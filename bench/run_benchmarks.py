#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Reproducible benchmark harness for the Pure-Blood Desktop Suite.

Measures cold-start wall-clock latency (min / avg ms) and peak resident set
size (peak RSS via `/usr/bin/time -f %M`) across the 12 installed Blood Desktop
binaries:
  launcher, sysmon, diskmap, calc, power, palette,
  bulky, thingy, webapp-manager, mintwelcome, fingwit, lightdm-settings
"""

from __future__ import annotations

import argparse
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import time
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import List, Optional, Sequence, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_LOCAL_BIN = Path.home() / ".local" / "bin"
DEFAULT_TARGET_DIR = REPO_ROOT / "target"
TIME_BIN = "/usr/bin/time"


@dataclass
class BenchSpec:
    name: str
    args: List[str]
    label: str


@dataclass
class BenchResult:
    name: str
    label: str
    binary_path: Optional[str]
    size_kb: Optional[float]
    status: str
    min_ms: Optional[float]
    avg_ms: Optional[float]
    peak_rss_mb: Optional[float]
    error: Optional[str] = None


def build_specs() -> List[BenchSpec]:
    sample_dir = str(REPO_ROOT / "systemd")
    return [
        BenchSpec("launcher", ["search", "term", "--limit", "5"], "launcher search term --limit 5"),
        BenchSpec("sysmon", ["summary"], "sysmon summary"),
        BenchSpec("diskmap", ["scan", sample_dir, "--limit", "10"], "diskmap scan systemd/ --limit 10"),
        BenchSpec("calc", ["sqrt(144) + 0xff"], 'calc "sqrt(144) + 0xff"'),
        BenchSpec("power", ["status"], "power status"),
        BenchSpec("palette", ["theme", "list"], "palette theme list"),
        BenchSpec("bulky", ["--preview", "--op", "case", "/etc/hosts"], "bulky --preview --op case /etc/hosts"),
        BenchSpec("thingy", ["apps"], "thingy apps"),
        BenchSpec("webapp-manager", ["list"], "webapp-manager list"),
        BenchSpec("mintwelcome", ["info"], "mintwelcome info"),
        BenchSpec("fingwit", ["status"], "fingwit status"),
        BenchSpec("lightdm-settings", ["show"], "lightdm-settings show"),
    ]


def resolve_binary(name: str, bin_dir: Optional[Path]) -> Optional[Path]:
    candidates: List[Path] = []
    if bin_dir is not None:
        candidates.append(bin_dir / name)
    candidates.append(DEFAULT_LOCAL_BIN / name)
    candidates.append(DEFAULT_TARGET_DIR / name)

    for candidate in candidates:
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return candidate

    found = shutil.which(name)
    return Path(found) if found else None


def measure_wall_ms(cmd: Sequence[str], runs: int, warmup: int) -> Tuple[Optional[float], Optional[float], Optional[str]]:
    for _ in range(warmup):
        proc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        if proc.returncode != 0:
            err = (proc.stderr or "").strip() or f"exit code {proc.returncode}"
            return None, None, err

    samples: List[float] = []
    for _ in range(runs):
        t0 = time.perf_counter()
        proc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        dt_ms = (time.perf_counter() - t0) * 1000.0
        if proc.returncode != 0:
            err = (proc.stderr or "").strip() or f"exit code {proc.returncode}"
            return None, None, err
        samples.append(dt_ms)

    return min(samples), statistics.mean(samples), None


def measure_peak_rss_mb(cmd: Sequence[str], runs: int) -> Tuple[Optional[float], Optional[str]]:
    if not Path(TIME_BIN).is_file():
        return None, f"{TIME_BIN} not found"

    rss_samples_kb: List[int] = []
    # Measure peak RSS across up to 3 invocations and take the max.
    rss_runs = max(1, min(runs, 3))
    for _ in range(rss_runs):
        proc = subprocess.run(
            [TIME_BIN, "-f", "%M", *cmd],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
        )
        if proc.returncode != 0:
            err = (proc.stderr or "").strip() or f"exit code {proc.returncode}"
            return None, err
        lines = [line.strip() for line in proc.stderr.splitlines() if line.strip()]
        if not lines:
            return None, "no RSS output from /usr/bin/time"
        try:
            rss_kb = int(lines[-1])
        except ValueError:
            return None, f"unparseable RSS: {lines[-1]!r}"
        rss_samples_kb.append(rss_kb)

    return max(rss_samples_kb) / 1024.0, None


def run_benchmark(spec: BenchSpec, bin_dir: Optional[Path], runs: int, warmup: int) -> BenchResult:
    binary = resolve_binary(spec.name, bin_dir)
    if binary is None:
        return BenchResult(
            name=spec.name,
            label=spec.label,
            binary_path=None,
            size_kb=None,
            status="MISSING",
            min_ms=None,
            avg_ms=None,
            peak_rss_mb=None,
            error="binary not found in ~/.local/bin or target/",
        )

    size_kb = binary.stat().st_size / 1024.0
    cmd = [str(binary), *spec.args]

    min_ms, avg_ms, wall_err = measure_wall_ms(cmd, runs=runs, warmup=warmup)
    if wall_err is not None:
        return BenchResult(
            name=spec.name,
            label=spec.label,
            binary_path=str(binary),
            size_kb=round(size_kb, 1),
            status="ERROR",
            min_ms=None,
            avg_ms=None,
            peak_rss_mb=None,
            error=wall_err,
        )

    peak_rss_mb, rss_err = measure_peak_rss_mb(cmd, runs=runs)
    return BenchResult(
        name=spec.name,
        label=spec.label,
        binary_path=str(binary),
        size_kb=round(size_kb, 1),
        status="OK" if rss_err is None else "PARTIAL",
        min_ms=round(min_ms, 2) if min_ms is not None else None,
        avg_ms=round(avg_ms, 2) if avg_ms is not None else None,
        peak_rss_mb=round(peak_rss_mb, 2) if peak_rss_mb is not None else None,
        error=rss_err,
    )


def format_table(results: Sequence[BenchResult], markdown: bool = False) -> str:
    headers = ["App", "Command", "Min (ms)", "Avg (ms)", "Peak RSS (MB)", "Size (KB)", "Status"]
    rows: List[List[str]] = []
    for r in results:
        rows.append([
            r.name,
            r.label,
            f"{r.min_ms:.2f}" if r.min_ms is not None else "-",
            f"{r.avg_ms:.2f}" if r.avg_ms is not None else "-",
            f"{r.peak_rss_mb:.2f}" if r.peak_rss_mb is not None else "-",
            f"{r.size_kb:.1f}" if r.size_kb is not None else "-",
            r.status if r.error is None else f"{r.status}: {r.error}",
        ])

    if markdown:
        lines = [
            "| " + " | ".join(headers) + " |",
            "| " + " | ".join(["---"] * len(headers)) + " |",
        ]
        for row in rows:
            lines.append("| " + " | ".join(row) + " |")
        return "\n".join(lines)

    widths = [max(len(h), *(len(row[i]) for row in rows)) for i, h in enumerate(headers)]
    sep = "-+-".join("-" * w for w in widths)
    out = [
        " | ".join(h.ljust(widths[i]) for i, h in enumerate(headers)),
        sep,
    ]
    for row in rows:
        out.append(" | ".join(row[i].ljust(widths[i]) for i in range(len(headers))))
    return "\n".join(out)


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Reproducible benchmark harness for Pure-Blood Desktop binaries."
    )
    parser.add_argument("--runs", type=int, default=5, help="Timed runs per binary (default: 5)")
    parser.add_argument("--warmup", type=int, default=1, help="Warmup runs per binary (default: 1)")
    parser.add_argument("--bin-dir", type=Path, default=None, help="Preferred directory containing binaries")
    parser.add_argument("--markdown", action="store_true", help="Print results as a Markdown table")
    parser.add_argument("--json", type=Path, default=None, help="Write full JSON benchmark report to path")
    return parser.parse_args(argv)


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = parse_args(argv)
    specs = build_specs()

    print(
        f"Blood Desktop Benchmark Harness — {platform.system()} {platform.release()} "
        f"({platform.machine()}), runs={args.runs}, warmup={args.warmup}"
    )
    print()

    results = [
        run_benchmark(spec, bin_dir=args.bin_dir, runs=args.runs, warmup=args.warmup)
        for spec in specs
    ]

    print(format_table(results, markdown=args.markdown))

    ok_results = [r for r in results if r.min_ms is not None and r.avg_ms is not None]
    rss_results = [r for r in results if r.peak_rss_mb is not None]
    size_results = [r for r in results if r.size_kb is not None]

    total_avg_ms = sum(r.avg_ms for r in ok_results if r.avg_ms is not None)
    total_rss_mb = sum(r.peak_rss_mb for r in rss_results if r.peak_rss_mb is not None)
    total_size_mb = sum(r.size_kb for r in size_results if r.size_kb is not None) / 1024.0

    print()
    print(
        f"Summary: {len(ok_results)}/{len(results)} binaries benchmarked | "
        f"Combined avg: {total_avg_ms:.2f} ms | "
        f"Combined peak RSS: {total_rss_mb:.2f} MB | "
        f"Total binary size: {total_size_mb:.2f} MB"
    )

    if args.json is not None:
        payload = {
            "host": {
                "system": platform.system(),
                "release": platform.release(),
                "machine": platform.machine(),
                "python": platform.python_version(),
            },
            "runs": args.runs,
            "warmup": args.warmup,
            "summary": {
                "benchmarked": len(ok_results),
                "total": len(results),
                "combined_avg_ms": round(total_avg_ms, 2),
                "combined_peak_rss_mb": round(total_rss_mb, 2),
                "total_size_mb": round(total_size_mb, 2),
            },
            "results": [asdict(r) for r in results],
        }
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote JSON report to {args.json}")

    return 0


if __name__ == "__main__":
    sys.exit(main())

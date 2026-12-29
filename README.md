# blood-debloat

Pure-Blood (`0.0.25`) drop-in replacements for bloated shell scripts, Python wrappers, and resident daemons audited from my wife's Linux Mint install.

> **Note:** These replacements were audited, built, and tuned specifically for a Linux Mint desktop install (Cinnamon / Ubuntu-based APT) — originally from my wife's Linux Mint machine — though most tools (`neofetch`, `xdg-open`, `search`, `blood-update-daemon`) work on other Debian/Ubuntu-based Linux desktops as well.

All binaries install into `~/.local/bin` (which precedes `/usr/local/bin` and `/usr/bin` on `$PATH`), so the original system files remain untouched and every replacement is instantly reversible.

## Included Replacements

| Binary | Replaces | Original Bloat | Blood Replacement |
|---|---|---|---|
| `neofetch` | `/usr/bin/neofetch` | 10,573 lines / 341 KB bash monolith; dozens of subshells per run | Direct `/proc`, `/sys`, `/etc`, `/var/lib/dpkg/status`, and `/usr/share/misc/pci.ids` reader + Mint ASCII logo |
| `xdg-open` | `/usr/bin/xdg-open` | 1,068 lines / 26 KB `/bin/sh` with chained DE heuristics | Direct `mimeapps.list` + `.desktop` resolver with detached `spawn_io` (`--resolve` supported) |
| `search` | `/usr/local/bin/search` | 67 lines bash using `find ... -exec grep ... {} \;` (1 fork per file) | Single in-process recursive directory walker & colored substring matcher |
| `apt` | `/usr/local/bin/apt` | 206 lines Python 3 wrapper (boots Python on every `apt` call + pipes to `sort`/`highlight-mint`) | Native Blood dispatcher with in-process `sort` & ANSI highlighting |
| `blood-update-daemon` | `mintUpdate` daemon | ~57 MB RSS resident Python/GTK process | Oneshot APT update checker + `systemd --user` timer (**0 MB RSS** idle, `< 2 MB` `--status`) |

## Benchmarks

Measured on this machine (**Lenovo Yoga 7 16IRL8**, 13th Gen Intel i5-1335U, Linux Mint 22.3 Cinnamon, Kernel `7.0.0-44-generic`, Blood `0.0.25`, `--release` builds, 5 runs each; peak RSS via `/usr/bin/time -f %M`):

| Benchmark | Original (min / avg, peak RSS) | Blood (min / avg, peak RSS) | Speedup |
|---|---|---|---|
| `neofetch --stdout` | 361.6 / 433.8 ms (28.5 MB) | **2.3 / 2.6 ms (4.1 MB)** | **166.9× faster** |
| `apt help install htop` | 18.2 / 21.1 ms (12.5 MB) | **0.6 / 0.8 ms (2.0 MB)** | **27.8× faster** |
| `xdg-open --resolve` vs `xdg-mime query` | 6.8 / 7.7 ms (2.5 MB) | **0.6 / 0.7 ms (2.1 MB)** | **11.0× faster** |
| `search` (23 files in `rook/src`) | 22.5 / 24.6 ms (3.5 MB) | **2.4 / 2.7 ms (2.0 MB)** | **9.3× faster** |
| `apt version bash` | 32.5 / 34.8 ms (12.6 MB) | **11.9 / 12.1 ms (9.8 MB)** | **2.9× faster** |
| `apt policy bash` | 54.2 / 58.2 ms (76.1 MB) | **38.7 / 40.5 ms (76.2 MB)** | **1.4× faster** |
| `blood-update-daemon --status` | — | **0.5 / 0.8 ms (1.9 MB peak, 0 MB idle)** | Replaces **57.1 MB** resident `mintUpdate` |

*(For `blood-update-daemon --once`, total wall time is ~711 ms while `apt-get -s` reads the APT cache, then it exits cleanly to **0 MB RSS idle** until the next 2-hour `systemd --user` timer tick.)*

**Release binary sizes:** `search` (217 KB), `xdg-open` (448 KB), `blood-update-daemon` (479 KB), `neofetch` (495 KB), `apt` (497 KB).

## Building & Installing

```sh
export BLOOD_CC=~/.local/llvm-18/usr/bin/clang-18

blood check .
blood test .

mkdir -p target
blood build neofetch.main --release -o target/neofetch
blood build xdg_open.main --release -o target/xdg-open
blood build mint_search.main --release -o target/search
blood build mint_apt.main --release -o target/apt
blood build update_daemon.main --release -o target/blood-update-daemon

install -m 755 target/neofetch target/xdg-open target/search target/apt target/blood-update-daemon ~/.local/bin/
```

## Enabling the Lightweight Update Timer (Replacing `mintUpdate`)

```sh
mkdir -p ~/.config/systemd/user
cp systemd/blood-update-daemon.service systemd/blood-update-daemon.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now blood-update-daemon.timer
```

Check cached status anytime in `< 1 ms`:

```sh
blood-update-daemon --status
blood-update-daemon --json
```

To also stop `mintUpdate` from autostarting on login, override its XDG autostart entry:

```sh
mkdir -p ~/.config/autostart
printf '[Desktop Entry]\nType=Application\nName=mintUpdate\nHidden=true\n' > ~/.config/autostart/mintupdate.desktop
```

## Uninstalling

Remove any binary from `~/.local/bin/` (`rm ~/.local/bin/{neofetch,xdg-open,search,apt,blood-update-daemon}`) to immediately fall back to the original system scripts.

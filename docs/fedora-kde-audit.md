# Fedora 45 KDE Plasma audit (this machine)

Audit host: `minis` — Fedora Linux 45 (KDE Plasma Desktop Edition), KDE Plasma 6.8.4,
KDE Frameworks 6.33.0, Qt 6.12.1, kernel `7.3.9-300.fc45.x86_64`, AMD Ryzen 5 7640HS
(12 threads), 64 GiB RAM. Toolchain: Blood `0.0.25`, Clang 23.1.8, `--release` builds.

This audit looked for two kinds of bloat:

1. **Interpreted CLIs/wrappers** in `/usr/bin`, `/usr/sbin`, `/usr/libexec` (size, line
   count, startup latency, peak RSS) that are invoked frequently or launch heavy toolkits.
2. **Resident desktop daemons** at login (RSS), separating scripts from C++/Qt session
   components that are not reasonable drop-in rewrites.

## What already applies from the Linux Mint packages

| Existing package | On this Fedora KDE machine | Notes |
|---|---|---|
| `xdg-open` | **Use it** | `/usr/bin/xdg-open` is 1,267 lines / 32 KB of `/bin/sh` here. The existing pure-Blood resolver works on Fedora KDE (tested `--resolve` on URLs and local files); it now also checks desktop-prefixed system `mimeapps.list` files such as `/usr/share/applications/kde-mimeapps.list` and validates the chosen `.desktop` exists. |
| `search` | Optional | Fedora has no `/usr/local/bin/search` command to replace, but the Blood `search` binary is still usable as a fast recursive grep. |
| `inxi`, `neofetch` | Not applicable | Not installed on Fedora. `fastfetch` 2.68.1 is a native binary and already fast; `kinfo` covers KDE's own system-info tool (below). |
| `apt`, `mintupdate-cli`, `mintreport`, `mintinstall`, `mintbackup`, `mintstick`, `sticky`, `blood-update-daemon` | Not applicable | Linux Mint / APT / Cinnamon specific. Fedora uses native C++ `dnf5` 5.4.10, not Python `dnf4`. |

## Rewritten in pure Blood for Fedora KDE

| New package | Replaces | Original bloat | What the Blood version does |
|---|---|---|---|
| `kinfo` | `/usr/bin/kinfo` | 588-byte shell wrapper that runs `kcmshell6 kcm_about-distro`; costs **~0.58 s and ~190 MB RSS** per call | Reads `/etc/os-release`, `/proc`, `/sys/class/drm`, `/run/udev/data/+dmi:id` (same DMI memory database KDE reads), `libdrm`'s `amdgpu.ids` / `pci.ids`, and KDE/Qt library symlink versions directly. Byte-for-byte identical output on this host. |
| `xdg-mime` | `/usr/bin/xdg-mime` | 1,794 lines / 48 KB of `/bin/sh`; shells out to desktop helpers | Parses `/usr/share/mime/globs2`, magic bytes, `mimeapps.list`, `defaults.list`, `mimeinfo.cache` and `.desktop` files in-process. Implements `query filetype`, `query default`, `default`, `install`, `uninstall`, `--help`, `--manual`, `--version`. |
| `xdg-settings` | `/usr/bin/xdg-settings` | 1,608 lines / 44 KB of `/bin/sh`; repeatedly forks `xdg-mime`, `kreadconfig6`, `kwriteconfig6` | Implements `get`/`check`/`set` for `default-web-browser` and `default-url-scheme-handler` on KDE and generic XDG desktops by reading/writing `mimeapps.list`, `kdeglobals` and `emaildefaults` directly. |

### Head-to-head benchmarks (Fedora 45 KDE, Blood 0.0.25 `--release`)

Averages over 40 runs (10 for `kinfo`; peak RSS via `/usr/bin/time -f %M`):

| Benchmark | Original avg (peak RSS) | Blood avg (peak RSS) | Speedup |
|---|---|---|---|
| `kinfo` | 583.7 ms (189.9 MB) | **4.0 ms (2.4 MB)** | **~146× faster, ~79× less RAM** |
| `xdg-mime query default text/plain` | 35.3 ms (5.0 MB) | **1.16 ms (2.5 MB)** | **30.3× faster** |
| `xdg-mime query default application/pdf` | 13.9 ms (4.9 MB) | **0.97 ms (2.5 MB)** | **14.3× faster** |
| `xdg-mime query filetype /bin/ls` | 12.7 ms (17.8 MB) | **1.24 ms (2.7 MB)** | **10.3× faster** |
| `xdg-mime query filetype /etc/hosts` | 12.9 ms (17.9 MB) | **5.67 ms (13.1 MB)** | **2.3× faster** (extensionless text uses `/usr/bin/file` fallback) |
| `xdg-mime --version` | 1.69 ms (3.9 MB) | **0.81 ms (2.4 MB)** | **2.1× faster** |
| `xdg-settings get default-web-browser` | 17.1 ms (4.9 MB) | **0.85 ms (2.5 MB)** | **20.1× faster** |
| `xdg-settings check default-web-browser google-chrome.desktop` | 53.7 ms (5.0 MB) | **1.07 ms (2.5 MB)** | **50.1× faster** |
| `xdg-settings get default-url-scheme-handler https` | 17.7 ms (4.9 MB) | **1.07 ms (2.5 MB)** | **16.5× faster** |
| `xdg-settings check default-url-scheme-handler https google-chrome.desktop` | 32.0 ms (4.8 MB) | **1.06 ms (2.5 MB)** | **30.1× faster** |
| `xdg-settings set default-web-browser org.mozilla.firefox.desktop` (temp config) | 290.1 ms | **59.6 ms** | **4.9× faster** (dominated by `kbuildsycoca6`) |
| `xdg-mime default org.mozilla.firefox.desktop application/pdf` (temp config) | 64.1 ms | **57.9 ms** | **1.1× faster** (both wait on `kbuildsycoca6`) |

Release binary sizes: `kinfo` 286 KB, `xdg-mime` 598 KB, `xdg-settings` 610 KB (1.49 MB total
for all three; existing `xdg-open` is 460 KB).

### Behaviour notes

- `xdg-mime query filetype` uses `/usr/share/mime/globs2` first, then strong magic-byte
  signatures, then `/usr/bin/file --mime-type` as a fallback for exotic/extensionless
  files, matching upstream's generic path.
- `xdg-settings get default-url-scheme-handler mailto` returns the clean desktop-file
  name (e.g. `io.github.billsecond.mailcraft.desktop`). Upstream xdg-utils 1.2.1
  accidentally prints a debug line (`handler is ...`) and the full `.desktop` path;
  this replacement follows the documented behaviour instead.
- `kinfo` falls back to `/sys/devices/system/memory` blocks if `/run/udev/data/+dmi:id`
  is unavailable, and to `MemTotal` if neither source is readable.

## Audited, but NOT rewritten (and why)

| Candidate | Size / composition | Measured / observed | Verdict |
|---|---|---|---|
| `firewall-cmd` / `firewall-config` / `firewall-offline-cmd` | 4,080 / 7,833 / ~2,500 lines Python | `firewall-cmd --list-all`: ~210 ms, 46.6 MB RSS; `firewalld` daemon: 53 MB RSS Python | **Not warranted now.** The CLI is a thin client over firewalld's D-Bus + polkit API and live runtime state; a file-only Blood rewrite would not be a safe drop-in for zone/interface changes. Security-critical; keep upstream. |
| `sensors-detect` | 7,692 lines / 220 KB Perl | Run rarely (hardware probe / module loading) | **Not warranted.** Large hardware database and risky probing logic; no frequent startup cost. |
| `alsa-info.sh` | 1,023 lines / 30 KB bash | Only used for audio bug reports | **Deferred.** Possible future pure-Blood diagnostic collector, but low call frequency and its output contract is consumed by bug triage. |
| `fpaste` | 1,221 lines / 37 KB Python | Niche Fedora pastebin upload | **Not warranted.** Main value is HTTPS multipart upload; not a desktop hot path. |
| `kvm_stat` | 1,888 lines / 64 KB Python | Fails immediately here: KVM module not loaded | **Not applicable** on this machine. |
| `quickemu` / `quickget` | 2,992 / 4,059 lines bash (118 KB / 157 KB) | Rarely used VM manager | **Not warranted.** Large, actively maintained orchestration app; a Blood rewrite would be a risky reimplementation, not a drop-in. |
| `dracut` | 3,612 lines / 130 KB bash | Boot-critical initramfs generation | **Never rewrite** as a drop-in for convenience; boot-critical. |
| `reporter-bugzilla` | 927 lines / 37 KB Python | Low-frequency bug reporting CLI | **Not warranted.** Network + Bugzilla workflow; low ROI. |
| `xdg-email`, `xdg-screensaver`, `xdg-desktop-menu`, `xdg-desktop-icon`, `xdg-icon-resource` | 697–1,493 lines each, 23–45 KB shell | Remaining xdg-utils scripts | **Future candidates** (same approach as `xdg-mime`/`xdg-settings`); lower call frequency than open/mime/settings. |
| `abrt` helpers and daemons | 3 MB package; mostly C++ ELF plus small Python helpers | Resident at login: `abrtd` 14.5 MB, `abrt-dump-journal-*` 62.5 MB combined, `abrt-applet` 22.4 MB, `abrt-dbus` 14.9 MB (~114 MB total) | **Not a Blood rewrite.** Deep systemd/journal/coredump/Bugzilla integration. If crash reporting is not needed, disable/remove ABRT via systemd instead. |
| Plasma / KDE session daemons | Compiled C++/Qt (not scripts) | `plasmashell` 460 MB, `kwin_wayland` 275 MB, `plasma-keyboard` 193 MB, `kded6` 100 MB, `kwalletd6` 60 MB, `kactivitymanagerd` 48 MB, `baloo_file` 39 MB + idle monitor 25 MB | **Not practical drop-in Blood rewrites.** Core compositor/shell components. Optional ones worth disabling if unused: virtual keyboard (`plasma-keyboard`) and Baloo file indexer (`balooctl6 disable`); ABRT if unwanted. |

## Building the three new packages

```sh
export PATH="/path/to/blood-0.0.25-toolchain:$PATH"
export BLOOD_CC=/path/to/clang-23

blood check packages/kinfo packages/xdg-mime packages/xdg-settings
blood test  packages/kinfo packages/xdg-mime packages/xdg-settings

mkdir -p target
blood build kinfo.main        --release -o target/kinfo
blood build xdg_mime.main     --release -o target/xdg-mime
blood build xdg_settings.main --release -o target/xdg-settings
# plus the existing Fedora-relevant replacement:
blood build xdg_open.main     --release -o target/xdg-open

install -m 755 target/kinfo target/xdg-mime target/xdg-settings target/xdg-open ~/.local/bin/
```

Installing into `~/.local/bin` shadows `/usr/bin/{kinfo,xdg-mime,xdg-settings,xdg-open}`
for the user only; deleting those four files from `~/.local/bin` restores the originals.

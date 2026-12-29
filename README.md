# blood-debloat

Pure-Blood (`0.0.25`) drop-in replacements for bloated shell scripts, Perl/Python wrappers, and resident daemons audited from my wife's Linux Mint install, plus Fedora KDE Plasma additions (`kinfo`, `xdg-mime`, `xdg-settings`).

> **Note:** The first 12 replacements were audited, built, and tuned for a Linux Mint desktop install (Cinnamon / Ubuntu-based APT), though most tools (`neofetch`, `inxi`, `xdg-open`, `search`, `blood-update-daemon`, `sticky`, `mintbackup`, `mintstick`) work on other Debian/Ubuntu-based Linux desktops as well. The `kinfo`, `xdg-mime`, and `xdg-settings` packages were audited on Fedora 45 KDE Plasma; see [`docs/fedora-kde-audit.md`](docs/fedora-kde-audit.md) for the scan and reject list.

All 15 binaries install into `~/.local/bin` (which precedes `/usr/local/bin` and `/usr/bin` on `$PATH`), so the original system files remain untouched and every replacement is instantly reversible.

## Included Replacements (15 Pure-Blood Binaries)

| Binary | Replaces | Original Bloat | Blood Replacement |
|---|---|---|---|
| `inxi` | `/usr/bin/inxi` | 38,457 lines / 1.3 MB Perl monolith | Direct `/proc`, `/sys`, `/etc`, `/usr/share/misc/pci.ids` reader (`-b`, `-F`, `-S`, `-M`, `-B`, `-C`, `-G`, `-A`, `-N`, `-D`, `-I`, `-z`, `-c0`) |
| `neofetch` | `/usr/bin/neofetch` | 10,573 lines / 341 KB bash monolith | Direct `/proc`, `/sys`, `/etc`, `/var/lib/dpkg/status`, and `pci.ids` reader + Mint ASCII logo |
| `xdg-open` | `/usr/bin/xdg-open` | 1,068 lines / 26 KB `/bin/sh` (Fedora: 1,267 lines / 32 KB) | Direct `mimeapps.list` (including desktop-prefixed lists like `kde-mimeapps.list`) + `.desktop` resolver with detached `spawn_io` (`--resolve` supported) |
| `search` | `/usr/local/bin/search` | 67 lines bash (`find -exec grep {} \;`, 1 fork/file) | Single in-process recursive directory walker & colored substring matcher |
| `apt` | `/usr/local/bin/apt` + `mintsystem` Python helpers | 206 lines Python 3 + `mint-apt-recommends.py` + `mint-apt-download.py` | Native Blood dispatcher with in-process `sort`, ANSI highlighting, native `recommends`, and native `download` |
| `blood-update-daemon` | `mintUpdate` daemon | ~57 MB RSS resident Python/GTK process | Oneshot APT update checker + `systemd --user` timer (**0 MB RSS** idle, `< 2 MB` `--status`) |
| `mintupdate-cli` | `/usr/bin/mintupdate-cli` | Python 3 CLI (part of 5,542-line `mintUpdate`) | Pure-Blood `list` / `upgrade` CLI with `-s`, `-k`, `-i`, `/etc/mintupdate.blacklist`, `-r`, `-d`, `-y` |
| `mintreport` | `mintreport` / `mintreport-tray` | 2,994 lines Python/GTK (autostarted on login) | **Native Blood `pkg/ui` GUI** (Reports + `inxi` System Info tabs) + headless CLI & `systemd --user` timer (**0 MB RSS** idle) |
| `mintinstall` | `/usr/bin/mintinstall` | 4,241 lines Python/GTK Software Manager | **Native Blood `pkg/ui` GUI** + CLI scanning `/var/lib/apt/lists/*_Packages` & `/var/lib/dpkg/status` directly |
| `mintbackup` | `/usr/bin/mintbackup` | 912 lines Python/GTK Backup Tool | **Native Blood `pkg/ui` GUI** + CLI for `backup-packages`, `restore-packages`, `backup-home`, `restore-home` |
| `mintstick` | `/usr/bin/mintstick` | Python/GTK USB Image Writer & Formatter | **Native Blood `pkg/ui` GUI** (`-m iso` / `-m format`) + CLI scanning `/sys/block/*/removable` (hard-refuses internal drives) |
| `sticky` | `/usr/bin/sticky` | Python/GTK Sticky Notes (autostarted on login) | **Native Blood `pkg/ui` Notes GUI** (sidebar, search, colors, pin, auto-save) + sub-millisecond CLI |
| `kinfo` | `/usr/bin/kinfo` | 588-byte shell wrapper launching `kcmshell6 kcm_about-distro` (~0.58 s / ~190 MB RSS) | Direct `/etc/os-release`, `/proc`, `/sys`, udev DMI memory db, `amdgpu.ids` / `pci.ids` and KDE/Qt library-version reader; byte-identical output |
| `xdg-mime` | `/usr/bin/xdg-mime` | 1,794 lines / 48 KB `/bin/sh` | Direct `globs2` + magic + `mimeapps.list` + `.desktop` resolver; `query`, `default`, `install`, `uninstall` |
| `xdg-settings` | `/usr/bin/xdg-settings` | 1,608 lines / 44 KB `/bin/sh` | Direct `mimeapps.list` / `kdeglobals` / `emaildefaults` get/check/set for `default-web-browser` and `default-url-scheme-handler` |

## Benchmarks

Measured on this machine (**Lenovo Yoga 7 16IRL8**, 13th Gen Intel i5-1335U, Linux Mint 22.3 Cinnamon, Kernel `7.0.0-44-generic`, Blood `0.0.25`, `--release` builds; peak RSS via `/usr/bin/time -f %M`):

### Head-to-Head vs Original Scripts / Tools

| Benchmark | Original (min / avg, peak RSS) | Blood (min / avg, peak RSS) | Speedup |
|---|---|---|---|
| `inxi -Fxxrzc0` | 1,562.0 / 1,620.7 ms (96.5 MB) | **2.3 / 2.6 ms (3.3 MB)** | **629.5× faster** |
| `inxi -bc0` | 1,306.3 / 1,358.4 ms (87.1 MB) | **2.3 / 2.4 ms (3.3 MB)** | **554.9× faster** |
| `neofetch --stdout` | 361.6 / 433.8 ms (28.5 MB) | **2.3 / 2.6 ms (4.1 MB)** | **166.9× faster** |
| `mintupdate-cli --help` | 64.1 / 67.3 ms (36.5 MB) | **0.6 / 0.9 ms (2.0 MB)** | **77.9× faster** |
| `apt help install htop` | 18.2 / 21.1 ms (12.5 MB) | **0.6 / 0.8 ms (2.0 MB)** | **27.8× faster** |
| `xdg-open --resolve` vs `xdg-mime query` | 6.8 / 7.7 ms (2.5 MB) | **0.6 / 0.7 ms (2.1 MB)** | **11.0× faster** |
| `search` (23 files in `rook/src`) | 22.5 / 24.6 ms (3.5 MB) | **2.4 / 2.7 ms (2.0 MB)** | **9.3× faster** |
| `apt recommends bash` | 882.5 / 905.8 ms (161.2 MB) | **198.0 / 200.6 ms (84.5 MB)** | **4.5× faster** |
| `apt version bash` | 32.5 / 34.8 ms (12.6 MB) | **11.9 / 12.1 ms (9.8 MB)** | **2.9× faster** |
| `apt policy bash` | 54.2 / 58.2 ms (76.1 MB) | **38.7 / 40.5 ms (76.2 MB)** | **1.4× faster** |
| `mintupdate-cli list` | 513.2 / 514.2 ms (125.2 MB) | 760.6 / 766.5 ms (**116.3 MB**) | 0.7× (shells to `apt-get -s`, lower RAM) |

### Lightweight Replacements for Python/GTK Daemons & Apps

| Command | Blood (min / avg, peak RSS) | Notes |
|---|---|---|
| `blood-update-daemon --status` | **0.5 / 0.8 ms (1.9 MB peak, 0 MB idle)** | Replaces ~57.1 MB resident `mintUpdate` |
| `mintbackup backup-home --dry-run` | **0.5 / 0.6 ms (2.0 MB peak)** | Replaces 912-line Python/GTK app |
| `sticky list` | **0.6 / 0.8 ms (1.8 MB peak, 0 MB idle)** | Replaces autostarted Python/GTK Sticky Notes |
| `mintstick --list` | **0.7 / 0.8 ms (2.1 MB peak)** | Replaces Python/GTK USB Writer/Formatter |
| `mintreport --check --no-notify` | **3.5 / 3.7 ms (6.3 MB peak, 0 MB idle)** | Replaces 2,994-line Python/GTK `mintreport-tray` |
| `mintinstall search firefox --limit 10` | **176.8 / 185.4 ms** | Scans full APT `Packages` lists directly in-process |

**Total release binary size (Mint tools combined):** **5.2 MB** (`217 KB – 566 KB` each).

### Fedora 45 KDE Plasma Additions (measured on an AMD Ryzen 5 7640HS host, Blood `0.0.25`)

| Benchmark | Original avg (peak RSS) | Blood avg (peak RSS) | Speedup |
|---|---|---|---|
| `kinfo` | 583.7 ms (189.9 MB) | **4.0 ms (2.4 MB)** | **~146× faster, ~79× less RAM** |
| `xdg-mime query default text/plain` | 35.3 ms (5.0 MB) | **1.16 ms (2.5 MB)** | **30.3× faster** |
| `xdg-mime query default application/pdf` | 13.9 ms (4.9 MB) | **0.97 ms (2.5 MB)** | **14.3× faster** |
| `xdg-mime query filetype /bin/ls` | 12.7 ms (17.8 MB) | **1.24 ms (2.7 MB)** | **10.3× faster** |
| `xdg-mime query filetype /etc/hosts` | 12.9 ms (17.9 MB) | **5.67 ms (13.1 MB)** | **2.3× faster** |
| `xdg-settings get default-web-browser` | 17.1 ms (4.9 MB) | **0.85 ms (2.5 MB)** | **20.1× faster** |
| `xdg-settings check default-web-browser google-chrome.desktop` | 53.7 ms (5.0 MB) | **1.07 ms (2.5 MB)** | **50.1× faster** |
| `xdg-settings get default-url-scheme-handler https` | 17.7 ms (4.9 MB) | **1.07 ms (2.5 MB)** | **16.5× faster** |
| `xdg-settings check default-url-scheme-handler https google-chrome.desktop` | 32.0 ms (4.8 MB) | **1.06 ms (2.5 MB)** | **30.1× faster** |
| `xdg-settings set default-web-browser org.mozilla.firefox.desktop` (temp config) | 290.1 ms | **59.6 ms** | **4.9× faster** (dominated by `kbuildsycoca6`) |
| `xdg-mime default org.mozilla.firefox.desktop application/pdf` (temp config) | 64.1 ms | **57.9 ms** | **1.1× faster** (both wait on `kbuildsycoca6`) |

Release sizes for the three Fedora additions: `kinfo` 286 KB, `xdg-mime` 598 KB,
`xdg-settings` 610 KB. The existing `xdg-open` replacement also works on Fedora KDE.
See [`docs/fedora-kde-audit.md`](docs/fedora-kde-audit.md) for the full scan, rejected
candidates (firewalld, ABRT, quickemu, dracut, Plasma daemons, etc.), and reasons.

## Building & Installing

### Prerequisites (for the 5 Native `pkg/ui` Desktop GUIs)

```sh
sudo apt install clang-19 libwayland-dev libxcb1-dev libxcb-randr0-dev libxkbcommon-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev
# Unpack wgpu-native v29 (gfx-rs/wgpu-native) headers & lib into /usr/local/{include/webgpu,lib}:
# sudo cp -r wgpu-native/include/webgpu /usr/local/include/ && sudo cp wgpu-native/lib/libwgpu_native.so /usr/local/lib/ && sudo ldconfig
```

```sh
export BLOOD_CC=/usr/bin/clang-19

blood check .
blood test .

mkdir -p target
for pair in \
  "neofetch.main:neofetch" \
  "xdg_open.main:xdg-open" \
  "mint_search.main:search" \
  "mint_apt.main:apt" \
  "update_daemon.main:blood-update-daemon" \
  "mintupdate_cli.main:mintupdate-cli" \
  "inxi.main:inxi" \
  "mintreport.main:mintreport" \
  "mintbackup.main:mintbackup" \
  "mintstick.main:mintstick" \
  "mintinstall.main:mintinstall" \
  "sticky.main:sticky" \
  "kinfo.main:kinfo" \
  "xdg_mime.main:xdg-mime" \
  "xdg_settings.main:xdg-settings"; do
  entry="${pair%%:*}"
  out="${pair##*:}"
  blood build "$entry" --release -o "target/$out"
done

install -m 755 target/* ~/.local/bin/
```

## Enabling the Lightweight Systemd Timers (Replacing `mintUpdate` & `mintreport-tray`)

```sh
mkdir -p ~/.config/systemd/user
cp systemd/*.service systemd/*.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now blood-update-daemon.timer blood-mintreport.timer
```

To disable the original Python/GTK autostart entries on login:

```sh
mkdir -p ~/.config/autostart
printf '[Desktop Entry]\nType=Application\nName=mintUpdate\nHidden=true\n' > ~/.config/autostart/mintupdate.desktop
printf '[Desktop Entry]\nType=Application\nName=mintreport\nHidden=true\n' > ~/.config/autostart/mintreport.desktop
printf '[Desktop Entry]\nType=Application\nName=sticky\nHidden=true\n' > ~/.config/autostart/sticky.desktop
```

## Uninstalling

Remove any binary from `~/.local/bin/` to immediately fall back to the original system script or app.

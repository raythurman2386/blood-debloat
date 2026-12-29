# blood-debloat

Pure-Blood (`0.0.25`) drop-in replacements for bloated shell scripts, Python wrappers, and resident daemons audited from my wife's Linux Mint install.

> **Note:** These replacements were audited, built, and tuned specifically for a Linux Mint desktop install (Cinnamon / Ubuntu-based APT) — originally from my wife's Linux Mint machine — though most tools (`neofetch`, `xdg-open`, `search`, `blood-update-daemon`) work on other Debian/Ubuntu-based Linux desktops as well.

All binaries install into `~/.local/bin` (which precedes `/usr/local/bin` and `/usr/bin` on `$PATH`), so the original system files remain untouched and every replacement is instantly reversible.

## Included Replacements

| Binary | Replaces | Original Bloat | Blood Replacement |
|---|---|---|---|
| `neofetch` | `/usr/bin/neofetch` | 10,573 lines / 341 KB bash monolith; dozens of subshells per run | Direct `/proc`, `/sys`, `/etc`, `/var/lib/dpkg/status` reader + Mint ASCII logo |
| `xdg-open` | `/usr/bin/xdg-open` | 1,068 lines / 26 KB `/bin/sh` with chained DE heuristics | Direct `mimeapps.list` + `.desktop` resolver with detached `spawn_io` (`--resolve` supported) |
| `search` | `/usr/local/bin/search` | 67 lines bash using `find ... -exec grep ... {} \;` (1 fork per file) | Single in-process recursive directory walker & colored substring matcher |
| `apt` | `/usr/local/bin/apt` | 206 lines Python 3 wrapper (boots Python on every `apt` call + pipes to `sort`/`highlight-mint`) | Native Blood dispatcher with in-process `sort` & ANSI highlighting |
| `blood-update-daemon` | `mintUpdate` daemon | ~56.5 MB RSS resident Python/GTK process | Oneshot APT update checker + `systemd --user` timer (**0 MB RSS** idle, `< 3 MB` peak) |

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

# Security Policy

## Scope

`blood-debloat` contains native Blood (`0.0.25`) drop-in replacements for local desktop utilities (`neofetch`, `xdg-open`, `search`, `apt`, `blood-update-daemon`).

- None of the binaries open network sockets or listen on ports.
- `apt` delegates privileged operations to `/usr/bin/apt`, `apt-get`, `dpkg`, and `sudo` without shell interpolation (`sh -c`).
- `blood-update-daemon` runs unprivileged as a `systemd --user` oneshot service using `apt-get -s -o Debug::NoLocking=true upgrade`.
- Blood itself is currently pre-alpha (`0.0.25`); none of these tools use Blood's cryptography or TLS modules.

## Reporting a Vulnerability

If you discover a security issue (such as argument injection, command execution, or unsafe path handling), please report it privately via GitHub Security Advisories on this repository rather than opening a public issue.

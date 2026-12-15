# Changelog

## [v1.2] - 2026-12-15
### Fixed
- Guarded `systemctl restart bluefalcon-panel` in `install.sh` and `uninstall.sh` with `BF_FROM_PANEL != 1` so installing or uninstalling from the Web Panel `+ Add Module` store completes cleanly with exit code `0` instead of receiving `SIGTERM` mid-script.

## [v1.1] - 2026-12-15
### Added
- Built shared core engine (`core/actions.sh`) covering system updates, essential utilities & Docker Engine + Compose, anti-lockout SSH hardening, Kernel BBR, Fail2Ban, anti-lockout UFW, and persistent Swap management.
- Built standalone `install.sh`, interactive `cli.sh` (`bf-essentials` with Option 5 Web Panel delegation to `bf-panel`), and `uninstall.sh` with automatic `bluefalcon-panel` reload hooks and Rule 11 TTY hygiene.
- Added drop-in `panel_plugin/` (`manifest.json`, `routes.py`, `templates/essentials.html`) with 4 Sanaie-styled tabs streaming live output into the unified Web Panel's Deployment Terminal.
- Added end-to-end plugin integration tests (`tests/test_essentials_plugin.py`).

## [v1.0] - 2026-12-15
### Added
- Initial repository scaffold for **BlueFalcon Server Essentials** (Part of the [BlueFalcon Server Suite](https://github.com/bluefalcon2270/bluefalcon-server-suite)).

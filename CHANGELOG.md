# Changelog

## [v1.20] - 2026-12-19
### Changed
- **Unified Server Suite Compatibility:** Updated Web Panel port/UFW lookups, test imports, and README links to use the unified **BlueFalcon Server Suite v10.0** (`/opt/bluefalcon/suite`, with `/opt/bluefalcon/panel` fallback).

## [v1.19] - 2026-12-18
### Changed
- **Mobile Header Inline Badges (`panel_plugin/templates/essentials.html`):** Placed `Installed` and `Missing` pills on the same row as `System & Packages` (right-aligned) on phone screens with tighter sizing under `480px`, keeping `Apply Selected` + `⋯` full-width on row 2 and desktop centered.

## [v1.18] - 2026-12-18
### Fixed
- **Mobile Status Badges Alignment (`panel_plugin/templates/essentials.html`):** Centered the static `Installed` and `Missing` pills on phone screens (`justify-self-center`) instead of left-aligning them.

## [v1.17] - 2026-12-18
### Changed
- **System & Packages Header (`panel_plugin/templates/essentials.html`):** Converted `Installed` and `Missing` pills into static non-clickable status counters centered on the same row as the `System & Packages` title, and grouped `Select Missing` / `Select All` / `Clear` into the compact `⋯` menu beside `Apply Selected` on both desktop and mobile (matching the phone layout).

## [v1.16] - 2026-12-17
### Changed
- **Local Workspace Layout:** Updated `.agents/AGENTS.md` and `tests/test_essentials_plugin.py` sibling `Panel` path to match `d:\Dev\Github\BlueFalcon\10- Server Suite\`.

## [v1.15] - 2026-12-17
### Fixed
- **SSH Password Login Toggle Override (`core/actions.sh`):** Wrote SSH directives into `/etc/ssh/sshd_config.d/00-bluefalcon.conf` (which loads before `50-cloud-init.conf` under OpenSSH's first-match-wins rule) alongside `sshd_config`, disabled `KbdInteractiveAuthentication` when turning off `PasswordAuthentication`, and added an anti-lockout guard preventing both Password and SSH Key login from being disabled at the same time.

## [v1.14] - 2026-12-17
### Changed
- **Symmetric Living `Installed` & `Missing` Stat Pills (`panel_plugin/templates/essentials.html`):** Replaced uneven status chips in `System & Packages` with centered, equal-width/equal-height interactive stat pills featuring pulsing status dots and vivid tabular counts on both desktop and mobile.

## [v1.13] - 2026-12-17
### Changed
- **Single-Row Sub-Tabs & Global 4-Style Mobile Toolbar (`panel_plugin/templates/essentials.html`):** Switched top tabs (`System & Packages`, `SSH Settings`, `Hardening & Tuning`) to single-row `.bf-subtabs`, hooked `System & Packages` actions (`Select Missing`, `Select All`, `Clear`, `Apply Selected`) into the global `.bf-action-bar` previewer, and made `+ Add SSH Key` symmetric full-width on mobile.

### Fixed
- **Zero Mobile Table Clipping (`panel_plugin/templates/essentials.html`):** Applied fixed column widths and compact mobile padding on `.ess-pkg-table` so `Checkbox | Item | Status` fits 100% inside narrow phone screens without clipping `System` / `Installed` / `Missing` badges.

## [v1.12] - 2026-12-17
### Fixed
- **Pixel-Exact Swap Slider Alignment (`panel_plugin/templates/essentials.html`):** Aligned `1G`–`8G` tick marks using exact 7-interval percentage offsets inset by half the thumb diameter (`9px`), added an active blue progress track fill, and removed the focus border outline around the range track.

## [v1.11] - 2026-12-17
### Changed
- **Single-Row `SSH Access` with Dual Apply (`core/actions.sh`, `panel_plugin/routes.py`, `essentials.html`):** Moved `Apply` to the far right (`SSH Port | SSH Username | Apply`) and updated it to save both the SSH port and the active SSH username cleanly (creating the Linux sudo user and syncing authorized keys if needed).
- **Balanced `Hardening & Tuning` Grid (`essentials.html`):** Placed `Kernel BBR`, `Fail2Ban`, and `UFW Firewall` in an equal-height 3-column top row with `Swap File` spanning full-width underneath as a sleek horizontal slider card with zero dead space.

## [v1.10] - 2026-12-17
### Added
- **Unified `System & Packages` Table with Smart Auto-Update (`core/actions.sh`, `panel_plugin/routes.py`, `essentials.html`):** Locked in the clean Table List layout under `System & Packages`, integrated `Update Package Lists` (`apt-get update`) and `Upgrade System Packages` (`apt-get upgrade`) as selectable rows at the top, and added Snappy-Driver–style auto-checking of `Update Package Lists` whenever any package or upgrade is selected (manually uncheckable anytime).
- **Interactive 1–8 GB Swap Slider (`core/actions.sh`, `panel_plugin/routes.py`, `essentials.html`):** Replaced the swap dropdown with a stepped `1–8 GB` slider pre-set to the server's active swap size with current-size markers, and replaced the top-right badge with a consistent `Active` / `Not Active` pill.

### Changed
- **Clean 3-Card `SSH Settings` Layout (`essentials.html`):** Reorganized SSH Settings into `SSH Access` (`SSH Port` + `SSH Username`), `Password Login` (toggle + inline password update), and `SSH Key Login` (toggle + Authorized SSH Keys).

## [v1.9] - 2026-12-17
### Added
- **Combined `Updates & Packages` Tab with Selective Installs & 4 Preview Layouts (`core/actions.sh`, `panel_plugin/routes.py`, `essentials.html`):** Merged System Update and Packages & Docker into one tab with selectable/deselectable packages, plain-English `ⓘ` tooltips for every package, selective `install_selected` backend action, and 4 switchable layout previews.
- **Full Interactive `Hardening & Tuning` Controls (`core/actions.sh`, `panel_plugin/routes.py`, `essentials.html`):** Added live animated/cancelable buttons plus state-aware controls: Kernel BBR Enable/Disable, Fail2Ban Install/Start/Stop/Settings (`maxretry`, `bantime`)/Remove + live banned IP count, UFW Enable/Disable/Reload + interactive Firewall Rules port manager, and Swap Create/Resize/Remove.

### Changed
- **Short Header Title & Balanced `SSH Settings` Layout (`essentials.html`):** Shortened header title to `Essentials` and combined `SSH Port` + `Authentication` into one balanced card with zero dead vertical space.

## [v1.8] - 2026-12-17
### Changed
- **Minimal UI with Plain-English Info (`ⓘ`) Popovers (`essentials.html`):** Removed distracting technical paragraphs and redundant labels (`Current Port`, `PasswordAuthentication — YES`, etc.), replacing them with sleek hover/tap `ⓘ` info popovers beside each heading and routing all alerts through Panel Core's global floating toasts.

## [v1.7] - 2026-12-16
### Added
- **AmneziaWG Anti-Lockout UFW Guard (`core/actions.sh`):** Automatically allows the active BlueFalcon AmneziaWG Server UDP port before enabling UFW.

## [v1.6] - 2026-12-15
### Added
- **3X-UI / Server Xray Anti-Lockout UFW & SSH Port Guard (`core/actions.sh`):** Automatically allows the active 3X-UI panel port and all enabled TCP/UDP inbound ports (Reality, Hysteria2, etc.) before enabling UFW, and blocks changing the SSH port to any active 3X-UI TCP port.

## [v1.5] - 2026-12-15
### Added
- **Authorized SSH Keys Manager (CLI & Web Panel):** View, add (with format + duplicate validation), and delete SSH public keys in `/root/.ssh/authorized_keys` with an anti-lockout guard preventing removal of the last key when Password Login is disabled.
- **Change SSH Password in Web Panel:** Added a **Change SSH Password** form to `Essentials → SSH Settings` using stdin `chpasswd` safely.

## [v1.4] - 2026-12-15
### Added
- Upgraded anti-lockout UFW (`core/actions.sh`) to automatically allow active **BlueFalcon OpenVPN Server** and **BlueFalcon WireGuard Server** ports alongside SSH and Web Panel before enabling UFW.
- Added TCP port-conflict checking (`check_tcp_port_conflict`) when changing the SSH port so it cannot collide with BlueFalcon Web Panel, OpenVPN TCP, or other listening services.

## [v1.3] - 2026-12-15
### Changed
- Redesigned `install.sh` with the unified 50-char intro card, automatic GitHub version comparison (skips update screen when already on the latest version), and automatic launch into `bf-essentials` without a second launch prompt.
- Redesigned `cli.sh` (`bf-essentials`) and `uninstall.sh` to the unified minimal layout (`Update System`, `System Packages & Docker`, `SSH Settings`, `Performance & Security`, `Update Essentials`, `Uninstall Essentials`), 3-column package status grid, and consistent `(Current: X, 0 to cancel)` / `[default: ...]` prompts.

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

<div align="center">

# 🦅 BlueFalcon Server Essentials

**Essential Linux VPS preparation & hardening tool (Updates, Packages, Docker, SSH, BBR, Fail2Ban, UFW, Swap). Part of BlueFalcon Server Suite.**

![Platform](https://img.shields.io/badge/Platform-Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![Version](https://img.shields.io/badge/Version-v1.20-007AFF?style=flat-square)
[![Suite](https://img.shields.io/badge/Part%20of-BlueFalcon%20Server%20Suite-0ea5e9?style=flat-square)](https://github.com/bluefalcon2270/bluefalcon-server-suite)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](LICENSE)

</div>

<br>

## 📖 About
Fast, lightweight, zero-dependency Bash CLI + drop-in Web Panel plugin to prepare and harden any fresh Ubuntu/Debian VPS — system updates, essential packages & Docker Engine, anti-lockout SSH hardening, Kernel BBR optimization, Fail2Ban, anti-lockout UFW firewall, and persistent Swap management.

> Part of the **[BlueFalcon Server Suite](https://github.com/bluefalcon2270/bluefalcon-server-suite)** ecosystem. Installs cleanly under `/opt/bluefalcon/essentials` with global command `bf-essentials`, and automatically registers its **Essentials** tab in **[BlueFalcon Server Suite Web Panel](https://github.com/bluefalcon2270/bluefalcon-server-suite)** when installed.

## 🚀 Quick Install
```bash
bash <(curl -Ls https://raw.githubusercontent.com/bluefalcon2270/bluefalcon-server-essentials/main/install.sh)
```

### CLI Commands (`bf-essentials`)
```bash
bf-essentials          # Open interactive Server Essentials menu
bf-essentials status   # Print SSH, BBR, Fail2Ban, UFW, Swap & Docker summary
bf-essentials version  # Print installed version
bf-essentials help     # Show usage help
```

## ✨ Features
- **System Update & Upgrade:** Non-interactive `apt-get update && apt-get upgrade` with live TTY output.
- **Essential Packages & Docker:** One-click status overview & install for core Linux utilities plus official Docker Engine & Compose plugin.
- **SSH Hardening (Anti-Lockout):** Change port (automatically allowed in UFW + validated via `sshd -t` before restarting), toggle Password / Pubkey auth, and update passwords.
- **Hardening & Performance:** Enable Kernel TCP BBR, configure Fail2Ban SSH jail, enable anti-lockout UFW (protects SSH & Web Panel ports), and manage persistent `/swapfile`.
- **Unified Web Panel Plugin (`panel_plugin/`):** Automatically adds the 4-tab **Essentials** view to `BlueFalcon Server Suite Web Panel`, and includes **Option 5: Web Panel** in `bf-essentials` to install or launch `bf-panel`.

## 💻 Supported Systems
| Operating System | Compatibility |
| :--- | :---: |
| **Ubuntu 22.04 / 24.04 LTS** | ✅ |
| **Debian 11 / 12 / 13** | ✅ |

---
<div align="center">
<i>Created by BlueFalcon</i>
</div>

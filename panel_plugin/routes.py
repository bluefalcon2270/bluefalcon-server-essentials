"""Drop-in Flask Blueprint for BlueFalcon Server Essentials."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

import psutil
from flask import Blueprint, Flask, current_app, jsonify, render_template, request

PLUGIN_DIR = Path(__file__).resolve().parent
MODULE_DIR = PLUGIN_DIR.parent
ACTIONS_SCRIPT = MODULE_DIR / "core" / "actions.sh"

ESSENTIAL_PACKAGES = [
    "curl",
    "wget",
    "git",
    "htop",
    "unzip",
    "zip",
    "nano",
    "net-tools",
    "tmux",
    "screen",
    "socat",
    "cron",
    "ufw",
    "iptables",
    "nftables",
    "qrencode",
    "dnsutils",
]


def _run_quick(cmd: list[str]) -> str:
    if not shutil.which(cmd[0]):
        return ""
    try:
        res = subprocess.run(
            cmd, capture_output=True, text=True, timeout=3, check=False
        )
        return (res.stdout or "").strip()
    except Exception:  # noqa: BLE001
        return ""


def _is_pkg_installed(pkg: str) -> bool:
    out = _run_quick(["dpkg-query", "-W", "-f=${Status}", pkg])
    return "ok installed" in out


def _collect_packages() -> list[dict[str, Any]]:
    pkgs = [{"name": p, "installed": _is_pkg_installed(p)} for p in ESSENTIAL_PACKAGES]
    docker_ok = bool(shutil.which("docker")) and _is_pkg_installed("docker-compose-plugin")
    pkgs.append({"name": "Docker + Compose", "installed": docker_ok})
    return pkgs


def _collect_ssh_state() -> dict[str, str]:
    out = _run_quick(["sshd", "-T"])
    state = {"port": "22", "passwordauthentication": "unknown", "pubkeyauthentication": "unknown"}
    for line in out.splitlines():
        parts = line.strip().split(None, 1)
        if len(parts) == 2:
            k = parts[0].lower()
            if k in state:
                state[k] = parts[1].lower()
    return state


def _collect_hardening_state() -> dict[str, str]:
    cc = _run_quick(["sysctl", "-n", "net.ipv4.tcp_congestion_control"])
    bbr = "enabled" if cc == "bbr" else (cc or "unavailable")

    if shutil.which("systemctl") and subprocess.run(
        ["systemctl", "is-active", "--quiet", "fail2ban"], check=False
    ).returncode == 0:
        f2b = "active"
    elif _is_pkg_installed("fail2ban"):
        f2b = "inactive"
    else:
        f2b = "not_installed"

    ufw_out = _run_quick(["ufw", "status"])
    if not shutil.which("ufw"):
        ufw_st = "not_installed"
    elif ufw_out.splitlines() and "active" in ufw_out.splitlines()[0].lower() and "inactive" not in ufw_out.splitlines()[0].lower():
        ufw_st = "active"
    else:
        ufw_st = "inactive"

    swap_total = psutil.swap_memory().total
    swap_str = f"{swap_total / (1024 ** 3):.1f} GB" if swap_total > 0 else "None"

    return {
        "bbr": bbr,
        "fail2ban": f2b,
        "ufw": ufw_st,
        "swap": swap_str,
    }


VALID_SSH_KEY_RE = re.compile(
    r"^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521|sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com)\s+[A-Za-z0-9+/=]+(?:\s+.*)?$"
)
VALID_LINUX_USER_RE = re.compile(r"^[a-z_][a-z0-9_-]{0,31}$")


def _list_ssh_keys(auth_file: Path) -> list[dict[str, Any]]:
    keys: list[dict[str, Any]] = []
    if not auth_file.is_file():
        return keys
    try:
        lines = auth_file.read_text(encoding="utf-8", errors="ignore").splitlines()
    except OSError:
        return keys
    idx = 0
    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        idx += 1
        parts = stripped.split(None, 2)
        ktype = parts[0] if len(parts) > 0 else "unknown"
        blob = parts[1] if len(parts) > 1 else ""
        comment = parts[2] if len(parts) > 2 else ""
        preview = f"{blob[:14]}...{blob[-10:]}" if len(blob) > 28 else blob
        keys.append(
            {
                "index": idx,
                "type": ktype,
                "preview": preview,
                "comment": comment or "No comment",
                "raw": stripped,
            }
        )
    return keys


def _add_ssh_key(auth_file: Path, raw_key: str) -> tuple[bool, str]:
    clean = raw_key.strip().replace("\r", "").replace("\n", "")
    if not VALID_SSH_KEY_RE.match(clean):
        return False, "Invalid SSH public key. Must start with ssh-ed25519, ssh-rsa, or ecdsa-sha2-*."
    existing = [k["raw"] for k in _list_ssh_keys(auth_file)]
    if clean in existing:
        return False, "This SSH public key is already authorized."
    try:
        auth_file.parent.mkdir(parents=True, exist_ok=True)
        try:
            os.chmod(auth_file.parent, 0o700)
        except OSError:
            pass
        with auth_file.open("a", encoding="utf-8") as f:
            f.write(clean + "\n")
        try:
            os.chmod(auth_file, 0o600)
        except OSError:
            pass
        return True, "SSH public key added."
    except OSError as exc:
        return False, f"Failed to write authorized_keys: {exc}"


def _delete_ssh_key(auth_file: Path, index: int, ssh_state: dict[str, str]) -> tuple[bool, str, int]:
    keys = _list_ssh_keys(auth_file)
    if index < 1 or index > len(keys):
        return False, f"SSH key #{index} not found.", 404
    if ssh_state.get("passwordauthentication") == "no" and len(keys) <= 1:
        return (
            False,
            "Cannot remove the last SSH key while Password Login is disabled (anti-lockout). Enable Password Login or add another key first.",
            409,
        )
    remaining = [k["raw"] for k in keys if k["index"] != index]
    try:
        auth_file.write_text(
            ("\n".join(remaining) + "\n") if remaining else "",
            encoding="utf-8",
        )
        try:
            os.chmod(auth_file, 0o600)
        except OSError:
            pass
        return True, f"SSH key #{index} deleted.", 200
    except OSError as exc:
        return False, f"Failed to update authorized_keys: {exc}", 500


def create_blueprint(app: Flask) -> Blueprint:
    bf_ext = app.extensions["bluefalcon"]
    login_required = bf_ext["login_required"]
    auth_keys_file = Path(
        app.config.get("BF_ESS_AUTH_KEYS_FILE") or "/root/.ssh/authorized_keys"
    )

    bp = Blueprint(
        "bf_essentials",
        __name__,
        template_folder="templates",
    )

    @bp.route("/")
    @login_required
    def index():
        tab = (request.args.get("tab") or "update").strip().lower()
        if tab not in {"update", "packages", "ssh", "hardening"}:
            tab = "update"
        return render_template(
            "essentials.html",
            active_tab=tab,
            packages=_collect_packages(),
            ssh=_collect_ssh_state(),
            ssh_keys=_list_ssh_keys(auth_keys_file),
            hardening=_collect_hardening_state(),
        )

    @bp.route("/api/ssh-keys", methods=["GET"])
    @login_required
    def api_ssh_keys():
        return jsonify({"ok": True, "keys": _list_ssh_keys(auth_keys_file)})

    @bp.route("/api/ssh-keys/add", methods=["POST"])
    @login_required
    def api_ssh_keys_add():
        payload = request.get_json(silent=True) or request.form
        raw_key = str(payload.get("key") or "")
        ok, msg = _add_ssh_key(auth_keys_file, raw_key)
        return jsonify({"ok": ok, "message": msg, "keys": _list_ssh_keys(auth_keys_file)}), (
            200 if ok else 400
        )

    @bp.route("/api/ssh-keys/delete", methods=["POST"])
    @login_required
    def api_ssh_keys_delete():
        payload = request.get_json(silent=True) or request.form
        try:
            idx = int(payload.get("index") or 0)
        except (ValueError, TypeError):
            return jsonify({"ok": False, "error": "Invalid key index."}), 400
        ok, msg, code = _delete_ssh_key(auth_keys_file, idx, _collect_ssh_state())
        return jsonify(
            {
                "ok": ok,
                "message": msg if ok else None,
                "error": None if ok else msg,
                "keys": _list_ssh_keys(auth_keys_file),
            }
        ), code

    @bp.route("/api/ssh-password", methods=["POST"])
    @login_required
    def api_ssh_password():
        payload = request.get_json(silent=True) or request.form
        username = str(payload.get("username") or "root").strip()
        password = str(payload.get("password") or "")
        confirm = str(payload.get("confirm_password") or "")

        if not VALID_LINUX_USER_RE.match(username):
            return jsonify({"ok": False, "error": "Invalid Linux username."}), 400
        if not password:
            return jsonify({"ok": False, "error": "Password cannot be empty."}), 400
        if "\n" in password or "\r" in password:
            return jsonify({"ok": False, "error": "Password cannot contain newlines."}), 400
        if password != confirm:
            return jsonify({"ok": False, "error": "Passwords do not match."}), 400
        if not shutil.which("chpasswd"):
            return jsonify({"ok": False, "error": "chpasswd utility is unavailable on this host."}), 500

        res = subprocess.run(
            ["chpasswd"],
            input=f"{username}:{password}\n",
            text=True,
            capture_output=True,
            timeout=10,
            check=False,
        )
        if res.returncode != 0:
            err = (res.stderr or res.stdout or "Failed to update SSH password.").strip()
            return jsonify({"ok": False, "error": err}), 400
        return jsonify({"ok": True, "message": f"SSH / system password updated for '{username}'."})

    @bp.route("/api/status")
    @login_required
    def api_status():
        return jsonify(
            {
                "packages": _collect_packages(),
                "ssh": _collect_ssh_state(),
                "hardening": _collect_hardening_state(),
            }
        )

    @bp.route("/api/action", methods=["POST"])
    @login_required
    def api_action():
        payload = request.get_json(silent=True) or request.form
        action = str(payload.get("action") or "").strip().lower()
        runner = current_app.extensions["bluefalcon"]["runner"]

        simple_map = {
            "update_system": ("System Update & Upgrade", ["bash", str(ACTIONS_SCRIPT), "update_system"]),
            "install_packages": ("Install Essential Packages & Docker", ["bash", str(ACTIONS_SCRIPT), "install_packages"]),
            "enable_bbr": ("Enable Kernel BBR", ["bash", str(ACTIONS_SCRIPT), "enable_bbr"]),
            "install_fail2ban": ("Install & Configure Fail2Ban", ["bash", str(ACTIONS_SCRIPT), "install_fail2ban"]),
            "enable_ufw": ("Enable UFW Firewall (Anti-Lockout)", ["bash", str(ACTIONS_SCRIPT), "enable_ufw"]),
            "remove_swap": ("Remove Swap File", ["bash", str(ACTIONS_SCRIPT), "remove_swap"]),
        }

        if action in simple_map:
            title, cmd = simple_map[action]
            ok, msg = runner.start_command(title=title, cmd=cmd, reload_panel_on_success=False)
            return jsonify({"ok": ok, "message": msg}), (200 if ok else 409)

        if action == "create_swap":
            size = str(payload.get("size") or "2").strip()
            if size not in {"1", "2", "4", "8"}:
                return jsonify({"ok": False, "error": "Swap size must be 1, 2, 4, or 8 GB."}), 400
            ok, msg = runner.start_command(
                title=f"Create {size}GB Swap File",
                cmd=["bash", str(ACTIONS_SCRIPT), "create_swap", size],
                reload_panel_on_success=False,
            )
            return jsonify({"ok": ok, "message": msg}), (200 if ok else 409)

        if action == "ssh_set_port":
            port_raw = str(payload.get("ssh_port") or "").strip()
            try:
                port = int(port_raw)
                if not (1 <= port <= 65535):
                    raise ValueError
            except ValueError:
                return jsonify({"ok": False, "error": "SSH port must be 1–65535."}), 400
            ok, msg = runner.start_command(
                title=f"Update SSH Port to {port}",
                cmd=["bash", str(ACTIONS_SCRIPT), "ssh_set_port", str(port)],
                reload_panel_on_success=False,
            )
            return jsonify({"ok": ok, "message": msg}), (200 if ok else 409)

        if action == "ssh_toggle":
            key = str(payload.get("key") or "").strip()
            val = str(payload.get("value") or "").strip().lower()
            if key not in {"PasswordAuthentication", "PubkeyAuthentication"} or val not in {"yes", "no"}:
                return jsonify({"ok": False, "error": "Invalid SSH toggle parameters."}), 400
            ok, msg = runner.start_command(
                title=f"Set {key} = {val}",
                cmd=["bash", str(ACTIONS_SCRIPT), "ssh_toggle", key, val],
                reload_panel_on_success=False,
            )
            return jsonify({"ok": ok, "message": msg}), (200 if ok else 409)

        return jsonify({"ok": False, "error": f"Unknown action: {action}"}), 400

    return bp

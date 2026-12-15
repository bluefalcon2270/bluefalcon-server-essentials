"""End-to-end test verifying Server Essentials drop-in plugin inside BlueFalcon Server Panel."""

from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
PANEL_REPO = REPO_ROOT.parent / "15- BlueFalcon Server Panel"


def test_manifest_is_valid():
    manifest = json.loads(
        (REPO_ROOT / "panel_plugin" / "manifest.json").read_text(encoding="utf-8")
    )
    assert manifest["id"] == "essentials"
    assert manifest["url_prefix"] == "/essentials"
    assert manifest["shortcut"] == "bf-essentials"


@pytest.mark.skipif(
    not (PANEL_REPO / "app" / "__init__.py").is_file(),
    reason="Sibling 15- BlueFalcon Server Panel repo not present",
)
def test_plugin_mounts_cleanly_in_panel_core(tmp_path: Path):
    if str(PANEL_REPO) not in sys.path:
        sys.path.insert(0, str(PANEL_REPO))

    from app import create_app

    modules_root = tmp_path / "modules"
    mod_dir = modules_root / "essentials"
    shutil.copytree(REPO_ROOT / "panel_plugin", mod_dir / "panel_plugin")
    shutil.copytree(REPO_ROOT / "core", mod_dir / "core")
    shutil.copy2(REPO_ROOT / "VERSION", mod_dir / "VERSION")

    panel_app = create_app(
        {
            "BF_DATA_DIR": tmp_path / "data",
            "BF_MODULES_ROOT": modules_root,
            "BF_BIN_DIR": tmp_path / "bin",
            "BF_CATALOG_FETCH_ENABLED": False,
            "TESTING": True,
        }
    )

    bf_ext = panel_app.extensions["bluefalcon"]
    assert [p.id for p in bf_ext["loaded_plugins"]] == ["essentials"]
    assert bf_ext["failed_plugins"] == []

    client = panel_app.test_client()

    # Unauthenticated request blocked (redirects to /setup or returns 401)
    assert client.get("/essentials/api/status").status_code in (302, 401)

    # Complete Panel first-run setup
    setup = client.post(
        "/setup",
        data={
            "username": "admin",
            "password": "password123",
            "confirm_password": "password123",
        },
    )
    assert setup.status_code == 302

    # Sidebar renders both Essentials tab and persistent "+" Add Module button
    dash = client.get("/dashboard")
    assert dash.status_code == 200
    assert b"Essentials" in dash.data
    assert b"Add Module" in dash.data

    # All 4 Essentials tabs render 200 extending Panel Core's base.html
    for tab in ("update", "packages", "ssh", "hardening"):
        res = client.get(f"/essentials/?tab={tab}")
        assert res.status_code == 200
        assert b"Server Essentials" in res.data
        assert b"Deployment Terminal" in res.data

    # Status API returns structured JSON
    st = client.get("/essentials/api/status")
    assert st.status_code == 200
    data = st.get_json()
    assert len(data["packages"]) >= 17
    assert "port" in data["ssh"]
    assert {"bbr", "fail2ban", "ufw", "swap"} <= set(data["hardening"].keys())

    # Action input validation
    assert client.post("/essentials/api/action", json={"action": "unknown"}).status_code == 400
    assert client.post("/essentials/api/action", json={"action": "create_swap", "size": "99"}).status_code == 400
    assert client.post("/essentials/api/action", json={"action": "ssh_set_port", "ssh_port": "99999"}).status_code == 400
    assert client.post("/essentials/api/action", json={"action": "ssh_toggle", "key": "BadKey", "value": "yes"}).status_code == 400

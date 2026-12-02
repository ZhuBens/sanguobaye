#!/usr/bin/env python3
"""P1 Verification Suite for SanGuoBaYe Godot 4 Project."""

from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def check_dirs():
    required = [
        "scenes", "scripts", "resources", "data", "assets", "tests", "tools", "docs",
        "scenes/boot", "scenes/menu", "scripts/core"
    ]
    for d in required:
        assert (ROOT / d).is_dir(), f"Missing directory: {d}"
    print("[PASS] Directory structure check")


def check_project_godot():
    txt = (ROOT / "project.godot").read_text(encoding="utf-8")
    assert 'renderer/rendering_method="gl_compatibility"' in txt, "gl_compatibility renderer not set"
    for autoload in [
        "EventBus", "ResourceManager", "SettingsManager", "SaveManager",
        "TimeManager", "InputManager", "SceneManager", "GameManager"
    ]:
        assert f'{autoload}="*res://scripts/core/{autoload}.gd"' in txt, f"Missing autoload: {autoload}"
    print("[PASS] project.godot renderer & 8 core autoloads check")


def check_base_scenes():
    for s in [
        "scenes/boot/Boot.tscn",
        "scenes/boot/LoadingScene.tscn",
        "scenes/boot/TestScene.tscn",
        "scenes/menu/MainMenu.tscn",
    ]:
        p = ROOT / s
        assert p.is_file(), f"Missing scene: {s}"
        assert "[gd_scene" in p.read_text(encoding="utf-8"), f"Invalid tscn header: {s}"
    print("[PASS] 4 base scenes check")


def check_save_and_input():
    save_txt = (ROOT / "scripts/core/SaveManager.gd").read_text(encoding="utf-8")
    for token in ["SCHEMA_VERSION", "sha256_text", ".tmp", ".bak", "migrate_envelope", "MAX_SLOTS"]:
        assert token in save_txt, f"SaveManager missing {token}"

    inp_txt = (ROOT / "scripts/core/InputManager.gd").read_text(encoding="utf-8")
    for token in ["InputEventMouseButton", "InputEventScreenTouch", "InputEventKey"]:
        assert token in inp_txt, f"InputManager missing {token}"
    print("[PASS] SaveManager & InputManager feature check")


def check_exports():
    exp_txt = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    assert 'platform="Windows Desktop"' in exp_txt, "Missing Windows Desktop export preset"
    assert 'platform="Android"' in exp_txt, "Missing Android export preset"
    print("[PASS] export_presets.cfg Android & Windows check")


def check_data_validator():
    res = subprocess.run(
        [sys.executable, str(ROOT / "tools/data_validator/validate_data.py")],
        capture_output=True, text=True, check=True
    )
    assert "OK:" in res.stdout, f"Data validator failed: {res.stdout}"
    print("[PASS] Data validator check:", res.stdout.strip())


def main():
    check_dirs()
    check_project_godot()
    check_base_scenes()
    check_save_and_input()
    check_exports()
    check_data_validator()
    print("ALL P1 CHECKS PASSED.")


if __name__ == "__main__":
    main()

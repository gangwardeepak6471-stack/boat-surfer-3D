#!/usr/bin/env python3
"""Static validation gate for Amazon Boat Surfer (Godot 4.4 Android project)."""
import configparser
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors: list[str] = []
warnings: list[str] = []

def check(cond: bool, msg: str) -> None:
    if not cond:
        errors.append(msg)

# 1) Check required files exist
required_files = [
    "project.godot",
    "export_presets.cfg",
    "icon.svg",
    "android/AndroidManifest.xml",
    "android/proguard-rules.pro",
    "android/gradle.properties",
    "android/res/values/strings.xml",
    "android/keystore.properties.template",
    "Scenes/Splash.tscn",
    "Scenes/MainMenu.tscn",
    "Scenes/Game.tscn",
    "Scenes/Garage.tscn",
]
for rf in required_files:
    check((ROOT / rf).exists(), f"Missing required file: {rf}")

# 2) Check res:// references resolve across project files
res_pat = re.compile(r'res://([A-Za-z0-9_./\-]+)')
for ext in ("*.gd", "*.tscn", "*.godot"):
    for p in ROOT.rglob(ext):
        if not p.is_file() or "tests/" in str(p) or ".godot/" in str(p):
            continue
        text = p.read_text(encoding="utf-8", errors="ignore")
        for match in res_pat.findall(text):
            # Ignore optional override directories (assets/models/, assets/audio/, assets/textures/)
            if match.startswith(("assets/models/", "assets/audio/", "assets/textures/")):
                continue
            target = ROOT / match
            check(target.exists(), f"Broken res://{match} referenced in {p.relative_to(ROOT)}")

# 3) Check zero TODO/FIXME/XXX stubs in Scripts/
for p in (ROOT / "Scripts").rglob("*.gd"):
    text = p.read_text(encoding="utf-8")
    for line_no, line in enumerate(text.splitlines(), 1):
        if re.search(r'\b(TODO|FIXME|XXX|HACK)\b', line):
            errors.append(f"Stub marker in {p.relative_to(ROOT)}:{line_no}: {line.strip()}")

# 4) Check autoload names do not collide with class_name declarations
proj_text = (ROOT / "project.godot").read_text(encoding="utf-8")
autoload_names = set(re.findall(r'^([A-Za-z_][A-Za-z0-9_]*)="\*res://', proj_text, re.M))
class_names: dict[str, str] = {}
for p in (ROOT / "Scripts").rglob("*.gd"):
    text = p.read_text(encoding="utf-8")
    m = re.search(r'^class_name\s+([A-Za-z_][A-Za-z0-9_]*)', text, re.M)
    if m:
        cn = m.group(1)
        check(cn not in autoload_names, f"class_name {cn} in {p.relative_to(ROOT)} collides with autoload singleton!")
        check(cn not in class_names, f"Duplicate class_name {cn}: {p.relative_to(ROOT)} and {class_names.get(cn)}")
        class_names[cn] = str(p.relative_to(ROOT))

# 5) Check zero GC anti-patterns inside _process / _physics_process
forbidden = ["instantiate(", "queue_free(", "find_child(", "find_node(", "get_node("]
for p in (ROOT / "Scripts").rglob("*.gd"):
    lines = p.read_text(encoding="utf-8").splitlines()
    in_hot_loop = False
    for idx, line in enumerate(lines, 1):
        stripped = line.strip()
        if stripped.startswith("func _process(") or stripped.startswith("func _physics_process("):
            in_hot_loop = True
            continue
        if in_hot_loop and stripped.startswith("func "):
            in_hot_loop = False
        if in_hot_loop and not stripped.startswith("#"):
            for tok in forbidden:
                if tok in stripped:
                    errors.append(f"Hot-loop anti-pattern '{tok}' in {p.relative_to(ROOT)}:{idx}: {stripped}")

# 6) Validate shaders
for p in (ROOT / "Shaders").rglob("*.gdshader"):
    text = p.read_text(encoding="utf-8")
    check("shader_type " in text, f"Missing shader_type in {p.relative_to(ROOT)}")
    check(text.count("{") == text.count("}"), f"Unbalanced braces in {p.relative_to(ROOT)}")

# 7) Validate AndroidManifest.xml minimal permissions & metadata
manifest_path = ROOT / "android/AndroidManifest.xml"
tree = ET.parse(manifest_path)
mroot = tree.getroot()
ns = {"android": "http://schemas.android.com/apk/res/android"}
perms = [el.attrib.get("{http://schemas.android.com/apk/res/android}name", "") for el in mroot.findall("uses-permission")]
disallowed = ["CAMERA", "RECORD_AUDIO", "ACCESS_FINE_LOCATION", "READ_CONTACTS", "READ_SMS", "WRITE_EXTERNAL_STORAGE"]
for d in disallowed:
    check(not any(d in pm for pm in perms), f"Unnecessary sensitive permission found in AndroidManifest.xml: {d}")
check("com.android.vending.BILLING" in perms, "Missing Play Billing permission")
check("android.permission.VIBRATE" in perms, "Missing VIBRATE permission")
check("android.permission.INTERNET" in perms, "Missing INTERNET permission")
metas = [el.attrib.get("{http://schemas.android.com/apk/res/android}name", "") for el in mroot.findall("./application/meta-data")]
check("com.google.android.gms.ads.APPLICATION_ID" in metas, "Missing AdMob APPLICATION_ID meta-data")

# 8) Validate export_presets.cfg (AAB, ARM64 + ARMv7, minSdk 24, targetSdk 35)
exp_text = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
check('gradle_build/export_format=1' in exp_text, "export_presets.cfg must export AAB (export_format=1)")
check('architectures/arm64-v8a=true' in exp_text, "export_presets.cfg must enable arm64-v8a")
check('architectures/armeabi-v7a=true' in exp_text, "export_presets.cfg must enable armeabi-v7a")
check('gradle_build/min_sdk="24"' in exp_text, "export_presets.cfg min_sdk must be 24")
check('gradle_build/target_sdk="35"' in exp_text, "export_presets.cfg target_sdk must be 35")

# 9) Validate strings.xml XML parse
ET.parse(ROOT / "android/res/values/strings.xml")

print(f"Static validation complete: {len(errors)} errors, {len(warnings)} warnings")
for w in warnings:
    print(f"  [WARN] {w}")
for e in errors:
    print(f"  [ERROR] {e}", file=sys.stderr)
sys.exit(1 if errors else 0)

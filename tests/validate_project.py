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

# 8) Validate export_presets.cfg (Release AAB preset.0 + Debug APK preset.1, no duplicates)
exp_text = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
raw_sections = re.findall(r'^\[([^\]]+)\]\s*$', exp_text, re.M)
check(len(raw_sections) == len(set(raw_sections)), f"Duplicate sections in export_presets.cfg: {raw_sections}")
preset_parser = configparser.ConfigParser(interpolation=None)
preset_parser.optionxform = str  # preserve case
preset_parser.read_string(exp_text)

check(preset_parser.has_section("preset.0") and preset_parser.has_section("preset.0.options"), "Missing preset.0 Release AAB section")
check(preset_parser.has_section("preset.1") and preset_parser.has_section("preset.1.options"), "Missing preset.1 Debug APK section")
if preset_parser.has_section("preset.0") and preset_parser.has_section("preset.0.options"):
    p0_name = preset_parser.get("preset.0", "name").strip('"')
    p0 = preset_parser["preset.0.options"]
    check(p0_name == "Android Play Store (AAB)", f"Unexpected preset.0 name: {p0_name}")
    check(p0.get("gradle_build/export_format") == "1", "preset.0 must export AAB (export_format=1)")
    check(p0.get("gradle_build/use_gradle_build") == "true", "preset.0 must use Gradle build")
    check(p0.get("architectures/arm64-v8a") == "true", "preset.0 must enable arm64-v8a")
    check(p0.get("architectures/armeabi-v7a") == "true", "preset.0 must enable armeabi-v7a")
    check(p0.get("gradle_build/min_sdk") == '"24"', "preset.0 min_sdk must be 24")
    check(p0.get("gradle_build/target_sdk") == '"35"', "preset.0 target_sdk must be 35")
    check(p0.get("package/show_in_app_library") == "true", "preset.0 must show in app library")
    check(p0.get("package/show_as_launcher_app") == "false", "preset.0 must not set show_as_launcher_app=true")
if preset_parser.has_section("preset.1") and preset_parser.has_section("preset.1.options"):
    p1_name = preset_parser.get("preset.1", "name").strip('"')
    p1 = preset_parser["preset.1.options"]
    check(p1_name == "Android Debug APK", f"Unexpected preset.1 name: {p1_name}")
    check(p1.get("gradle_build/export_format") == "0", "preset.1 must export APK (export_format=0)")
    check(p1.get("gradle_build/use_gradle_build") == "false", "preset.1 must disable Gradle build for standard templates")
    check(p1.get("gradle_build/compress_native_libraries") == "false", "preset.1 must disable compress_native_libraries without Gradle")
    check(p1.get("architectures/arm64-v8a") == "true", "preset.1 must enable arm64-v8a")
    check(p1.get("architectures/armeabi-v7a") == "true", "preset.1 must enable armeabi-v7a")
    check(p1.get("gradle_build/min_sdk") == '""', "preset.1 min_sdk must be empty string without Gradle")
    check(p1.get("gradle_build/target_sdk") == '""', "preset.1 target_sdk must be empty string without Gradle")
    check(p1.get("package/show_in_app_library") == "true", "preset.1 must show in app library")
    check(p1.get("package/show_as_launcher_app") == "false", "preset.1 must disable show_as_launcher_app without Gradle")
if preset_parser.has_section("preset.0") and preset_parser.has_section("preset.1"):
    check(preset_parser.get("preset.0", "name") != preset_parser.get("preset.1", "name"), "Duplicate preset names in export_presets.cfg")

# 9) Validate strings.xml XML parse
ET.parse(ROOT / "android/res/values/strings.xml")

print(f"Static validation complete: {len(errors)} errors, {len(warnings)} warnings")
for w in warnings:
    print(f"  [WARN] {w}")
for e in errors:
    print(f"  [ERROR] {e}", file=sys.stderr)
sys.exit(1 if errors else 0)

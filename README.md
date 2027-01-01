# Amazon Boat Surfer (3D Android Game)

A commercial-grade 3D Android boat-surfing game built with **Godot 4.4 (Vulkan Mobile + OpenGL ES 3.0 Fallback, GDScript 2.0)** featuring GTA-style multi-point Gerstner water physics, motion-sensor steering, split-screen touch throttle/brake, seamless Amazon biome transitions, 120 FPS adaptive scaling, and full Play Store monetization/compliance architecture.

## Highlights
- **3 Seamless Amazon Biomes:** Narrow mossy Jungle Tributaries -> Wide rushing Amazon River Rapids -> Expansive misty Rainforest Lakes with lily pads and ruined temples.
- **Dynamic Weather & Lighting:** Golden Sunrise, Tropical Noon, Amber Sunset, and Rainforest Storm (rain streaks, ripples, lightning flashes), ACES Filmic tonemapping, bloom, SSAO (tiered), and volumetric god rays.
- **GTA-Style Water Physics:** Deterministic 4-wave Gerstner [`WaveField`](Scripts/Physics/WaveField.gd) synced 1:1 with [`amazon_water.gdshader`](Shaders/amazon_water.gdshader), 6-point hull [`BuoyancyComponent`](Scripts/Physics/BuoyancyComponent.gd), lateral water drag, banking, weight transfer, waterfall stunt jumps, and whirlpool pull.
- **Mobile Motion + Split Touch Controls:** Gyroscope + Accelerometer sensor fusion with complementary + low-pass filtering, auto neutral-angle calibration, sensitivity/deadzone sliders, optional on-screen buttons, Right-half hold Throttle (double-tap Nitro), Left-half hold Brake/Reverse.
- **120 FPS & Zero-Stutter Anti-Lag Engine:** 4 hardware auto-detected tiers (Ultra 120 FPS / High 60-90 / Medium 60 / Low Battery Saver), 3-second rolling DRS + thermal FPS watchdog (1.0 -> 0.70 viewport scale), time-sliced async chunk streaming, pre-allocated object pools, cached HUD strings, shader pre-warming, and primitive colliders.
- **Complete Progression & Monetization:** 5 unlockable 3D boats + 4 upgrade tracks, Endless Surf & 6 Expedition Stages, 8 hazards, 6 pickups, daily login rewards, mission checklists, procedural PCM audio engine, encrypted/checksummed JSON saves, Google Play Games hooks, AdMob + UMP GDPR consent, and Google Play Billing v7.

## Quick Verification (Headless)
```bash
# Static validation (links, hot-loop GC checks, stubs, shaders, manifest, export preset)
python3 tests/validate_project.py

# Godot 4.4 runtime automated test suite
godot --headless --path . --import
godot --headless --path . res://tests/TestScene.tscn
```

## Desktop Test Controls
- `A`/`D` or `Left`/`Right`: Steer
- `W` or `Up`: Throttle (or hold Right Half of screen)
- `S` or `Down`: Brake / Reverse (or hold Left Half of screen)
- `Space`: Nitro Boost (or double-tap Right Half of screen)
- `Esc`: Pause

## Publishing
See [`PLAYSTORE_RELEASE_GUIDE.md`](PLAYSTORE_RELEASE_GUIDE.md) for the exact files to paste production AdMob IDs, Play Billing SKUs, Keystore credentials, and Privacy Policy URLs.

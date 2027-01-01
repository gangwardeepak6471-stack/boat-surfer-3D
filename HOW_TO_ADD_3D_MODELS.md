# How to Add Custom 3D Models (`.glb`)

**Amazon Boat Surfer** includes a zero-code drop-in 3D asset pipeline. Place any `.glb` file into [`assets/models/`](assets/models/) using the exact filenames below—the game automatically detects, normalizes scale/orientation/grounding, preserves embedded PBR materials/textures, and uses GPU `MultiMeshInstance3D` instancing on the next build.

If a file is absent, the game automatically falls back to its built-in procedural mesh without crashing.

## Bundled CC0 Poly Haven Assets
The repository already includes real CC0 (Public Domain) assets from Poly Haven:
- `assets/models/jungle_fern.glb` (`fern_02` hero cluster with embedded RGBA alpha cutout, normal & roughness maps)
- `assets/models/river_rock.glb` (`rock_09` with embedded 1K diffuse, normal & roughness maps)
- 1K PBR textures in `assets/textures/*_cc0.jpg` (bark albedo/normal, wet rock, mossy forest floor, river mud, weathered wood planks)

## Exact Drop-In Filenames (`assets/models/`)

| Filename | Replaces | Auto-Normalization |
|---|---|---|
| `boat_player.glb` | Hero player speedboat (all boats; per-boat `boat_<id>.glb` is also supported if `boat_player.glb` is absent) | Scaled by boat length, aligned along `-Z` forward, centered vertically |
| `tree_canopy.glb` | Rainforest bank canopy trees (`MultiMeshInstance3D`; automatically hides procedural trunks) | Scaled to ~15.5 m height, base grounded at `y = 0` |
| `palm_tree.glb` | Additional riverbank tropical palm trees (`MultiMeshInstance3D`) | Scaled to ~12.5 m height, base grounded at `y = 0` |
| `jungle_fern.glb` | Shoreline ferns & undergrowth (`MultiMeshInstance3D`, **already bundled**) | Scaled to ~2.8 m max extent, base grounded at `y = 0` |
| `river_rock.glb` | Both river rock obstacles and shoreline boulders (`MultiMeshInstance3D`, **already bundled**) | Scaled to ~3.6–4.5 m max extent, base grounded at `y = 0` |
| `wooden_ramp.glb` | Stunt jump boost ramps | Scaled to ~9.6 m length, aligned along `-Z` forward, base grounded at `y = 0` |

## Upload via GitHub Web UI
1. Open the repository on GitHub and navigate to `assets/models/`.
2. Click **Add file → Upload files**.
3. Drag your `.glb` file named with one of the exact filenames above (replace if it already exists).
4. Commit directly to `main`—GitHub Actions automatically imports the model and rebuilds the Android Debug APK.

## Recommended Mobile Budgets (Android 60–120 FPS)
- **File format:** Binary glTF (`.glb`) with textures embedded.
- **File size:** Under `5 MB` per model (keep total APK compact for sideloading).
- **Triangle budget:** `≤ 15,000` tris for `boat_player.glb`; `≤ 8,000` tris for `tree_canopy.glb`, `palm_tree.glb`, and `wooden_ramp.glb`; `≤ 4,000` tris for instanced `jungle_fern.glb` and `river_rock.glb`.
- **Textures:** `512×512` or `1024×1024` (use PNG with RGBA alpha channel for cutout foliage leaves, JPEG for opaque bark/rock/hull).
- **License:** Only use CC0, MIT, or assets you own commercial rights to publish on Google Play.

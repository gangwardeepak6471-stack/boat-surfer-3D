# Amazon Boat Surfer — Play Store Release Guide

This checklist lists the **exact file paths** where you only need to paste your production credentials before exporting `export/amazon_boat_surfer_release.aab` for Google Play Console.

## 1. Production AdMob App ID & Ad Unit IDs
Replace the official Google Test IDs in **two** places:

1. **Ad Unit IDs & Frequency Caps:** [`Scripts/Monetization/MonetizationConfig.gd`](Scripts/Monetization/MonetizationConfig.gd)
   - `USE_TEST_ADS` -> set to `false`
   - `ADMOB_APP_ID_ANDROID` -> `ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`
   - `BANNER_AD_UNIT_ANDROID` -> your Banner Ad Unit ID (shown ONLY on Main Menu & Garage)
   - `INTERSTITIAL_AD_UNIT_ANDROID` -> your Interstitial Ad Unit ID (capped at 1 per 3 runs, never mid-play)
   - `REWARDED_AD_UNIT_ANDROID` -> your Rewarded Video Ad Unit ID (Revive, 2x Run Coins, Free Daily Coins)
2. **Android App ID Resource:** [`android/res/values/strings.xml`](android/res/values/strings.xml)
   - `<string name="admob_app_id">...</string>` (referenced automatically by `android/AndroidManifest.xml`)
3. **AdMob Native Plugin:** Install [`poingstudios/godot-admob-plugin`](https://github.com/poingstudios/godot-admob-plugin) v5.1.0+ into `addons/admob/` and enable it in **Project -> Project Settings -> Plugins**. (Includes built-in Google UMP GDPR consent SDK.)

## 2. Google Play Billing v6+/v7+ Product IDs
Create these exact managed products in **Google Play Console -> Monetize -> Products -> In-app products**, or update the SKUs inside [`Scripts/Monetization/MonetizationConfig.gd`](Scripts/Monetization/MonetizationConfig.gd):

| Constant | Default SKU | Type | Reward |
| --- | --- | --- | --- |
| `SKU_REMOVE_ADS` | `remove_ads_permanent` | Non-consumable | Permanently disables Banner & Interstitial ads |
| `SKU_COINS_SMALL` | `coins_pack_small_1000` | Consumable | +1,000 Coins |
| `SKU_COINS_MEDIUM` | `coins_pack_medium_3500` | Consumable | +3,500 Coins |
| `SKU_COINS_MEGA` | `coins_pack_mega_12000` | Consumable | +12,000 Coins |
| `SKU_PRO_BOAT_BUNDLE` | `pro_boat_bundle_hyper` | Non-consumable | Unlocks Hyper-Catamaran + Remove Ads + 5,000 Coins |

Install the official [`godot-google-play-billing`](https://github.com/godot-sdk-integrations/godot-google-play-billing) plugin into `android/plugins/` and enable it in the Android export preset.

## 3. Google Play Games Services IDs (Leaderboards & Achievements)
- Numeric App ID: [`android/res/values/strings.xml`](android/res/values/strings.xml) (`play_games_app_id`)
- Leaderboard & Achievement IDs: [`Scripts/Core/PlayGamesManager.gd`](Scripts/Core/PlayGamesManager.gd)
  - `LEADERBOARD_HIGH_SCORE`
  - `LEADERBOARD_LONGEST_RUN`
  - `ACH_FIRST_SURF`, `ACH_1000M`, `ACH_NEAR_MISS_MASTER`, `ACH_EXPLORER`

## 4. Android Release Keystore Credentials
1. Generate a release keystore (keep it **outside** Git):
   ```bash
   keytool -genkey -v -keystore ~/keys/amazon_boat_surfer_release.jks \
     -alias amazon_boat_surfer -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Copy [`android/keystore.properties.template`](android/keystore.properties.template) to `android/keystore.properties` (already in `.gitignore`) and fill in `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`.
3. Paste the same keystore path/alias/password into **Godot -> Project -> Export -> Android Play Store (AAB) -> Keystore -> Release** (stored locally in `export_presets.cfg` or passed via environment variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`).

## 5. Privacy Policy & GDPR Compliance URLs
Update [`Scripts/Monetization/MonetizationConfig.gd`](Scripts/Monetization/MonetizationConfig.gd):
- `PRIVACY_POLICY_URL` -> your live hosted Privacy Policy URL (required by Google Play Data Safety & AdMob)
- `TERMS_URL` -> your Terms of Service URL
- `SUPPORT_EMAIL` -> your developer support email

## 6. Exporting the Signed Android App Bundle (`.aab`)
1. Open the project in **Godot 4.4+** (`Project -> Install Android Build Template...`).
2. Install Android Export Templates (**Editor -> Manage Export Templates -> Download & Install**).
3. Apply [`android/build.gradle.patch.md`](android/build.gradle.patch.md), copy [`android/AndroidManifest.xml`](android/AndroidManifest.xml), [`android/proguard-rules.pro`](android/proguard-rules.pro), [`android/gradle.properties`](android/gradle.properties), and [`android/res/values/strings.xml`](android/res/values/strings.xml) into the installed `android/build/` template.
4. Export via CLI:
   ```bash
   godot --headless --export-release "Android Play Store (AAB)" export/amazon_boat_surfer_release.aab
   ```
5. Pre-verified Play Store compliance settings in [`export_presets.cfg`](export_presets.cfg):
   - Export Format: **AAB** (`gradle_build/export_format=1`)
   - Architectures: **ARM64 (`arm64-v8a`) + ARMv7 (`armeabi-v7a`)**
   - Minimum SDK: **API 24 (Android 7.0+)** | Target SDK: **API 35 (Android 15)**
   - Graphics: **Vulkan Mobile** with automatic **OpenGL ES 3.0** fallback
   - Permissions: Minimal only (`INTERNET`, `ACCESS_NETWORK_STATE`, `VIBRATE`, `BILLING`, `AD_ID`)
   - R8/ProGuard shrinking & keep rules: [`android/proguard-rules.pro`](android/proguard-rules.pro)

## 7. Optional Artist Asset Swaps
Drop production assets in these folders — the project auto-loads them over procedural fallbacks:
- Custom Boat GLBs: `assets/models/boat_<boat_id>.glb` (`wooden_skiff`, `jungle_jet`, `speed_hydroplane`, `armored_explorer`, `hyper_catamaran`)
- Audio Vorbis Loops: `assets/audio/engine_loop.ogg`, `water_loop.ogg`, `music_adventure.ogg`
- PBR Textures (ASTC/ETC2): `assets/textures/temple_stone.png`

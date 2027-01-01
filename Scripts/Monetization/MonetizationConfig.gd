class_name MonetizationConfig
extends RefCounted
## SINGLE SOURCE OF TRUTH for AdMob IDs, Google Play Billing v6+/v7+ Product IDs,
## frequency caps, and Privacy Policy URL.
## Replace the official Google TEST IDs below with your live production IDs before publishing.

# --- Google AdMob (OFFICIAL GOOGLE TEST IDs BY DEFAULT) ---
const USE_TEST_ADS: bool = true
const ADMOB_APP_ID_ANDROID: String = "ca-app-pub-3940256099942544~3347511713"
const BANNER_AD_UNIT_ANDROID: String = "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_AD_UNIT_ANDROID: String = "ca-app-pub-3940256099942544/1033173712"
const REWARDED_AD_UNIT_ANDROID: String = "ca-app-pub-3940256099942544/5224354917"

# Frequency caps (non-intrusive Play Store best practice)
const INTERSTITIAL_MIN_RUNS_BETWEEN: int = 3
const INTERSTITIAL_COOLDOWN_SECONDS: int = 120

# --- Google Play Billing v6+/v7+ Product IDs ---
const SKU_REMOVE_ADS: String = "remove_ads_permanent"
const SKU_COINS_SMALL: String = "coins_pack_small_1000"
const SKU_COINS_MEDIUM: String = "coins_pack_medium_3500"
const SKU_COINS_MEGA: String = "coins_pack_mega_12000"
const SKU_PRO_BOAT_BUNDLE: String = "pro_boat_bundle_hyper"

const CONSUMABLE_SKUS: Array[String] = [SKU_COINS_SMALL, SKU_COINS_MEDIUM, SKU_COINS_MEGA]
const NON_CONSUMABLE_SKUS: Array[String] = [SKU_REMOVE_ADS, SKU_PRO_BOAT_BUNDLE]

const COIN_PACK_AMOUNTS: Dictionary = {
	SKU_COINS_SMALL: 1000,
	SKU_COINS_MEDIUM: 3500,
	SKU_COINS_MEGA: 12000,
}

const DISPLAY_PRICES_FALLBACK: Dictionary = {
	SKU_REMOVE_ADS: "$2.99",
	SKU_COINS_SMALL: "$0.99",
	SKU_COINS_MEDIUM: "$2.99",
	SKU_COINS_MEGA: "$7.99",
	SKU_PRO_BOAT_BUNDLE: "$6.99",
}

# --- Compliance & Legal ---
const PRIVACY_POLICY_URL: String = "https://example.com/amazon-boat-surfer/privacy-policy"
const TERMS_URL: String = "https://example.com/amazon-boat-surfer/terms"
const SUPPORT_EMAIL: String = "support@example.com"

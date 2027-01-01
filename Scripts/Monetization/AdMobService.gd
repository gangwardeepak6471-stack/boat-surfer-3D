class_name AdMobService
extends Node
## Wrapper around poingstudios/godot-admob-plugin v5+ (Android) with deterministic mock mode.
## Strictly enforces: Banner ONLY on menu/garage, Interstitial capped 1 per 3 runs & never mid-play,
## Rewarded ads for Revive, 2x Run Coins, and Free Daily Coins.

signal rewarded_completed(reward_type: String, granted: bool)
signal interstitial_closed

var initialized: bool = false
var banner_visible: bool = false
var last_interstitial_ms: int = -999999
var _admob_plugin: Object = null
var _mock_mode: bool = true
var _pending_reward_type: String = ""

func initialize(can_request_ads: bool, personalized: bool) -> void:
	if not can_request_ads:
		initialized = false
		return
	if Engine.has_singleton("PoingGodotAdMob"):
		_admob_plugin = Engine.get_singleton("PoingGodotAdMob")
		_mock_mode = false
		if _admob_plugin.has_method("initialize"):
			_admob_plugin.call("initialize")
	else:
		_mock_mode = true
	initialized = true
	var _p: bool = personalized

func set_banner_visible(show_banner: bool, ads_removed: bool) -> void:
	var should_show: bool = show_banner and not ads_removed and initialized
	if should_show == banner_visible:
		return
	banner_visible = should_show
	if not _mock_mode and _admob_plugin != null:
		if should_show and _admob_plugin.has_method("showBanner"):
			_admob_plugin.call("showBanner", MonetizationConfig.BANNER_AD_UNIT_ANDROID)
		elif not should_show and _admob_plugin.has_method("hideBanner"):
			_admob_plugin.call("hideBanner")

func can_show_interstitial(runs_since_last: int, ads_removed: bool, is_playing: bool) -> bool:
	if ads_removed or is_playing or not initialized:
		return false
	if runs_since_last < MonetizationConfig.INTERSTITIAL_MIN_RUNS_BETWEEN:
		return false
	var elapsed_s: float = float(Time.get_ticks_msec() - last_interstitial_ms) / 1000.0
	return elapsed_s >= float(MonetizationConfig.INTERSTITIAL_COOLDOWN_SECONDS)

func show_interstitial(runs_since_last: int, ads_removed: bool, is_playing: bool) -> bool:
	if not can_show_interstitial(runs_since_last, ads_removed, is_playing):
		return false
	last_interstitial_ms = Time.get_ticks_msec()
	if not _mock_mode and _admob_plugin != null and _admob_plugin.has_method("showInterstitial"):
		_admob_plugin.call("showInterstitial", MonetizationConfig.INTERSTITIAL_AD_UNIT_ANDROID)
	else:
		interstitial_closed.emit()
	return true

func show_rewarded(reward_type: String) -> void:
	if not initialized:
		rewarded_completed.emit(reward_type, false)
		return
	_pending_reward_type = reward_type
	if not _mock_mode and _admob_plugin != null and _admob_plugin.has_method("showRewarded"):
		_admob_plugin.call("showRewarded", MonetizationConfig.REWARDED_AD_UNIT_ANDROID)
	else:
		# Deterministic Editor/Test mock grants reward smoothly
		rewarded_completed.emit(reward_type, true)

func on_native_reward_earned() -> void:
	if _pending_reward_type != "":
		var rt: String = _pending_reward_type
		_pending_reward_type = ""
		rewarded_completed.emit(rt, true)

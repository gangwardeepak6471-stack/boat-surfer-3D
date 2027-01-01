extends Node
## Autoload singleton: MonetizationManager
## Orchestrates UMP Consent -> AdMob initialization -> Google Play Billing v6+/v7+.
## Enforces banner placement rules, interstitial caps, and rewarded entitlements.

signal reward_granted(reward_type: String)
signal store_purchase_result(sku: String, success: bool, message: String)
signal restore_finished(count: int)

var consent: ConsentManager
var admob: AdMobService
var billing: BillingService
var ready_complete: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	consent = ConsentManager.new()
	consent.name = "ConsentManager"
	add_child(consent)

	admob = AdMobService.new()
	admob.name = "AdMobService"
	add_child(admob)

	billing = BillingService.new()
	billing.name = "BillingService"
	add_child(billing)

	consent.consent_resolved.connect(_on_consent_resolved)
	admob.rewarded_completed.connect(_on_rewarded_completed)
	billing.purchase_completed.connect(_on_purchase_completed)
	billing.restore_completed.connect(func(c: int) -> void: restore_finished.emit(c))
	GameState.phase_changed.connect(_on_phase_changed)

	consent.request_consent_if_needed()
	billing.initialize()
	ready_complete = true

func _on_consent_resolved(can_request: bool, personalized: bool) -> void:
	admob.initialize(can_request, personalized)
	_sync_banner_for_phase(GameState.phase)

func _on_phase_changed(new_phase: int) -> void:
	_sync_banner_for_phase(new_phase)

func _sync_banner_for_phase(phase: int) -> void:
	# Strictly display banner ads ONLY on Main Menu / Garage — never during active gameplay!
	var allow_banner: bool = (phase == GameConstants.RunPhase.MENU or phase == GameConstants.RunPhase.GARAGE)
	admob.set_banner_visible(allow_banner, SaveManager.are_ads_removed())

func try_show_post_run_interstitial() -> bool:
	var mon: Dictionary = SaveManager.data.get("monetization", {})
	var runs: int = int(mon.get("completed_runs_since_interstitial", 0))
	var shown: bool = admob.show_interstitial(runs, SaveManager.are_ads_removed(), false)
	if shown:
		mon["completed_runs_since_interstitial"] = 0
		SaveManager.data["monetization"] = mon
		SaveManager.save_game()
	return shown

func watch_rewarded_revive() -> void:
	admob.show_rewarded("revive")

func watch_rewarded_double_coins() -> void:
	admob.show_rewarded("double_coins")

func watch_rewarded_daily_coins() -> void:
	if not MissionManager.can_claim_free_daily_ad_coins():
		return
	admob.show_rewarded("daily_coins")

func _on_rewarded_completed(reward_type: String, granted: bool) -> void:
	if not granted:
		return
	match reward_type:
		"revive":
			GameState.trigger_revive()
		"double_coins":
			GameState.claim_double_coins()
		"daily_coins":
			MissionManager.mark_free_daily_ad_coins_claimed()
	reward_granted.emit(reward_type)

func buy_sku(sku: String) -> void:
	billing.purchase(sku)

func restore_purchases() -> void:
	billing.restore_purchases()

func _on_purchase_completed(sku: String, success: bool, msg: String) -> void:
	if success and (sku == MonetizationConfig.SKU_REMOVE_ADS or sku == MonetizationConfig.SKU_PRO_BOAT_BUNDLE):
		_sync_banner_for_phase(GameState.phase)
	store_purchase_result.emit(sku, success, msg)

func open_privacy_policy() -> void:
	OS.shell_open(MonetizationConfig.PRIVACY_POLICY_URL)

func open_privacy_options() -> void:
	consent.show_privacy_options_form()

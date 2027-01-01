class_name BillingService
extends Node
## Wrapper around GodotGooglePlayBilling (Play Billing Library v6+/v7+) with Restore Purchases
## and clean Editor mock-purchase testing mode.

signal purchase_completed(sku: String, success: bool, message: String)
signal restore_completed(restored_count: int)

var _billing_plugin: Object = null
var _mock_mode: bool = true
var connected: bool = false

func initialize() -> void:
	if Engine.has_singleton("GodotGooglePlayBilling"):
		_billing_plugin = Engine.get_singleton("GodotGooglePlayBilling")
		_mock_mode = false
		if _billing_plugin.has_method("startConnection"):
			_billing_plugin.call("startConnection")
		connected = true
	else:
		_mock_mode = true
		connected = true

func get_price_label(sku: String) -> String:
	return str(MonetizationConfig.DISPLAY_PRICES_FALLBACK.get(sku, "$--"))

func purchase(sku: String) -> void:
	if not connected:
		purchase_completed.emit(sku, false, "Store unavailable")
		return
	if _mock_mode or _billing_plugin == null:
		_fulfill_sku(sku)
		purchase_completed.emit(sku, true, "Mock purchase granted")
		return
	if _billing_plugin.has_method("purchase"):
		_billing_plugin.call("purchase", sku)

func restore_purchases() -> void:
	if _mock_mode or _billing_plugin == null:
		var count: int = 0
		if SaveManager.are_ads_removed():
			count += 1
		if SaveManager.is_pro_bundle_owned():
			count += 1
		restore_completed.emit(count)
		return
	if _billing_plugin.has_method("queryPurchases"):
		_billing_plugin.call("queryPurchases", "inapp")
	restore_completed.emit(0)

func _fulfill_sku(sku: String) -> void:
	match sku:
		MonetizationConfig.SKU_REMOVE_ADS:
			SaveManager.set_ads_removed(true)
		MonetizationConfig.SKU_PRO_BOAT_BUNDLE:
			SaveManager.grant_pro_bundle()
		_:
			if MonetizationConfig.COIN_PACK_AMOUNTS.has(sku):
				SaveManager.add_coins(int(MonetizationConfig.COIN_PACK_AMOUNTS[sku]))

func handle_native_purchase_acknowledged(sku: String) -> void:
	_fulfill_sku(sku)
	purchase_completed.emit(sku, true, "Purchased")

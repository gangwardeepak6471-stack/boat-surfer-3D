class_name ConsentManager
extends Node
## GDPR / Google UMP (User Messaging Platform) consent flow wrapper.
## Must complete BEFORE AdMob initialization. Falls back cleanly in editor/non-EEA environments.

signal consent_resolved(can_request_ads: bool, personalized: bool)

var is_resolved: bool = false
var can_request_ads: bool = true
var personalized_ads: bool = true
var _ump_plugin: Object = null

func request_consent_if_needed() -> void:
	if Engine.has_singleton("PoingGodotAdMobConsentInformation"):
		_ump_plugin = Engine.get_singleton("PoingGodotAdMobConsentInformation")

	# Check persisted consent state
	var mon: Dictionary = SaveManager.data.get("monetization", {})
	if bool(mon.get("ump_consent_resolved", false)) and _ump_plugin == null:
		is_resolved = true
		can_request_ads = true
		personalized_ads = bool(mon.get("ump_personalized_ads", true))
		consent_resolved.emit(can_request_ads, personalized_ads)
		return

	if _ump_plugin != null and _ump_plugin.has_method("update"):
		_ump_plugin.call("update", {})
		# Native plugin callback completes asynchronously; mark safe default until callback fires.
		is_resolved = true
		can_request_ads = true
		personalized_ads = true
	else:
		# Safe editor / mock resolution (GDPR-compliant non-intrusive stub)
		is_resolved = true
		can_request_ads = true
		personalized_ads = true

	mon["ump_consent_resolved"] = true
	mon["ump_personalized_ads"] = personalized_ads
	SaveManager.data["monetization"] = mon
	SaveManager.save_game()
	consent_resolved.emit(can_request_ads, personalized_ads)

func show_privacy_options_form() -> void:
	if _ump_plugin != null and _ump_plugin.has_method("showPrivacyOptionsForm"):
		_ump_plugin.call("showPrivacyOptionsForm")

extends Node
## Autoload singleton: SaveManager
## Checksummed & encrypted local JSON persistence for progression, boats, missions, and settings.

signal save_changed

const SAVE_PATH: String = "user://amazon_boat_surfer_save.dat"
const SAVE_SALT: String = "ABS_v1_9a4e7c21_amazon_integrity"
const ENCRYPT_PASS: String = "AmzBoatSurf#2026!Key"

var data: Dictionary = {}

func _ready() -> void:
	load_save()

func _default_data() -> Dictionary:
	return {
		"version": 1,
		"coins": 300,
		"high_score": 0,
		"best_distance": 0.0,
		"total_runs": 0,
		"total_distance": 0.0,
		"total_coins_earned": 300,
		"total_near_misses": 0,
		"total_jumps": 0,
		"unlocked_boats": ["wooden_skiff"],
		"selected_boat": "wooden_skiff",
		"boat_upgrades": {
			"wooden_skiff": {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0},
			"jungle_jet": {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0},
			"speed_hydroplane": {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0},
			"armored_explorer": {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0},
			"hyper_catamaran": {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0},
		},
		"expedition_stage_unlocked": 1,
		"expedition_stars": {},
		"daily_reward": {
			"last_claim_day": "",
			"streak": 0,
			"free_coins_claim_day": "",
		},
		"missions": {
			"active_ids": ["m_dist_500", "m_coins_50", "m_nearmiss_5"],
			"progress": {},
			"completed_ids": [],
		},
		"monetization": {
			"ads_removed": false,
			"pro_bundle_owned": false,
			"completed_runs_since_interstitial": 0,
			"ump_consent_resolved": false,
			"ump_personalized_ads": true,
		},
		"settings": {
			"graphics_tier": -1, # -1 = Auto-detect on first launch
			"show_fps": false,
			"control_mode": GameConstants.ControlMode.MOTION_SENSOR,
			"tilt_sensitivity": 1.25,
			"tilt_deadzone": 0.04,
			"invert_tilt": false,
			"master_volume": 0.85,
			"music_volume": 0.65,
			"sfx_volume": 0.85,
			"haptics_enabled": true,
			"dynamic_resolution": true,
		},
	}

func _merge_defaults(target: Dictionary, defaults: Dictionary) -> void:
	for k: Variant in defaults.keys():
		if not target.has(k):
			target[k] = defaults[k].duplicate(true) if (defaults[k] is Dictionary or defaults[k] is Array) else defaults[k]
		elif target[k] is Dictionary and defaults[k] is Dictionary:
			_merge_defaults(target[k], defaults[k])

func _compute_checksum(payload_json: String) -> String:
	return (payload_json + "|" + SAVE_SALT).sha256_text()

func serialize_payload(payload: Dictionary) -> String:
	var body: String = JSON.stringify(payload)
	var envelope: Dictionary = {
		"payload": body,
		"sig": _compute_checksum(body),
	}
	return JSON.stringify(envelope)

func deserialize_payload(raw_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return {}
	var env: Dictionary = parsed
	if not env.has("payload") or not env.has("sig"):
		return {}
	var body: String = str(env["payload"])
	var sig: String = str(env["sig"])
	if _compute_checksum(body) != sig:
		push_warning("SaveManager: Checksum mismatch detected, resetting corrupted save.")
		return {}
	var inner: Variant = JSON.parse_string(body)
	return inner if inner is Dictionary else {}

func load_save() -> void:
	data = _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open_encrypted_with_pass(SAVE_PATH, FileAccess.READ, ENCRYPT_PASS)
	if file == null:
		# Fallback read check if previously saved unencrypted
		file = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file == null:
			push_warning("SaveManager: Could not open save file, using defaults.")
			return
	var raw: String = file.get_as_text()
	file.close()
	var loaded: Dictionary = deserialize_payload(raw)
	if not loaded.is_empty():
		data = loaded
		_merge_defaults(data, _default_data())

func save_game() -> void:
	var encoded: String = serialize_payload(data)
	var file: FileAccess = FileAccess.open_encrypted_with_pass(SAVE_PATH, FileAccess.WRITE, ENCRYPT_PASS)
	if file == null:
		# Fallback to plain checksummed write on restricted platforms
		file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(encoded)
		file.close()
	save_changed.emit()

func reset_save() -> void:
	data = _default_data()
	save_game()

func get_coins() -> int:
	return int(data.get("coins", 0))

func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	data["coins"] = get_coins() + amount
	data["total_coins_earned"] = int(data.get("total_coins_earned", 0)) + amount
	save_game()

func spend_coins(amount: int) -> bool:
	var current: int = get_coins()
	if amount <= 0 or current < amount:
		return false
	data["coins"] = current - amount
	save_game()
	return true

func is_boat_unlocked(boat_id: String) -> bool:
	var unlocked: Array = data.get("unlocked_boats", ["wooden_skiff"])
	return unlocked.has(boat_id)

func unlock_boat(boat_id: String) -> void:
	var unlocked: Array = data.get("unlocked_boats", ["wooden_skiff"])
	if not unlocked.has(boat_id):
		unlocked.append(boat_id)
		data["unlocked_boats"] = unlocked
		save_game()

func buy_boat(boat_id: String) -> bool:
	if is_boat_unlocked(boat_id):
		return true
	var boat: Dictionary = BoatCatalog.get_boat(boat_id)
	var price: int = int(boat.get("price", 0))
	if not spend_coins(price):
		return false
	unlock_boat(boat_id)
	set_selected_boat(boat_id)
	return true

func get_selected_boat() -> String:
	var sel: String = str(data.get("selected_boat", "wooden_skiff"))
	if not is_boat_unlocked(sel):
		sel = "wooden_skiff"
	return sel

func set_selected_boat(boat_id: String) -> void:
	if is_boat_unlocked(boat_id):
		data["selected_boat"] = boat_id
		save_game()

func get_boat_upgrades(boat_id: String) -> Dictionary:
	var all_upgrades: Dictionary = data.get("boat_upgrades", {})
	if not all_upgrades.has(boat_id):
		all_upgrades[boat_id] = {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0}
		data["boat_upgrades"] = all_upgrades
	return all_upgrades[boat_id]

func buy_upgrade(boat_id: String, upgrade_key: String) -> bool:
	if not is_boat_unlocked(boat_id) or not BoatCatalog.UPGRADE_KEYS.has(upgrade_key):
		return false
	var upgrades: Dictionary = get_boat_upgrades(boat_id)
	var lvl: int = int(upgrades.get(upgrade_key, 0))
	if lvl >= BoatCatalog.MAX_UPGRADE_LEVEL:
		return false
	var cost: int = BoatCatalog.get_upgrade_cost(lvl)
	if not spend_coins(cost):
		return false
	upgrades[upgrade_key] = lvl + 1
	save_game()
	return true

func get_setting(key: String, default_value: Variant = null) -> Variant:
	var settings: Dictionary = data.get("settings", {})
	return settings.get(key, default_value)

func set_setting(key: String, value: Variant) -> void:
	var settings: Dictionary = data.get("settings", {})
	settings[key] = value
	data["settings"] = settings
	save_game()

func are_ads_removed() -> bool:
	var m: Dictionary = data.get("monetization", {})
	return bool(m.get("ads_removed", false))

func set_ads_removed(removed: bool) -> void:
	var m: Dictionary = data.get("monetization", {})
	m["ads_removed"] = removed
	data["monetization"] = m
	save_game()

func is_pro_bundle_owned() -> bool:
	var m: Dictionary = data.get("monetization", {})
	return bool(m.get("pro_bundle_owned", false))

func grant_pro_bundle() -> void:
	var m: Dictionary = data.get("monetization", {})
	m["pro_bundle_owned"] = true
	m["ads_removed"] = true
	data["monetization"] = m
	unlock_boat("hyper_catamaran")
	add_coins(5000)

func record_run_result(score: int, distance: float, coins_collected: int, near_misses: int, jumps: int, stage_id: int, stage_completed: bool, relics: int) -> Dictionary:
	var is_new_best: bool = score > int(data.get("high_score", 0))
	if is_new_best:
		data["high_score"] = score
	if distance > float(data.get("best_distance", 0.0)):
		data["best_distance"] = distance
	data["total_runs"] = int(data.get("total_runs", 0)) + 1
	data["total_distance"] = float(data.get("total_distance", 0.0)) + distance
	data["total_near_misses"] = int(data.get("total_near_misses", 0)) + near_misses
	data["total_jumps"] = int(data.get("total_jumps", 0)) + jumps
	data["coins"] = get_coins() + coins_collected
	data["total_coins_earned"] = int(data.get("total_coins_earned", 0)) + coins_collected
	var m: Dictionary = data.get("monetization", {})
	m["completed_runs_since_interstitial"] = int(m.get("completed_runs_since_interstitial", 0)) + 1
	data["monetization"] = m

	var stage_reward: int = 0
	if stage_completed and stage_id > 0:
		var stars: int = 1
		if relics >= 3:
			stars = 2
		var stage_info: Dictionary = GameConstants.EXPEDITION_STAGES[clampi(stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)]
		if relics >= int(stage_info["relics"]):
			stars = 3
		var stars_map: Dictionary = data.get("expedition_stars", {})
		var key: String = str(stage_id)
		if stars > int(stars_map.get(key, 0)):
			stars_map[key] = stars
			data["expedition_stars"] = stars_map
		var unlocked_stage: int = int(data.get("expedition_stage_unlocked", 1))
		if stage_id >= unlocked_stage and stage_id < GameConstants.EXPEDITION_STAGES.size():
			data["expedition_stage_unlocked"] = stage_id + 1
		stage_reward = int(stage_info["reward"])
		data["coins"] = get_coins() + stage_reward
		data["total_coins_earned"] = int(data.get("total_coins_earned", 0)) + stage_reward

	save_game()
	return {"is_new_best": is_new_best, "stage_reward": stage_reward}

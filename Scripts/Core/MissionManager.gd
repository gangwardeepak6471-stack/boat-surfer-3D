extends Node
## Autoload singleton: MissionManager
## Manages daily login rewards, free daily ad coins, and rotating mission checklists.

signal missions_updated
signal daily_reward_claimed(day_streak: int, coins_reward: int)

const DAILY_REWARDS: Array[int] = [100, 150, 225, 325, 450, 600, 1000]

const MISSION_DEFS: Array[Dictionary] = [
	{"id": "m_dist_500", "title": "Surf 500m in runs", "metric": "distance", "target": 500, "reward": 120},
	{"id": "m_coins_50", "title": "Collect 50 Amazon Coins", "metric": "coins", "target": 50, "reward": 150},
	{"id": "m_nearmiss_5", "title": "Land 5 Near-Misses", "metric": "near_misses", "target": 5, "reward": 180},
	{"id": "m_jumps_4", "title": "Perform 4 Waterfall Jumps", "metric": "jumps", "target": 4, "reward": 200},
	{"id": "m_dist_2000", "title": "Travel 2,000m across the Amazon", "metric": "distance", "target": 2000, "reward": 350},
	{"id": "m_relics_3", "title": "Recover 3 Temple Relics", "metric": "relics", "target": 3, "reward": 320},
	{"id": "m_score_5000", "title": "Score 5,000 in a single run", "metric": "best_score", "target": 5000, "reward": 400},
	{"id": "m_coins_200", "title": "Hoard 200 Amazon Coins", "metric": "coins", "target": 200, "reward": 450},
]

func _today_key() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system(false)
	return "%04d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])]

func can_claim_daily_reward() -> bool:
	var d: Dictionary = SaveManager.data.get("daily_reward", {})
	return str(d.get("last_claim_day", "")) != _today_key()

func get_daily_streak() -> int:
	var d: Dictionary = SaveManager.data.get("daily_reward", {})
	return int(d.get("streak", 0))

func get_next_daily_reward_amount() -> int:
	var idx: int = clampi(get_daily_streak(), 0, DAILY_REWARDS.size() - 1)
	return DAILY_REWARDS[idx]

func claim_daily_reward() -> int:
	if not can_claim_daily_reward():
		return 0
	var d: Dictionary = SaveManager.data.get("daily_reward", {})
	var streak: int = int(d.get("streak", 0))
	var reward: int = DAILY_REWARDS[streak % DAILY_REWARDS.size()]
	d["last_claim_day"] = _today_key()
	d["streak"] = (streak + 1) % DAILY_REWARDS.size()
	SaveManager.data["daily_reward"] = d
	SaveManager.add_coins(reward)
	daily_reward_claimed.emit(d["streak"], reward)
	return reward

func can_claim_free_daily_ad_coins() -> bool:
	var d: Dictionary = SaveManager.data.get("daily_reward", {})
	return str(d.get("free_coins_claim_day", "")) != _today_key()

func mark_free_daily_ad_coins_claimed() -> void:
	var d: Dictionary = SaveManager.data.get("daily_reward", {})
	d["free_coins_claim_day"] = _today_key()
	SaveManager.data["daily_reward"] = d
	SaveManager.add_coins(250)

func get_active_missions() -> Array[Dictionary]:
	var m_data: Dictionary = SaveManager.data.get("missions", {})
	var active_ids: Array = m_data.get("active_ids", [])
	var progress: Dictionary = m_data.get("progress", {})
	var result: Array[Dictionary] = []
	for raw_id: Variant in active_ids:
		var mid: String = str(raw_id)
		var def: Dictionary = _find_def(mid)
		if def.is_empty():
			continue
		var entry: Dictionary = def.duplicate()
		entry["current"] = int(progress.get(mid, 0))
		entry["completed"] = entry["current"] >= int(def["target"])
		result.append(entry)
	return result

func _find_def(mid: String) -> Dictionary:
	for def: Dictionary in MISSION_DEFS:
		if str(def["id"]) == mid:
			return def
	return {}

func record_run_metrics(distance: float, coins: int, near_misses: int, jumps: int, relics: int, run_score: int) -> void:
	var m_data: Dictionary = SaveManager.data.get("missions", {})
	var active_ids: Array = m_data.get("active_ids", [])
	var progress: Dictionary = m_data.get("progress", {})
	var completed_ids: Array = m_data.get("completed_ids", [])
	var changed: bool = false

	for raw_id: Variant in active_ids:
		var mid: String = str(raw_id)
		var def: Dictionary = _find_def(mid)
		if def.is_empty():
			continue
		var metric: String = str(def["metric"])
		var prev: int = int(progress.get(mid, 0))
		var updated: int = prev
		match metric:
			"distance": updated += int(distance)
			"coins": updated += coins
			"near_misses": updated += near_misses
			"jumps": updated += jumps
			"relics": updated += relics
			"best_score": updated = maxi(prev, run_score)
		if updated != prev:
			progress[mid] = updated
			changed = true
		if updated >= int(def["target"]) and not completed_ids.has(mid):
			completed_ids.append(mid)

	if changed:
		m_data["progress"] = progress
		m_data["completed_ids"] = completed_ids
		SaveManager.data["missions"] = m_data
		SaveManager.save_game()
		missions_updated.emit()

func claim_mission(mid: String) -> int:
	var m_data: Dictionary = SaveManager.data.get("missions", {})
	var active_ids: Array = m_data.get("active_ids", [])
	var progress: Dictionary = m_data.get("progress", {})
	var def: Dictionary = _find_def(mid)
	if def.is_empty() or not active_ids.has(mid):
		return 0
	if int(progress.get(mid, 0)) < int(def["target"]):
		return 0
	var reward: int = int(def["reward"])
	active_ids.erase(mid)
	progress.erase(mid)
	# Refill slot with next incomplete mission
	for candidate: Dictionary in MISSION_DEFS:
		var cid: String = str(candidate["id"])
		if not active_ids.has(cid):
			active_ids.append(cid)
			progress[cid] = 0
			break
	m_data["active_ids"] = active_ids
	m_data["progress"] = progress
	SaveManager.data["missions"] = m_data
	SaveManager.add_coins(reward)
	missions_updated.emit()
	return reward

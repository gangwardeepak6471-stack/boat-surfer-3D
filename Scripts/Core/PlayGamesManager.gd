extends Node
## Autoload singleton: PlayGamesManager
## Google Play Games Services integration hooks (Leaderboards & Achievements) with safe offline mock.

signal sign_in_changed(signed_in: bool, player_name: String)

const LEADERBOARD_HIGH_SCORE: String = "CgkI_REPLACE_HIGH_SCORE"
const LEADERBOARD_LONGEST_RUN: String = "CgkI_REPLACE_DISTANCE"
const ACH_FIRST_SURF: String = "CgkI_REPLACE_FIRST_SURF"
const ACH_1000M: String = "CgkI_REPLACE_1000M"
const ACH_NEAR_MISS_MASTER: String = "CgkI_REPLACE_NEARMISS"
const ACH_EXPLORER: String = "CgkI_REPLACE_EXPLORER"

var _pgs_plugin: Object = null
var is_signed_in: bool = false
var player_display_name: String = "Explorer"
var unlocked_achievements: Array[String] = []

func _ready() -> void:
	if Engine.has_singleton("GodotPlayGameServices"):
		_pgs_plugin = Engine.get_singleton("GodotPlayGameServices")
	elif Engine.has_singleton("PlayGameServices"):
		_pgs_plugin = Engine.get_singleton("PlayGameServices")

func sign_in() -> void:
	if _pgs_plugin != null and _pgs_plugin.has_method("signIn"):
		_pgs_plugin.call("signIn")
		is_signed_in = true
	else:
		is_signed_in = false
		player_display_name = "Local Explorer"
	sign_in_changed.emit(is_signed_in, player_display_name)

func submit_score(score: int) -> void:
	if score <= 0:
		return
	if _pgs_plugin != null and is_signed_in and _pgs_plugin.has_method("submitLeaderboardScore"):
		_pgs_plugin.call("submitLeaderboardScore", LEADERBOARD_HIGH_SCORE, score)

func show_leaderboards() -> void:
	if _pgs_plugin != null and is_signed_in and _pgs_plugin.has_method("showLeaderboard"):
		_pgs_plugin.call("showLeaderboard", LEADERBOARD_HIGH_SCORE)

func show_achievements() -> void:
	if _pgs_plugin != null and is_signed_in and _pgs_plugin.has_method("showAchievements"):
		_pgs_plugin.call("showAchievements")

func unlock_achievement(ach_id: String) -> void:
	if unlocked_achievements.has(ach_id):
		return
	unlocked_achievements.append(ach_id)
	if _pgs_plugin != null and is_signed_in and _pgs_plugin.has_method("unlockAchievement"):
		_pgs_plugin.call("unlockAchievement", ach_id)

func check_run_achievements(distance: float, near_misses: int, stage_won: bool) -> void:
	unlock_achievement(ACH_FIRST_SURF)
	if distance >= 1000.0:
		unlock_achievement(ACH_1000M)
	if near_misses >= 10:
		unlock_achievement(ACH_NEAR_MISS_MASTER)
	if stage_won:
		unlock_achievement(ACH_EXPLORER)

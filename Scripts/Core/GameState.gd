extends Node
## Autoload singleton: GameState
## Owns game mode, high-level run phase machine, active run stats, and decoupled signals.

signal phase_changed(new_phase: int)
signal stats_changed
signal biome_changed(biome: int)
signal weather_changed(time_of_day: int)
signal near_miss_triggered(combo: int, bonus_points: int)
signal crash_occurred(hull_remaining: int)
signal stage_completed(stage_id: int)
signal revive_requested

var phase: int = GameConstants.RunPhase.BOOT
var mode: int = GameConstants.GameMode.ENDLESS
var active_stage_id: int = 1
var current_biome: int = GameConstants.BiomeType.TRIBUTARY
var current_weather: int = GameConstants.TimeOfDay.SUNRISE

# Live run counters (primitive values, zero heap churn)
var run_distance: float = 0.0
var run_score: float = 0.0
var run_coins: int = 0
var run_relics: int = 0
var run_speed_kmh: float = 0.0
var run_nitro: float = 40.0
var run_nitro_max: float = 100.0
var run_nitro_active: bool = false
var run_hull: int = 2
var run_hull_max: int = 2
var run_combo: int = 0
var run_combo_timer: float = 0.0
var run_multiplier: int = 1
var run_multiplier_timer: float = 0.0
var run_shield_timer: float = 0.0
var run_magnet_timer: float = 0.0
var run_near_misses: int = 0
var run_jumps: int = 0
var run_best_combo: int = 0
var revive_used: bool = false
var doubled_coins_claimed: bool = false
var run_stage_won: bool = false

# Target stage parameters
var stage_target_distance: float = 0.0
var stage_target_relics: int = 0

func set_phase(new_phase: int) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	get_tree().paused = (phase == GameConstants.RunPhase.PAUSED or phase == GameConstants.RunPhase.REVIVE_PROMPT)
	phase_changed.emit(new_phase)

func start_run(selected_mode: int, stage_id: int = 1) -> void:
	mode = selected_mode
	active_stage_id = stage_id
	var boat_id: String = SaveManager.get_selected_boat()
	var stats: Dictionary = BoatCatalog.compute_effective_stats(boat_id, SaveManager.get_boat_upgrades(boat_id))

	run_distance = 0.0
	run_score = 0.0
	run_coins = 0
	run_relics = 0
	run_speed_kmh = 0.0
	run_nitro_max = float(stats["nitro_capacity"])
	run_nitro = run_nitro_max * 0.45
	run_nitro_active = false
	run_hull_max = int(stats["hull_durability"])
	run_hull = run_hull_max
	run_combo = 0
	run_combo_timer = 0.0
	run_multiplier = 1
	run_multiplier_timer = 0.0
	run_shield_timer = 0.0
	run_magnet_timer = 0.0
	run_near_misses = 0
	run_jumps = 0
	run_best_combo = 0
	revive_used = false
	doubled_coins_claimed = false
	run_stage_won = false

	if mode == GameConstants.GameMode.EXPEDITION:
		var idx: int = clampi(stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)
		var st: Dictionary = GameConstants.EXPEDITION_STAGES[idx]
		stage_target_distance = float(st["distance"])
		stage_target_relics = int(st["relics"])
		current_biome = int(st["biome"])
		current_weather = int(st["weather"])
	else:
		stage_target_distance = 0.0
		stage_target_relics = 0
		current_biome = GameConstants.BiomeType.TRIBUTARY
		current_weather = GameConstants.TimeOfDay.SUNRISE

	set_phase(GameConstants.RunPhase.PLAYING)
	biome_changed.emit(current_biome)
	weather_changed.emit(current_weather)
	stats_changed.emit()

func tick_timers(dt: float) -> void:
	if phase != GameConstants.RunPhase.PLAYING:
		return
	if run_combo_timer > 0.0:
		run_combo_timer -= dt
		if run_combo_timer <= 0.0:
			run_combo = 0
	if run_multiplier_timer > 0.0:
		run_multiplier_timer -= dt
		if run_multiplier_timer <= 0.0:
			run_multiplier = 1
	if run_shield_timer > 0.0:
		run_shield_timer = maxf(0.0, run_shield_timer - dt)
	if run_magnet_timer > 0.0:
		run_magnet_timer = maxf(0.0, run_magnet_timer - dt)

func add_distance_and_score(delta_dist: float) -> void:
	if delta_dist <= 0.0 or phase != GameConstants.RunPhase.PLAYING:
		return
	run_distance += delta_dist
	var combo_mult: float = 1.0 + float(mini(run_combo, 10)) * 0.1
	run_score += delta_dist * float(run_multiplier) * combo_mult
	if mode == GameConstants.GameMode.EXPEDITION and not run_stage_won and run_distance >= stage_target_distance:
		run_stage_won = true
		stage_completed.emit(active_stage_id)

func add_coin(value: int = 1) -> void:
	run_coins += value
	run_score += float(value * 10 * run_multiplier)

func add_nitro(amount: float) -> void:
	run_nitro = clampf(run_nitro + amount, 0.0, run_nitro_max)

func add_relic() -> void:
	run_relics += 1
	run_score += float(250 * run_multiplier)
	run_coins += 25

func activate_shield() -> void:
	run_shield_timer = GameConstants.SHIELD_DURATION

func activate_magnet() -> void:
	run_magnet_timer = GameConstants.MAGNET_DURATION

func activate_multiplier() -> void:
	run_multiplier = 4 if run_multiplier >= 2 else 2
	run_multiplier_timer = GameConstants.MULTIPLIER_DURATION

func register_near_miss() -> void:
	run_combo += 1
	run_combo_timer = GameConstants.COMBO_TIMEOUT
	run_near_misses += 1
	if run_combo > run_best_combo:
		run_best_combo = run_combo
	var bonus: int = 50 * run_combo * run_multiplier
	run_score += float(bonus)
	near_miss_triggered.emit(run_combo, bonus)

func register_jump() -> void:
	run_jumps += 1
	run_combo += 1
	run_combo_timer = GameConstants.COMBO_TIMEOUT
	if run_combo > run_best_combo:
		run_best_combo = run_combo
	var bonus: int = 75 * run_multiplier
	run_score += float(bonus)
	near_miss_triggered.emit(run_combo, bonus)

func apply_hull_damage(amount: int = 1) -> bool:
	if run_shield_timer > 0.0:
		run_shield_timer = 0.0
		crash_occurred.emit(run_hull)
		return false
	run_hull = maxi(0, run_hull - amount)
	run_combo = 0
	run_combo_timer = 0.0
	crash_occurred.emit(run_hull)
	return run_hull <= 0

func trigger_revive() -> void:
	revive_used = true
	run_hull = maxi(1, run_hull_max / 2)
	run_shield_timer = GameConstants.REVIVE_INVULN_TIME
	set_phase(GameConstants.RunPhase.PLAYING)
	revive_requested.emit()

func set_biome(new_biome: int) -> void:
	if current_biome == new_biome:
		return
	current_biome = new_biome
	biome_changed.emit(new_biome)

func set_weather(new_weather: int) -> void:
	if current_weather == new_weather:
		return
	current_weather = new_weather
	weather_changed.emit(new_weather)

func finalize_run() -> Dictionary:
	var result: Dictionary = SaveManager.record_run_result(
		int(run_score),
		run_distance,
		run_coins,
		run_near_misses,
		run_jumps,
		active_stage_id if mode == GameConstants.GameMode.EXPEDITION else 0,
		run_stage_won,
		run_relics
	)
	MissionManager.record_run_metrics(run_distance, run_coins, run_near_misses, run_jumps, run_relics, int(run_score))
	PlayGamesManager.submit_score(int(run_score))
	PlayGamesManager.check_run_achievements(run_distance, run_near_misses, run_stage_won)
	set_phase(GameConstants.RunPhase.GAME_OVER)
	return result

func claim_double_coins() -> int:
	if doubled_coins_claimed or run_coins <= 0:
		return 0
	doubled_coins_claimed = true
	SaveManager.add_coins(run_coins)
	return run_coins

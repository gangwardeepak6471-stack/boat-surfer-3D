class_name FollowCamera
extends Camera3D
## Heroic Forza / Hydro-Thunder chase camera: closer, lower, wider (FOV ~65°) directly behind
## the boat so the boat feels commanding & fast while towering rainforest canopy frames the sky.

var target: Node3D
var base_fov: float = 65.0
var boost_fov_add: float = 14.0
var back_dist: float = 8.4
var height_offset: float = 3.55
var shake_strength: float = 0.0
var orbit_angle: float = 0.0
var menu_mode: bool = false

func _ready() -> void:
	fov = base_fov
	far = float(GraphicsManager.get_active_budget()["draw_distance"])
	GraphicsManager.tier_changed.connect(func(_t: int) -> void:
		far = float(GraphicsManager.get_active_budget()["draw_distance"])
	)

func add_shake(amount: float) -> void:
	shake_strength = clampf(shake_strength + amount, 0.0, 1.3)

func _get_stage_biome() -> int:
	var idx: int = clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)
	return int(GameConstants.EXPEDITION_STAGES[idx]["biome"])

func update_camera(delta: float, speed_ratio: float, steer: float, nitro: bool) -> void:
	if target == null:
		return
	var dt: float = clampf(delta, 0.0, 0.05)
	var b_pos: Vector3 = target.global_position
	var stage_biome: int = _get_stage_biome()

	if menu_mode:
		orbit_angle += dt * 0.24
		var tan_now: Vector3 = RiverPath.get_river_tangent(b_pos.z, GameState.mode, stage_biome)
		var look_ahead_x: float = RiverPath.get_river_center_x(b_pos.z - 26.0, GameState.mode, stage_biome)
		var desired_menu: Vector3 = b_pos - tan_now * 7.8 + Vector3(sin(orbit_angle) * 3.4, 3.0, 0.0)
		global_position = global_position.lerp(desired_menu, clampf(dt * 4.5, 0.0, 1.0))
		look_at(Vector3(lerpf(b_pos.x, look_ahead_x, 0.35), b_pos.y + 1.5, b_pos.z - 15.0), Vector3.UP)
		fov = lerpf(fov, 62.0, clampf(dt * 4.0, 0.0, 1.0))
		return

	var tan_cur: Vector3 = RiverPath.get_river_tangent(b_pos.z, GameState.mode, stage_biome)
	var tan_ahead: Vector3 = RiverPath.get_river_tangent(b_pos.z - 24.0, GameState.mode, stage_biome)
	var blend_tan: Vector3 = tan_cur.lerp(tan_ahead, 0.42).normalized()
	var right_v: Vector3 = Vector3(-blend_tan.z, 0.0, blend_tan.x).normalized()

	var desired_pos: Vector3 = b_pos - blend_tan * back_dist + right_v * (steer * 0.95) + Vector3(0.0, height_offset, 0.0)
	desired_pos.y = maxf(2.9, desired_pos.y)
	global_position = global_position.lerp(desired_pos, clampf(dt * 8.2, 0.0, 1.0))

	if shake_strength > 0.01:
		var t_ms: float = float(Time.get_ticks_msec())
		global_position.x += sin(t_ms * 0.07) * shake_strength * 0.38
		global_position.y += cos(t_ms * 0.09) * shake_strength * 0.30
		shake_strength = maxf(0.0, shake_strength - dt * 3.4)

	var ahead_cx: float = RiverPath.get_river_center_x(b_pos.z - 22.0, GameState.mode, stage_biome)
	var look_pt: Vector3 = b_pos + blend_tan * 18.0 + Vector3(0.0, 2.05, 0.0)
	look_pt.x = lerpf(look_pt.x, ahead_cx, 0.30)
	look_at(look_pt, Vector3.UP)
	rotation.z = lerpf(rotation.z, -steer * 0.055, clampf(dt * 6.0, 0.0, 1.0))

	var target_fov: float = base_fov + clampf(speed_ratio, 0.0, 1.2) * 8.0 + (boost_fov_add if nitro else 0.0)
	fov = lerpf(fov, target_fov, clampf(dt * 5.2, 0.0, 1.0))

class_name FollowCamera
extends Camera3D
## Dynamic chase camera blending boat heading with upcoming RiverPath curve tangent
## so the player sees dramatic upcoming S-bends clearly ahead!

var target: Node3D
var base_fov: float = 66.0
var boost_fov_add: float = 15.0
var back_dist: float = 11.8
var height_offset: float = 5.4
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
		orbit_angle += dt * 0.25
		var tan_now: Vector3 = RiverPath.get_river_tangent(b_pos.z, GameState.mode, stage_biome)
		var look_ahead_x: float = RiverPath.get_river_center_x(b_pos.z - 28.0, GameState.mode, stage_biome)
		var desired_menu: Vector3 = b_pos - tan_now * 10.2 + Vector3(sin(orbit_angle) * 4.2, 4.1, 0.0)
		global_position = global_position.lerp(desired_menu, clampf(dt * 4.5, 0.0, 1.0))
		look_at(Vector3(lerpf(b_pos.x, look_ahead_x, 0.42), b_pos.y + 1.0, b_pos.z - 16.0), Vector3.UP)
		fov = lerpf(fov, 58.0, clampf(dt * 4.0, 0.0, 1.0))
		return

	# Blend current river tangent with look-ahead tangent 24m downriver so curves read clearly!
	var tan_cur: Vector3 = RiverPath.get_river_tangent(b_pos.z, GameState.mode, stage_biome)
	var tan_ahead: Vector3 = RiverPath.get_river_tangent(b_pos.z - 24.0, GameState.mode, stage_biome)
	var blend_tan: Vector3 = tan_cur.lerp(tan_ahead, 0.45).normalized()
	var right_v: Vector3 = Vector3(-blend_tan.z, 0.0, blend_tan.x).normalized()

	var desired_pos: Vector3 = b_pos - blend_tan * back_dist + right_v * (steer * 1.1) + Vector3(0.0, height_offset, 0.0)
	desired_pos.y = maxf(4.2, desired_pos.y)
	global_position = global_position.lerp(desired_pos, clampf(dt * 7.5, 0.0, 1.0))

	if shake_strength > 0.01:
		var t_ms: float = float(Time.get_ticks_msec())
		global_position.x += sin(t_ms * 0.07) * shake_strength * 0.42
		global_position.y += cos(t_ms * 0.09) * shake_strength * 0.34
		shake_strength = maxf(0.0, shake_strength - dt * 3.4)

	var ahead_cx: float = RiverPath.get_river_center_x(b_pos.z - 22.0, GameState.mode, stage_biome)
	var look_pt: Vector3 = b_pos + blend_tan * 20.0 + Vector3(0.0, 1.45, 0.0)
	look_pt.x = lerpf(look_pt.x, ahead_cx, 0.35)
	look_at(look_pt, Vector3.UP)
	rotation.z = lerpf(rotation.z, -steer * 0.05, clampf(dt * 6.0, 0.0, 1.0))

	var target_fov: float = base_fov + clampf(speed_ratio, 0.0, 1.2) * 8.0 + (boost_fov_add if nitro else 0.0)
	fov = lerpf(fov, target_fov, clampf(dt * 5.2, 0.0, 1.0))

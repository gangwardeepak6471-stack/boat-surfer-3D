class_name FollowCamera
extends Camera3D
## Forza Horizon 5-inspired chase camera with dynamic FOV boost, banking, jump look-ahead,
## crash camera shake, Main Menu cinematic orbit, and Garage turntable view.

var target: Node3D
var base_fov: float = 64.0
var boost_fov_add: float = 16.0
var offset: Vector3 = Vector3(0.0, 5.2, 11.4)
var look_ahead: Vector3 = Vector3(0.0, 1.4, -12.0)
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

func update_camera(delta: float, speed_ratio: float, steer: float, nitro: bool) -> void:
	if target == null:
		return
	var dt: float = clampf(delta, 0.0, 0.05)

	if menu_mode:
		orbit_angle += dt * 0.28
		var r: float = 10.5
		var desired_menu: Vector3 = target.global_position + Vector3(sin(orbit_angle) * r, 3.8, cos(orbit_angle) * r)
		global_position = global_position.lerp(desired_menu, clampf(dt * 4.5, 0.0, 1.0))
		look_at(target.global_position + Vector3(0.0, 0.9, -2.5), Vector3.UP)
		fov = lerpf(fov, 54.0, clampf(dt * 4.0, 0.0, 1.0))
		return

	var desired_pos: Vector3 = Vector3(
		target.global_position.x * 0.86 + steer * 1.15,
		maxf(3.8, target.global_position.y + offset.y),
		target.global_position.z + offset.z
	)
	global_position = global_position.lerp(desired_pos, clampf(dt * 7.8, 0.0, 1.0))

	if shake_strength > 0.01:
		var t_ms: float = float(Time.get_ticks_msec())
		global_position.x += sin(t_ms * 0.07) * shake_strength * 0.45
		global_position.y += cos(t_ms * 0.09) * shake_strength * 0.35
		shake_strength = maxf(0.0, shake_strength - dt * 3.4)

	var look_pt: Vector3 = Vector3(
		target.global_position.x * 0.92 + steer * 2.2,
		target.global_position.y + look_ahead.y,
		target.global_position.z + look_ahead.z
	)
	look_at(look_pt, Vector3.UP)
	rotation.z = lerpf(rotation.z, -steer * 0.055, clampf(dt * 6.0, 0.0, 1.0))

	var target_fov: float = base_fov + clampf(speed_ratio, 0.0, 1.2) * 8.5 + (boost_fov_add if nitro else 0.0)
	fov = lerpf(fov, target_fov, clampf(dt * 5.2, 0.0, 1.0))

class_name BoatController
extends RigidBody3D
## GTA-style hydrodynamic boat controller riding the winding RiverPath S-bends!
## Features 6-point Gerstner buoyancy, curve-aligned steering & yaw, elastic sliding bank
## collision with spray feedback, banking turns, weight transfer, nitro, brakes, and shield.

signal splashed(world_pos: Vector3, intensity: float)
signal jumped(world_pos: Vector3)
signal damaged(world_pos: Vector3, hull_left: int, lethal: bool)
signal nitro_activated

var wave_field: WaveField
var buoyancy: BuoyancyComponent = BuoyancyComponent.new()
var hull_mesh_root: Node3D
var shield_mesh: MeshInstance3D
var collision_shape: CollisionShape3D

var top_speed: float = 30.0
var acceleration: float = 18.0
var handling: float = 1.05
var boat_length: float = 4.6
var boat_beam: float = 1.95
var damage_reduction: float = 0.0
var current_river_half_width: float = 13.8
var bank_clamp_margin: float = 2.6

var is_grounded_water: bool = true
var was_airborne: bool = false
var airborne_time: float = 0.0
var forward_speed: float = 0.0
var current_throttle: float = 0.0
var current_steer: float = 0.0
var current_brake: float = 0.0
var nitro_active: bool = false
var invuln_timer: float = 0.0
var whirlpool_pull: Vector3 = Vector3.ZERO
var autopilot_enabled: bool = false
var _last_crash_ms: int = 0
var _last_bank_splash_ms: int = 0
var _near_miss_cd: float = 0.0
var _bob_bank: float = 0.0
var _pitch_transfer: float = 0.0

func _ready() -> void:
	collision_layer = GameConstants.LAYER_BOAT
	collision_mask = GameConstants.LAYER_OBSTACLE | GameConstants.LAYER_RAMP | GameConstants.LAYER_WORLD
	mass = 240.0
	gravity_scale = 1.0
	linear_damp = 0.35
	angular_damp = 1.8
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_ensure_collider()
	_ensure_shield_visual()
	apply_selected_boat()

func _ensure_collider() -> void:
	if collision_shape != null:
		return
	collision_shape = get_node_or_null("HullCollision") as CollisionShape3D
	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "HullCollision"
		add_child(collision_shape)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(boat_beam * 0.9, 0.9, boat_length * 0.92)
	collision_shape.shape = box
	collision_shape.position = Vector3(0.0, 0.28, 0.0)

func _ensure_shield_visual() -> void:
	shield_mesh = get_node_or_null("ShieldBubble") as MeshInstance3D
	if shield_mesh == null:
		shield_mesh = MeshInstance3D.new()
		shield_mesh.name = "ShieldBubble"
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 2.95
		sph.height = 5.9
		sph.radial_segments = 18
		sph.rings = 10
		shield_mesh.mesh = sph
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.95, 1.0, 0.22)
		mat.emission_enabled = true
		mat.emission = Color(0.15, 0.85, 1.0)
		mat.emission_energy_multiplier = 1.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.08
		shield_mesh.material_override = mat
		shield_mesh.visible = false
		add_child(shield_mesh)

func apply_selected_boat(override_boat_id: String = "") -> void:
	var boat_id: String = override_boat_id if override_boat_id != "" else SaveManager.get_selected_boat()
	var stats: Dictionary = BoatCatalog.compute_effective_stats(boat_id, SaveManager.get_boat_upgrades(boat_id))
	top_speed = float(stats["top_speed"])
	acceleration = float(stats["acceleration"])
	handling = float(stats["handling"])
	boat_length = float(stats["length"])
	boat_beam = float(stats["beam"])
	damage_reduction = float(stats["damage_reduction"])
	buoyancy.configure_hull(boat_length, boat_beam)

	if collision_shape != null and collision_shape.shape is BoxShape3D:
		(collision_shape.shape as BoxShape3D).size = Vector3(boat_beam * 0.88, 0.9, boat_length * 0.9)

	hull_mesh_root = get_node_or_null("HullVisual") as Node3D
	if hull_mesh_root == null:
		hull_mesh_root = Node3D.new()
		hull_mesh_root.name = "HullVisual"
		add_child(hull_mesh_root)
	for child: Node in hull_mesh_root.get_children():
		child.queue_free()
	hull_mesh_root.add_child(ProceduralMeshFactory.build_boat_model(stats))

func _get_stage_biome() -> int:
	var idx: int = clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)
	return int(GameConstants.EXPEDITION_STAGES[idx]["biome"])

func reset_for_run(start_pos: Vector3) -> void:
	var sx: float = RiverPath.get_river_center_x(start_pos.z, GameState.mode, _get_stage_biome())
	global_position = Vector3(sx, start_pos.y, start_pos.z)
	rotation = Vector3(0.0, RiverPath.get_river_yaw(start_pos.z, GameState.mode, _get_stage_biome()), 0.0)
	linear_velocity = Vector3(0.0, 0.0, -8.5)
	angular_velocity = Vector3.ZERO
	forward_speed = 8.5
	airborne_time = 0.0
	was_airborne = false
	invuln_timer = 1.2
	whirlpool_pull = Vector3.ZERO
	nitro_active = false
	_bob_bank = 0.0
	_pitch_transfer = 0.0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", false)

func set_whirlpool_pull(force_vec: Vector3) -> void:
	whirlpool_pull = force_vec

func launch_off_ramp(launch_height_vel: float, forward_boost: float) -> void:
	var r_tan: Vector3 = RiverPath.get_river_tangent(global_position.z, GameState.mode, _get_stage_biome())
	linear_velocity.y = maxf(linear_velocity.y, launch_height_vel)
	linear_velocity += r_tan * forward_boost
	was_airborne = true
	airborne_time = 0.0
	jumped.emit(global_position)
	GameState.register_jump()
	HapticManager.pulse_jump()
	AudioManager.play_sfx("splash", -3.0, 1.25)

func register_near_miss_if_ready() -> void:
	if _near_miss_cd > 0.0 or GameState.phase != GameConstants.RunPhase.PLAYING:
		return
	_near_miss_cd = GameConstants.NEAR_MISS_COOLDOWN
	GameState.register_near_miss()
	HapticManager.pulse_coin()

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, GameConstants.MAX_DELTA_TIME)
	if dt <= 0.0 or wave_field == null:
		return

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - dt)
	if _near_miss_cd > 0.0:
		_near_miss_cd = maxf(0.0, _near_miss_cd - dt)

	if shield_mesh != null:
		var show_shield: bool = (GameState.run_shield_timer > 0.0)
		shield_mesh.visible = show_shield
		if show_shield:
			shield_mesh.rotation.y += dt * 1.8

	buoyancy.solve(global_position, global_transform.basis, linear_velocity, angular_velocity, wave_field, mass)
	apply_central_force(buoyancy.total_force)
	apply_torque(buoyancy.total_torque)

	var in_water: bool = buoyancy.submerged_count > 0
	if not in_water:
		airborne_time += dt
		if airborne_time > 0.25:
			was_airborne = true
	else:
		if was_airborne and airborne_time > 0.22:
			var impact: float = clampf(absf(linear_velocity.y) / 9.0, 0.35, 1.3)
			splashed.emit(global_position, impact)
			HapticManager.pulse_jump()
			AudioManager.play_sfx("splash", -1.5, lerpf(0.85, 1.15, impact * 0.6))
		was_airborne = false
		airborne_time = 0.0
	is_grounded_water = in_water

	var stage_biome: int = _get_stage_biome()
	var r_cx: float = RiverPath.get_river_center_x(global_position.z, GameState.mode, stage_biome)
	var r_hw: float = RiverPath.get_river_half_width(global_position.z, GameState.mode, stage_biome)
	var r_tan: Vector3 = RiverPath.get_river_tangent(global_position.z, GameState.mode, stage_biome)
	var r_right: Vector3 = Vector3(-r_tan.z, 0.0, r_tan.x).normalized()
	current_river_half_width = r_hw

	if autopilot_enabled:
		# Smoothly carve along the winding S-bend for the live Main Menu showcase
		var target_err: float = (r_cx - global_position.x) * 0.14
		current_steer = clampf(target_err + sin(wave_field.wave_time * 0.65) * 0.18, -0.55, 0.55)
		current_throttle = 0.62
		current_brake = 0.0
		nitro_active = false
	elif GameState.phase == GameConstants.RunPhase.PLAYING:
		current_steer = InputManager.steer_value
		current_throttle = InputManager.throttle_value
		current_brake = InputManager.brake_value
		if InputManager.consume_nitro_request() and GameState.run_nitro >= GameConstants.NITRO_MIN_ACTIVATE:
			nitro_active = true
			nitro_activated.emit()
			HapticManager.pulse_nitro()
			AudioManager.play_sfx("nitro", -1.0, 1.0)
	else:
		current_steer = 0.0
		current_throttle = 0.0
		current_brake = 0.0
		nitro_active = false

	if nitro_active:
		GameState.run_nitro -= GameConstants.NITRO_DRAIN_PER_SEC * dt
		if GameState.run_nitro <= 0.0:
			GameState.run_nitro = 0.0
			nitro_active = false
	GameState.run_nitro_active = nitro_active

	var speed_cap: float = top_speed * (GameConstants.NITRO_SPEED_MULT if nitro_active else 1.0)
	var accel_val: float = acceleration * (GameConstants.NITRO_ACCEL_MULT if nitro_active else 1.0)

	var v_fwd: float = linear_velocity.dot(r_tan)
	var v_lat: float = linear_velocity.dot(r_right)
	forward_speed = v_fwd

	if in_water:
		# Mild river current along the winding tangent
		apply_central_force((r_tan * (wave_field.current_speed * 0.35) - Vector3(linear_velocity.x, 0.0, linear_velocity.z) * 0.14) * mass)
		if whirlpool_pull.length_squared() > 0.01:
			apply_central_force(whirlpool_pull * mass)
			whirlpool_pull = whirlpool_pull.move_toward(Vector3.ZERO, dt * 16.0)

		var eff_throttle: float = current_throttle
		if GameState.phase == GameConstants.RunPhase.PLAYING and current_brake <= 0.05 and eff_throttle < 0.25 and not autopilot_enabled:
			eff_throttle = 0.26
		if nitro_active:
			eff_throttle = 1.0

		if eff_throttle > 0.01 and v_fwd < speed_cap:
			var speed_ratio: float = clampf(v_fwd / maxf(speed_cap, 1.0), 0.0, 1.0)
			apply_central_force(r_tan * (accel_val * eff_throttle * (1.06 - speed_ratio * 0.36) * mass))
			if not nitro_active and GameState.phase == GameConstants.RunPhase.PLAYING and speed_ratio > 0.55:
				GameState.add_nitro(dt * 4.5)

		if current_brake > 0.05:
			if v_fwd > 2.0:
				apply_central_force(-r_tan * (acceleration * 1.48 * current_brake * mass))
				HapticManager.pulse_brake()
			elif v_fwd > -7.5:
				apply_central_force(-r_tan * (acceleration * 0.55 * current_brake * mass))

		# Responsive river-relative lateral steering (Left = -1 toward -r_right, Right = +1 toward +r_right)
		var steer_authority: float = clampf(0.50 + absf(v_fwd) / 14.0, 0.50, 1.40)
		var lateral_target: float = current_steer * (17.5 * handling * steer_authority)
		apply_central_force(r_right * ((lateral_target - v_lat) * (5.2 * handling) * mass))

		if v_fwd > 22.0 and buoyancy.avg_water_height > 0.30 and global_position.y > buoyancy.avg_water_height - 0.15:
			apply_central_force(Vector3.UP * (mass * 4.0))
	else:
		apply_central_force(r_right * (current_steer * 4.8 * mass))

	# Smooth visual hull banking & pitch weight transfer
	var bank_target: float = clampf(-current_steer * 0.36 * clampf(absf(v_fwd) / 18.0, 0.25, 1.0), -0.45, 0.45)
	var pitch_target: float = clampf((current_throttle * 0.09 - current_brake * 0.095) + (0.09 if nitro_active else 0.0), -0.14, 0.18)
	_bob_bank = lerpf(_bob_bank, bank_target, clampf(dt * 8.5, 0.0, 1.0))
	_pitch_transfer = lerpf(_pitch_transfer, pitch_target, clampf(dt * 6.5, 0.0, 1.0))

	# Align boat yaw naturally with upcoming river curve + crisp turn lead!
	var river_yaw: float = RiverPath.get_river_yaw(global_position.z, GameState.mode, stage_biome)
	var desired_yaw: float = river_yaw + clampf(-current_steer * 0.30, -0.38, 0.38)
	var yaw_err: float = wrapf(desired_yaw - rotation.y, -PI, PI)
	apply_torque(Vector3(0.0, yaw_err * mass * 9.5 - angular_velocity.y * mass * 2.4, 0.0))

	if hull_mesh_root != null:
		hull_mesh_root.rotation.z = _bob_bank
		hull_mesh_root.rotation.x = _pitch_transfer

	# Smooth elastic/sliding bank collision hugging curved RiverPath!
	var offset_from_center: float = global_position.x - r_cx
	var max_offset: float = maxf(r_hw - bank_clamp_margin, 4.0)
	if absf(offset_from_center) > max_offset:
		var sign_x: float = signf(offset_from_center)
		global_position.x = r_cx + sign_x * max_offset
		# Slide smoothly along the curving bank instead of dead-stopping
		var lat_vel: float = linear_velocity.dot(r_right)
		if lat_vel * sign_x > 0.0:
			linear_velocity -= r_right * (lat_vel * 1.32)
		var now_ms: int = Time.get_ticks_msec()
		if in_water and now_ms - _last_bank_splash_ms > 220:
			_last_bank_splash_ms = now_ms
			splashed.emit(global_position + r_right * (sign_x * 1.35), 0.65)
			HapticManager.pulse_brake()

	if GameState.phase == GameConstants.RunPhase.PLAYING:
		var speed_ms: float = maxf(0.0, v_fwd)
		GameState.run_speed_kmh = speed_ms * 3.6
		GameState.add_distance_and_score(speed_ms * dt)
		GameState.tick_timers(dt)
		var storm_fac: float = 1.0 if GameState.current_weather == GameConstants.TimeOfDay.RAINFOREST_STORM else 0.0
		AudioManager.update_boat_audio(clampf(speed_ms / maxf(top_speed, 1.0), 0.0, 1.5), current_throttle, nitro_active, storm_fac)

	if absf(rotation.z) > 1.15:
		angular_velocity.z -= signf(rotation.z) * 5.0 * dt
	if absf(rotation.x) > 0.95:
		angular_velocity.x -= signf(rotation.x) * 5.0 * dt

func _on_body_entered(other: Node) -> void:
	if GameState.phase != GameConstants.RunPhase.PLAYING:
		return
	if other == null or not other.is_in_group("hazard"):
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_crash_ms < 550 or invuln_timer > 0.0:
		return
	_last_crash_ms = now
	var lethal: bool = GameState.apply_hull_damage(1)
	if not lethal:
		invuln_timer = 1.4
		linear_velocity *= 0.56
		splashed.emit(global_position, 1.15)
		HapticManager.pulse_collision()
		AudioManager.play_sfx("crash", -1.0, 0.95)
	else:
		linear_velocity *= 0.2
		splashed.emit(global_position, 1.4)
		HapticManager.pulse_collision()
		AudioManager.play_sfx("crash", 0.5, 0.78)
	damaged.emit(global_position, GameState.run_hull, lethal)

func get_hull_speed_ratio() -> float:
	return clampf(maxf(0.0, forward_speed) / maxf(top_speed, 1.0), 0.0, 1.6)

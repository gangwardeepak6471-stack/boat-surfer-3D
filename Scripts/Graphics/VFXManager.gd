class_name VFXManager
extends Node3D
## Pooled VFX manager using soft alpha-blended misty billboard sprites (water_spray.png).
## ZERO solid white sphere particles! Includes continuous stern rooster-tail spray + pooled landing splashes.

var splash_pool: ObjectPool
var droplet_amount: float = 0.0
var nitro_flame_left: MeshInstance3D
var nitro_flame_right: MeshInstance3D
var wake_spray_left: GPUParticles3D
var wake_spray_right: GPUParticles3D
var _splash_timers: Array[Dictionary] = []
var _spray_mat: StandardMaterial3D

func _ready() -> void:
	_build_spray_material()
	splash_pool = ObjectPool.new()
	splash_pool.name = "SplashPool"
	add_child(splash_pool)
	splash_pool.setup(self, _create_splash_burst, 10, 18)

func _build_spray_material() -> void:
	_spray_mat = StandardMaterial3D.new()
	_spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_spray_mat.vertex_color_use_as_albedo = true
	_spray_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_spray_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.72)
	var spray_tex: Texture2D = TextureFactory.get_water_spray_texture()
	if spray_tex != null:
		_spray_mat.albedo_texture = spray_tex

func _make_spray_quad(sz: float) -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(sz, sz)
	q.material = _spray_mat
	return q

func _create_splash_burst() -> Node3D:
	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.one_shot = true
	gp.emitting = false
	gp.amount = 22
	gp.lifetime = 0.58
	gp.explosiveness = 0.88
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.25)
	pm.spread = 54.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 10.5
	pm.gravity = Vector3(0.0, -16.0, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 1.65
	pm.color = Color(0.88, 0.98, 1.0, 0.65)
	gp.process_material = pm
	gp.draw_pass_1 = _make_spray_quad(1.15)
	return gp

func _create_wake_emitter(side_x: float, stern_z: float) -> GPUParticles3D:
	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.amount = 18
	gp.lifetime = 0.48
	gp.local_coords = false
	gp.emitting = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(side_x * 0.55, 0.48, 0.75)
	pm.spread = 22.0
	pm.initial_velocity_min = 2.8
	pm.initial_velocity_max = 5.6
	pm.gravity = Vector3(0.0, -8.5, 0.0)
	pm.scale_min = 0.55
	pm.scale_max = 1.35
	pm.color = Color(0.86, 0.98, 1.0, 0.58)
	gp.process_material = pm
	gp.draw_pass_1 = _make_spray_quad(0.95)
	gp.position = Vector3(side_x, 0.16, stern_z)
	return gp

func attach_boat_trails(boat: BoatController) -> void:
	var mat_flame: StandardMaterial3D = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(0.18, 0.94, 1.0, 0.85)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(0.12, 0.84, 1.0)
	mat_flame.emission_energy_multiplier = 2.6
	mat_flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.20
	cone.bottom_radius = 0.04
	cone.height = 1.8

	nitro_flame_left = MeshInstance3D.new()
	nitro_flame_left.mesh = cone
	nitro_flame_left.material_override = mat_flame
	nitro_flame_left.rotation_degrees.x = -90.0
	nitro_flame_left.position = Vector3(-boat.boat_beam * 0.24, 0.34, boat.boat_length * 0.50 + 0.9)
	nitro_flame_left.visible = false
	boat.add_child(nitro_flame_left)

	nitro_flame_right = MeshInstance3D.new()
	nitro_flame_right.mesh = cone
	nitro_flame_right.material_override = mat_flame
	nitro_flame_right.rotation_degrees.x = -90.0
	nitro_flame_right.position = Vector3(boat.boat_beam * 0.24, 0.34, boat.boat_length * 0.50 + 0.9)
	nitro_flame_right.visible = false
	boat.add_child(nitro_flame_right)

	wake_spray_left = _create_wake_emitter(-boat.boat_beam * 0.48, boat.boat_length * 0.36)
	wake_spray_right = _create_wake_emitter(boat.boat_beam * 0.48, boat.boat_length * 0.36)
	boat.add_child(wake_spray_left)
	boat.add_child(wake_spray_right)

func spawn_splash(world_pos: Vector3, intensity: float = 1.0) -> void:
	var node: Node3D = splash_pool.acquire()
	node.global_position = world_pos
	if node is GPUParticles3D:
		var gp: GPUParticles3D = node as GPUParticles3D
		gp.restart()
		gp.emitting = true
	if intensity >= 0.85:
		droplet_amount = clampf(droplet_amount + 0.52, 0.0, 0.85)
	_splash_timers.append({"node": node, "life": 0.65})

func update_vfx(delta: float, boat_nitro: bool, rain_intensity: float, speed_ratio: float = 0.0, in_water: bool = true) -> void:
	if nitro_flame_left != null and nitro_flame_right != null:
		nitro_flame_left.visible = boat_nitro
		nitro_flame_right.visible = boat_nitro
		if boat_nitro:
			var flicker: float = 0.85 + sin(float(Time.get_ticks_msec()) * 0.04) * 0.22
			nitro_flame_left.scale = Vector3(1.0, flicker, 1.0)
			nitro_flame_right.scale = Vector3(1.0, flicker, 1.0)

	var show_wake: bool = in_water and speed_ratio > 0.14
	if wake_spray_left != null:
		wake_spray_left.emitting = show_wake
	if wake_spray_right != null:
		wake_spray_right.emitting = show_wake

	var min_droplets: float = rain_intensity * 0.52
	droplet_amount = lerpf(droplet_amount, min_droplets, clampf(delta * 1.6, 0.0, 1.0))

	var i: int = _splash_timers.size() - 1
	while i >= 0:
		var entry: Dictionary = _splash_timers[i]
		var rem: float = float(entry["life"]) - delta
		if rem <= 0.0:
			splash_pool.release(entry["node"] as Node3D)
			_splash_timers.remove_at(i)
		else:
			entry["life"] = rem
		i -= 1

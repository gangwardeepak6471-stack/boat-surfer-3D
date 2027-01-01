class_name VFXManager
extends Node3D
## Pooled VFX manager for water splashes, hull spray, nitro boost plume, coin bursts,
## wake trails, and screen-edge water droplet intensity tracking.

var splash_pool: ObjectPool
var droplet_amount: float = 0.0
var wake_ribbon: MeshInstance3D
var nitro_flame_left: MeshInstance3D
var nitro_flame_right: MeshInstance3D
var _splash_timers: Array[Dictionary] = []

func _ready() -> void:
	splash_pool = ObjectPool.new()
	splash_pool.name = "SplashPool"
	add_child(splash_pool)
	splash_pool.setup(self, _create_splash_burst, 10, 18)

func _create_splash_burst() -> Node3D:
	var gp: GPUParticles3D = GPUParticles3D.new()
	gp.one_shot = true
	gp.emitting = false
	gp.amount = 24
	gp.lifetime = 0.65
	gp.explosiveness = 0.85
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.2)
	pm.spread = 58.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 11.5
	pm.gravity = Vector3(0.0, -18.0, 0.0)
	gp.process_material = pm
	var drop: SphereMesh = SphereMesh.new()
	drop.radius = 0.22
	drop.height = 0.44
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.90, 0.98, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	drop.material = mat
	gp.draw_pass_1 = drop
	return gp

func attach_boat_trails(boat: BoatController) -> void:
	var mat_flame: StandardMaterial3D = StandardMaterial3D.new()
	mat_flame.albedo_color = Color(0.18, 0.92, 1.0, 0.85)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(0.12, 0.82, 1.0)
	mat_flame.emission_energy_multiplier = 2.8
	mat_flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.22
	cone.bottom_radius = 0.04
	cone.height = 1.9

	nitro_flame_left = MeshInstance3D.new()
	nitro_flame_left.mesh = cone
	nitro_flame_left.material_override = mat_flame
	nitro_flame_left.rotation_degrees.x = -90.0
	nitro_flame_left.position = Vector3(-boat.boat_beam * 0.22, 0.34, boat.boat_length * 0.52 + 1.0)
	nitro_flame_left.visible = false
	boat.add_child(nitro_flame_left)

	nitro_flame_right = MeshInstance3D.new()
	nitro_flame_right.mesh = cone
	nitro_flame_right.material_override = mat_flame
	nitro_flame_right.rotation_degrees.x = -90.0
	nitro_flame_right.position = Vector3(boat.boat_beam * 0.22, 0.34, boat.boat_length * 0.52 + 1.0)
	nitro_flame_right.visible = false
	boat.add_child(nitro_flame_right)

func spawn_splash(world_pos: Vector3, intensity: float = 1.0) -> void:
	var node: Node3D = splash_pool.acquire()
	node.global_position = world_pos
	if node is GPUParticles3D:
		var gp: GPUParticles3D = node as GPUParticles3D
		gp.restart()
		gp.emitting = true
	droplet_amount = clampf(droplet_amount + 0.42 * intensity, 0.0, 1.0)
	_splash_timers.append({"node": node, "life": 0.72})

func update_vfx(delta: float, boat_nitro: bool, rain_intensity: float) -> void:
	if nitro_flame_left != null and nitro_flame_right != null:
		nitro_flame_left.visible = boat_nitro
		nitro_flame_right.visible = boat_nitro
		if boat_nitro:
			var flicker: float = 0.85 + sin(float(Time.get_ticks_msec()) * 0.04) * 0.22
			nitro_flame_left.scale = Vector3(1.0, flicker, 1.0)
			nitro_flame_right.scale = Vector3(1.0, flicker, 1.0)

	var min_droplets: float = rain_intensity * 0.58
	droplet_amount = lerpf(droplet_amount, min_droplets, clampf(delta * 1.4, 0.0, 1.0))

	# Release finished pooled splashes (iterate backward, zero allocations)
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

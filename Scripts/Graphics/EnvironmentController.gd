class_name EnvironmentController
extends Node3D
## Vibrant sunlit tropical sky, fluffy sunlit horizon horizon haze (ZERO dull beige fog!),
## golden directional sunlight with crisp shadows, god rays, rain streaks, and lightning.

var world_env: WorldEnvironment
var env: Environment
var sun_light: DirectionalLight3D
var god_rays_root: Node3D
var rain_particles: GPUParticles3D
var _target_fog_density: float = 0.0024
var _target_fog_color: Color = Color(0.56, 0.84, 0.94)
var _target_sun_color: Color = Color(1.0, 0.96, 0.84)
var _target_sun_energy: float = 1.95
var _target_sun_rot: Vector3 = Vector3(-42.0, -30.0, 0.0)
var _target_sky_top: Color = Color(0.08, 0.44, 0.88)
var _target_sky_horizon: Color = Color(0.58, 0.86, 0.98)
var _target_rain: float = 0.0
var _lightning_timer: float = 6.0
var _flash_energy: float = 0.0
var _sky_mat: ProceduralSkyMaterial
var _shader_time: float = 0.0
var current_rain_intensity: float = 0.0

func _ready() -> void:
	_build_environment()
	_build_sun()
	_build_god_rays()
	_build_rain_system()
	apply_graphics_tier(GraphicsManager.current_tier)
	apply_weather(GameState.current_weather, true)
	GraphicsManager.tier_changed.connect(apply_graphics_tier)
	GameState.weather_changed.connect(func(w: int) -> void: apply_weather(w, false))

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env = Environment.new()
	var sky: Sky = Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = _target_sky_top
	_sky_mat.sky_horizon_color = _target_sky_horizon
	_sky_mat.sky_curve = 0.14
	_sky_mat.ground_bottom_color = Color(0.04, 0.24, 0.18)
	_sky_mat.ground_horizon_color = Color(0.32, 0.68, 0.72)
	_sky_mat.sun_angle_max = 18.0
	sky.sky_material = _sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.82
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.15
	# Crisp light sky-blue distance haze ONLY far downriver so nearby jungle is vivid and sharp!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = _target_fog_density
	env.fog_light_color = _target_fog_color
	env.fog_sky_affect = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.24
	env.adjustment_contrast = 1.08
	world_env.environment = env
	add_child(world_env)

func _build_sun() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.light_color = _target_sun_color
	sun_light.light_energy = _target_sun_energy
	sun_light.rotation_degrees = _target_sun_rot
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.shadow_opacity = 0.72
	add_child(sun_light)

func _build_god_rays() -> void:
	god_rays_root = Node3D.new()
	god_rays_root.name = "GodRays"
	var mat: ShaderMaterial = TextureFactory.get_god_ray_material()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(8.5, 24.0)
	for i: int in range(3):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = Vector3(-9.0 + float(i) * 9.0, 12.0, -34.0 - float(i) * 18.0)
		mi.rotation_degrees = Vector3(14.0, -16.0, 20.0)
		god_rays_root.add_child(mi)
	add_child(god_rays_root)

func _build_rain_system() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "RainStreaks"
	rain_particles.amount = 140
	rain_particles.lifetime = 0.65
	rain_particles.emitting = false
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 1.0, 28.0)
	pm.direction = Vector3(0.08, -1.0, 0.2)
	pm.spread = 4.0
	pm.initial_velocity_min = 32.0
	pm.initial_velocity_max = 42.0
	pm.gravity = Vector3.ZERO
	rain_particles.process_material = pm
	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.035, 1.45, 0.035)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.80, 0.94, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = mat
	rain_particles.draw_pass_1 = streak
	add_child(rain_particles)

func apply_graphics_tier(tier: int) -> void:
	var b: Dictionary = GraphicsManager.get_tier_budget(tier)
	sun_light.shadow_enabled = bool(b["shadows_enabled"])
	env.glow_enabled = bool(b["glow"])
	env.ssao_enabled = bool(b["ssao"])
	var is_forward_plus: bool = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")) == "forward_plus"
	env.volumetric_fog_enabled = bool(b["volumetric_mist"]) and is_forward_plus
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	god_rays_root.visible = bool(b["god_rays"])
	rain_particles.amount = maxi(24, int(b["particle_cap"]))

func apply_weather(weather: int, immediate: bool = false) -> void:
	match weather:
		GameConstants.TimeOfDay.SUNRISE:
			# Crisp sunlit tropical morning with vivid blue sky & bright golden warmth
			_target_sun_color = Color(1.0, 0.94, 0.78)
			_target_sun_energy = 1.92
			_target_sun_rot = Vector3(-36.0, -32.0, 0.0)
			_target_sky_top = Color(0.08, 0.46, 0.90)
			_target_sky_horizon = Color(0.58, 0.88, 0.98)
			_target_fog_color = Color(0.56, 0.84, 0.90)
			_target_fog_density = 0.0024
			_target_rain = 0.0
		GameConstants.TimeOfDay.TROPICAL_NOON:
			_target_sun_color = Color(1.0, 0.99, 0.94)
			_target_sun_energy = 2.15
			_target_sun_rot = Vector3(-58.0, -20.0, 0.0)
			_target_sky_top = Color(0.06, 0.42, 0.92)
			_target_sky_horizon = Color(0.62, 0.90, 1.0)
			_target_fog_color = Color(0.58, 0.86, 0.92)
			_target_fog_density = 0.0020
			_target_rain = 0.0
		GameConstants.TimeOfDay.AMBER_SUNSET:
			_target_sun_color = Color(1.0, 0.68, 0.36)
			_target_sun_energy = 1.72
			_target_sun_rot = Vector3(-20.0, 28.0, 0.0)
			_target_sky_top = Color(0.16, 0.28, 0.62)
			_target_sky_horizon = Color(0.98, 0.62, 0.38)
			_target_fog_color = Color(0.62, 0.68, 0.76)
			_target_fog_density = 0.0028
			_target_rain = 0.0
		_:
			_target_sun_color = Color(0.56, 0.72, 0.88)
			_target_sun_energy = 0.96
			_target_sun_rot = Vector3(-48.0, -10.0, 0.0)
			_target_sky_top = Color(0.08, 0.18, 0.28)
			_target_sky_horizon = Color(0.28, 0.46, 0.56)
			_target_fog_color = Color(0.24, 0.44, 0.50)
			_target_fog_density = 0.0052
			_target_rain = 1.0

	if immediate:
		sun_light.light_color = _target_sun_color
		sun_light.light_energy = _target_sun_energy
		sun_light.rotation_degrees = _target_sun_rot
		_sky_mat.sky_top_color = _target_sky_top
		_sky_mat.sky_horizon_color = _target_sky_horizon
		env.fog_light_color = _target_fog_color
		env.fog_density = _target_fog_density
		current_rain_intensity = _target_rain
		rain_particles.emitting = _target_rain > 0.1

func follow_target(target_pos: Vector3, delta: float) -> void:
	_shader_time += delta
	var t: float = clampf(delta * 1.4, 0.0, 1.0)
	sun_light.light_color = sun_light.light_color.lerp(_target_sun_color, t)
	_sky_mat.sky_top_color = _sky_mat.sky_top_color.lerp(_target_sky_top, t)
	_sky_mat.sky_horizon_color = _sky_mat.sky_horizon_color.lerp(_target_sky_horizon, t)
	env.fog_light_color = env.fog_light_color.lerp(_target_fog_color, t)
	env.fog_density = lerpf(env.fog_density, _target_fog_density, t)
	current_rain_intensity = lerpf(current_rain_intensity, _target_rain, clampf(delta * 2.0, 0.0, 1.0))

	if current_rain_intensity > 0.1:
		rain_particles.global_position = target_pos + Vector3(0.0, 18.0, -14.0)
		rain_particles.emitting = true
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = 7.0 + fmod(float(Time.get_ticks_msec()) * 0.001, 6.0)
			_flash_energy = 2.6
			AudioManager.play_sfx("thunder", -4.0, 0.9)
	else:
		rain_particles.emitting = false

	_flash_energy = maxf(0.0, _flash_energy - delta * 8.0)
	sun_light.light_energy = lerpf(sun_light.light_energy, _target_sun_energy, t) + _flash_energy

	god_rays_root.global_position = Vector3(target_pos.x, 0.0, target_pos.z)
	god_rays_root.visible = bool(GraphicsManager.get_active_budget()["god_rays"]) and current_rain_intensity < 0.4
	TextureFactory.get_god_ray_material().set_shader_parameter("shimmer_time", _shader_time)
	TextureFactory.get_foliage_material().set_shader_parameter("wind_time", _shader_time)
	TextureFactory.get_waterfall_material().set_shader_parameter("scroll_time", _shader_time)

func get_sky_reflect_color() -> Color:
	return _sky_mat.sky_horizon_color if _sky_mat != null else Color(0.45, 0.78, 0.98)

func get_sun_dir() -> Vector3:
	return -sun_light.global_transform.basis.z.normalized() if sun_light != null else Vector3(-0.32, 0.72, -0.62)

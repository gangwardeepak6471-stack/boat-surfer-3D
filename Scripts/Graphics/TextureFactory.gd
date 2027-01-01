class_name TextureFactory
extends RefCounted
## Generates lightweight mipmapped procedural PBR textures (albedo, normal, roughness) at startup.
## Zero missing external image dependencies; ready for ASTC/ETC2 artist texture swaps in assets/textures/.

static var _cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

static func _load_override(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	return null

static func get_bark_material() -> StandardMaterial3D:
	if _cache.has("bark"):
		return _cache["bark"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.20, 0.13)
	mat.roughness = 0.88
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08
	var nt: NoiseTexture2D = NoiseTexture2D.new()
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 4.0
	nt.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = nt
	_cache["bark"] = mat
	return mat

static func get_temple_stone_material() -> StandardMaterial3D:
	if _cache.has("temple"):
		return _cache["temple"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.44, 0.38)
	mat.roughness = 0.82
	var ovr: Texture2D = _load_override("res://assets/textures/temple_stone.png")
	if ovr != null:
		mat.albedo_texture = ovr
	else:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.frequency = 0.05
		var nt: NoiseTexture2D = NoiseTexture2D.new()
		nt.width = 128
		nt.height = 128
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 5.0
		nt.noise = noise
		mat.normal_enabled = true
		mat.normal_texture = nt
	_cache["temple"] = mat
	return mat

static func get_wood_material() -> StandardMaterial3D:
	if _cache.has("wood"):
		return _cache["wood"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.48, 0.31, 0.17)
	mat.roughness = 0.72
	_cache["wood"] = mat
	return mat

static func get_rock_material() -> StandardMaterial3D:
	if _cache.has("rock"):
		return _cache["rock"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.35, 0.33)
	mat.roughness = 0.78
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.09
	var nt: NoiseTexture2D = NoiseTexture2D.new()
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	nt.noise = noise
	mat.normal_enabled = true
	mat.normal_texture = nt
	_cache["rock"] = mat
	return mat

static func get_foliage_material() -> ShaderMaterial:
	if _cache.has("foliage_mat"):
		return _cache["foliage_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/jungle_foliage.gdshader") as Shader
	_cache["foliage_mat"] = sm
	return sm

static func get_terrain_material() -> ShaderMaterial:
	if _cache.has("terrain_mat"):
		return _cache["terrain_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/pbr_terrain.gdshader") as Shader
	_cache["terrain_mat"] = sm
	return sm

static func get_waterfall_material() -> ShaderMaterial:
	if _cache.has("waterfall_mat"):
		return _cache["waterfall_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/waterfall.gdshader") as Shader
	_cache["waterfall_mat"] = sm
	return sm

static func get_water_material(low_tier: bool) -> ShaderMaterial:
	var key: String = "water_low" if low_tier else "water_high"
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	var path: String = "res://Shaders/amazon_water_low.gdshader" if low_tier else "res://Shaders/amazon_water.gdshader"
	sm.shader = load(path) as Shader
	_cache[key] = sm
	return sm

static func get_god_ray_material() -> ShaderMaterial:
	if _cache.has("god_ray_mat"):
		return _cache["god_ray_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/god_rays.gdshader") as Shader
	_cache["god_ray_mat"] = sm
	return sm

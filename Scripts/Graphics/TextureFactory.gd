class_name TextureFactory
extends RefCounted
## Loads real generated seamless PBR PNG textures + cloudy tropical sky panorama from res://assets/textures/
## and caches shared ShaderMaterials & StandardMaterial3Ds for SRP/Vulkan batching.

static var _cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

static func _load_tex(filename: String) -> Texture2D:
	var path: String = "res://assets/textures/" + filename
	if _cache.has("tex_" + filename):
		return _cache["tex_" + filename] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex != null:
		_cache["tex_" + filename] = tex
	return tex

static func _load_preferred(primary: String, fallback: String) -> Texture2D:
	var t: Texture2D = _load_tex(primary)
	return t if t != null else _load_tex(fallback)

static func get_sky_panorama_texture() -> Texture2D:
	return _load_tex("amazon_sky_clouds.png")

static func get_bark_material() -> StandardMaterial3D:
	if _cache.has("bark"):
		return _cache["bark"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var alb: Texture2D = _load_preferred("tree_bark_albedo_cc0.jpg", "tree_bark_albedo.png")
	var nrm: Texture2D = _load_preferred("tree_bark_normal_cc0.jpg", "tree_bark_normal.png")
	if alb != null:
		mat.albedo_texture = alb
		mat.uv1_scale = Vector3(1.5, 3.0, 1.0)
	else:
		mat.albedo_color = Color(0.24, 0.18, 0.12)
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
	mat.roughness = 0.88
	_cache["bark"] = mat
	return mat

static func get_temple_stone_material() -> StandardMaterial3D:
	if _cache.has("temple"):
		return _cache["temple"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var rock_t: Texture2D = _load_preferred("terrain_wet_rock_cc0.jpg", "terrain_wet_rock.png")
	if rock_t != null:
		mat.albedo_texture = rock_t
		mat.albedo_color = Color(0.86, 0.88, 0.78)
	else:
		mat.albedo_color = Color(0.36, 0.38, 0.34)
	mat.roughness = 0.82
	_cache["temple"] = mat
	return mat

static func get_wood_material() -> StandardMaterial3D:
	if _cache.has("wood"):
		return _cache["wood"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var plank: Texture2D = _load_preferred("wood_plank_tex_cc0.jpg", "wood_plank_tex.png")
	if plank != null:
		mat.albedo_texture = plank
		mat.albedo_color = Color(0.88, 0.78, 0.64)
	else:
		mat.albedo_color = Color(0.42, 0.28, 0.16)
	mat.roughness = 0.80
	_cache["wood"] = mat
	return mat

static func get_rock_material() -> StandardMaterial3D:
	if _cache.has("rock"):
		return _cache["rock"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var rt: Texture2D = _load_preferred("terrain_wet_rock_cc0.jpg", "terrain_wet_rock.png")
	if rt != null:
		mat.albedo_texture = rt
		mat.uv1_scale = Vector3(1.8, 1.8, 1.8)
	else:
		mat.albedo_color = Color(0.24, 0.28, 0.24)
	mat.roughness = 0.56
	_cache["rock"] = mat
	return mat

static func get_boat_hull_texture() -> Texture2D:
	return _load_tex("boat_hull_tex.png")

static func get_water_spray_texture() -> Texture2D:
	return _load_tex("water_spray.png")

static func get_foliage_material() -> ShaderMaterial:
	if _cache.has("foliage_mat"):
		return _cache["foliage_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/jungle_foliage.gdshader") as Shader
	var leaf_t: Texture2D = _load_tex("jungle_leaf_card.png")
	if leaf_t != null:
		sm.set_shader_parameter("leaf_texture", leaf_t)
	sm.set_shader_parameter("leaf_tint", Color(0.92, 0.96, 0.86))
	_cache["foliage_mat"] = sm
	return sm

static func get_bg_foliage_material() -> ShaderMaterial:
	if _cache.has("bg_foliage_mat"):
		return _cache["bg_foliage_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/jungle_foliage.gdshader") as Shader
	var leaf_t: Texture2D = _load_tex("jungle_leaf_card.png")
	if leaf_t != null:
		sm.set_shader_parameter("leaf_texture", leaf_t)
	sm.set_shader_parameter("leaf_tint", Color(0.56, 0.66, 0.52))
	sm.set_shader_parameter("wind_strength", 0.14)
	_cache["bg_foliage_mat"] = sm
	return sm

static func get_terrain_material() -> ShaderMaterial:
	if _cache.has("terrain_mat"):
		return _cache["terrain_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/pbr_terrain.gdshader") as Shader
	var gt: Texture2D = _load_preferred("terrain_grass_moss_cc0.jpg", "terrain_grass_moss.png")
	var rt: Texture2D = _load_preferred("terrain_wet_rock_cc0.jpg", "terrain_wet_rock.png")
	var mt: Texture2D = _load_preferred("terrain_river_mud_cc0.jpg", "terrain_river_mud.png")
	if gt != null:
		sm.set_shader_parameter("grass_tex", gt)
	if rt != null:
		sm.set_shader_parameter("rock_tex", rt)
	if mt != null:
		sm.set_shader_parameter("mud_sand_tex", mt)
	_cache["terrain_mat"] = sm
	return sm

static func get_waterfall_material() -> ShaderMaterial:
	if _cache.has("waterfall_mat"):
		return _cache["waterfall_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/waterfall.gdshader") as Shader
	var pt: Texture2D = _load_preferred("wood_plank_tex.png", "wood_plank_tex_cc0.jpg")
	if pt != null:
		sm.set_shader_parameter("plank_tex", pt)
	_cache["waterfall_mat"] = sm
	return sm

static func get_water_material(low_tier: bool) -> ShaderMaterial:
	var key: String = "water_low" if low_tier else "water_high"
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	var path: String = "res://Shaders/amazon_water_low.gdshader" if low_tier else "res://Shaders/amazon_water.gdshader"
	sm.shader = load(path) as Shader
	var na: Texture2D = _load_tex("water_normal_a.png")
	var nb: Texture2D = _load_tex("water_normal_b.png")
	var ft: Texture2D = _load_tex("water_foam.png")
	var sky_t: Texture2D = _load_tex("amazon_sky_clouds.png")
	if na != null:
		sm.set_shader_parameter("normal_map_a", na)
	if nb != null and not low_tier:
		sm.set_shader_parameter("normal_map_b", nb)
	if ft != null:
		sm.set_shader_parameter("foam_tex", ft)
	if sky_t != null and not low_tier:
		sm.set_shader_parameter("sky_pano_tex", sky_t)
	_cache[key] = sm
	return sm

static func get_god_ray_material() -> ShaderMaterial:
	if _cache.has("god_ray_mat"):
		return _cache["god_ray_mat"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load("res://Shaders/god_rays.gdshader") as Shader
	_cache["god_ray_mat"] = sm
	return sm

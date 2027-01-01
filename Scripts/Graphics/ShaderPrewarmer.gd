class_name ShaderPrewarmer
extends Node3D
## Renders tiny offscreen quads with every custom shader during the loading screen
## so first splash, waterfall, god ray, or storm never causes a shader-compile stutter.

var _mats: Array[Material] = []
var _warmed: bool = false

func prewarm_all(parent: Node) -> int:
	if _warmed:
		return _mats.size()
	_mats.clear()
	_mats.append(TextureFactory.get_water_material(false))
	_mats.append(TextureFactory.get_water_material(true))
	_mats.append(TextureFactory.get_foliage_material())
	_mats.append(TextureFactory.get_terrain_material())
	_mats.append(TextureFactory.get_god_ray_material())
	_mats.append(TextureFactory.get_waterfall_material())
	_mats.append(TextureFactory.get_bark_material())
	_mats.append(TextureFactory.get_rock_material())
	_mats.append(TextureFactory.get_temple_stone_material())

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.1, 0.1)
	var holder: Node3D = Node3D.new()
	holder.name = "ShaderWarmupRig"
	holder.position = Vector3(0.0, -90.0, -2.0)
	parent.add_child(holder)

	for i: int in range(_mats.size()):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = _mats[i]
		mi.position = Vector3(float(i) * 0.12, 0.0, 0.0)
		holder.add_child(mi)

	_warmed = true
	return _mats.size()

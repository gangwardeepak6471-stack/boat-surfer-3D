class_name ProceduralMeshFactory
extends RefCounted
## Generates clean procedural 3D PBR assets (5 distinct boats, foliage, cliffs, rocks,
## logs, bridges, whirlpools, waterfall ramps, barges, caimans, jumping fish, temple ruins, pickups).
## Checks res://assets/models/<name>.glb first so artists can swap in custom meshes instantly.

static func _try_load_glb(model_name: String) -> Node3D:
	var path: String = "res://assets/models/%s.glb" % model_name
	if ResourceLoader.exists(path):
		var scene: PackedScene = ResourceLoader.load(path) as PackedScene
		if scene != null:
			return scene.instantiate() as Node3D
	return null

static func build_boat_model(stats: Dictionary) -> Node3D:
	var boat_id: String = str(stats.get("id", "wooden_skiff"))
	var override_node: Node3D = _try_load_glb("boat_" + boat_id)
	if override_node != null:
		return override_node

	var root: Node3D = Node3D.new()
	root.name = "BoatMesh_" + boat_id
	var style: int = int(stats.get("hull_style", 0))
	var length: float = float(stats.get("length", 4.4))
	var beam: float = float(stats.get("beam", 1.85))
	var col_main: Color = stats.get("primary_color", Color(0.56, 0.31, 0.16))
	var col_acc: Color = stats.get("accent_color", Color(0.95, 0.72, 0.22))

	var mat_hull: StandardMaterial3D = StandardMaterial3D.new()
	mat_hull.albedo_color = col_main
	mat_hull.roughness = 0.28 if style > 0 else 0.62
	mat_hull.metallic = 0.35 if style >= 2 else 0.08
	mat_hull.clearcoat_enabled = style >= 1
	mat_hull.clearcoat = 0.85

	var mat_accent: StandardMaterial3D = StandardMaterial3D.new()
	mat_accent.albedo_color = col_acc
	mat_accent.roughness = 0.24
	mat_accent.metallic = 0.42

	var mat_glass: StandardMaterial3D = StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.08, 0.16, 0.24, 0.88)
	mat_glass.roughness = 0.06
	mat_glass.metallic = 0.82

	var mat_dark: StandardMaterial3D = StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.11, 0.12, 0.14)
	mat_dark.roughness = 0.55
	mat_dark.metallic = 0.45

	if style == 4:
		# Hyper-Catamaran twin sponsons
		for side: float in [-1.0, 1.0]:
			var sponson: MeshInstance3D = _box_part(Vector3(beam * 0.28, 0.52, length), Vector3(side * beam * 0.36, 0.18, 0.0), mat_hull)
			root.add_child(sponson)
			var nose: MeshInstance3D = _prism_nose(beam * 0.28, 0.48, length * 0.32, mat_accent)
			nose.position = Vector3(side * beam * 0.36, 0.2, -length * 0.66)
			root.add_child(nose)
		root.add_child(_box_part(Vector3(beam * 0.86, 0.32, length * 0.72), Vector3(0.0, 0.48, 0.22), mat_hull))
	else:
		# Sleek monohull deck + tapered bow
		var main_hull: MeshInstance3D = _box_part(Vector3(beam, 0.58, length * 0.72), Vector3(0.0, 0.22, length * 0.12), mat_hull)
		root.add_child(main_hull)
		var bow: MeshInstance3D = _prism_nose(beam * 0.98, 0.56, length * 0.42, mat_hull)
		bow.position = Vector3(0.0, 0.24, -length * 0.44)
		root.add_child(bow)
		var stripe: MeshInstance3D = _box_part(Vector3(beam * 1.03, 0.12, length * 0.68), Vector3(0.0, 0.38, length * 0.12), mat_accent)
		root.add_child(stripe)

	# Cockpit / canopy / armored cabin / spoiler by style
	if style == 0:
		# Wooden Skiff: plank seats + outboard motor
		root.add_child(_box_part(Vector3(beam * 0.82, 0.12, 0.42), Vector3(0.0, 0.58, -0.35), mat_accent))
		root.add_child(_box_part(Vector3(beam * 0.82, 0.12, 0.42), Vector3(0.0, 0.58, 0.65), mat_accent))
		root.add_child(_box_part(Vector3(0.36, 0.66, 0.46), Vector3(0.0, 0.56, length * 0.52), mat_dark))
	elif style == 3:
		# Armored Explorer: tall wheelhouse + roof lightbar + twin hull fenders
		root.add_child(_box_part(Vector3(beam * 0.72, 0.92, length * 0.42), Vector3(0.0, 0.94, 0.15), mat_hull))
		root.add_child(_box_part(Vector3(beam * 0.74, 0.36, 0.12), Vector3(0.0, 1.08, -length * 0.06), mat_glass))
		root.add_child(_box_part(Vector3(beam * 0.68, 0.12, 0.18), Vector3(0.0, 1.46, -0.25), mat_accent))
	else:
		# Sleek windshield + engine cowl + rear aero wing for Jet/Hydroplane/Catamaran
		var windshield: MeshInstance3D = _box_part(Vector3(beam * 0.68, 0.38, length * 0.24), Vector3(0.0, 0.72, -0.35), mat_glass)
		windshield.rotation_degrees.x = -26.0
		root.add_child(windshield)
		var engine_cowl: MeshInstance3D = _box_part(Vector3(beam * 0.56, 0.38, length * 0.34), Vector3(0.0, 0.68, length * 0.24), mat_accent)
		root.add_child(engine_cowl)
		if style >= 2:
			var wing: MeshInstance3D = _box_part(Vector3(beam * 1.08, 0.08, 0.38), Vector3(0.0, 1.04, length * 0.42), mat_dark)
			root.add_child(wing)
			for side: float in [-1.0, 1.0]:
				root.add_child(_box_part(Vector3(0.09, 0.42, 0.22), Vector3(side * beam * 0.38, 0.82, length * 0.42), mat_accent))

	# Twin glowing exhaust/nitro nozzles on stern
	var mat_nozzle: StandardMaterial3D = StandardMaterial3D.new()
	mat_nozzle.albedo_color = Color(0.2, 0.85, 1.0)
	mat_nozzle.emission_enabled = true
	mat_nozzle.emission = Color(0.15, 0.78, 1.0)
	mat_nozzle.emission_energy_multiplier = 1.4
	for side: float in [-1.0, 1.0]:
		var noz: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.18
		cyl.height = 0.32
		noz.mesh = cyl
		noz.rotation_degrees.x = 90.0
		noz.position = Vector3(side * beam * 0.22, 0.34, length * 0.51)
		noz.material_override = mat_nozzle
		root.add_child(noz)

	return root

static func _box_part(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi

static func _prism_nose(width: float, height: float, length: float, mat: Material) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	var hl: float = length * 0.5
	var tip: Vector3 = Vector3(0.0, hh * 0.2, -hl)
	var bl: Vector3 = Vector3(-hw, -hh, hl)
	var br: Vector3 = Vector3(hw, -hh, hl)
	var tl: Vector3 = Vector3(-hw, hh, hl)
	var tr: Vector3 = Vector3(hw, hh, hl)
	# Top slope
	_tri(st, tl, tr, tip)
	# Left slope
	_tri(st, bl, tl, tip)
	# Right slope
	_tri(st, tr, br, tip)
	# Bottom
	_tri(st, br, bl, tip)
	# Back cap
	_tri(st, tl, bl, br)
	_tri(st, tl, br, tr)
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func build_water_plane_mesh(width: float, length: float, seg_x: int, seg_z: int) -> ArrayMesh:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(width, length)
	pm.subdivide_width = seg_x
	pm.subdivide_depth = seg_z
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
	return am

static func build_riverbank_mesh(length: float, side: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps_z: int = 8
	var profile: Array[Vector2] = [
		Vector2(0.0, -1.6),
		Vector2(2.6, 0.35),
		Vector2(6.5, 2.8),
		Vector2(13.0, 7.6),
		Vector2(28.0, 12.2),
	]
	for iz: int in range(steps_z):
		var z0: float = -length * 0.5 + (float(iz) / float(steps_z)) * length
		var z1: float = -length * 0.5 + (float(iz + 1) / float(steps_z)) * length
		var w0: float = sin(z0 * 0.08 + side) * 1.4
		var w1: float = sin(z1 * 0.08 + side) * 1.4
		for ip: int in range(profile.size() - 1):
			var p0: Vector2 = profile[ip]
			var p1: Vector2 = profile[ip + 1]
			var a: Vector3 = Vector3((p0.x + w0) * side, p0.y, z0)
			var b: Vector3 = Vector3((p1.x + w0) * side, p1.y, z0)
			var c: Vector3 = Vector3((p1.x + w1) * side, p1.y, z1)
			var d: Vector3 = Vector3((p0.x + w1) * side, p0.y, z1)
			if side > 0.0:
				_tri(st, a, b, c)
				_tri(st, a, c, d)
			else:
				_tri(st, a, c, b)
				_tri(st, a, d, c)
	st.generate_normals()
	return st.commit()

static func build_palm_tree() -> Node3D:
	var root: Node3D = Node3D.new()
	var trunk: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.42
	cyl.height = 8.5
	cyl.radial_segments = 6
	trunk.mesh = cyl
	trunk.position = Vector3(0.0, 4.25, 0.0)
	trunk.material_override = TextureFactory.get_bark_material()
	root.add_child(trunk)

	var frond_mat: ShaderMaterial = TextureFactory.get_foliage_material()
	var frond_mesh: QuadMesh = QuadMesh.new()
	frond_mesh.size = Vector2(2.4, 5.4)
	for i: int in range(5):
		var f: MeshInstance3D = MeshInstance3D.new()
		f.mesh = frond_mesh
		f.material_override = frond_mat
		var ang: float = float(i) * (TAU / 5.0)
		f.position = Vector3(cos(ang) * 1.4, 8.2, sin(ang) * 1.4)
		f.rotation = Vector3(-0.98, -ang + PI * 0.5, 0.0)
		root.add_child(f)
	return root

static func build_rock_obstacle() -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 2.0
	sph.height = 2.8
	sph.radial_segments = 8
	sph.rings = 5
	mi.mesh = sph
	mi.scale = Vector3(1.15, 0.95, 0.9)
	mi.position = Vector3(0.0, 0.55, 0.0)
	mi.material_override = TextureFactory.get_rock_material()
	root.add_child(mi)
	return root

static func build_log_obstacle() -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.58
	cyl.bottom_radius = 0.68
	cyl.height = 6.2
	cyl.radial_segments = 8
	mi.mesh = cyl
	mi.rotation_degrees.z = 90.0
	mi.position = Vector3(0.0, 0.2, 0.0)
	mi.material_override = TextureFactory.get_bark_material()
	root.add_child(mi)
	return root

static func build_bridge_obstacle() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = TextureFactory.get_wood_material()
	# Deck spanning above water with two flanking support pillars (safe center channel!)
	root.add_child(_box_part(Vector3(18.0, 0.85, 3.6), Vector3(0.0, 4.6, 0.0), mat))
	root.add_child(_box_part(Vector3(2.1, 6.2, 2.4), Vector3(-5.8, 2.0, 0.0), mat))
	root.add_child(_box_part(Vector3(2.1, 6.2, 2.4), Vector3(5.8, 2.0, 0.0), mat))
	return root

static func build_whirlpool_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.88, 0.84, 0.58)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i: int in range(3):
		var ring: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = 1.4 + float(i) * 1.15
		tm.outer_radius = 1.75 + float(i) * 1.15
		ring.mesh = tm
		ring.position.y = 0.08 + float(i) * 0.04
		ring.material_override = mat
		root.add_child(ring)
	return root

static func build_ramp_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = _box_part(Vector3(5.8, 0.45, 9.0), Vector3(0.0, 0.9, 0.0), TextureFactory.get_waterfall_material())
	mi.rotation_degrees.x = 18.0
	root.add_child(mi)
	var rail_mat: StandardMaterial3D = TextureFactory.get_wood_material()
	root.add_child(_box_part(Vector3(0.45, 0.9, 9.0), Vector3(-2.95, 1.0, 0.0), rail_mat))
	root.add_child(_box_part(Vector3(0.45, 0.9, 9.0), Vector3(2.95, 1.0, 0.0), rail_mat))
	return root

static func build_barge_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat_b: StandardMaterial3D = StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.55, 0.22, 0.16)
	mat_b.roughness = 0.72
	root.add_child(_box_part(Vector3(5.6, 1.35, 9.2), Vector3(0.0, 0.55, 0.0), mat_b))
	var mat_cargo: StandardMaterial3D = TextureFactory.get_wood_material()
	root.add_child(_box_part(Vector3(4.0, 1.6, 5.2), Vector3(0.0, 1.9, 0.6), mat_cargo))
	var mat_roof: StandardMaterial3D = StandardMaterial3D.new()
	mat_roof.albedo_color = Color(0.86, 0.80, 0.66)
	root.add_child(_box_part(Vector3(3.2, 1.2, 2.2), Vector3(0.0, 1.8, -2.8), mat_roof))
	return root

static func build_caiman_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.30, 0.14)
	mat.roughness = 0.78
	root.add_child(_box_part(Vector3(1.15, 0.55, 3.8), Vector3(0.0, 0.18, 0.0), mat))
	root.add_child(_box_part(Vector3(0.82, 0.42, 1.9), Vector3(0.0, 0.22, -2.6), mat))
	root.add_child(_box_part(Vector3(0.45, 0.32, 2.5), Vector3(0.0, 0.16, 2.8), mat))
	var eye_mat: StandardMaterial3D = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.75, 0.12)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.68, 0.08)
	root.add_child(_box_part(Vector3(0.18, 0.18, 0.18), Vector3(-0.32, 0.50, -2.1), eye_mat))
	root.add_child(_box_part(Vector3(0.18, 0.18, 0.18), Vector3(0.32, 0.50, -2.1), eye_mat))
	return root

static func build_fish_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.56, 0.16)
	mat.metallic = 0.55
	mat.roughness = 0.22
	var body: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.9
	body.mesh = sph
	body.rotation_degrees.x = 90.0
	body.scale = Vector3(0.6, 1.0, 0.9)
	body.material_override = mat
	root.add_child(body)
	return root

static func build_temple_ruin() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = TextureFactory.get_temple_stone_material()
	root.add_child(_box_part(Vector3(9.5, 2.0, 9.5), Vector3(0.0, 1.0, 0.0), mat))
	root.add_child(_box_part(Vector3(6.8, 2.0, 6.8), Vector3(0.0, 3.0, 0.0), mat))
	root.add_child(_box_part(Vector3(4.2, 2.2, 4.2), Vector3(0.0, 5.1, 0.0), mat))
	for sx: float in [-3.4, 3.4]:
		root.add_child(_box_part(Vector3(0.9, 4.2, 0.9), Vector3(sx, 2.8, 3.4), mat))
	return root

static func build_lily_pad() -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.45
	cyl.bottom_radius = 1.45
	cyl.height = 0.08
	cyl.radial_segments = 10
	mi.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.48, 0.16)
	mat.roughness = 0.62
	mi.material_override = mat
	return mi

static func build_pickup_visual(pickup_type: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.metallic = 0.72
	mat.roughness = 0.18
	mat.emission_enabled = true

	match pickup_type:
		GameConstants.PickupType.COIN:
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.68
			cyl.bottom_radius = 0.68
			cyl.height = 0.18
			mi.mesh = cyl
			mi.rotation_degrees.z = 90.0
			mat.albedo_color = Color(1.0, 0.84, 0.18)
			mat.emission = Color(0.95, 0.68, 0.08)
			mat.emission_energy_multiplier = 0.9
		GameConstants.PickupType.NITRO:
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.45
			cyl.bottom_radius = 0.45
			cyl.height = 1.45
			mi.mesh = cyl
			mat.albedo_color = Color(0.15, 0.85, 1.0)
			mat.emission = Color(0.12, 0.75, 1.0)
			mat.emission_energy_multiplier = 1.35
		GameConstants.PickupType.SHIELD:
			var sph: SphereMesh = SphereMesh.new()
			sph.radius = 0.78
			sph.height = 1.56
			mi.mesh = sph
			mat.albedo_color = Color(0.28, 1.0, 0.85)
			mat.emission = Color(0.2, 0.95, 0.82)
			mat.emission_energy_multiplier = 1.25
		GameConstants.PickupType.MAGNET:
			var tm: TorusMesh = TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.72
			mi.mesh = tm
			mat.albedo_color = Color(0.96, 0.25, 0.36)
			mat.emission = Color(0.95, 0.18, 0.32)
			mat.emission_energy_multiplier = 1.2
		GameConstants.PickupType.SCORE_MULTIPLIER:
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(1.1, 1.1, 1.1)
			mi.mesh = bm
			mi.rotation_degrees = Vector3(35.0, 45.0, 0.0)
			mat.albedo_color = Color(0.75, 0.35, 1.0)
			mat.emission = Color(0.72, 0.28, 1.0)
			mat.emission_energy_multiplier = 1.35
		GameConstants.PickupType.RELIC:
			var pm: PrismMesh = PrismMesh.new()
			pm.size = Vector3(1.4, 1.85, 1.4)
			mi.mesh = pm
			mat.albedo_color = Color(1.0, 0.72, 0.16)
			mat.emission = Color(1.0, 0.62, 0.08)
			mat.emission_energy_multiplier = 1.8

	mi.material_override = mat
	mi.position.y = 1.2
	root.add_child(mi)
	return root

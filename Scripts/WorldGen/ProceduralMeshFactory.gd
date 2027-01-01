class_name ProceduralMeshFactory
extends RefCounted
## Builds sleek contoured V-hull speedboats (with boat_hull_tex.png), curved seamless river
## water ribbons & sculpted mossy riverbanks following RiverPath, lush leafy rainforest tree
## crowns/ferns/reeds for GPU MultiMeshInstance3D instancing, textured boost ramps, and beveled coins.
## Automatically loads and normalizes artist/CC0 .glb models from res://assets/models/ if present:
## boat_player.glb, tree_canopy.glb, palm_tree.glb, jungle_fern.glb, river_rock.glb, wooden_ramp.glb

static var _glb_mesh_cache: Dictionary = {}

static func clear_glb_cache() -> void:
	_glb_mesh_cache.clear()

static func _normalize_glb_filename(filename: String) -> String:
	return filename if filename.ends_with(".glb") else (filename + ".glb")

static func has_glb_model(filename: String) -> bool:
	var path: String = "res://assets/models/%s" % _normalize_glb_filename(filename)
	return ResourceLoader.exists(path)

static func _collect_mesh_instances(node: Node, parent_xf: Transform3D, out_list: Array[Dictionary]) -> void:
	var xf: Transform3D = parent_xf * (node as Node3D).transform if node is Node3D else parent_xf
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			out_list.append({"mesh": mi.mesh, "xf": xf, "override": mi.material_override})
	for child: Node in node.get_children():
		_collect_mesh_instances(child, xf, out_list)

static func _compute_combined_aabb(items: Array[Dictionary]) -> AABB:
	var has_any: bool = false
	var combined: AABB = AABB()
	for item: Dictionary in items:
		var m: Mesh = item["mesh"] as Mesh
		var xf: Transform3D = item["xf"] as Transform3D
		var local_box: AABB = m.get_aabb()
		for cx: int in range(2):
			for cy: int in range(2):
				for cz: int in range(2):
					var corner: Vector3 = local_box.position + Vector3(
						local_box.size.x * float(cx),
						local_box.size.y * float(cy),
						local_box.size.z * float(cz)
					)
					var wp: Vector3 = xf * corner
					if not has_any:
						combined = AABB(wp, Vector3.ZERO)
						has_any = true
					else:
						combined = combined.expand(wp)
	return combined

static func _compute_norm_scale(aabb: AABB, target_size: float, fit_mode: String) -> float:
	var ref_dim: float = aabb.size.y
	if fit_mode == "length":
		ref_dim = maxf(aabb.size.z, aabb.size.x)
	elif fit_mode == "max":
		ref_dim = maxf(maxf(aabb.size.x, aabb.size.y), aabb.size.z)
	return target_size / maxf(ref_dim, 0.001)

static func load_glb_scene_normalized(
	filename: String,
	target_size: float,
	fit_mode: String = "height",
	ground_base_y: bool = true
) -> Node3D:
	var fname: String = _normalize_glb_filename(filename)
	var path: String = "res://assets/models/%s" % fname
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = ResourceLoader.load(path) as PackedScene
	if scene == null:
		return null
	var inner: Node3D = scene.instantiate() as Node3D
	if inner == null:
		return null
	var items: Array[Dictionary] = []
	_collect_mesh_instances(inner, Transform3D.IDENTITY, items)
	if items.is_empty():
		inner.free()
		return null
	var aabb: AABB = _compute_combined_aabb(items)
	var s: float = _compute_norm_scale(aabb, target_size, fit_mode)
	var center: Vector3 = aabb.get_center()
	var holder: Node3D = Node3D.new()
	holder.name = fname.get_basename()
	var anchor_y: float = aabb.position.y if ground_base_y else center.y
	var pivot: Node3D = Node3D.new()
	pivot.name = "NormPivot"
	# Auto-align boats/ramps whose longest axis is X so nose/ramp faces along -Z forward
	if fit_mode == "length" and aabb.size.x > aabb.size.z * 1.15:
		pivot.rotation.y = PI * 0.5
	inner.scale = Vector3.ONE * s
	inner.position = Vector3(-center.x * s, -anchor_y * s, -center.z * s)
	pivot.add_child(inner)
	holder.add_child(pivot)
	return holder

static func extract_normalized_mesh_from_glb(
	filename: String,
	target_size: float,
	fit_mode: String = "max",
	ground_base_y: bool = true
) -> ArrayMesh:
	var fname: String = _normalize_glb_filename(filename)
	var cache_key: String = "%s|%.2f|%s|%s" % [fname, target_size, fit_mode, str(ground_base_y)]
	if _glb_mesh_cache.has(cache_key):
		return _glb_mesh_cache[cache_key] as ArrayMesh
	var path: String = "res://assets/models/%s" % fname
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = ResourceLoader.load(path) as PackedScene
	if scene == null:
		return null
	var inner: Node3D = scene.instantiate() as Node3D
	if inner == null:
		return null
	var items: Array[Dictionary] = []
	_collect_mesh_instances(inner, Transform3D.IDENTITY, items)
	if items.is_empty():
		inner.free()
		return null
	var aabb: AABB = _compute_combined_aabb(items)
	var s: float = _compute_norm_scale(aabb, target_size, fit_mode)
	var center: Vector3 = aabb.get_center()
	var anchor_y: float = aabb.position.y if ground_base_y else center.y
	var norm_xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), Vector3(-center.x * s, -anchor_y * s, -center.z * s))

	var out_mesh: ArrayMesh = ArrayMesh.new()
	var surf_out: int = 0
	for item: Dictionary in items:
		var src_mesh: Mesh = item["mesh"] as Mesh
		var item_xf: Transform3D = norm_xf * (item["xf"] as Transform3D)
		var norm_basis: Basis = item_xf.basis.orthonormalized()
		var ov_mat: Material = item["override"] as Material
		for si: int in range(src_mesh.get_surface_count()):
			var arr: Array = src_mesh.surface_get_arrays(si)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if verts.is_empty():
				continue
			for vi: int in range(verts.size()):
				verts[vi] = item_xf * verts[vi]
			arr[Mesh.ARRAY_VERTEX] = verts
			if arr.size() > Mesh.ARRAY_NORMAL and arr[Mesh.ARRAY_NORMAL] != null:
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
				for ni: int in range(norms.size()):
					norms[ni] = (norm_basis * norms[ni]).normalized()
				arr[Mesh.ARRAY_NORMAL] = norms
			if arr.size() > Mesh.ARRAY_TANGENT and arr[Mesh.ARRAY_TANGENT] != null:
				var tans: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array
				var ti: int = 0
				while ti + 3 < tans.size():
					var tv: Vector3 = (norm_basis * Vector3(tans[ti], tans[ti + 1], tans[ti + 2])).normalized()
					tans[ti] = tv.x
					tans[ti + 1] = tv.y
					tans[ti + 2] = tv.z
					ti += 4
				arr[Mesh.ARRAY_TANGENT] = tans
			out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mat: Material = ov_mat if ov_mat != null else src_mesh.surface_get_material(si)
			if mat != null:
				out_mesh.surface_set_material(surf_out, mat)
			surf_out += 1
	inner.free()
	if surf_out == 0:
		return null
	_glb_mesh_cache[cache_key] = out_mesh
	return out_mesh

static func build_boat_model(stats: Dictionary) -> Node3D:
	var boat_id: String = str(stats.get("id", "wooden_skiff"))
	var length: float = float(stats.get("length", 4.6))
	var override_hero: Node3D = load_glb_scene_normalized("boat_player.glb", length, "length", false)
	if override_hero != null:
		override_hero.position.y = 0.28
		return override_hero
	var override_node: Node3D = load_glb_scene_normalized("boat_" + boat_id + ".glb", length, "length", false)
	if override_node != null:
		override_node.position.y = 0.28
		return override_node

	var root: Node3D = Node3D.new()
	root.name = "BoatMesh_" + boat_id
	var style: int = int(stats.get("hull_style", 0))
	var beam: float = float(stats.get("beam", 1.95))
	var col_main: Color = stats.get("primary_color", Color(0.92, 0.34, 0.14))
	var col_acc: Color = stats.get("accent_color", Color(0.98, 0.80, 0.22))

	var mat_hull: StandardMaterial3D = StandardMaterial3D.new()
	mat_hull.albedo_color = col_main
	var hull_tex: Texture2D = TextureFactory.get_boat_hull_texture()
	if hull_tex != null:
		mat_hull.albedo_texture = hull_tex
	mat_hull.roughness = 0.20 if style > 0 else 0.44
	mat_hull.metallic = 0.38 if style >= 2 else 0.12
	mat_hull.clearcoat_enabled = true
	mat_hull.clearcoat = 0.92
	mat_hull.clearcoat_roughness = 0.12

	var mat_deck: StandardMaterial3D = StandardMaterial3D.new()
	mat_deck.albedo_color = Color(0.94, 0.96, 0.98)
	mat_deck.roughness = 0.28
	mat_deck.metallic = 0.12

	var mat_accent: StandardMaterial3D = StandardMaterial3D.new()
	mat_accent.albedo_color = col_acc
	mat_accent.roughness = 0.22
	mat_accent.metallic = 0.52

	var mat_glass: StandardMaterial3D = StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.05, 0.14, 0.24, 0.92)
	mat_glass.roughness = 0.04
	mat_glass.metallic = 0.88

	var mat_seat: StandardMaterial3D = StandardMaterial3D.new()
	mat_seat.albedo_color = Color(0.14, 0.16, 0.19)
	mat_seat.roughness = 0.72

	var mat_trim: StandardMaterial3D = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.09, 0.11, 0.13)
	mat_trim.roughness = 0.42
	mat_trim.metallic = 0.65

	if style == 4:
		# Sleek Hyper-Catamaran twin contoured sponsons
		for side: float in [-1.0, 1.0]:
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.mesh = _build_v_hull_mesh(length, beam * 0.34, 0.68)
			sp_mi.position = Vector3(side * beam * 0.36, 0.28, 0.0)
			sp_mi.material_override = mat_hull
			root.add_child(sp_mi)
		root.add_child(_box_part(Vector3(beam * 0.76, 0.28, length * 0.66), Vector3(0.0, 0.52, 0.22), mat_hull))
	else:
		# Contoured sleek V-hull speedboat with sharp prow & flared gunwales!
		var hull_mi: MeshInstance3D = MeshInstance3D.new()
		hull_mi.mesh = _build_v_hull_mesh(length, beam, 0.76)
		hull_mi.position = Vector3(0.0, 0.28, 0.0)
		hull_mi.material_override = mat_hull
		root.add_child(hull_mi)
		# Inner recessed cockpit deck liner
		root.add_child(_box_part(Vector3(beam * 0.66, 0.14, length * 0.42), Vector3(0.0, 0.58, length * 0.08), mat_deck))
		# Sporty twin bucket seats
		for sx: float in [-beam * 0.18, beam * 0.18]:
			root.add_child(_box_part(Vector3(0.38, 0.38, 0.38), Vector3(sx, 0.74, length * 0.08), mat_seat))

	# Sleek wrap-around tinted windshield
	if style == 3:
		# Armored Explorer tall cabin
		root.add_child(_box_part(Vector3(beam * 0.70, 0.86, length * 0.38), Vector3(0.0, 0.96, 0.12), mat_hull))
		root.add_child(_box_part(Vector3(beam * 0.72, 0.34, 0.16), Vector3(0.0, 1.08, -length * 0.08), mat_glass))
		root.add_child(_box_part(Vector3(beam * 0.64, 0.10, 0.22), Vector3(0.0, 1.44, -0.22), mat_accent))
	else:
		var ws_front: MeshInstance3D = _box_part(Vector3(beam * 0.68, 0.38, 0.10), Vector3(0.0, 0.80, -length * 0.14), mat_glass)
		ws_front.rotation_degrees.x = -52.0
		root.add_child(ws_front)
		for side: float in [-1.0, 1.0]:
			var ws_side: MeshInstance3D = _box_part(Vector3(0.08, 0.28, length * 0.22), Vector3(side * beam * 0.34, 0.76, -length * 0.03), mat_glass)
			ws_side.rotation_degrees.y = side * -12.0
			root.add_child(ws_side)
		# Aerodynamic rear engine cowling & racing fin
		root.add_child(_box_part(Vector3(beam * 0.56, 0.28, length * 0.26), Vector3(0.0, 0.72, length * 0.30), mat_accent))
		if style >= 1:
			var wing: MeshInstance3D = _box_part(Vector3(beam * 1.04, 0.07, 0.34), Vector3(0.0, 1.06, length * 0.42), mat_trim)
			root.add_child(wing)
			for side: float in [-1.0, 1.0]:
				root.add_child(_box_part(Vector3(0.08, 0.36, 0.18), Vector3(side * beam * 0.36, 0.88, length * 0.42), mat_accent))

	# Twin outboard / jet-thruster housings with glowing cyan-white water jet nozzles
	var mat_nozzle: StandardMaterial3D = StandardMaterial3D.new()
	mat_nozzle.albedo_color = Color(0.28, 0.94, 1.0)
	mat_nozzle.emission_enabled = true
	mat_nozzle.emission = Color(0.20, 0.88, 1.0)
	mat_nozzle.emission_energy_multiplier = 2.0
	for side: float in [-1.0, 1.0]:
		root.add_child(_box_part(Vector3(0.30, 0.46, 0.42), Vector3(side * beam * 0.24, 0.44, length * 0.48), mat_trim))
		var noz: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.15
		cyl.height = 0.22
		noz.mesh = cyl
		noz.rotation_degrees.x = 90.0
		noz.position = Vector3(side * beam * 0.24, 0.30, length * 0.56)
		noz.material_override = mat_nozzle
		root.add_child(noz)

	return root

static func _build_v_hull_mesh(length: float, beam: float, height: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cross-sections from stern (+hl) to sharp bow (-hl): [z_norm, width_scale, keel_y, chine_y, deck_y]
	var sections: Array = [
		[0.50, 0.94, -height * 0.42, -height * 0.08, height * 0.42],
		[0.22, 1.00, -height * 0.48, -height * 0.08, height * 0.46],
		[-0.10, 0.88, -height * 0.42, -height * 0.02, height * 0.50],
		[-0.36, 0.48, -height * 0.22, height * 0.14, height * 0.52],
		[-0.54, 0.03, height * 0.16, height * 0.28, height * 0.42],
	]
	var hw_base: float = beam * 0.5
	for i: int in range(sections.size() - 1):
		var s0: Array = sections[i]
		var s1: Array = sections[i + 1]
		var z0: float = float(s0[0]) * length
		var z1: float = float(s1[0]) * length
		var w0: float = float(s0[1]) * hw_base
		var w1: float = float(s1[1]) * hw_base
		var v0: float = float(i) / float(sections.size() - 1)
		var v1: float = float(i + 1) / float(sections.size() - 1)

		var k0: Vector3 = Vector3(0.0, float(s0[2]), z0)
		var k1: Vector3 = Vector3(0.0, float(s1[2]), z1)
		var cl0: Vector3 = Vector3(-w0, float(s0[3]), z0)
		var cl1: Vector3 = Vector3(-w1, float(s1[3]), z1)
		var cr0: Vector3 = Vector3(w0, float(s0[3]), z0)
		var cr1: Vector3 = Vector3(w1, float(s1[3]), z1)
		var dl0: Vector3 = Vector3(-w0 * 1.06, float(s0[4]), z0)
		var dl1: Vector3 = Vector3(-w1 * 1.06, float(s1[4]), z1)
		var dr0: Vector3 = Vector3(w0 * 1.06, float(s0[4]), z0)
		var dr1: Vector3 = Vector3(w1 * 1.06, float(s1[4]), z1)
		var dm0: Vector3 = Vector3(0.0, float(s0[4]) + 0.08, z0)
		var dm1: Vector3 = Vector3(0.0, float(s1[4]) + 0.08, z1)

		# Hull bottom V-keel (outward winding)
		_quad_uv(st, k0, k1, cl1, cl0, Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.0, v1), Vector2(0.0, v0))
		_quad_uv(st, cr0, cr1, k1, k0, Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.5, v1), Vector2(0.5, v0))
		# Flared sides (outward winding)
		_quad_uv(st, cl0, cl1, dl1, dl0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.18, v1), Vector2(0.18, v0))
		_quad_uv(st, dr0, dr1, cr1, cr0, Vector2(0.82, v0), Vector2(0.82, v1), Vector2(1.0, v1), Vector2(1.0, v0))
		# Contoured top deck (outward +Y normal, racing stripe UV down center!)
		_quad_uv(st, dl0, dl1, dm1, dm0, Vector2(0.15, v0), Vector2(0.15, v1), Vector2(0.5, v1), Vector2(0.5, v0))
		_quad_uv(st, dm0, dm1, dr1, dr0, Vector2(0.5, v0), Vector2(0.5, v1), Vector2(0.85, v1), Vector2(0.85, v0))

	# Stern transom cap (+Z outward normal)
	var sb: Array = sections[0]
	var zb: float = float(sb[0]) * length
	var wb: float = float(sb[1]) * hw_base
	_quad_uv(
		st,
		Vector3(-wb, float(sb[3]), zb),
		Vector3(-wb * 1.06, float(sb[4]), zb),
		Vector3(wb * 1.06, float(sb[4]), zb),
		Vector3(wb, float(sb[3]), zb),
		Vector2(0.0, 0.0), Vector2(0.0, 0.2), Vector2(1.0, 0.2), Vector2(1.0, 0.0)
	)
	st.generate_normals()
	return st.commit()

static func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ud); st.add_vertex(d)

static func _box_part(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi

static func build_water_plane_mesh(width: float, length: float, seg_x: int, seg_z: int) -> ArrayMesh:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(width, length)
	pm.subdivide_width = seg_x
	pm.subdivide_depth = seg_z
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
	return am

## Curved seamless river water ribbon following RiverPath.get_river_center_x(z) & get_river_half_width(z).
## UV.x = 0.0 (left bank) .. 0.5 (river center) .. 1.0 (right bank) for perfect bank-hugging foam!
static func build_curved_water_mesh(z_start: float, z_end: float, seg_x: int, seg_z: int, mode: int, stage_biome: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in range(seg_z):
		var tz0: float = float(iz) / float(seg_z)
		var tz1: float = float(iz + 1) / float(seg_z)
		var wz0: float = lerpf(z_start, z_end, tz0)
		var wz1: float = lerpf(z_start, z_end, tz1)
		var cx0: float = RiverPath.get_river_center_x(wz0, mode, stage_biome)
		var cx1: float = RiverPath.get_river_center_x(wz1, mode, stage_biome)
		var hw0: float = RiverPath.get_river_half_width(wz0, mode, stage_biome) + 1.8
		var hw1: float = RiverPath.get_river_half_width(wz1, mode, stage_biome) + 1.8
		for ix: int in range(seg_x):
			var tx0: float = float(ix) / float(seg_x)
			var tx1: float = float(ix + 1) / float(seg_x)
			var a: Vector3 = Vector3(cx0 + lerpf(-hw0, hw0, tx0), 0.0, wz0 - z_start)
			var b: Vector3 = Vector3(cx0 + lerpf(-hw0, hw0, tx1), 0.0, wz0 - z_start)
			var c: Vector3 = Vector3(cx1 + lerpf(-hw1, hw1, tx1), 0.0, wz1 - z_start)
			var d: Vector3 = Vector3(cx1 + lerpf(-hw1, hw1, tx0), 0.0, wz1 - z_start)
			# Clockwise from above (a -> d -> c -> b) yields +Y normal in Godot 4
			_quad_uv(st, a, d, c, b, Vector2(tx0, tz0), Vector2(tx0, tz1), Vector2(tx1, tz1), Vector2(tx1, tz0))
	st.generate_normals()
	return st.commit()

## Curved seamless mossy riverbank cliff mesh hugging RiverPath identically on left (-1) or right (+1).
static func build_curved_bank_mesh(z_start: float, z_end: float, side: float, seg_z: int, mode: int, stage_biome: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector2] = [
		Vector2(-1.2, -2.0),
		Vector2(0.8, 0.45),
		Vector2(3.8, 2.2),
		Vector2(9.2, 5.8),
		Vector2(18.0, 9.6),
		Vector2(36.0, 14.5),
	]
	for iz: int in range(seg_z):
		var tz0: float = float(iz) / float(seg_z)
		var tz1: float = float(iz + 1) / float(seg_z)
		var wz0: float = lerpf(z_start, z_end, tz0)
		var wz1: float = lerpf(z_start, z_end, tz1)
		var cx0: float = RiverPath.get_river_center_x(wz0, mode, stage_biome)
		var cx1: float = RiverPath.get_river_center_x(wz1, mode, stage_biome)
		var hw0: float = RiverPath.get_river_half_width(wz0, mode, stage_biome)
		var hw1: float = RiverPath.get_river_half_width(wz1, mode, stage_biome)
		var hill0: float = 0.85 + 0.30 * sin(wz0 * 0.05 + side * 1.4)
		var hill1: float = 0.85 + 0.30 * sin(wz1 * 0.05 + side * 1.4)
		for ip: int in range(profile.size() - 1):
			var p0: Vector2 = profile[ip]
			var p1: Vector2 = profile[ip + 1]
			var u0: float = float(ip) / float(profile.size() - 1)
			var u1: float = float(ip + 1) / float(profile.size() - 1)
			var a: Vector3 = Vector3(cx0 + (hw0 + p0.x) * side, p0.y * hill0 if p0.y > 0.5 else p0.y, wz0 - z_start)
			var b: Vector3 = Vector3(cx0 + (hw0 + p1.x) * side, p1.y * hill0 if p1.y > 0.5 else p1.y, wz0 - z_start)
			var c: Vector3 = Vector3(cx1 + (hw1 + p1.x) * side, p1.y * hill1 if p1.y > 0.5 else p1.y, wz1 - z_start)
			var d: Vector3 = Vector3(cx1 + (hw1 + p0.x) * side, p0.y * hill1 if p0.y > 0.5 else p0.y, wz1 - z_start)
			if side > 0.0:
				_quad_uv(st, a, d, c, b, Vector2(u0, tz0), Vector2(u0, tz1), Vector2(u1, tz1), Vector2(u1, tz0))
			else:
				_quad_uv(st, a, b, c, d, Vector2(u0, tz0), Vector2(u1, tz0), Vector2(u1, tz1), Vector2(u0, tz1))
	st.generate_normals()
	return st.commit()

## GPU-instancing-friendly trunk & big lush leafy canopy card meshes!
static func build_tree_trunk_mesh() -> ArrayMesh:
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.56
	cyl.height = 9.0
	cyl.radial_segments = 6
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(cyl, 0)
	var xform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 4.5, 0.0))
	return _offset_mesh_arrays(st.commit(), xform)

static func build_canopy_cluster_mesh() -> ArrayMesh:
	# Wide asymmetrical multi-tier rainforest crowns (overhanging branches framing the sky!)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers: Array = [
		[7.6, 8.2, 0.2],
		[9.2, 9.4, 0.9],
		[10.8, 7.6, 1.5],
		[12.2, 6.0, 0.4],
	]
	for t: Array in tiers:
		var y_base: float = float(t[0])
		var rad: float = float(t[1])
		var yaw_off: float = float(t[2])
		for i: int in range(5):
			var ang: float = yaw_off + float(i) * (TAU / 5.0)
			var tilt: float = -0.68 - 0.14 * float(i % 2)
			var b: Basis = Basis.from_euler(Vector3(tilt, ang, 0.0))
			var center: Vector3 = Vector3(cos(ang) * rad * 0.36, y_base, sin(ang) * rad * 0.36)
			var hw: float = rad * 0.46
			var hl: float = rad * 0.58
			var p0: Vector3 = center + b * Vector3(-hw, -hl * 0.5, 0.0)
			var p1: Vector3 = center + b * Vector3(hw, -hl * 0.5, 0.0)
			var p2: Vector3 = center + b * Vector3(hw, hl, 0.0)
			var p3: Vector3 = center + b * Vector3(-hw, hl, 0.0)
			_quad_uv(st, p0, p1, p2, p3, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0))
	st.generate_normals()
	return st.commit()

static func build_bg_forest_wall_mesh() -> ArrayMesh:
	# Massive overlapping dark-green forest silhouette clusters hiding bare hillside terrain completely!
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(6):
		var ang: float = float(i) * (TAU / 6.0)
		var b: Basis = Basis.from_euler(Vector3(-0.35, ang, 0.0))
		var hw: float = 6.8
		var hh: float = 11.5
		var p0: Vector3 = b * Vector3(-hw, 0.0, 0.0)
		var p1: Vector3 = b * Vector3(hw, 0.0, 0.0)
		var p2: Vector3 = b * Vector3(hw, hh, 0.0)
		var p3: Vector3 = b * Vector3(-hw, hh, 0.0)
		_quad_uv(st, p0, p1, p2, p3, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0))
	st.generate_normals()
	return st.commit()

static func build_fern_bush_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(5):
		var ang: float = float(i) * (TAU / 5.0) + 0.25
		var b: Basis = Basis.from_euler(Vector3(-0.38, ang, 0.0))
		var hw: float = 2.6
		var hh: float = 3.8
		var p0: Vector3 = b * Vector3(-hw, 0.0, 0.0)
		var p1: Vector3 = b * Vector3(hw, 0.0, 0.0)
		var p2: Vector3 = b * Vector3(hw, hh, 0.0)
		var p3: Vector3 = b * Vector3(-hw, hh, 0.0)
		_quad_uv(st, p0, p1, p2, p3, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0))
	st.generate_normals()
	return st.commit()

static func _offset_mesh_arrays(src: ArrayMesh, xform: Transform3D) -> ArrayMesh:
	var arr: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in range(verts.size()):
		verts[i] = xform * verts[i]
	arr[Mesh.ARRAY_VERTEX] = verts
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

static func build_rock_obstacle() -> Node3D:
	var root: Node3D = Node3D.new()
	var glb_rock: Node3D = load_glb_scene_normalized("river_rock.glb", 4.6, "max", true)
	if glb_rock != null:
		glb_rock.position.y = -0.32
		root.add_child(glb_rock)
		return root
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 2.1
	sph.height = 3.0
	sph.radial_segments = 9
	sph.rings = 6
	mi.mesh = sph
	mi.scale = Vector3(1.2, 0.92, 0.95)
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
	cyl.radial_segments = 10
	mi.mesh = cyl
	mi.rotation_degrees.z = 90.0
	mi.position = Vector3(0.0, 0.25, 0.0)
	mi.material_override = TextureFactory.get_bark_material()
	root.add_child(mi)
	return root

static func build_bridge_obstacle() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = TextureFactory.get_wood_material()
	root.add_child(_box_part(Vector3(18.0, 0.85, 3.6), Vector3(0.0, 4.8, 0.0), mat))
	root.add_child(_box_part(Vector3(2.1, 6.2, 2.4), Vector3(-5.8, 2.0, 0.0), mat))
	root.add_child(_box_part(Vector3(2.1, 6.2, 2.4), Vector3(5.8, 2.0, 0.0), mat))
	return root

static func build_whirlpool_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.92, 0.96, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i: int in range(3):
		var ring: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = 1.4 + float(i) * 1.15
		tm.outer_radius = 1.72 + float(i) * 1.15
		ring.mesh = tm
		ring.position.y = 0.12 + float(i) * 0.04
		ring.material_override = mat
		root.add_child(ring)
	return root

static func build_ramp_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var glb_ramp: Node3D = load_glb_scene_normalized("wooden_ramp.glb", 9.6, "length", true)
	if glb_ramp != null:
		root.add_child(glb_ramp)
		return root
	var mi: MeshInstance3D = _box_part(Vector3(6.2, 0.45, 9.5), Vector3(0.0, 0.95, 0.0), TextureFactory.get_waterfall_material())
	mi.rotation_degrees.x = 18.0
	root.add_child(mi)
	var rail_mat: StandardMaterial3D = TextureFactory.get_wood_material()
	root.add_child(_box_part(Vector3(0.45, 0.9, 9.5), Vector3(-3.15, 1.05, 0.0), rail_mat))
	root.add_child(_box_part(Vector3(0.45, 0.9, 9.5), Vector3(3.15, 1.05, 0.0), rail_mat))
	return root

static func build_barge_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat_b: StandardMaterial3D = StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.62, 0.22, 0.14)
	mat_b.roughness = 0.62
	root.add_child(_box_part(Vector3(5.6, 1.35, 9.2), Vector3(0.0, 0.55, 0.0), mat_b))
	root.add_child(_box_part(Vector3(4.0, 1.6, 5.2), Vector3(0.0, 1.9, 0.6), TextureFactory.get_wood_material()))
	var mat_roof: StandardMaterial3D = StandardMaterial3D.new()
	mat_roof.albedo_color = Color(0.92, 0.88, 0.78)
	root.add_child(_box_part(Vector3(3.2, 1.2, 2.2), Vector3(0.0, 1.8, -2.8), mat_roof))
	return root

static func build_caiman_visual() -> Node3D:
	var root: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.34, 0.14)
	mat.roughness = 0.68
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
	mat.albedo_color = Color(0.98, 0.58, 0.16)
	mat.metallic = 0.58
	mat.roughness = 0.20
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

static func build_lush_island() -> Node3D:
	var root: Node3D = Node3D.new()
	var base: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 5.4
	sph.height = 3.2
	sph.radial_segments = 12
	sph.rings = 6
	base.mesh = sph
	base.position.y = -0.35
	base.material_override = TextureFactory.get_terrain_material()
	root.add_child(base)
	var island_tree: Node3D = load_glb_scene_normalized("palm_tree.glb", 11.5, "height", true)
	if island_tree == null:
		island_tree = load_glb_scene_normalized("tree_canopy.glb", 12.5, "height", true)
	if island_tree != null:
		island_tree.position.y = 0.6
		root.add_child(island_tree)
		return root
	var trunk_mi: MeshInstance3D = MeshInstance3D.new()
	trunk_mi.mesh = build_tree_trunk_mesh()
	trunk_mi.scale = Vector3(0.85, 0.85, 0.85)
	trunk_mi.material_override = TextureFactory.get_bark_material()
	root.add_child(trunk_mi)
	var crown_mi: MeshInstance3D = MeshInstance3D.new()
	crown_mi.mesh = build_canopy_cluster_mesh()
	crown_mi.scale = Vector3(0.92, 0.92, 0.92)
	crown_mi.material_override = TextureFactory.get_foliage_material()
	root.add_child(crown_mi)
	return root

static func build_lily_pad() -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.65
	cyl.bottom_radius = 1.65
	cyl.height = 0.09
	cyl.radial_segments = 12
	mi.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.56, 0.18)
	mat.roughness = 0.52
	mi.material_override = mat
	return mi

static func build_pickup_visual(pickup_type: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.metallic = 0.85
	mat.roughness = 0.14
	mat.emission_enabled = true

	match pickup_type:
		GameConstants.PickupType.COIN:
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.52
			cyl.bottom_radius = 0.52
			cyl.height = 0.16
			cyl.radial_segments = 18
			mi.mesh = cyl
			mi.rotation_degrees.z = 90.0
			mat.albedo_color = Color(1.0, 0.82, 0.18)
			mat.metallic = 0.92
			mat.roughness = 0.16
			mat.emission = Color(0.95, 0.65, 0.08)
			mat.emission_energy_multiplier = 0.65
		GameConstants.PickupType.NITRO:
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.48
			cyl.bottom_radius = 0.48
			cyl.height = 1.5
			mi.mesh = cyl
			mat.albedo_color = Color(0.15, 0.88, 1.0)
			mat.emission = Color(0.12, 0.80, 1.0)
			mat.emission_energy_multiplier = 1.45
		GameConstants.PickupType.SHIELD:
			var sph: SphereMesh = SphereMesh.new()
			sph.radius = 0.80
			sph.height = 1.60
			mi.mesh = sph
			mat.albedo_color = Color(0.28, 1.0, 0.86)
			mat.emission = Color(0.20, 0.96, 0.84)
			mat.emission_energy_multiplier = 1.35
		GameConstants.PickupType.MAGNET:
			var tm: TorusMesh = TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.72
			mi.mesh = tm
			mat.albedo_color = Color(0.98, 0.25, 0.36)
			mat.emission = Color(0.96, 0.18, 0.32)
			mat.emission_energy_multiplier = 1.30
		GameConstants.PickupType.SCORE_MULTIPLIER:
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(1.12, 1.12, 1.12)
			mi.mesh = bm
			mi.rotation_degrees = Vector3(35.0, 45.0, 0.0)
			mat.albedo_color = Color(0.76, 0.35, 1.0)
			mat.emission = Color(0.72, 0.28, 1.0)
			mat.emission_energy_multiplier = 1.45
		GameConstants.PickupType.RELIC:
			var pm: PrismMesh = PrismMesh.new()
			pm.size = Vector3(1.45, 1.9, 1.45)
			mi.mesh = pm
			mat.albedo_color = Color(1.0, 0.76, 0.16)
			mat.emission = Color(1.0, 0.62, 0.08)
			mat.emission_energy_multiplier = 1.9

	mi.material_override = mat
	mi.position.y = 1.25
	root.add_child(mi)
	return root

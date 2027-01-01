class_name WorldStreamer
extends Node3D
## Curved winding river & lake chunk streamer with STRICT river-clearance guards
## (NO tree, bush, fern, or boulder ever spawns inside half_width + 2.2m of river centerline!)
## and 3-layer GPU-instanced MultiMeshInstance3D Amazon rainforest wall hiding bare hills.

const POOL_CHUNKS: int = 9
const POOL_OBSTACLES: int = 44
const POOL_PICKUPS: int = 72
const TREES_PER_CHUNK: int = 52
const FERNS_PER_CHUNK: int = 56
const FERNS_GLB_MAX: int = 26
const BOULDERS_PER_CHUNK: int = 18
const BOULDERS_GLB_MAX: int = 6
const PALMS_GLB_MAX: int = 18
const BG_WALL_PER_CHUNK: int = 36
const MIN_BANK_CLEARANCE: float = 2.2

var wave_field: WaveField
var boat: BoatController
var obstacle_pool: ObjectPool
var pickup_pool: ObjectPool

var _chunks: Array[ChunkData] = []
var _active_chunks: Array[ChunkData] = []
var _next_chunk_index: int = 0
var _water_mat: ShaderMaterial
var _terrain_mat: ShaderMaterial
var _trunk_mesh: ArrayMesh
var _canopy_mesh: ArrayMesh
var _fern_mesh: ArrayMesh
var _bg_wall_mesh: ArrayMesh
var _boulder_mesh: Mesh
var _palm_mesh: ArrayMesh
var _canopy_is_glb: bool = false
var _fern_is_glb: bool = false
var _boulder_is_glb: bool = false
var _pending_queue: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _active_obstacles: Array[ObstacleController] = []
var _active_pickups: Array[PickupController] = []

func setup(wf: WaveField, boat_ref: BoatController) -> void:
	wave_field = wf
	boat = boat_ref
	_rng.seed = 20260711
	_update_materials_for_tier(GraphicsManager.current_tier)
	GraphicsManager.tier_changed.connect(_update_materials_for_tier)

	_trunk_mesh = ProceduralMeshFactory.build_tree_trunk_mesh()
	var glb_tree: ArrayMesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("tree_canopy.glb", 15.5, "height", true)
	if glb_tree != null:
		_canopy_mesh = glb_tree
		_canopy_is_glb = true
	else:
		_canopy_mesh = ProceduralMeshFactory.build_canopy_cluster_mesh()
		_canopy_is_glb = false

	_palm_mesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("palm_tree.glb", 12.5, "height", true)

	var glb_fern: ArrayMesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("jungle_fern.glb", 2.8, "max", true)
	if glb_fern != null:
		_fern_mesh = glb_fern
		_fern_is_glb = true
	else:
		_fern_mesh = ProceduralMeshFactory.build_fern_bush_mesh()
		_fern_is_glb = false

	_bg_wall_mesh = ProceduralMeshFactory.build_bg_forest_wall_mesh()

	var glb_rock: ArrayMesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("river_rock.glb", 3.6, "max", true)
	if glb_rock != null:
		_boulder_mesh = glb_rock
		_boulder_is_glb = true
	else:
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 1.55
		sph.height = 2.1
		sph.radial_segments = 8
		sph.rings = 5
		_boulder_mesh = sph
		_boulder_is_glb = false

	obstacle_pool = ObjectPool.new()
	obstacle_pool.name = "ObstaclePool"
	add_child(obstacle_pool)
	obstacle_pool.setup(self, func() -> Node3D: return ObstacleController.new(), POOL_OBSTACLES, POOL_OBSTACLES + 12)

	pickup_pool = ObjectPool.new()
	pickup_pool.name = "PickupPool"
	add_child(pickup_pool)
	pickup_pool.setup(self, func() -> Node3D: return PickupController.new(), POOL_PICKUPS, POOL_PICKUPS + 20)

	_preallocate_chunks()
	reset_world(GameConstants.BiomeType.TRIBUTARY, GameConstants.TimeOfDay.SUNRISE)

func _update_materials_for_tier(tier: int) -> void:
	var low_water: bool = bool(GraphicsManager.get_tier_budget(tier)["use_low_water"]) or GraphicsManager.is_gles3_fallback
	_water_mat = TextureFactory.get_water_material(low_water)
	_terrain_mat = TextureFactory.get_terrain_material()
	for cd: ChunkData in _chunks:
		if cd.water_mesh != null:
			cd.water_mesh.material_override = _water_mat

func _make_multimesh_node(mesh_res: Mesh, mat: Material, max_count: int, node_name: String, cast_shadows: bool = true) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_res
	mm.instance_count = max_count
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.material_override = mat
	if not cast_shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

func _preallocate_chunks() -> void:
	var bark_mat: StandardMaterial3D = TextureFactory.get_bark_material()
	var fol_mat: ShaderMaterial = TextureFactory.get_foliage_material()
	var bg_fol_mat: ShaderMaterial = TextureFactory.get_bg_foliage_material()
	var rock_mat: StandardMaterial3D = TextureFactory.get_rock_material()

	for i: int in range(POOL_CHUNKS):
		var cd: ChunkData = ChunkData.new()
		cd.root = Node3D.new()
		cd.root.name = "Chunk_%d" % i
		cd.root.visible = false
		add_child(cd.root)

		cd.water_mesh = MeshInstance3D.new()
		cd.water_mesh.material_override = _water_mat
		cd.root.add_child(cd.water_mesh)

		cd.left_bank = MeshInstance3D.new()
		cd.left_bank.material_override = _terrain_mat
		cd.root.add_child(cd.left_bank)

		cd.right_bank = MeshInstance3D.new()
		cd.right_bank.material_override = _terrain_mat
		cd.root.add_child(cd.right_bank)

		cd.trunk_mm = _make_multimesh_node(_trunk_mesh, bark_mat, TREES_PER_CHUNK, "TrunksMM", true)
		cd.trunk_mm.visible = not _canopy_is_glb
		cd.canopy_mm = _make_multimesh_node(_canopy_mesh, null if _canopy_is_glb else fol_mat, TREES_PER_CHUNK, "CanopiesMM", true)
		cd.fern_mm = _make_multimesh_node(_fern_mesh, null if _fern_is_glb else fol_mat, FERNS_GLB_MAX if _fern_is_glb else FERNS_PER_CHUNK, "FernsMM", false)
		cd.boulder_mm = _make_multimesh_node(_boulder_mesh, null if _boulder_is_glb else rock_mat, BOULDERS_GLB_MAX if _boulder_is_glb else BOULDERS_PER_CHUNK, "BouldersMM", false)
		cd.bg_wall_mm = _make_multimesh_node(_bg_wall_mesh, bg_fol_mat, BG_WALL_PER_CHUNK, "BgForestWallMM", false)
		cd.root.add_child(cd.trunk_mm)
		cd.root.add_child(cd.canopy_mm)
		cd.root.add_child(cd.fern_mm)
		cd.root.add_child(cd.boulder_mm)
		cd.root.add_child(cd.bg_wall_mm)
		if _palm_mesh != null:
			cd.palm_mm = _make_multimesh_node(_palm_mesh, null, PALMS_GLB_MAX, "PalmsMM", true)
			cd.root.add_child(cd.palm_mm)

		var temple: Node3D = ProceduralMeshFactory.build_temple_ruin()
		temple.visible = false
		cd.root.add_child(temple)
		cd.extra_props.append(temple)

		var island: Node3D = ProceduralMeshFactory.build_lush_island()
		island.visible = false
		cd.root.add_child(island)
		cd.extra_props.append(island)

		for _l: int in range(5):
			var lily: MeshInstance3D = ProceduralMeshFactory.build_lily_pad()
			lily.visible = false
			cd.root.add_child(lily)
			cd.extra_props.append(lily)

		cd.initialized = true
		_chunks.append(cd)

func _get_stage_biome() -> int:
	var idx: int = clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)
	return int(GameConstants.EXPEDITION_STAGES[idx]["biome"])

func _get_stage_weather() -> int:
	var idx: int = clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)
	return int(GameConstants.EXPEDITION_STAGES[idx]["weather"])

func reset_world(start_biome: int, start_weather: int) -> void:
	_pending_queue.clear()
	_active_obstacles.clear()
	_active_pickups.clear()
	obstacle_pool.release_all()
	pickup_pool.release_all()
	for cd: ChunkData in _chunks:
		cd.root.visible = false
		cd.chunk_index = -1
		cd.attached_obstacles.clear()
		cd.attached_pickups.clear()
	_active_chunks.clear()
	_next_chunk_index = 0
	_rng.seed = 20260711 + GameState.active_stage_id * 97
	_apply_biome_visuals(start_biome)
	GameState.set_weather(start_weather)
	for _i: int in range(GameConstants.CHUNKS_AHEAD + 1):
		_spawn_next_chunk(false)
	_flush_pending_jobs(999)

func _apply_biome_visuals(biome: int) -> void:
	var bp: Dictionary = BiomeManager.get_biome_params(biome)
	var hw: float = float(bp["half_width"])
	wave_field.set_biome_params(
		float(bp["wave_amp"]),
		float(bp["wave_chop"]),
		float(bp["current_speed"]),
		hw
	)
	if boat != null:
		boat.current_river_half_width = hw
	_terrain_mat.set_shader_parameter("sand_amount", float(bp["sand_amount"]))
	_water_mat.set_shader_parameter("river_half_width", hw)
	_water_mat.set_shader_parameter("shallow_color", bp["shallow_color"])
	_water_mat.set_shader_parameter("deep_color", bp["deep_color"])
	GameState.set_biome(biome)

func _acquire_free_chunk() -> ChunkData:
	for cd: ChunkData in _chunks:
		if not cd.root.visible:
			return cd
	var oldest: ChunkData = _active_chunks.pop_front()
	_release_chunk_contents(oldest)
	return oldest

func _release_chunk_contents(cd: ChunkData) -> void:
	for obs: Node3D in cd.attached_obstacles:
		obstacle_pool.release(obs)
		var oi: int = _active_obstacles.find(obs as ObstacleController)
		if oi != -1:
			_active_obstacles.remove_at(oi)
	cd.attached_obstacles.clear()
	for pk: Node3D in cd.attached_pickups:
		pickup_pool.release(pk)
		var pi: int = _active_pickups.find(pk as PickupController)
		if pi != -1:
			_active_pickups.remove_at(pi)
	cd.attached_pickups.clear()
	cd.root.visible = false
	cd.chunk_index = -1

## Computes a guaranteed river-safe X coordinate strictly outside half_width + 2.2m
## checking neighboring Z samples (±3.5m) so sharp S-bends never let foliage touch the river!
func _safe_bank_world_x(wz: float, side: float, extra_offset: float, mode: int, stage_biome: int) -> float:
	var min_edge: float = maxf(extra_offset, MIN_BANK_CLEARANCE + 0.15)
	var cx: float = RiverPath.get_river_center_x(wz, mode, stage_biome)
	var hw: float = RiverPath.get_river_half_width(wz, mode, stage_biome)
	var safe_x: float = cx + (hw + min_edge) * side

	# Verify neighbor curve envelope (±3.5m) to prevent clipping inside adjacent S-bend apexes
	for dz: float in [-3.5, 3.5]:
		var n_cx: float = RiverPath.get_river_center_x(wz + dz, mode, stage_biome)
		var n_hw: float = RiverPath.get_river_half_width(wz + dz, mode, stage_biome)
		var req_x: float = n_cx + (n_hw + MIN_BANK_CLEARANCE + 0.15) * side
		if side > 0.0 and safe_x < req_x:
			safe_x = req_x
		elif side < 0.0 and safe_x > req_x:
			safe_x = req_x
	return safe_x

func _populate_rainforest_multimesh(cd: ChunkData, mode: int, stage_biome: int, overhang: bool) -> void:
	var density: float = float(GraphicsManager.get_active_budget()["foliage_density"])
	var tree_count: int = maxi(18, int(round(float(TREES_PER_CHUNK) * density)))
	var fern_base: int = FERNS_GLB_MAX if _fern_is_glb else FERNS_PER_CHUNK
	var boulder_base: int = BOULDERS_GLB_MAX if _boulder_is_glb else BOULDERS_PER_CHUNK
	var fern_count: int = clampi(int(round(float(fern_base) * density)), 8 if _fern_is_glb else 20, fern_base)
	var boulder_count: int = clampi(int(round(float(boulder_base) * density)), 2 if _boulder_is_glb else 6, boulder_base)
	var wall_count: int = maxi(16, int(round(float(BG_WALL_PER_CHUNK) * density)))

	cd.placed_foliage_world_pts.clear()

	# --- Layer 2: Tall wide spreading rainforest canopy trees framing sky ---
	var tr_mm: MultiMesh = cd.trunk_mm.multimesh
	var cn_mm: MultiMesh = cd.canopy_mm.multimesh
	tr_mm.visible_instance_count = 0 if _canopy_is_glb else tree_count
	cn_mm.visible_instance_count = tree_count
	for i: int in range(tree_count):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var tz: float = float(i) / float(maxi(tree_count, 1))
		var wz: float = lerpf(cd.z_start, cd.z_end, tz)
		var row_band: int = (i / 2) % 3
		var bank_off: float = 4.2 + float(row_band) * 5.2 + _rng.randf_range(0.0, 2.4)
		var wx: float = _safe_bank_world_x(wz, side, bank_off, mode, stage_biome)
		var ly: float = 1.6 + float(row_band) * 2.4 + _rng.randf_range(-0.2, 0.5)
		var lz: float = wz - cd.z_start
		var sc: float = _rng.randf_range(1.05, 1.55) + float(row_band) * 0.14
		var lean: float = (-side * 0.12) if (overhang and row_band == 0) else _rng.randf_range(-0.07, 0.07)
		var basis: Basis = Basis.from_euler(Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(0.0, TAU), lean)).scaled(Vector3.ONE * sc)
		var xf: Transform3D = Transform3D(basis, Vector3(wx, ly, lz))
		if not _canopy_is_glb:
			tr_mm.set_instance_transform(i, xf)
		cn_mm.set_instance_transform(i, xf)
		cd.placed_foliage_world_pts.append(Vector3(wx, ly, wz))

	# --- Optional drop-in palm_tree.glb layer ---
	if cd.palm_mm != null:
		var palm_count: int = clampi(int(round(float(PALMS_GLB_MAX) * density)), 6, PALMS_GLB_MAX)
		var pm_mm: MultiMesh = cd.palm_mm.multimesh
		pm_mm.visible_instance_count = palm_count
		for p: int in range(palm_count):
			var side: float = -1.0 if (p % 2 == 0) else 1.0
			var tz: float = float(p) / float(maxi(palm_count, 1))
			var wz: float = lerpf(cd.z_start, cd.z_end, tz)
			var bank_off: float = _rng.randf_range(3.2, 9.8)
			var wx: float = _safe_bank_world_x(wz, side, bank_off, mode, stage_biome)
			var ly: float = 1.0 + (bank_off - 3.2) * 0.45
			var sc: float = _rng.randf_range(0.85, 1.32)
			var lean: float = -side * _rng.randf_range(0.06, 0.16)
			var b: Basis = Basis.from_euler(Vector3(_rng.randf_range(-0.04, 0.04), _rng.randf_range(0.0, TAU), lean)).scaled(Vector3.ONE * sc)
			pm_mm.set_instance_transform(p, Transform3D(b, Vector3(wx, ly, wz - cd.z_start)))
			cd.placed_foliage_world_pts.append(Vector3(wx, ly, wz))

	# --- Layer 1: Dense shoreline tropical ferns, bushes & low palms ---
	var f_mm: MultiMesh = cd.fern_mm.multimesh
	f_mm.visible_instance_count = fern_count
	for f: int in range(fern_count):
		var side: float = -1.0 if (f % 2 == 0) else 1.0
		var wz: float = lerpf(cd.z_start, cd.z_end, _rng.randf())
		var bank_off: float = _rng.randf_range(2.5, 11.5)
		var wx: float = _safe_bank_world_x(wz, side, bank_off, mode, stage_biome)
		var ly: float = 0.65 + (bank_off - 2.5) * 0.42
		var sc: float = _rng.randf_range(0.95, 1.65) if _fern_is_glb else _rng.randf_range(0.95, 1.85)
		var b: Basis = Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * sc)
		f_mm.set_instance_transform(f, Transform3D(b, Vector3(wx, ly, wz - cd.z_start)))
		cd.placed_foliage_world_pts.append(Vector3(wx, ly, wz))

	# --- Shoreline mossy wet boulders (STRICTLY outside river channel!) ---
	var b_mm: MultiMesh = cd.boulder_mm.multimesh
	b_mm.visible_instance_count = boulder_count
	for r: int in range(boulder_count):
		var side: float = -1.0 if (r % 2 == 0) else 1.0
		var wz: float = lerpf(cd.z_start, cd.z_end, _rng.randf())
		var bank_off: float = _rng.randf_range(2.4, 4.4)
		var wx: float = _safe_bank_world_x(wz, side, bank_off, mode, stage_biome)
		var sc_v: Vector3 = Vector3.ONE * _rng.randf_range(0.85, 1.45) if _boulder_is_glb else Vector3(_rng.randf_range(0.9, 1.8), _rng.randf_range(0.55, 1.05), _rng.randf_range(0.9, 1.7))
		var b_y: float = -0.18 if _boulder_is_glb else 0.35
		var b: Basis = Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(sc_v)
		b_mm.set_instance_transform(r, Transform3D(b, Vector3(wx, b_y, wz - cd.z_start)))
		cd.placed_foliage_world_pts.append(Vector3(wx, b_y, wz))

	# --- Layer 3: Towering dark-green background forest wall (hides ALL bare hills!) ---
	var w_mm: MultiMesh = cd.bg_wall_mm.multimesh
	w_mm.visible_instance_count = wall_count
	for w: int in range(wall_count):
		var side: float = -1.0 if (w % 2 == 0) else 1.0
		var tz: float = float(w) / float(maxi(wall_count, 1))
		var wz: float = lerpf(cd.z_start, cd.z_end, tz)
		var bank_off: float = _rng.randf_range(12.5, 26.0)
		var wx: float = _safe_bank_world_x(wz, side, bank_off, mode, stage_biome)
		var ly: float = 3.2 + (bank_off - 12.5) * 0.36
		var sc: float = _rng.randf_range(1.15, 1.85)
		var b: Basis = Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * sc)
		w_mm.set_instance_transform(w, Transform3D(b, Vector3(wx, ly, wz - cd.z_start)))
		cd.placed_foliage_world_pts.append(Vector3(wx, ly, wz))

## Diagnostic verifier invoked by TestScene.tscn: returns count of bank-foliage/boulder
## instances violating the strict (river_half_width + 2.2m) clearance rule.
## Uses placed_foliage_world_pts because Godot's headless dummy renderer does not store
## MultiMesh GPU readback buffers (get_instance_transform returns zero in dummy mode).
func count_foliage_inside_river() -> int:
	var violations: int = 0
	var mode: int = GameState.mode
	var stage_biome: int = _get_stage_biome()
	for cd: ChunkData in _active_chunks:
		for pt: Vector3 in cd.placed_foliage_world_pts:
			var cx: float = RiverPath.get_river_center_x(pt.z, mode, stage_biome)
			var hw: float = RiverPath.get_river_half_width(pt.z, mode, stage_biome)
			if absf(pt.x - cx) < (hw + MIN_BANK_CLEARANCE):
				violations += 1
	return violations

func _spawn_next_chunk(time_sliced: bool = true) -> void:
	var idx: int = _next_chunk_index
	_next_chunk_index += 1
	var cd: ChunkData = _acquire_free_chunk()
	cd.chunk_index = idx
	cd.z_start = -float(idx) * GameConstants.CHUNK_LENGTH
	cd.z_end = -float(idx + 1) * GameConstants.CHUNK_LENGTH
	cd.z_center = (cd.z_start + cd.z_end) * 0.5

	var mode: int = GameState.mode
	var stage_biome: int = _get_stage_biome()
	var stage_weather: int = _get_stage_weather()
	cd.biome = RiverPath.get_biome_at_z(cd.z_center, mode, stage_biome)
	var b_params: Dictionary = BiomeManager.get_biome_params(cd.biome)
	cd.half_width = RiverPath.get_river_half_width(cd.z_center, mode, stage_biome)

	var seg_x: int = 14 if GraphicsManager.current_tier >= GameConstants.GraphicsTier.HIGH else 10
	var seg_z: int = 18 if GraphicsManager.current_tier >= GameConstants.GraphicsTier.HIGH else 12
	cd.water_mesh.mesh = ProceduralMeshFactory.build_curved_water_mesh(cd.z_start, cd.z_end, seg_x, seg_z, mode, stage_biome)
	cd.left_bank.mesh = ProceduralMeshFactory.build_curved_bank_mesh(cd.z_start, cd.z_end, -1.0, seg_z, mode, stage_biome)
	cd.right_bank.mesh = ProceduralMeshFactory.build_curved_bank_mesh(cd.z_start, cd.z_end, 1.0, seg_z, mode, stage_biome)
	cd.root.position = Vector3(0.0, 0.0, cd.z_start)
	cd.root.visible = true

	_populate_rainforest_multimesh(cd, mode, stage_biome, bool(b_params["canopy_overhang"]))

	var is_lake: bool = RiverPath.is_island_zone(cd.z_center, mode, stage_biome)
	var cx_mid: float = RiverPath.get_river_center_x(cd.z_center, mode, stage_biome)
	var hw_mid: float = RiverPath.get_river_half_width(cd.z_center, mode, stage_biome)
	for p_i: int in range(cd.extra_props.size()):
		var prop: Node3D = cd.extra_props[p_i]
		prop.visible = is_lake
		if is_lake:
			if p_i == 0:
				var side: float = -1.0 if idx % 2 == 0 else 1.0
				prop.position = Vector3(cx_mid + side * (hw_mid - 8.5), -0.35, -GameConstants.CHUNK_LENGTH * 0.5)
			elif p_i == 1:
				var is_side: float = 1.0 if idx % 2 == 0 else -1.0
				prop.position = Vector3(cx_mid + is_side * 10.5, 0.0, -GameConstants.CHUNK_LENGTH * 0.35)
			else:
				var lz_w: float = lerpf(cd.z_start, cd.z_end, float(p_i) / 7.0)
				var lcx: float = RiverPath.get_river_center_x(lz_w, mode, stage_biome)
				prop.position = Vector3(lcx + _rng.randf_range(-(hw_mid - 5.0), hw_mid - 5.0), 0.10, lz_w - cd.z_start)

	_active_chunks.append(cd)

	if idx == 0:
		return

	var obs_count: int = mini(5, 2 + (idx / 4))
	for j: int in range(obs_count):
		var otype: int = _pick_obstacle_type(cd.biome, idx, j)
		var oz: float = lerpf(cd.z_start - 12.0, cd.z_end + 12.0, float(j) / float(maxi(obs_count - 1, 1)))
		var rcx: float = RiverPath.get_river_center_x(oz, mode, stage_biome)
		var rhw: float = RiverPath.get_river_half_width(oz, mode, stage_biome)
		var offset_x: float = _rng.randf_range(-(rhw - 5.2), rhw - 5.2)
		if otype == GameConstants.ObstacleType.WOODEN_BRIDGE:
			offset_x = 0.0
		var yaw: float = RiverPath.get_river_yaw(oz, mode, stage_biome)
		_queue_or_spawn({
			"kind": "obstacle", "chunk": cd, "type": otype,
			"pos": Vector3(rcx + offset_x, 0.0, oz),
			"center_x": rcx, "hw": rhw, "yaw": yaw, "seed": _rng.randf() * 10.0
		}, time_sliced)

	var lane_off: float = _rng.randf_range(-5.5, 5.5)
	for c: int in range(5):
		var cz: float = lerpf(cd.z_start - 16.0, cd.z_end + 16.0, float(c) / 4.0)
		var ccx: float = RiverPath.get_river_center_x(cz, mode, stage_biome)
		var chw: float = RiverPath.get_river_half_width(cz, mode, stage_biome)
		var cx: float = ccx + clampf(lane_off + sin(float(c) * 0.7) * 2.2, -(chw - 4.5), chw - 4.5)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": GameConstants.PickupType.COIN, "pos": Vector3(cx, 0.95, cz), "phase": float(c) * 0.45}, time_sliced)

	if idx % 2 == 1:
		var p_roll: float = _rng.randf()
		var ptype: int = GameConstants.PickupType.NITRO
		if p_roll < 0.25: ptype = GameConstants.PickupType.SHIELD
		elif p_roll < 0.50: ptype = GameConstants.PickupType.MAGNET
		elif p_roll < 0.75: ptype = GameConstants.PickupType.SCORE_MULTIPLIER
		var pz: float = cd.z_center - 14.0
		var pcx: float = RiverPath.get_river_center_x(pz, mode, stage_biome)
		var phw: float = RiverPath.get_river_half_width(pz, mode, stage_biome)
		var px: float = pcx + _rng.randf_range(-(phw - 5.5), phw - 5.5)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": ptype, "pos": Vector3(px, 1.1, pz), "phase": _rng.randf() * 4.0}, time_sliced)

	if GameState.mode == GameConstants.GameMode.EXPEDITION and idx % 3 == 1:
		var rz: float = cd.z_center - 4.0
		var rcx_r: float = RiverPath.get_river_center_x(rz, mode, stage_biome)
		var rhw_r: float = RiverPath.get_river_half_width(rz, mode, stage_biome)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": GameConstants.PickupType.RELIC, "pos": Vector3(rcx_r + _rng.randf_range(-(rhw_r - 6.0), rhw_r - 6.0), 1.35, rz), "phase": 0.0}, time_sliced)

	if idx > 0 and idx % 9 == 0 and GameState.mode == GameConstants.GameMode.ENDLESS:
		GameState.set_weather(BiomeManager.get_weather_for_chunk(idx, mode, stage_weather))

func _pick_obstacle_type(biome: int, chunk_idx: int, slot: int) -> int:
	if slot == 1 and chunk_idx % 2 == 0:
		return GameConstants.ObstacleType.WATERFALL_RAMP
	var r: float = _rng.randf()
	if biome == GameConstants.BiomeType.TRIBUTARY:
		if r < 0.30: return GameConstants.ObstacleType.FLOATING_LOG
		if r < 0.58: return GameConstants.ObstacleType.JAGGED_ROCK
		if r < 0.74: return GameConstants.ObstacleType.WOODEN_BRIDGE
		if r < 0.90: return GameConstants.ObstacleType.CAIMAN
		return GameConstants.ObstacleType.JUMPING_FISH
	elif biome == GameConstants.BiomeType.AMAZON_RIVER:
		if r < 0.24: return GameConstants.ObstacleType.WHIRLPOOL
		if r < 0.48: return GameConstants.ObstacleType.PATROL_BARGE
		if r < 0.68: return GameConstants.ObstacleType.JAGGED_ROCK
		if r < 0.85: return GameConstants.ObstacleType.FLOATING_LOG
		return GameConstants.ObstacleType.WATERFALL_RAMP
	else:
		if r < 0.28: return GameConstants.ObstacleType.WHIRLPOOL
		if r < 0.52: return GameConstants.ObstacleType.CAIMAN
		if r < 0.72: return GameConstants.ObstacleType.JUMPING_FISH
		if r < 0.88: return GameConstants.ObstacleType.PATROL_BARGE
		return GameConstants.ObstacleType.WATERFALL_RAMP

func _queue_or_spawn(job: Dictionary, time_sliced: bool) -> void:
	if time_sliced:
		_pending_queue.append(job)
	else:
		_execute_job(job)

func _execute_job(job: Dictionary) -> void:
	var cd: ChunkData = job["chunk"] as ChunkData
	if cd == null or not cd.root.visible:
		return
	if str(job["kind"]) == "obstacle":
		var obs: ObstacleController = obstacle_pool.acquire() as ObstacleController
		obs.configure(int(job["type"]), job["pos"] as Vector3, float(job["hw"]), wave_field, float(job["seed"]), float(job["center_x"]), float(job["yaw"]))
		cd.attached_obstacles.append(obs)
		_active_obstacles.append(obs)
	else:
		var pk: PickupController = pickup_pool.acquire() as PickupController
		pk.configure(int(job["type"]), job["pos"] as Vector3, wave_field, float(job["phase"]))
		cd.attached_pickups.append(pk)
		_active_pickups.append(pk)

func _flush_pending_jobs(budget: int) -> void:
	var processed: int = 0
	while _pending_queue.size() > 0 and processed < budget:
		_execute_job(_pending_queue.pop_front())
		processed += 1

func update_world(delta: float, boat_pos: Vector3, env_ctrl: EnvironmentController) -> void:
	_flush_pending_jobs(GameConstants.TIME_SLICE_BUDGET_ITEMS)

	var boat_chunk_idx: int = int(floor(-boat_pos.z / GameConstants.CHUNK_LENGTH))
	while _next_chunk_index <= boat_chunk_idx + GameConstants.CHUNKS_AHEAD:
		_spawn_next_chunk(true)

	while _active_chunks.size() > 0 and _active_chunks[0].chunk_index < boat_chunk_idx - GameConstants.CHUNKS_BEHIND:
		var old_cd: ChunkData = _active_chunks.pop_front()
		_release_chunk_contents(old_cd)

	var live_biome: int = RiverPath.get_biome_at_z(boat_pos.z, GameState.mode, _get_stage_biome())
	if live_biome != GameState.current_biome:
		_apply_biome_visuals(live_biome)

	_water_mat.set_shader_parameter("wave_time", wave_field.wave_time)
	_water_mat.set_shader_parameter("wave_amplitude", wave_field.get_effective_amplitude())
	_water_mat.set_shader_parameter("wave_choppiness", wave_field.wave_choppiness)
	_water_mat.set_shader_parameter("current_speed", wave_field.current_speed)
	_water_mat.set_shader_parameter("boat_world_pos", boat_pos)
	if boat != null:
		_water_mat.set_shader_parameter("boat_yaw", boat.rotation.y)
	if env_ctrl != null:
		_water_mat.set_shader_parameter("sky_reflect_color", env_ctrl.get_sky_reflect_color())
		_water_mat.set_shader_parameter("sun_dir", env_ctrl.get_sun_dir())
		_water_mat.set_shader_parameter("rain_intensity", env_ctrl.current_rain_intensity)
		wave_field.set_storm_factor(env_ctrl.current_rain_intensity)

	for obs: ObstacleController in _active_obstacles:
		obs.update_hazard(delta, boat)

	var i: int = _active_pickups.size() - 1
	while i >= 0:
		var pk: PickupController = _active_pickups[i]
		if pk.update_pickup(delta, boat):
			pickup_pool.release(pk)
			_active_pickups.remove_at(i)
		i -= 1

class_name WorldStreamer
extends Node3D
## Time-sliced async Amazon river/lake chunk streamer with pre-allocated ObjectPools.
## Activates/populates upcoming chunk props across 3-5 frames to guarantee ZERO chunk-load stutters.

const POOL_CHUNKS: int = 10
const POOL_OBSTACLES: int = 44
const POOL_PICKUPS: int = 72

var wave_field: WaveField
var boat: BoatController
var obstacle_pool: ObjectPool
var pickup_pool: ObjectPool

var _chunks: Array[ChunkData] = []
var _active_chunks: Array[ChunkData] = []
var _next_chunk_index: int = 0
var _water_mat: ShaderMaterial
var _terrain_mat: ShaderMaterial
var _pending_queue: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _active_obstacles: Array[ObstacleController] = []
var _active_pickups: Array[PickupController] = []
var _current_biome_params: Dictionary = {}

func setup(wf: WaveField, boat_ref: BoatController) -> void:
	wave_field = wf
	boat = boat_ref
	_rng.seed = 20260711
	_update_materials_for_tier(GraphicsManager.current_tier)
	GraphicsManager.tier_changed.connect(_update_materials_for_tier)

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

func _preallocate_chunks() -> void:
	var seg_x: int = 18 if GraphicsManager.current_tier >= GameConstants.GraphicsTier.HIGH else 12
	var seg_z: int = 24 if GraphicsManager.current_tier >= GameConstants.GraphicsTier.HIGH else 14
	var water_mesh_res: ArrayMesh = ProceduralMeshFactory.build_water_plane_mesh(96.0, GameConstants.CHUNK_LENGTH + 0.5, seg_x, seg_z)
	var bank_l_res: ArrayMesh = ProceduralMeshFactory.build_riverbank_mesh(GameConstants.CHUNK_LENGTH + 0.5, -1.0)
	var bank_r_res: ArrayMesh = ProceduralMeshFactory.build_riverbank_mesh(GameConstants.CHUNK_LENGTH + 0.5, 1.0)

	for i: int in range(POOL_CHUNKS):
		var cd: ChunkData = ChunkData.new()
		cd.root = Node3D.new()
		cd.root.name = "Chunk_%d" % i
		cd.root.visible = false
		add_child(cd.root)

		cd.water_mesh = MeshInstance3D.new()
		cd.water_mesh.mesh = water_mesh_res
		cd.water_mesh.material_override = _water_mat
		cd.root.add_child(cd.water_mesh)

		cd.left_bank = MeshInstance3D.new()
		cd.left_bank.mesh = bank_l_res
		cd.left_bank.material_override = _terrain_mat
		cd.root.add_child(cd.left_bank)

		cd.right_bank = MeshInstance3D.new()
		cd.right_bank.mesh = bank_r_res
		cd.right_bank.material_override = _terrain_mat
		cd.root.add_child(cd.right_bank)

		# Pre-build pooled foliage trees per chunk (toggled by graphics tier density!)
		for t: int in range(10):
			var palm: Node3D = ProceduralMeshFactory.build_palm_tree()
			var side: float = -1.0 if t % 2 == 0 else 1.0
			var row_z: float = -GameConstants.CHUNK_LENGTH * 0.44 + float(t / 2) * 20.0
			palm.position = Vector3(side * 6.5, 2.2, row_z)
			palm.scale = Vector3.ONE * _rng.randf_range(0.85, 1.38)
			palm.rotation.y = _rng.randf_range(0.0, TAU)
			if side < 0.0:
				cd.left_bank.add_child(palm)
			else:
				cd.right_bank.add_child(palm)
			cd.tree_nodes.append(palm)

		# Pre-build decorative lake temple & lily pads (hidden unless OPEN_LAKE biome)
		var temple: Node3D = ProceduralMeshFactory.build_temple_ruin()
		temple.position = Vector3(22.0, -0.4, 0.0)
		temple.visible = false
		cd.root.add_child(temple)
		cd.extra_props.append(temple)

		for l: int in range(4):
			var lily: MeshInstance3D = ProceduralMeshFactory.build_lily_pad()
			lily.position = Vector3(-16.0 + float(l) * 10.5, 0.08, -28.0 + float(l) * 18.0)
			lily.visible = false
			cd.root.add_child(lily)
			cd.extra_props.append(lily)

		cd.initialized = true
		_chunks.append(cd)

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
	# Seed initial runway chunks immediately
	for _i: int in range(GameConstants.CHUNKS_AHEAD + 1):
		_spawn_next_chunk(false)
	# Flush initial chunk population synchronously so frame 1 is fully populated
	_flush_pending_jobs(999)

func _apply_biome_visuals(biome: int) -> void:
	_current_biome_params = BiomeManager.get_biome_params(biome)
	var hw: float = float(_current_biome_params["half_width"])
	wave_field.set_biome_params(
		float(_current_biome_params["wave_amp"]),
		float(_current_biome_params["wave_chop"]),
		float(_current_biome_params["current_speed"]),
		hw
	)
	if boat != null:
		boat.current_river_half_width = hw
	_terrain_mat.set_shader_parameter("sand_amount", float(_current_biome_params["sand_amount"]))
	_water_mat.set_shader_parameter("river_half_width", hw)
	_water_mat.set_shader_parameter("shallow_color", _current_biome_params["shallow_color"])
	_water_mat.set_shader_parameter("deep_color", _current_biome_params["deep_color"])
	GameState.set_biome(biome)

func _acquire_free_chunk() -> ChunkData:
	for cd: ChunkData in _chunks:
		if not cd.root.visible:
			return cd
	# Recycle oldest active chunk if needed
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

func _spawn_next_chunk(time_sliced: bool = true) -> void:
	var idx: int = _next_chunk_index
	_next_chunk_index += 1
	var cd: ChunkData = _acquire_free_chunk()
	cd.chunk_index = idx
	cd.z_center = -float(idx) * GameConstants.CHUNK_LENGTH

	var stage_biome: int = int(GameConstants.EXPEDITION_STAGES[clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)]["biome"])
	var stage_weather: int = int(GameConstants.EXPEDITION_STAGES[clampi(GameState.active_stage_id - 1, 0, GameConstants.EXPEDITION_STAGES.size() - 1)]["weather"])
	cd.biome = BiomeManager.get_biome_for_chunk(idx, GameState.mode, stage_biome)
	var b_params: Dictionary = BiomeManager.get_biome_params(cd.biome)
	cd.half_width = float(b_params["half_width"])

	cd.root.position = Vector3(0.0, 0.0, cd.z_center)
	cd.left_bank.position = Vector3(-cd.half_width, 0.0, 0.0)
	cd.right_bank.position = Vector3(cd.half_width, 0.0, 0.0)
	cd.root.visible = true

	var density: float = float(GraphicsManager.get_active_budget()["foliage_density"])
	var visible_trees: int = maxi(2, int(round(float(cd.tree_nodes.size()) * density)))
	for t: int in range(cd.tree_nodes.size()):
		cd.tree_nodes[t].visible = (t < visible_trees)

	# Lake temples and lily pads
	var is_lake: bool = bool(b_params["temples"])
	for p_i: int in range(cd.extra_props.size()):
		var p: Node3D = cd.extra_props[p_i]
		p.visible = is_lake
		if is_lake and p_i == 0:
			var side: float = -1.0 if idx % 2 == 0 else 1.0
			p.position = Vector3(side * (cd.half_width - 7.5), -0.35, 0.0)

	_active_chunks.append(cd)

	# Skip obstacles on chunk 0 so player gets a smooth launch
	if idx == 0:
		return

	# Queue obstacle & pickup placement jobs for time-sliced async streaming (zero frame spike!)
	var obs_count: int = mini(5, 2 + (idx / 4))
	for j: int in range(obs_count):
		var otype: int = _pick_obstacle_type(cd.biome, idx, j)
		var ox: float = _rng.randf_range(-(cd.half_width - 4.8), cd.half_width - 4.8)
		if otype == GameConstants.ObstacleType.WOODEN_BRIDGE:
			ox = 0.0
		var oz: float = cd.z_center - GameConstants.CHUNK_LENGTH * 0.38 + float(j) * (GameConstants.CHUNK_LENGTH * 0.78 / float(maxi(obs_count, 1)))
		_queue_or_spawn({"kind": "obstacle", "chunk": cd, "type": otype, "pos": Vector3(ox, 0.0, oz), "hw": cd.half_width, "seed": _rng.randf() * 10.0}, time_sliced)

	# Queue curved coin line + occasional power-up / expedition relic
	var lane_x: float = _rng.randf_range(-(cd.half_width - 5.2), cd.half_width - 5.2)
	for c: int in range(5):
		var cz: float = cd.z_center + 24.0 - float(c) * 11.5
		var cx: float = clampf(lane_x + sin(float(c) * 0.6) * 2.4, -(cd.half_width - 4.0), cd.half_width - 4.0)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": GameConstants.PickupType.COIN, "pos": Vector3(cx, 1.0, cz), "phase": float(c) * 0.4}, time_sliced)

	if idx % 2 == 1:
		var p_roll: float = _rng.randf()
		var ptype: int = GameConstants.PickupType.NITRO
		if p_roll < 0.25:
			ptype = GameConstants.PickupType.SHIELD
		elif p_roll < 0.50:
			ptype = GameConstants.PickupType.MAGNET
		elif p_roll < 0.75:
			ptype = GameConstants.PickupType.SCORE_MULTIPLIER
		var px: float = _rng.randf_range(-(cd.half_width - 5.0), cd.half_width - 5.0)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": ptype, "pos": Vector3(px, 1.1, cd.z_center - 16.0), "phase": _rng.randf() * 4.0}, time_sliced)

	if GameState.mode == GameConstants.GameMode.EXPEDITION and idx % 3 == 1:
		var rx: float = _rng.randf_range(-(cd.half_width - 5.5), cd.half_width - 5.5)
		_queue_or_spawn({"kind": "pickup", "chunk": cd, "type": GameConstants.PickupType.RELIC, "pos": Vector3(rx, 1.3, cd.z_center - 6.0), "phase": 0.0}, time_sliced)

	# Seamless Endless weather shift
	var new_weather: int = BiomeManager.get_weather_for_chunk(idx, GameState.mode, stage_weather)
	if idx > 0 and idx % 9 == 0 and GameState.mode == GameConstants.GameMode.ENDLESS:
		GameState.set_weather(new_weather)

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
		obs.configure(int(job["type"]), job["pos"] as Vector3, float(job["hw"]), wave_field, float(job["seed"]))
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
		var job: Dictionary = _pending_queue.pop_front()
		_execute_job(job)
		processed += 1

func update_world(delta: float, boat_pos: Vector3, env_ctrl: EnvironmentController) -> void:
	# 1) Time-sliced async chunk job processing (max TIME_SLICE_BUDGET_ITEMS per frame)
	_flush_pending_jobs(GameConstants.TIME_SLICE_BUDGET_ITEMS)

	# 2) Spawn chunks ahead & recycle chunks behind
	var boat_chunk_idx: int = int(floor(-boat_pos.z / GameConstants.CHUNK_LENGTH))
	while _next_chunk_index <= boat_chunk_idx + GameConstants.CHUNKS_AHEAD:
		_spawn_next_chunk(true)

	while _active_chunks.size() > 0 and _active_chunks[0].chunk_index < boat_chunk_idx - GameConstants.CHUNKS_BEHIND:
		var old_cd: ChunkData = _active_chunks.pop_front()
		_release_chunk_contents(old_cd)

	# 3) Update active biome visuals based on current chunk under boat
	for cd: ChunkData in _active_chunks:
		if cd.chunk_index == boat_chunk_idx:
			if cd.biome != GameState.current_biome:
				_apply_biome_visuals(cd.biome)
			break

	# 4) Update water shader uniforms
	_water_mat.set_shader_parameter("wave_time", wave_field.wave_time)
	_water_mat.set_shader_parameter("wave_amplitude", wave_field.get_effective_amplitude())
	_water_mat.set_shader_parameter("wave_choppiness", wave_field.wave_choppiness)
	_water_mat.set_shader_parameter("current_speed", wave_field.current_speed)
	_water_mat.set_shader_parameter("boat_world_pos", boat_pos)
	if env_ctrl != null:
		_water_mat.set_shader_parameter("sky_reflect_color", env_ctrl.get_sky_reflect_color())
		_water_mat.set_shader_parameter("sun_dir", env_ctrl.get_sun_dir())
		_water_mat.set_shader_parameter("rain_intensity", env_ctrl.current_rain_intensity)
		wave_field.set_storm_factor(env_ctrl.current_rain_intensity)

	# 5) Update hazards and collectibles
	for obs: ObstacleController in _active_obstacles:
		obs.update_hazard(delta, boat)

	var i: int = _active_pickups.size() - 1
	while i >= 0:
		var pk: PickupController = _active_pickups[i]
		if pk.update_pickup(delta, boat):
			pickup_pool.release(pk)
			_active_pickups.remove_at(i)
		i -= 1

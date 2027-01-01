class_name ObstacleController
extends Node3D
## Pooled hazard controller handling all 8 Amazon hazards:
## Floating logs, jagged rocks, wooden bridges, whirlpools, waterfall stunt ramps,
## patrolling river barges, lunging caimans, and jumping river fish.

var obstacle_type: int = GameConstants.ObstacleType.JAGGED_ROCK
var base_x: float = 0.0
var river_half_width: float = 14.0
var wave_field: WaveField
var _visual_root: Node3D
var _body: StaticBody3D
var _col: CollisionShape3D
var _near_miss_awarded: bool = false
var _anim_phase: float = 0.0
var _patrol_dir: float = 1.0
var _cached_visuals: Dictionary = {}

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "HazardBody"
	_body.add_to_group("hazard")
	_body.collision_layer = GameConstants.LAYER_OBSTACLE
	_body.collision_mask = GameConstants.LAYER_BOAT
	_col = CollisionShape3D.new()
	_body.add_child(_col)
	add_child(_body)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

func configure(type: int, world_pos: Vector3, half_w: float, wf: WaveField, seed_val: float) -> void:
	obstacle_type = type
	position = world_pos
	base_x = world_pos.x
	river_half_width = half_w
	wave_field = wf
	_near_miss_awarded = false
	_anim_phase = seed_val * 6.283
	_patrol_dir = 1.0 if fmod(seed_val, 2.0) > 1.0 else -1.0

	# Hide all cached visuals and reuse the matching mesh (ZERO runtime instantiation!)
	for k: Variant in _cached_visuals.keys():
		(_cached_visuals[k] as Node3D).visible = false
	if not _cached_visuals.has(type):
		var v: Node3D = _build_visual_for_type(type)
		_visual_root.add_child(v)
		_cached_visuals[type] = v
	(_cached_visuals[type] as Node3D).visible = true

	_configure_collider(type)

func _build_visual_for_type(type: int) -> Node3D:
	match type:
		GameConstants.ObstacleType.FLOATING_LOG: return ProceduralMeshFactory.build_log_obstacle()
		GameConstants.ObstacleType.JAGGED_ROCK: return ProceduralMeshFactory.build_rock_obstacle()
		GameConstants.ObstacleType.WOODEN_BRIDGE: return ProceduralMeshFactory.build_bridge_obstacle()
		GameConstants.ObstacleType.WHIRLPOOL: return ProceduralMeshFactory.build_whirlpool_visual()
		GameConstants.ObstacleType.WATERFALL_RAMP: return ProceduralMeshFactory.build_ramp_visual()
		GameConstants.ObstacleType.PATROL_BARGE: return ProceduralMeshFactory.build_barge_visual()
		GameConstants.ObstacleType.CAIMAN: return ProceduralMeshFactory.build_caiman_visual()
		_: return ProceduralMeshFactory.build_fish_visual()

func _configure_collider(type: int) -> void:
	# Primitive colliders only (never MeshColliders!)
	_body.collision_layer = GameConstants.LAYER_OBSTACLE
	_col.disabled = false
	match type:
		GameConstants.ObstacleType.FLOATING_LOG:
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(5.8, 1.3, 1.4)
			_col.shape = box
			_col.position = Vector3(0.0, 0.45, 0.0)
		GameConstants.ObstacleType.JAGGED_ROCK:
			var sph: SphereShape3D = SphereShape3D.new()
			sph.radius = 2.0
			_col.shape = sph
			_col.position = Vector3(0.0, 0.75, 0.0)
		GameConstants.ObstacleType.WOODEN_BRIDGE:
			# Pillars flank safe center lane; single box collider offset wouldn't cover both, so bridge relies on visual/trigger check
			_col.disabled = true
		GameConstants.ObstacleType.WHIRLPOOL, GameConstants.ObstacleType.WATERFALL_RAMP:
			_col.disabled = true
		GameConstants.ObstacleType.PATROL_BARGE:
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(5.2, 2.2, 8.8)
			_col.shape = box
			_col.position = Vector3(0.0, 1.0, 0.0)
		GameConstants.ObstacleType.CAIMAN:
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(1.5, 1.0, 4.6)
			_col.shape = box
			_col.position = Vector3(0.0, 0.35, 0.0)
		_:
			var sph: SphereShape3D = SphereShape3D.new()
			sph.radius = 0.85
			_col.shape = sph
			_col.position = Vector3(0.0, 0.8, 0.0)

func update_hazard(delta: float, boat: BoatController) -> void:
	if not visible or wave_field == null:
		return
	_anim_phase += delta
	var wy: float = wave_field.sample_height(position.x, position.z)

	match obstacle_type:
		GameConstants.ObstacleType.FLOATING_LOG:
			position.y = wy * 0.85
			_visual_root.rotation.z = sin(_anim_phase * 1.4) * 0.06
		GameConstants.ObstacleType.WHIRLPOOL:
			position.y = wy + 0.05
			_visual_root.rotation.y += delta * 2.6
			if boat != null:
				var dx: float = position.x - boat.global_position.x
				var dz: float = position.z - boat.global_position.z
				var dist_sq: float = dx * dx + dz * dz
				if dist_sq < 68.0 and dist_sq > 0.5:
					var dist: float = sqrt(dist_sq)
					var pull: float = (1.0 - dist / 8.25) * 14.0
					boat.set_whirlpool_pull(Vector3((dx / dist) * pull, 0.0, (dz / dist) * pull * 0.5))
		GameConstants.ObstacleType.WATERFALL_RAMP:
			position.y = wy * 0.4
			if boat != null:
				if absf(boat.global_position.x - position.x) < 3.2 and absf(boat.global_position.z - position.z) < 4.5 and boat.global_position.y < 2.4:
					boat.launch_off_ramp(11.8, 8.5)
		GameConstants.ObstacleType.PATROL_BARGE:
			var limit_x: float = maxf(river_half_width - 5.5, 4.0)
			position.x += _patrol_dir * 4.2 * delta
			if absf(position.x) > limit_x:
				_patrol_dir = -_patrol_dir
			position.y = wy * 0.6
		GameConstants.ObstacleType.CAIMAN:
			position.y = wy * 0.9
			position.x = base_x + sin(_anim_phase * 1.2) * 3.8
			_visual_root.rotation.y = cos(_anim_phase * 1.2) * 0.45
		GameConstants.ObstacleType.JUMPING_FISH:
			var arc: float = sin(_anim_phase * 2.3)
			position.y = wy + maxf(-0.8, arc * 3.8)
			_visual_root.rotation.x = -cos(_anim_phase * 2.3) * 0.9
		GameConstants.ObstacleType.WOODEN_BRIDGE:
			position.y = 0.0
			if boat != null and absf(boat.global_position.z - position.z) < 2.1:
				if absf(boat.global_position.x - (position.x - 5.8)) < 2.0 or absf(boat.global_position.x - (position.x + 5.8)) < 2.0:
					boat._on_body_entered(_body)

	# Near-miss stunt detection
	if not _near_miss_awarded and boat != null and GameState.phase == GameConstants.RunPhase.PLAYING:
		if obstacle_type != GameConstants.ObstacleType.WHIRLPOOL and obstacle_type != GameConstants.ObstacleType.WATERFALL_RAMP and obstacle_type != GameConstants.ObstacleType.WOODEN_BRIDGE:
			var d_z: float = boat.global_position.z - position.z
			if d_z < -0.5 and d_z > -4.0:
				var d_x: float = absf(boat.global_position.x - position.x)
				if d_x > 2.0 and d_x <= GameConstants.NEAR_MISS_DISTANCE:
					_near_miss_awarded = true
					boat.register_near_miss_if_ready()

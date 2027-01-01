class_name PickupController
extends Node3D
## Pooled collectible controller for Coins, Nitro Canisters, Shield, Magnet,
## Score Multiplier (2x/4x), and Temple Relics with magnetic attraction.

var pickup_type: int = GameConstants.PickupType.COIN
var wave_field: WaveField
var _visual_root: Node3D
var _cached_visuals: Dictionary = {}
var _spin_phase: float = 0.0
var _collected: bool = false

func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "PickupVisual"
	add_child(_visual_root)

func configure(type: int, world_pos: Vector3, wf: WaveField, phase: float = 0.0) -> void:
	pickup_type = type
	position = world_pos
	wave_field = wf
	_spin_phase = phase
	_collected = false

	for k: Variant in _cached_visuals.keys():
		(_cached_visuals[k] as Node3D).visible = false
	if not _cached_visuals.has(type):
		var v: Node3D = ProceduralMeshFactory.build_pickup_visual(type)
		_visual_root.add_child(v)
		_cached_visuals[type] = v
	(_cached_visuals[type] as Node3D).visible = true

func update_pickup(delta: float, boat: BoatController) -> bool:
	# Returns true if collected this frame so WorldStreamer can return it to the pool.
	if not visible or _collected:
		return false
	_spin_phase += delta
	_visual_root.rotation.y += delta * (3.2 if pickup_type == GameConstants.PickupType.COIN else 2.2)
	var wy: float = wave_field.sample_height(position.x, position.z) if wave_field != null else 0.0
	position.y = wy + sin(_spin_phase * 3.0) * 0.25

	if boat == null or GameState.phase != GameConstants.RunPhase.PLAYING:
		return false

	var dx: float = boat.global_position.x - position.x
	var dz: float = boat.global_position.z - position.z
	var dist_sq: float = dx * dx + dz * dz

	# Coin Magnet attraction
	if pickup_type == GameConstants.PickupType.COIN and GameState.run_magnet_timer > 0.0:
		if dist_sq < GameConstants.MAGNET_RADIUS * GameConstants.MAGNET_RADIUS:
			var pull_t: float = clampf(delta * 12.0, 0.0, 1.0)
			position.x = lerpf(position.x, boat.global_position.x, pull_t)
			position.z = lerpf(position.z, boat.global_position.z, pull_t)
			dx = boat.global_position.x - position.x
			dz = boat.global_position.z - position.z
			dist_sq = dx * dx + dz * dz

	if dist_sq <= 7.2:
		_collected = true
		_grant_effect()
		return true
	return false

func _grant_effect() -> void:
	match pickup_type:
		GameConstants.PickupType.COIN:
			GameState.add_coin(1)
			HapticManager.pulse_coin()
			AudioManager.play_sfx("coin", -4.0, 0.96 + fmod(_spin_phase, 0.25))
		GameConstants.PickupType.NITRO:
			GameState.add_nitro(38.0)
			HapticManager.pulse_coin()
			AudioManager.play_sfx("powerup", -2.0, 1.1)
		GameConstants.PickupType.SHIELD:
			GameState.activate_shield()
			HapticManager.pulse_coin()
			AudioManager.play_sfx("powerup", -1.5, 0.95)
		GameConstants.PickupType.MAGNET:
			GameState.activate_magnet()
			HapticManager.pulse_coin()
			AudioManager.play_sfx("powerup", -1.5, 1.2)
		GameConstants.PickupType.SCORE_MULTIPLIER:
			GameState.activate_multiplier()
			HapticManager.pulse_coin()
			AudioManager.play_sfx("powerup", -1.0, 1.35)
		GameConstants.PickupType.RELIC:
			GameState.add_relic()
			HapticManager.pulse_jump()
			AudioManager.play_sfx("relic", 0.0, 1.0)

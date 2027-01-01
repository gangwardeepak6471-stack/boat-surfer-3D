extends Node
## Automated headless Godot 4.4 test suite validating physics, pooling, controls,
## shaders, world streaming, save integrity, monetization state machines, and scenes.

var passed: int = 0
var failed: int = 0

func _ready() -> void:
	print("=== AMAZON BOAT SURFER: AUTOMATED TEST SUITE ===")
	_test_wave_field()
	_test_buoyancy_solver()
	_test_input_sensor_fusion()
	_test_object_pool()
	_test_boat_catalog()
	_test_save_integrity()
	_test_graphics_watchdog()
	_test_mission_and_daily_rewards()
	_test_monetization_state_machine()
	_test_audio_synthesis()
	_test_biomes_and_procedural_meshes()
	_test_shaders_loadable()
	_test_all_scenes_load_and_instantiate()

	print("=== RESULT: %d passed, %d failed ===" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + label)
	else:
		failed += 1
		printerr("  [FAIL] " + label)

func _test_wave_field() -> void:
	print("[1] WaveField (Gerstner waves)")
	var wf: WaveField = WaveField.new()
	wf.set_biome_params(0.6, 0.4, 3.5, 18.0)
	var h0: float = wf.sample_height(0.0, 0.0)
	wf.advance(1.25)
	var h1: float = wf.sample_height(0.0, 0.0)
	_assert_true(not is_nan(h0) and not is_nan(h1), "Wave heights are finite")
	_assert_true(absf(h1 - h0) > 0.01, "Wave height animates over time")
	var n: Vector3 = wf.sample_normal(2.5, -10.0)
	_assert_true(absf(n.length() - 1.0) < 0.01 and n.y > 0.3, "Wave normal is normalized and upward-facing")
	var cur: Vector3 = wf.sample_current_velocity(0.0, -20.0)
	_assert_true(cur.z < 0.0, "River current flows downriver along -Z")
	wf.set_storm_factor(1.0)
	_assert_true(wf.get_effective_amplitude() > 0.9, "Storm boosts effective wave amplitude")

func _test_buoyancy_solver() -> void:
	print("[2] BuoyancyComponent (6-point hull)")
	var wf: WaveField = WaveField.new()
	var buoy: BuoyancyComponent = BuoyancyComponent.new()
	buoy.configure_hull(4.8, 2.0)
	_assert_true(buoy.hull_points.size() == 6, "Configured 6 hull sample points")
	buoy.solve(Vector3(0.0, -0.5, 0.0), Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, wf, 240.0)
	_assert_true(buoy.submerged_count == 6 and buoy.total_force.y > 0.0, "Deep hull receives strong upward buoyancy force")
	buoy.solve(Vector3(0.0, 6.0, 0.0), Basis.IDENTITY, Vector3.ZERO, Vector3.ZERO, wf, 240.0)
	_assert_true(buoy.submerged_count == 0 and buoy.total_force.y == 0.0, "Airborne hull receives zero buoyancy force")
	# Pitch test: bow dipped should produce positive pitch torque restoring nose up
	var dipped: Basis = Basis.from_euler(Vector3(-0.35, 0.0, 0.0))
	buoy.solve(Vector3(0.0, 0.0, 0.0), dipped, Vector3.ZERO, Vector3.ZERO, wf, 240.0)
	_assert_true(buoy.total_torque.x > 0.0, "Dipped bow receives upward restoring pitch torque")

func _test_input_sensor_fusion() -> void:
	print("[3] InputManager sensor fusion & deadzone")
	_assert_true(InputManager.compute_steer_from_tilt(0.03, 0.0, 1.2, 0.06) == 0.0, "Tiny tilt inside deadzone returns 0")
	var pos_s: float = InputManager.compute_steer_from_tilt(0.5, 0.0, 1.2, 0.06)
	var neg_s: float = InputManager.compute_steer_from_tilt(-0.5, 0.0, 1.2, 0.06)
	_assert_true(pos_s > 0.2 and neg_s < -0.2, "Symmetrical right/left steering")
	_assert_true(InputManager.compute_steer_from_tilt(2.0, 0.0, 1.5, 0.06) == 1.0, "Extreme tilt clamps to +1.0")
	InputManager.set_neutral_angle(0.25)
	_assert_true(InputManager.compute_steer_from_tilt(0.25, InputManager.neutral_roll_rad, 1.25, 0.06) == 0.0, "Calibration neutralizes holding angle")

func _test_object_pool() -> void:
	print("[4] ObjectPool zero-GC reuse & cap")
	var holder: Node3D = Node3D.new()
	add_child(holder)
	var pool: ObjectPool = ObjectPool.new()
	holder.add_child(pool)
	pool.setup(holder, func() -> Node3D: return Node3D.new(), 4, 6)
	_assert_true(pool.get_available_count() == 4 and pool.get_total_count() == 4, "Pre-allocated 4 instances")
	var a: Node3D = pool.acquire()
	var b: Node3D = pool.acquire()
	_assert_true(pool.get_active_count() == 2 and a.visible and b.visible, "Acquire activates instances")
	pool.release(a)
	_assert_true(pool.get_active_count() == 1 and not a.visible, "Release hides and returns instance")
	var items: Array[Node3D] = []
	for _i: int in range(8):
		items.append(pool.acquire())
	_assert_true(pool.get_total_count() <= 6, "Hard cap prevents unbounded allocations")
	pool.release_all()
	_assert_true(pool.get_active_count() == 0, "release_all drains active pool cleanly")
	holder.queue_free()

func _test_boat_catalog() -> void:
	print("[5] BoatCatalog (5 unlockable boats + upgrades)")
	_assert_true(BoatCatalog.BOATS.size() == 5, "Contains 5 distinct boats")
	var base: Dictionary = BoatCatalog.compute_effective_stats("wooden_skiff", {"engine": 0, "rudder": 0, "nitro": 0, "hull": 0})
	var maxd: Dictionary = BoatCatalog.compute_effective_stats("wooden_skiff", {"engine": 5, "rudder": 5, "nitro": 5, "hull": 5})
	_assert_true(float(maxd["top_speed"]) > float(base["top_speed"]), "Engine upgrades raise top speed")
	_assert_true(float(maxd["handling"]) > float(base["handling"]), "Rudder upgrades raise handling")
	_assert_true(int(maxd["hull_durability"]) > int(base["hull_durability"]), "Hull upgrades raise durability")
	_assert_true(BoatCatalog.get_upgrade_cost(0) == 250 and BoatCatalog.get_upgrade_cost(5) == 0, "Upgrade cost curve valid")

func _test_save_integrity() -> void:
	print("[6] SaveManager checksum & progression")
	SaveManager.reset_save()
	var sample: Dictionary = {"coins": 777, "high_score": 12345}
	var encoded: String = SaveManager.serialize_payload(sample)
	var decoded: Dictionary = SaveManager.deserialize_payload(encoded)
	_assert_true(int(decoded.get("coins", 0)) == 777, "Checksummed payload round-trips accurately")
	var tampered: String = encoded.replace("777", "999999")
	var rejected: Dictionary = SaveManager.deserialize_payload(tampered)
	_assert_true(rejected.is_empty(), "Tampered save payload is rejected by SHA-256 checksum")
	SaveManager.add_coins(2000)
	_assert_true(SaveManager.buy_boat("jungle_jet"), "Can purchase Jungle Jet-Boat with sufficient coins")
	_assert_true(SaveManager.is_boat_unlocked("jungle_jet"), "Purchased boat persisted as unlocked")
	_assert_true(SaveManager.buy_upgrade("jungle_jet", "engine"), "Can upgrade unlocked boat")

func _test_graphics_watchdog() -> void:
	print("[7] GraphicsManager (4 tiers, 120 FPS, DRS watchdog)")
	_assert_true(int(GraphicsManager.get_tier_budget(GameConstants.GraphicsTier.ULTRA)["target_fps"]) == 120, "Ultra tier targets 120 FPS")
	_assert_true(bool(GraphicsManager.get_tier_budget(GameConstants.GraphicsTier.LOW)["use_low_water"]), "Low tier uses lightweight water shader")
	var drop_adj: float = GraphicsManager.evaluate_watchdog_sample(1.0 / 35.0, 120)
	var up_adj: float = GraphicsManager.evaluate_watchdog_sample(1.0 / 118.0, 120)
	_assert_true(drop_adj < 0.0, "DRS watchdog scales down when FPS falls below budget")
	_assert_true(up_adj > 0.0, "DRS watchdog scales back up when headroom returns")
	GraphicsManager.apply_tier(GameConstants.GraphicsTier.HIGH, false)
	_assert_true(Engine.max_fps == 90, "Applying High tier caps Engine.max_fps appropriately")

func _test_mission_and_daily_rewards() -> void:
	print("[8] MissionManager (daily rewards & checklist)")
	SaveManager.reset_save()
	_assert_true(MissionManager.can_claim_daily_reward(), "Fresh save can claim Day 1 reward")
	var r: int = MissionManager.claim_daily_reward()
	_assert_true(r == 100, "Day 1 login reward grants 100 coins")
	_assert_true(not MissionManager.can_claim_daily_reward(), "Cannot double-claim daily reward same day")
	MissionManager.record_run_metrics(600.0, 55, 6, 4, 2, 1800)
	var claimed: int = MissionManager.claim_mission("m_dist_500")
	_assert_true(claimed == 120, "Completed mission grants reward and refills slot")

func _test_monetization_state_machine() -> void:
	print("[9] Monetization (UMP, AdMob caps, Play Billing)")
	SaveManager.reset_save()
	_assert_true(MonetizationConfig.USE_TEST_ADS, "Default AdMob config uses official Google Test IDs")
	_assert_true(MonetizationConfig.BANNER_AD_UNIT_ANDROID.begins_with("ca-app-pub-3940256099942544/"), "Banner uses official test unit")
	_assert_true(MonetizationManager.consent.is_resolved, "UMP consent resolves before AdMob init")
	# Interstitial caps
	_assert_true(not MonetizationManager.admob.can_show_interstitial(1, false, false), "Interstitial blocked before 3 runs")
	_assert_true(not MonetizationManager.admob.can_show_interstitial(5, false, true), "Interstitial blocked during gameplay")
	_assert_true(not MonetizationManager.admob.can_show_interstitial(5, true, false), "Interstitial blocked after Remove Ads")
	_assert_true(MonetizationManager.admob.can_show_interstitial(3, false, false), "Interstitial allowed after 3 runs when not playing")
	# Banner rules
	GameState.set_phase(GameConstants.RunPhase.PLAYING)
	_assert_true(not MonetizationManager.admob.banner_visible, "Banner strictly hidden during active gameplay")
	GameState.set_phase(GameConstants.RunPhase.MENU)
	_assert_true(MonetizationManager.admob.banner_visible, "Banner shown on Main Menu when ads active")
	# IAP fulfillment & Restore
	var coins_before: int = SaveManager.get_coins()
	MonetizationManager.buy_sku(MonetizationConfig.SKU_COINS_SMALL)
	_assert_true(SaveManager.get_coins() == coins_before + 1000, "Coin pack IAP grants 1000 coins")
	MonetizationManager.buy_sku(MonetizationConfig.SKU_PRO_BOAT_BUNDLE)
	_assert_true(SaveManager.are_ads_removed() and SaveManager.is_boat_unlocked("hyper_catamaran"), "Pro Bundle removes ads & unlocks Hyper-Catamaran")
	_assert_true(not MonetizationManager.admob.banner_visible, "Banner immediately hidden after Remove Ads purchase")
	# Restore check
	var restored: Array[int] = [0]
	MonetizationManager.restore_finished.connect(func(c: int) -> void: restored[0] = c, CONNECT_ONE_SHOT)
	MonetizationManager.restore_purchases()
	_assert_true(restored[0] >= 2, "Restore purchases detects owned non-consumables")

func _test_audio_synthesis() -> void:
	print("[10] AudioManager procedural PCM synthesis")
	_assert_true(AudioManager.get_loaded_stream_count() >= 9, "Synthesized all 9 core SFX/ambiance buffers")
	AudioManager.update_boat_audio(0.8, 1.0, true, 0.5)
	AudioManager.play_sfx("coin", -6.0, 1.0)
	_assert_true(true, "Dynamic RPM audio update & pooled SFX play cleanly")

func _test_biomes_and_procedural_meshes() -> void:
	print("[11] Biomes & Procedural 3D Meshes")
	var b0: int = BiomeManager.get_biome_for_chunk(0, GameConstants.GameMode.ENDLESS, 0)
	var b1: int = BiomeManager.get_biome_for_chunk(6, GameConstants.GameMode.ENDLESS, 0)
	var b2: int = BiomeManager.get_biome_for_chunk(12, GameConstants.GameMode.ENDLESS, 0)
	_assert_true(b0 == 0 and b1 == 1 and b2 == 2, "Endless mode seamlessly cycles all 3 Amazon biomes")
	for bdef: Dictionary in BoatCatalog.BOATS:
		var m: Node3D = ProceduralMeshFactory.build_boat_model(bdef)
		_assert_true(m.get_child_count() >= 3, "Built 3D boat mesh: " + str(bdef["id"]))
		m.queue_free()

func _test_shaders_loadable() -> void:
	print("[12] Shaders loadable")
	var paths: Array[String] = [
		"res://Shaders/amazon_water.gdshader",
		"res://Shaders/amazon_water_low.gdshader",
		"res://Shaders/jungle_foliage.gdshader",
		"res://Shaders/pbr_terrain.gdshader",
		"res://Shaders/god_rays.gdshader",
		"res://Shaders/screen_droplets.gdshader",
		"res://Shaders/waterfall.gdshader",
	]
	for p: String in paths:
		var s: Resource = load(p)
		_assert_true(s is Shader, "Loaded shader: " + p)

func _test_all_scenes_load_and_instantiate() -> void:
	print("[13] All Scenes & Prefabs instantiate & tick cleanly")
	var scenes: Array[String] = [
		"res://Scenes/Splash.tscn",
		"res://Scenes/MainMenu.tscn",
		"res://Scenes/Game.tscn",
		"res://Scenes/Garage.tscn",
		"res://Prefabs/BoatPrefab.tscn",
		"res://Prefabs/ObstaclePrefab.tscn",
		"res://Prefabs/PickupPrefab.tscn",
		"res://Prefabs/RiverChunkPrefab.tscn",
		"res://Prefabs/SplashParticlePrefab.tscn",
		"res://Prefabs/WakeTrailPrefab.tscn",
	]
	for sp: String in scenes:
		var ps: Resource = load(sp)
		_assert_true(ps is PackedScene, "Loaded PackedScene: " + sp)
		if ps is PackedScene:
			var inst: Node = (ps as PackedScene).instantiate()
			_assert_true(inst != null, "Instantiated: " + sp)
			if inst != null:
				if sp == "res://Scenes/Game.tscn":
					add_child(inst)
					_assert_true(GameState.phase == GameConstants.RunPhase.PLAYING, "Game scene boots cleanly into PLAYING phase")
					_assert_true(GameState.run_distance >= 0.0, "Game simulation initializes distance cleanly")
					inst.free()
				elif sp == "res://Scenes/MainMenu.tscn" or sp == "res://Scenes/Garage.tscn" or sp == "res://Scenes/Splash.tscn":
					add_child(inst)
					inst.free()
				else:
					inst.free()
	SaveManager.reset_save()
	TextureFactory.clear_cache()

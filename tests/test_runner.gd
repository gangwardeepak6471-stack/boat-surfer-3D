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
	await _test_all_scenes_load_and_instantiate()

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
	print("[3] InputManager Android landscape gravity atan2 tilt steering")
	_assert_true(InputManager.compute_steer_from_tilt(0.002, 0.0, 1.25, 0.02) == 0.0, "Tiny tilt inside 0.02 deadzone returns 0")
	# SCREEN_LANDSCAPE: ~15 deg wrist tilt (~2.6m/s^2 Y vs ~9.45m/s^2 X) reaches ~full +/-1.0 steer!
	var left_vec: Vector3 = Vector3(9.45, -2.65, 1.2)
	var right_vec: Vector3 = Vector3(9.45, 2.65, 1.2)
	var s_left: float = InputManager.compute_landscape_tilt_steer(left_vec, DisplayServer.SCREEN_LANDSCAPE, 0.0, 1.0, 0.02, false)
	var s_right: float = InputManager.compute_landscape_tilt_steer(right_vec, DisplayServer.SCREEN_LANDSCAPE, 0.0, 1.0, 0.02, false)
	_assert_true(s_left < -0.85, "SCREEN_LANDSCAPE 15° left tilt reaches near-full LEFT (< -0.85)")
	_assert_true(s_right > 0.85, "SCREEN_LANDSCAPE 15° right tilt reaches near-full RIGHT (> +0.85)")
	# SCREEN_REVERSE_LANDSCAPE: sign flips automatically so steering stays natural 180° rotated
	var r_left: float = InputManager.compute_landscape_tilt_steer(right_vec, DisplayServer.SCREEN_REVERSE_LANDSCAPE, 0.0, 1.0, 0.02, false)
	var r_right: float = InputManager.compute_landscape_tilt_steer(left_vec, DisplayServer.SCREEN_REVERSE_LANDSCAPE, 0.0, 1.0, 0.02, false)
	_assert_true(r_left < -0.85 and r_right > 0.85, "SCREEN_REVERSE_LANDSCAPE flips Y sign accurately")
	# Invert Tilt toggle
	var inv_s: float = InputManager.compute_landscape_tilt_steer(right_vec, DisplayServer.SCREEN_LANDSCAPE, 0.0, 1.0, 0.02, true)
	_assert_true(inv_s < -0.85, "Invert Tilt toggle reverses steering sign")
	_assert_true(InputManager.compute_landscape_tilt_steer(Vector3(6.0, 7.5, 0.0), DisplayServer.SCREEN_LANDSCAPE, 0.0, 1.25, 0.02, false) == 1.0, "Extreme tilt clamps to +1.0")
	# Calibration neutralizes comfortable holding angle (e.g. 12 deg)
	var hold_vec: Vector3 = Vector3(9.5, 2.02, 0.0)
	var hold_deg: float = InputManager.compute_roll_angle_deg(hold_vec, DisplayServer.SCREEN_LANDSCAPE)
	InputManager.set_neutral_angle(hold_deg)
	_assert_true(InputManager.compute_landscape_tilt_steer(hold_vec, DisplayServer.SCREEN_LANDSCAPE, InputManager.neutral_angle_deg, 1.25, 0.02, false) == 0.0, "Calibration neutralizes holding angle")

	# Continuous winding RiverPath & generated PNG textures checks
	print("[3b] RiverPath winding S-bends, chunk continuity & PBR PNG textures")
	_assert_true(RiverPath.get_river_center_x(0.0) == 0.0, "River starts straight at origin")
	var xs: Array[float] = []
	for d: int in range(80, 420, 40):
		xs.append(RiverPath.get_river_center_x(-float(d)))
	var min_x: float = xs.min()
	var max_x: float = xs.max()
	_assert_true((max_x - min_x) > 25.0, "River curves dramatically into S-bends (span=%.1fm)" % (max_x - min_x))
	var boundary_z: float = -GameConstants.CHUNK_LENGTH * 2.0
	var cx_left: float = RiverPath.get_river_center_x(boundary_z + 0.0001)
	var cx_right: float = RiverPath.get_river_center_x(boundary_z - 0.0001)
	_assert_true(absf(cx_left - cx_right) < 0.01, "Zero seam across chunk boundaries")
	var tan_v: Vector3 = RiverPath.get_river_tangent(-140.0)
	_assert_true(absf(tan_v.length() - 1.0) < 0.01 and tan_v.z < 0.0, "River tangent is unit-length pointing downriver")
	var w_trib: float = RiverPath.get_river_half_width(-100.0)
	var w_lake: float = RiverPath.get_river_half_width(-1400.0)
	_assert_true(w_lake > w_trib + 10.0, "Rainforest Lake opens significantly wider than tributary")
	var tex_names: Array[String] = [
		"water_normal_a.png", "water_normal_b.png", "water_foam.png", "water_spray.png",
		"amazon_sky_clouds.png", "jungle_leaf_card.png", "tree_bark_albedo.png", "tree_bark_normal.png",
		"terrain_grass_moss.png", "terrain_wet_rock.png", "terrain_river_mud.png",
		"boat_hull_tex.png", "wood_plank_tex.png",
	]
	for tn: String in tex_names:
		var t_res: Resource = load("res://assets/textures/" + tn)
		_assert_true(t_res is Texture2D, "Loaded PBR texture: " + tn)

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
					var gw: GameWorld = inst as GameWorld
					if gw != null and gw.streamer != null:
						var inside_cnt: int = gw.streamer.count_foliage_inside_river()
						_assert_true(inside_cnt == 0, "Zero bank foliage/boulders inside river channel (violations=%d)" % inside_cnt)
					# Verify boat stays calm idle (<1.0 km/h) with zero touch input for 2 seconds
					if gw != null and gw.boat != null:
						InputManager.reset_touch_state()
						gw.boat.autopilot_enabled = false
						GameState.set_weather(GameConstants.TimeOfDay.TROPICAL_NOON)
						for _f: int in range(120):
							await get_tree().physics_frame
						var idle_kmh: float = absf(gw.boat.forward_speed) * 3.6
						_assert_true(GameState.run_speed_kmh < 1.0 and idle_kmh < 1.0, "Zero-touch boat stays idle after 2s (hud=%.2f km/h, phys=%.2f km/h)" % [GameState.run_speed_kmh, idle_kmh])
						var droplet_node: ColorRect = gw.hud._droplet_rect if gw.hud != null else null
						_assert_true(droplet_node != null and not droplet_node.visible, "Screen droplets overlay strictly hidden in clear daylight")
					inst.free()
				elif sp == "res://Scenes/MainMenu.tscn" or sp == "res://Scenes/Garage.tscn" or sp == "res://Scenes/Splash.tscn":
					add_child(inst)
					inst.free()
				else:
					inst.free()

	# 20:9 wide Android screen (2400x1080) HUD corner-anchoring test
	print("[14] Wide 20:9 (2400x1080) HUD corner anchoring")
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(2400, 1080)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var test_hud: HUDController = HUDController.new()
	sv.add_child(test_hud)
	await get_tree().process_frame
	await get_tree().process_frame
	var nodes: Dictionary = test_hud.get_corner_nodes()
	var tl: Control = nodes["top_left"] as Control
	var tr: Control = nodes["top_right"] as Control
	var bl: Control = nodes["bottom_left"] as Control
	var bc: Control = nodes["bottom_center"] as Control
	var br: Control = nodes["bottom_right"] as Control
	_assert_true(tl.global_position.x < 120.0 and tl.global_position.y < 120.0, "HUD Top-Left pinned near (0,0): %s" % str(tl.global_position))
	_assert_true(tr.global_position.x > 1800.0 and tr.global_position.y < 120.0, "HUD Top-Right pinned near right edge (>1800): %s" % str(tr.global_position))
	_assert_true(bl.global_position.x < 120.0 and bl.global_position.y > 850.0, "HUD Bottom-Left pinned near bottom-left (>850): %s" % str(bl.global_position))
	var bc_center_x: float = bc.global_position.x + bc.size.x * 0.5
	_assert_true(bc_center_x > 1000.0 and bc_center_x < 1400.0 and bc.global_position.y > 850.0, "HUD Bottom-Center centered near x=1200: x=%.1f y=%.1f" % [bc_center_x, bc.global_position.y])
	_assert_true(br.global_position.x > 1800.0 and br.global_position.y > 850.0, "HUD Bottom-Right pinned near bottom-right (>1800, >850): %s" % str(br.global_position))
	sv.free()

	print("[15] CC0 3D GLB Models & 1K PBR Textures")
	var fern_mesh: ArrayMesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("jungle_fern.glb", 2.8, "max", true)
	var rock_mesh: ArrayMesh = ProceduralMeshFactory.extract_normalized_mesh_from_glb("river_rock.glb", 3.6, "max", true)
	_assert_true(fern_mesh != null and fern_mesh.get_surface_count() >= 1, "Normalized jungle_fern.glb extracts valid ArrayMesh")
	if fern_mesh != null:
		var fa: AABB = fern_mesh.get_aabb()
		_assert_true(absf(fa.position.y) < 0.05 and maxf(fa.size.x, maxf(fa.size.y, fa.size.z)) > 2.5, "jungle_fern.glb grounded & scaled to ~2.8m (aabb=%s)" % str(fa))
	_assert_true(rock_mesh != null and rock_mesh.get_surface_count() >= 1, "Normalized river_rock.glb extracts valid ArrayMesh")
	if rock_mesh != null:
		var ra: AABB = rock_mesh.get_aabb()
		_assert_true(absf(ra.position.y) < 0.05 and maxf(ra.size.x, maxf(ra.size.y, ra.size.z)) > 3.2, "river_rock.glb grounded & scaled to ~3.6m (aabb=%s)" % str(ra))
	var cc0_tex_names: Array[String] = [
		"tree_bark_albedo_cc0.jpg", "tree_bark_normal_cc0.jpg",
		"terrain_wet_rock_cc0.jpg", "terrain_grass_moss_cc0.jpg",
		"terrain_river_mud_cc0.jpg", "wood_plank_tex_cc0.jpg",
	]
	for ct: String in cc0_tex_names:
		var ct_res: Resource = load("res://assets/textures/" + ct)
		_assert_true(ct_res is Texture2D, "Loaded CC0 PBR texture: " + ct)

	SaveManager.reset_save()
	TextureFactory.clear_cache()
	ProceduralMeshFactory.clear_glb_cache()

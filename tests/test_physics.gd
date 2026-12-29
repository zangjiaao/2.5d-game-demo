extends Node

var _passed := 0
var _failed := 0


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		push_error("  [FAIL] " + label)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Running Dual-Layer Abyss Open-World Jolt Physics Tests ===")
	await _test_beauty_corner()
	await _test_beauty_corner_tavern_interior()
	await _test_town_overlook_vista_and_elder_ramp()
	await _test_interiors_walking_and_exit_bounds()
	await _test_forest_shrine_ramp_and_abyss_rim_vista()
	await _test_abyss_layer1_sunlit_canyon_and_puzzles()
	await _test_abyss_layer2_inverted_forest_and_beacons()
	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_beauty_corner() -> void:
	print("-- Beauty Corner: stair transitions, retaining wall and perimeter --")
	var demo := preload("res://scenes/overworld/BeautyCornerDemo.tscn").instantiate()
	add_child(demo)
	var player := demo.get_node("Player") as PlayerController
	await get_tree().physics_frame
	var weather := demo.get_node("WeatherController") as Hd2dWeatherController
	_assert(player.step_sound == "stone", "Street uses stone footsteps")
	_assert(weather.ambience.wind.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Wind loops")
	CornerClock.phase = 1.0
	weather._process(0)
	demo._process(0)
	var sun := demo.get_node("OctopathGoldenSun") as DirectionalLight3D
	var afternoon := sun.light_energy
	var window := demo.get_node("PracticalLights/TavernWindowSpill") as OmniLight3D
	_assert(window.light_energy == 0 and not demo._glass.is_empty(), "Daylight switches off window lighting")
	CornerClock.phase = 3.0
	weather._process(0)
	demo._process(0)
	_assert(sun.light_energy < afternoon * 0.2 and window.light_energy > 0, "Night dims sun and lights windows")
	CornerClock.target = 4.0
	weather._process(1.6)
	_assert(is_zero_approx(CornerClock.phase), "Manual time advance wraps to dawn")
	CornerClock.advance(weather.cycle_seconds / 8.0, weather.cycle_seconds)
	_assert(is_equal_approx(CornerClock.phase, 0.5) and CornerClock.daylight > 0.77 and CornerClock.daylight < 1.15, "Automatic cycle interpolates between dawn and afternoon")
	for light_name in ["StreetlampPool", "TavernPorchGlow"]:
		var lamp := demo.get_node("PracticalLights/" + light_name) as FlickerLight
		var expected := 2.4 if light_name == "StreetlampPool" else 2.1
		_assert(is_equal_approx(lamp.base_energy, expected), light_name + " respects authored energy")

	# Exercise the real controller, including floor snap and gravity. Check each tick
	# so recovery to the last safe position cannot turn a fall into a passing test.
	for route in [
		["Ascent", Vector3(3.65, 0.02, 1.4), "move_up", 110, 0.0],
		["Descent", Vector3(3.65, 2.67, -5.7), "move_down", 120, 0.0],
		["West alley", Vector3(-8.1, 0.02, 2.8), "move_up", 170, 0.0],
		["North edge", Vector3(1.8, 2.67, -6.0), "move_up", 130, 2.66],
		["East edge", Vector3(3.65, 2.67, -5.7), "move_right", 90, 2.66],
		["West edge", Vector3(-6.8, 2.67, -5.7), "move_left", 90, 2.66],
		["South edge", Vector3(0, 0.02, 2.4), "move_down", 90, 0.0],
		["Behind tavern", Vector3(3.65, 2.67, -6.1), "move_left", 85, 2.66],
		["Parapet", Vector3(-2.05, 2.67, -6.2), "move_down", 60, 2.66],
		["Left stair wall", Vector3(3.65, 1.54, -2.25), "move_left", 50, 1.4],
		["Right stair wall", Vector3(3.65, 1.54, -2.25), "move_right", 50, 1.4],
	]:
		player.position = route[1]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
		Input.action_press(route[2])
		var safe := true
		for tick in range(route[3]):
			await get_tree().physics_frame
			if player.position.y < float(route[4]) - 0.03 or player.velocity.y < -2.0:
				safe = false
				break
		Input.action_release(route[2])
		var pos := player.position
		match route[0]:
			"Ascent": safe = safe and pos.z < -5.0 and pos.y > 2.63
			"Descent": safe = safe and pos.z > 1.0 and pos.y < 0.03
			"West alley": safe = safe and pos.z < -3.0 and pos.z > -4.6
			"North edge": safe = safe and pos.z > -10.65
			"East edge": safe = safe and pos.x < 5.85
			"West edge": safe = safe and pos.x > -8.55
			"South edge": safe = safe and pos.z > 4.8 and pos.z < 5.35
			"Behind tavern": safe = safe and pos.x < -2.4
			"Parapet": safe = safe and pos.z < -4.7
		_assert(safe, "%s stays on the playable surface (pos=%s)" % [route[0], pos])
	demo.queue_free()
	await get_tree().process_frame


func _test_beauty_corner_tavern_interior() -> void:
	print("-- Beauty Corner Dual-Floor Tavern (Scheme C): 1F, continuous stairs, dynamic floor vis, 2F rooms & East balcony --")
	var room := preload("res://scenes/overworld/BeautyCornerTavernInterior.tscn").instantiate()
	add_child(room)
	var player := room.get_node("Player") as PlayerController
	var floor_vis := room.get_node_or_null("FloorVisibilityController") as FloorVisibilityController
	var f2_root := room.get_node_or_null("Architecture/Floor2") as Node3D
	await get_tree().physics_frame
	await get_tree().process_frame

	var weather := room.get_node("WeatherController") as Hd2dWeatherController
	var sound := weather.ambience
	weather.set_weather_preset(Hd2dWeatherController.Preset.RAINY_DUSK, true)
	sound._process(0.5)
	_assert(player.step_sound == "wood" and sound.fire.volume_linear > 0, "Tavern uses wood steps and fire")
	_assert(sound.sheltered.volume_linear > 0 and sound.rain.volume_linear < 0.001, "Indoor rain is filtered")
	var shaft := room.get_node("WindowShaftLights/ShaftF1_WestN") as SpotLight3D
	var morning := shaft.light_energy
	CornerClock.phase = 3.0
	weather._process(0)
	_assert(shaft.light_energy < morning * 0.2, "Tavern shafts dim at night even in rain")
	CornerClock.phase = 0.0
	weather._process(0)
	weather.set_weather_preset(Hd2dWeatherController.Preset.SUNNY_BREEZE, true)

	var exit_door := room.get_node_or_null("TavernExitDoorPortal") as BeautyCornerDoorLink
	_assert(exit_door != null and exit_door.target_scene_path.ends_with("BeautyCornerDemo.tscn"), "Tavern interior links cleanly back to BeautyCornerDemo")
	_assert(floor_vis != null and f2_root != null, "Dual-floor interior has FloorVisibilityController & Architecture/Floor2")
	_assert(floor_vis.current_floor2_opacity <= 0.05 and not f2_root.visible, "Floor 2 is completely hidden when player is on Floor 1")

	# 1. Floor 1 grounded walking routes (NW bar, NE fireplace aligned with exterior chimney, West wall, South exit)
	for route in [
		["1F Walk to NE Hearth", Vector3(2.5, 0.02, 0.8), "move_up", 75, 0.0],
		["1F Walk to NW Bar",    Vector3(-2.5, 0.02, 0.4), "move_up", 70, 0.0],
		["1F Walk to West Wall", Vector3(-1.5, 0.02, -0.5), "move_left", 130, 0.0],
		["1F Walk to South Exit", Vector3(0.0, 0.02, 2.5), "move_down", 90, 0.0],
	]:
		player.position = route[1]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
		Input.action_press(route[2])
		var safe := true
		for _t in range(route[3]):
			await get_tree().physics_frame
			if player.position.y < float(route[4]) - 0.04 or player.velocity.y < -2.0:
				safe = false
				break
		Input.action_release(route[2])
		var pos := player.position
		safe = safe and absf(pos.x) < 7.25 and pos.z > -4.95 and pos.z < 5.05
		_assert(safe, "Interior %s stays grounded & bounded (pos=%s)" % [route[0], pos])

	# 2. Continuous zero-cutscene climb UP East staircase (Y=0.0 -> Y=3.20) + dynamic Floor 2 reveal!
	player.position = Vector3(6.38, 0.02, 3.05)
	player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	Input.action_press("move_up")
	var climb_ok := true
	for _t in range(135):
		await get_tree().physics_frame
		if player.velocity.y < -2.5 or player.position.y < -0.05:
			climb_ok = false
			break
	Input.action_release("move_up")
	floor_vis.force_sync_now()
	var f2_npc := room.get_node_or_null("Architecture/Floor2/InnGuestApothecary") as Node3D
	_assert(climb_ok and player.position.y >= 3.12 and player.position.z < -2.9, "Player climbs continuously from 1F to 2F top landing (pos=%s)" % player.position)
	_assert(floor_vis.current_floor2_opacity >= 0.98 and f2_root.visible, "Floor 2 smoothly becomes fully visible upstairs (op=%.2f)" % floor_vis.current_floor2_opacity)
	_assert(f2_npc != null and f2_npc.visible, "2F NPC is visible once Floor 2 is solid")

	# 3. Mid-staircase turnaround: walk halfway down stairs and continue down to 1F -> Floor 2 hides cleanly!
	player.position = Vector3(6.38, 1.65, -0.15)
	player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	floor_vis.force_sync_now()
	var mid_op := floor_vis.current_floor2_opacity
	_assert(mid_op > 0.10 and mid_op < 0.90, "Mid-staircase produces partial Bayer transition opacity (op=%.2f)" % mid_op)
	_assert(f2_npc != null and not f2_npc.visible, "2F NPC stays hidden mid-staircase so it never floats above faint floor (op=%.2f)" % mid_op)
	Input.action_press("move_down")
	var desc_ok := true
	for _t in range(95):
		await get_tree().physics_frame
		if player.position.y < -0.05:
			desc_ok = false
			break
	Input.action_release("move_down")
	floor_vis.force_sync_now()
	_assert(desc_ok and player.position.y < 0.15 and floor_vis.current_floor2_opacity <= 0.05 and not f2_root.visible, "Turning back down stairs returns to 1F and hides Floor 2 (pos=%s)" % player.position)

	# 4. Floor 2 Guest Rooms, Stairwell Guard & ZERO-TELEPORT Walk from Corridor through Wide Balcony Foyer onto East Balcony!
	for f2_test in [
		["2F Enter West Guest Suite",     Vector3(-4.05, 3.22, -0.40), "move_up",    65, -1.80, -7.25, 7.25, "z_lt"],
		["2F Enter East Chimney Room",    Vector3( 1.32, 3.22, -0.40), "move_up",    65, -1.80, -7.25, 7.25, "z_lt"],
		["2F Stairwell Banister Guard",   Vector3( 4.65, 3.22,  0.50), "move_right", 65,  5.35, -7.25, 5.45, "x_lt"],
		["2F Walk Corridor->East Balcony",Vector3( 4.20, 3.22,  3.65), "move_right",110,  8.60,  4.00, 10.15, "x_gt"],
		["2F East Balcony Rail Guard",    Vector3( 8.60, 3.22,  2.20), "move_right", 75, 10.15,  7.30, 10.15, "x_lt"],
		["2F Balcony North Rail Guard",   Vector3( 8.80, 3.22,  1.20), "move_up",    75, -0.75,  7.30, 10.15, "z_gt"],
	]:
		player.position = f2_test[1]
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
		Input.action_press(f2_test[2])
		var ok := true
		for _t in range(int(f2_test[3])):
			await get_tree().physics_frame
			if player.position.y < 3.10 or player.velocity.y < -2.0:
				ok = false
				break
		Input.action_release(f2_test[2])
		var pos := player.position
		var check_mode: String = f2_test[7]
		var target_v: float = float(f2_test[4])
		if check_mode == "z_lt":
			ok = ok and pos.z < target_v
		elif check_mode == "z_gt":
			ok = ok and pos.z > target_v
		elif check_mode == "x_gt":
			ok = ok and pos.x > target_v
		elif check_mode == "x_lt":
			ok = ok and pos.x < target_v
		ok = ok and pos.x >= float(f2_test[5]) and pos.x <= float(f2_test[6])
		_assert(ok, "%s stays on 2F safely (pos=%s)" % [f2_test[0], pos])

	room.queue_free()
	await get_tree().process_frame


func _test_town_overlook_vista_and_elder_ramp() -> void:
	print("-- TapNow-Blueprint Route B Orth City: 3 Stairs, Arch Bridge, East Wharf Anti-Fall & SW TownGate --")
	var town: OverworldZone = (load("res://scenes/overworld/AbyssEdgeTown.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(town)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	town.place_party_at_spawn("town_hearth", party)
	town.sync_world_from_party(party)
	_assert(not town.follower.visible, "CompanionFollower hidden before recruiting")
	party.recruit_companion(load("res://data/combatants/eira.tres"))
	town.sync_world_from_party(party)
	_assert(town.follower.visible, "CompanionFollower appears after recruiting")

	var player := town.player
	player.control_enabled = false

	# 1. Climb Central Grand Staircase: Lower Market (Y=0.0, X=-4.8, Z=+7.4) -> Middle Guild Promenade (Y=+3.6, Z=-1.5)
	player.global_position = Vector3(-4.8, 0.12, 7.4)
	await get_tree().physics_frame
	for _i in range(160):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < -0.6 and player.global_position.y >= 3.50, "Player climbs Central Grand Stairs to Middle Guild Promenade (pos=%s)" % str(player.global_position))

	# 2. Climb West Tavern Staircase: Lower Forge Alley (Y=0.0, X=-16.6, Z=+9.4) -> West Tavern Terrace (Y=+3.6, Z=+0.5)
	player.global_position = Vector3(-16.6, 0.12, 9.4)
	await get_tree().physics_frame
	for _i in range(160):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < 1.2 and player.global_position.y >= 3.50, "Player climbs West Tavern Stairs to West Tavern Terrace (pos=%s)" % str(player.global_position))

	# 3. Walk across Sculpted Stone Arch Bridge (WestTavernTerrace X=-15.5 -> MidGuildPromenade X=-8.2 at Z=-3.8, Y=+3.6)
	player.global_position = Vector3(-15.5, 3.72, -3.8)
	await get_tree().physics_frame
	for _i in range(130):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x > -9.2 and player.global_position.y >= 3.50, "Player crosses Stone Arch Bridge cleanly onto Guild Promenade (pos=%s)" % str(player.global_position))

	# 4. Climb Upper Crown Staircase: Middle Promenade (Y=+3.6, X=-7.2, Z=-5.2) -> Upper Orphanage/Clocktower (Y=+7.2, Z=-14.0)
	player.global_position = Vector3(-7.2, 3.72, -5.2)
	await get_tree().physics_frame
	for _i in range(165):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < -13.2 and player.global_position.y >= 7.10, "Player climbs Upper Crown Stairs to Orphanage/Clocktower Terrace (pos=%s)" % str(player.global_position))

	# 5. Walk EAST onto Cantilevered Official Wharf Pier (Y=+3.6, Z=-6.2) -> Panoramic East Abyss Vista + 3-sided anti-fall!
	player.global_position = Vector3(5.6, 3.72, -6.2)
	await get_tree().physics_frame
	for _i in range(170):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(town.overworld_camera.is_in_vista() and town.overworld_camera.fov > 42.0, "TapNow East Wharf Pier activates panoramic Abyss Vista (fov=%.1f)" % town.overworld_camera.fov)
	_assert(player.global_position.y >= 3.50 and player.global_position.x < 16.5, "Wharf East tip airtight wall blocks walking onto crane beams or falling (pos=%s)" % str(player.global_position))

	# Slam hard NORTH & SOUTH on Wharf pier -> MUST NOT fall into Abyss!
	for _i in range(70):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.y >= 3.50 and player.global_position.z > -8.65, "Wharf North airtight wall prevents falling into Abyss (pos=%s)" % str(player.global_position))
	for _i in range(110):
		player.velocity = Vector3(0.0, 0.0, player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.y >= 3.50 and player.global_position.z < -3.75, "Wharf South airtight wall prevents falling into Abyss (pos=%s)" % str(player.global_position))

	# 6. Walk EAST onto SE Fountain Cliff Overlook Balcony (X=11.0 -> X=16.0 at Z=11.4, Y=0.0) -> airtight balcony rails!
	player.global_position = Vector3(11.0, 0.12, 11.4)
	await get_tree().physics_frame
	for _i in range(100):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x > 13.8 and player.global_position.x < 16.6 and player.global_position.y >= -0.05, "SE Abyss Overlook Balcony is walkable & airtight against falling (pos=%s)" % str(player.global_position))

	# 7. Walk SOUTH straight through SW SM_Orth_TownGate archway into EastGatePortal (Z=16.6 -> Z=20.6 at X=-17.4)!
	player.global_position = Vector3(-17.4, 0.12, 16.6)
	await get_tree().physics_frame
	for _i in range(95):
		player.velocity = Vector3(0.0, 0.0, player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z >= 20.2 and player.global_position.y >= -0.05, "Player walks cleanly through SW SM_Orth_TownGate arch into Forest portal (pos=%s)" % str(player.global_position))

	town.queue_free()
	await get_tree().process_frame


func _test_interiors_walking_and_exit_bounds() -> void:
	print("-- Enterable Interiors: OrphanageInterior & DelverTavernInterior walking & bounds --")
	for cfg in [
		["res://scenes/overworld/OrphanageInterior.tscn", "lino_bed", "OrphanageInterior"],
		["res://scenes/overworld/DelverTavernInterior.tscn", "from_town", "DelverTavernInterior"],
	]:
		var z: OverworldZone = (load(cfg[0]) as PackedScene).instantiate() as OverworldZone
		add_child(z)
		await get_tree().physics_frame
		var party := PartyState.new()
		party.initialize_from_hero(load("res://data/combatants/hero.tres"))
		z.place_party_at_spawn(cfg[1], party)
		z.sync_world_from_party(party)
		var p := z.player
		p.control_enabled = false
		for _i in range(45):
			p.velocity = Vector3(0.0, 0.0, p.move_speed)
			p.move_and_slide()
			await get_tree().physics_frame
		_assert(p.global_position.y >= -0.08 and p.global_position.z < 6.1, "%s keeps player grounded & bounded (pos=%s)" % [cfg[2], str(p.global_position)])
		z.queue_free()
		await get_tree().process_frame


func _test_forest_shrine_ramp_and_abyss_rim_vista() -> void:
	print("-- Grand Forest: East Shrine ramp, defeated boss collider & Great Abyss Rim vista --")
	var forest: OverworldZone = (load("res://scenes/overworld/RuinsCampOverworld.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(forest)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	party.set_quest_stage(4)
	party.mark_enemy_defeated("enemy_skeleton_01")
	forest.sync_world_from_party(party)
	await get_tree().physics_frame

	var skel: OverworldEnemy = forest.enemies_root.get_node("SkeletonEnemy") as OverworldEnemy
	_assert(skel.collision_layer == 0 and skel.body_collider.disabled, "Defeated skeleton disables physics collider")

	# Walk east up East Starlight Forest Shrine ramp (x=+5.0 -> x=+13.0 along z=0.0)
	var player := forest.player
	player.control_enabled = false
	player.global_position = Vector3(5.0, 0.1, 0.0)
	await get_tree().physics_frame
	for _i in range(105):
		player.velocity.x = player.move_speed
		player.velocity.z = 0.0
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x > 11.0 and player.global_position.y >= 1.15, "Player climbs East Forest Shrine ramp smoothly onto y=1.2m terrace")

	# Walk north onto Great Abyss Rim GondolaDeck -> triggers vista, stays flush, left/right rails block falling, and walks smoothly back south!
	player.global_position = Vector3(0.0, 0.1, -18.5)
	await get_tree().physics_frame
	for _i in range(65):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(forest.overworld_camera.is_in_vista() and forest.overworld_camera.fov > 41.0, "Forest Great Abyss Rim activates panoramic CameraVistaZone (fov=%.1f)" % forest.overworld_camera.fov)
	_assert(player.global_position.z < -21.0 and player.global_position.y >= -0.05, "Player walks cleanly onto flush GondolaDeck (pos=%s)" % str(player.global_position))
	# Slam hard LEFT on GondolaDeck -> must NOT fall off the side!
	for _i in range(80):
		player.velocity = Vector3(-player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.y >= -0.05 and player.global_position.x > -3.0, "GondolaDeck left rail prevents falling into Abyss (pos=%s)" % str(player.global_position))
	# Slam hard RIGHT on GondolaDeck -> must NOT fall off the side!
	for _i in range(110):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.y >= -0.05 and player.global_position.x < 3.0, "GondolaDeck right rail prevents falling into Abyss (pos=%s)" % str(player.global_position))
	# Center & walk BACK SOUTH off GondolaDeck onto MeadowGround -> must NEVER get trapped!
	player.global_position.x = 0.0
	for _i in range(85):
		player.velocity = Vector3(0.0, 0.0, player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z > -18.5 and player.global_position.y >= -0.05, "Player walks smoothly BACK south off GondolaDeck (z=%.2f)" % player.global_position.z)

	forest.queue_free()
	await get_tree().process_frame


func _test_abyss_layer1_sunlit_canyon_and_puzzles() -> void:
	print("-- Layer 1 Sunlit Highland Canyon: Bridge, Ramps, Puzzles & Layer 2 Vista --")
	var ab: OverworldZone = (load("res://scenes/overworld/AbyssLayer1.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(ab)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	party.recruit_companion(load("res://data/combatants/eira.tres"))
	party.set_quest_stage(5)
	ab.place_party_at_spawn("surface_lift", party)
	ab.sync_world_from_party(party)
	await get_tree().physics_frame

	var player := ab.player
	player.control_enabled = false

	# Walk north across Wooden Suspension Bridge over waterfall stream (z=+11 -> z=+1)
	player.global_position = Vector3(0.0, 0.1, 11.2)
	await get_tree().physics_frame
	for _i in range(135):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < 2.0 and player.global_position.y >= -0.05, "Player crosses Layer 1 Suspension Bridge cleanly (z=%.2f)" % player.global_position.z)

	# Climb West Mossy Cliffside Ruin ramp (x=-6.0 -> x=-12.5 at z=-1.0)
	player.global_position = Vector3(-6.0, 0.1, -1.0)
	await get_tree().physics_frame
	for _i in range(95):
		player.velocity = Vector3(-player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x < -11.0 and player.global_position.y >= 1.15, "Player climbs Layer 1 West Ruin Terrace ramp smoothly (y=%.2f)" % player.global_position.y)

	# Climb East Sunlit Windmill Ruin ramp (x=+6.0 -> x=+12.5 at z=-1.0)
	player.global_position = Vector3(6.0, 0.1, -1.0)
	await get_tree().physics_frame
	for _i in range(95):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x > 11.0 and player.global_position.y >= 1.15, "Player climbs Layer 1 East Ruin Terrace ramp smoothly (y=%.2f)" % player.global_position.y)

	# Twin puzzle: PushBlock on West Terrace + East Crystal unlocks BossBarrierGate
	var gate: SealedGate = ab.puzzles_root.get_node("BossBarrierGate") as SealedGate
	var block: PushBlock = ab.puzzles_root.get_node("RunePushBlock") as PushBlock
	var plate: PressurePlate = ab.puzzles_root.get_node("WestPressurePlate") as PressurePlate
	var crystal: CrystalSwitch = ab.puzzles_root.get_node("EastCrystalSwitch") as CrystalSwitch

	_assert(not gate.is_open and gate.collision_layer == 1, "Layer 1 BossBarrierGate starts locked")
	for _s in range(3):
		await block.try_push_from(block.global_position + Vector3(0.0, 0.0, 1.1), ab.player.get_rid())
	await get_tree().physics_frame
	_assert(plate.is_pressed and block.locked, "Layer 1 PushBlock snaps onto WestPressurePlate")

	crystal.activate()
	party.set_flag("abyss1_plate_lit", true)
	party.set_flag("abyss1_crystal_lit", true)
	ab.sync_world_from_party(party)
	await get_tree().physics_frame
	_assert(gate.is_open and gate.collision_layer == 0, "Layer 1 BossBarrierGate opens when both highland ruins are lit")

	# Step onto North Layer 2 Overlook Deck -> panoramic vista + airtight guardrail
	player.global_position = Vector3(0.0, 0.1, -17.5)
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(ab.overworld_camera.is_in_vista() and ab.overworld_camera.fov > 41.0, "Layer 1 North Overlook activates Layer 2 Canopy Vista (fov=%.1f)" % ab.overworld_camera.fov)

	ab.queue_free()
	await get_tree().process_frame


func _test_abyss_layer2_inverted_forest_and_beacons() -> void:
	print("-- Layer 2 Inverted Forest: Root Bridge, 3 Relic Beacons, Miasma Gate & Great Fault Vista --")
	var l2: OverworldZone = (load("res://scenes/overworld/AbyssLayer2.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(l2)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	party.recruit_companion(load("res://data/combatants/eira.tres"))
	party.set_quest_stage(6)
	l2.place_party_at_spawn("layer1_arrival", party)
	l2.sync_world_from_party(party)
	await get_tree().physics_frame

	var player := l2.player
	player.control_enabled = false

	# Walk north across Central Root Bridge (z=+6.5 -> z=-2.5)
	player.global_position = Vector3(0.0, 0.1, 6.5)
	await get_tree().physics_frame
	for _i in range(135):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < -1.5 and player.global_position.y >= -0.05, "Player crosses Layer 2 Root Bridge cleanly (z=%.2f)" % player.global_position.z)

	# 3 Hanging Relic Beacons unlock MiasmaBarrierGate!
	var miasma_gate: SealedGate = l2.puzzles_root.get_node("MiasmaBarrierGate") as SealedGate
	_assert(not miasma_gate.is_open and miasma_gate.collision_layer == 1, "Layer 2 MiasmaBarrierGate starts locked")
	for flag in ["abyss2_beacon_west", "abyss2_beacon_center", "abyss2_beacon_east"]:
		party.set_flag(flag, true)
	l2.sync_world_from_party(party)
	await get_tree().physics_frame
	_assert(miasma_gate.is_open and miasma_gate.collision_layer == 0, "Layer 2 MiasmaBarrierGate opens when all 3 Relic Beacons are lit")

	# Seeker Camp Tree-Hollow wall occlusion fade works smoothly
	var trunk_mesh := l2.get_node("InvertedForestWorld/SeekerTrunkBack/Mesh") as MeshInstance3D
	player.global_position = Vector3(-11.0, 0.1, 5.2)
	for _i in range(45):
		await get_tree().process_frame
	_assert(trunk_mesh.transparency > 0.5, "FollowCamera fades Seeker Camp hollow trunk wall when behind it (transparency=%.2f)" % trunk_mesh.transparency)

	# North Great Fault Overlook Deck -> panoramic vista + airtight guardrail
	player.global_position = Vector3(0.0, 0.1, -17.5)
	for _i in range(30):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(l2.overworld_camera.is_in_vista() and l2.overworld_camera.fov > 42.0, "Layer 2 Great Fault Overlook activates panoramic vista (fov=%.1f)" % l2.overworld_camera.fov)

	l2.queue_free()
	await get_tree().process_frame

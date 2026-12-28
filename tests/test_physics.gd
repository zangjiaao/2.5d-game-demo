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
	await _test_town_overlook_vista_and_elder_ramp()
	await _test_interiors_walking_and_exit_bounds()
	await _test_forest_shrine_ramp_and_abyss_rim_vista()
	await _test_abyss_layer1_sunlit_canyon_and_puzzles()
	await _test_abyss_layer2_inverted_forest_and_beacons()
	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_town_overlook_vista_and_elder_ramp() -> void:
	print("-- Orth 3-Tier Cliffside City: Central/Orphanage/East Stairs & Overhanging Wharf Vista --")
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

	# 1. Climb Central Grand Ceremonial Staircase: Lower Market (0.0m, z=5.0) -> Middle Abyss Promenade (+2.4m, z=-2.0)
	player.global_position = Vector3(0.0, 0.1, 5.0)
	await get_tree().physics_frame
	for _i in range(135):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z < -1.2 and player.global_position.y >= 2.35, "Player climbs Central Grand Stairs to Middle Promenade (pos=%s)" % str(player.global_position))

	# 1b. Climb West Market Staircase (0.0m, z=7.2) -> Middle West Landing (+2.4m, z=-2.2) -> walk East onto Middle Promenade (ZERO pinch or dead-end!)
	player.global_position = Vector3(-7.8, 0.1, 7.2)
	await get_tree().physics_frame
	for _i in range(155):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	for _i in range(90):
		player.velocity = Vector3(player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x > -3.5 and player.global_position.z < -2.0 and player.global_position.y >= 2.35, "Player climbs West Market Stairs & walks smoothly onto Middle Promenade (pos=%s)" % str(player.global_position))

	# 2. Climb Upper Orphanage Grand Staircase: Middle West Promenade (+2.4m, x=-4.0, z=-5.4) -> Upper Orphanage Courtyard (+4.8m, x=-11.2)
	player.global_position = Vector3(-4.0, 2.5, -5.4)
	await get_tree().physics_frame
	for _i in range(135):
		player.velocity = Vector3(-player.move_speed, 0.0, 0.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x < -10.2 and player.global_position.y >= 4.75, "Player climbs Orphanage Grand Stairs to Upper Belltower Terrace (pos=%s)" % str(player.global_position))

	# 3. Descend East Tavern Staircase: Middle East District (+2.4m, z=1.0) -> Lower Forge Alley (0.0m, z=7.8)
	player.global_position = Vector3(13.8, 2.5, 1.0)
	await get_tree().physics_frame
	for _i in range(130):
		player.velocity = Vector3(0.0, -4.0, player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z > 6.8 and player.global_position.y <= 0.18, "Player descends East Tavern Stairs cleanly into Lower Forge Alley (pos=%s)" % str(player.global_position))

	# 4. Walk onto Overhanging Wharf Crane Deck (+2.4m) -> panoramic vista + airtight left rail + smooth retreat!
	player.global_position = Vector3(0.0, 2.5, -12.5)
	await get_tree().physics_frame
	for _i in range(85):
		player.velocity = Vector3(0.0, 0.0, -player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(town.overworld_camera.is_in_vista() and town.overworld_camera.fov > 42.0, "Orth Overhanging Wharf activates panoramic Abyss Vista (fov=%.1f)" % town.overworld_camera.fov)
	for _i in range(110):
		player.velocity = Vector3(-player.move_speed, 0.0, -1.0)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.y >= 2.25 and player.global_position.x > -5.9, "Wharf left guardrail prevents falling into Abyss (pos=%s)" % str(player.global_position))
	for _i in range(85):
		player.velocity = Vector3(0.0, 0.0, player.move_speed)
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.z > -13.4 and player.global_position.y >= 2.25, "Player smoothly walks back south off Overhanging Wharf (z=%.2f)" % player.global_position.z)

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

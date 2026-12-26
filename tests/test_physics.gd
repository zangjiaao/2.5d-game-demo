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
	print("=== Running Milestone 3 Grand World, Vista & Puzzle Jolt Physics Tests ===")
	await _test_town_overlook_vista_and_elder_ramp()
	await _test_forest_shrine_ramp_and_abyss_rim_vista()
	await _test_abyss_layer1_puzzles_and_wall_fade()
	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_town_overlook_vista_and_elder_ramp() -> void:
	print("-- Grand Town: Elder terrace ramp & North Abyss Overlook CameraVistaZone --")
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

	# Climb West Elder Research Terrace ramp (from x=-7.0 west toward x=-13.0 at z=0.5)
	var player := town.player
	player.control_enabled = false
	player.global_position = Vector3(-7.0, 0.1, 0.5)
	await get_tree().physics_frame
	for _i in range(85):
		player.velocity.x = -player.move_speed
		player.velocity.z = 0.0
		player.move_and_slide()
		await get_tree().physics_frame
	_assert(player.global_position.x < -11.5 and player.global_position.y >= 0.95, "Player climbs Town West Elder Terrace ramp smoothly")

	# Step onto North Abyss Overlook Deck -> triggers CameraVistaZone!
	player.global_position = Vector3(0.0, 0.25, -13.2)
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(town.overworld_camera.is_in_vista() and town.overworld_camera.fov > 40.0, "Town North Abyss Overlook activates panoramic CameraVistaZone (fov=%.1f)" % town.overworld_camera.fov)

	town.queue_free()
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

	# Step onto North Great Abyss Rim Boardwalk -> triggers GreatAbyssRimVista!
	player.global_position = Vector3(0.0, 0.15, -19.0)
	for _i in range(25):
		await get_tree().physics_frame
		await get_tree().process_frame
	_assert(forest.overworld_camera.is_in_vista() and forest.overworld_camera.fov > 41.0, "Forest Great Abyss Rim activates panoramic CameraVistaZone (fov=%.1f)" % forest.overworld_camera.fov)

	forest.queue_free()
	await get_tree().process_frame


func _test_abyss_layer1_puzzles_and_wall_fade() -> void:
	print("-- Monumental Abyss Layer 1: PushBlock, Plate, Crystal, Barrier & Wall Fade --")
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

	var gate: SealedGate = ab.puzzles_root.get_node("BossBarrierGate") as SealedGate
	var block: PushBlock = ab.puzzles_root.get_node("RunePushBlock") as PushBlock
	var plate: PressurePlate = ab.puzzles_root.get_node("WestPressurePlate") as PressurePlate
	var crystal: CrystalSwitch = ab.puzzles_root.get_node("EastCrystalSwitch") as CrystalSwitch

	_assert(not gate.is_open and gate.collision_layer == 1, "BossBarrierGate starts locked")
	for _s in range(3):
		await block.try_push_from(block.global_position + Vector3(0.0, 0.0, 1.1), ab.player.get_rid())
	await get_tree().physics_frame
	_assert(plate.is_pressed and block.locked, "PushBlock snaps onto WestPressurePlate")

	crystal.activate()
	party.set_flag("abyss1_plate_lit", true)
	party.set_flag("abyss1_crystal_lit", true)
	ab.sync_world_from_party(party)
	await get_tree().physics_frame
	_assert(gate.is_open and gate.collision_layer == 0, "BossBarrierGate opens when both switches lit")

	# Wall occlusion fade behind SanctumWallL
	var wall_mesh := ab.get_node("CavernAndTemple/SanctumWallL/Mesh") as MeshInstance3D
	ab.player.global_position = Vector3(-5.0, 0.1, -5.6)
	for _i in range(45):
		await get_tree().process_frame
	_assert(wall_mesh.transparency > 0.5, "FollowCamera fades occluding SanctumWallL (transparency=%.2f)" % wall_mesh.transparency)

	ab.queue_free()
	await get_tree().process_frame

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
	print("=== Running Chapter 1 Multi-Zone & Puzzle Jolt Physics Regression Tests ===")
	await _test_forest_stairs_and_leash()
	await _test_abyss_layer1_push_block_and_sealed_gate()
	await _test_town_and_follower_spawn()
	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_forest_stairs_and_leash() -> void:
	print("-- Forest stairs, defeated boss collider & leash test --")
	var ow: OverworldZone = (load("res://scenes/overworld/RuinsCampOverworld.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(ow)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	party.set_quest_stage(4)

	var skel: OverworldEnemy = ow.enemies_root.get_node("SkeletonEnemy") as OverworldEnemy
	skel.global_position = Vector3(0.0, 0.25, -1.6)
	party.mark_enemy_defeated("enemy_slime_01")
	party.mark_enemy_defeated("enemy_skeleton_01")
	ow.sync_world_from_party(party)
	await get_tree().physics_frame

	_assert(skel.collision_layer == 0 and skel.body_collider.disabled, "Defeated skeleton disables physics collider")

	var player: PlayerController = ow.player
	player.control_enabled = false
	player.global_position = Vector3(0.0, 0.1, 0.5)
	await get_tree().physics_frame
	for _i in range(110):
		player.velocity.x = 0.0
		player.velocity.z = -player.move_speed
		player.move_and_slide()
		await get_tree().physics_frame

	_assert(player.global_position.z < -5.5 and player.global_position.y >= 1.15, "Player climbs forest stairs smoothly onto ruins terrace")

	# Leash return check
	skel.set_defeated(false)
	skel.reset_to_home()
	skel.global_position = Vector3(-1.4, 0.1, 1.65)
	skel.ai_state = OverworldEnemy.AiState.CHASE
	skel.alert_count = 0
	player.global_position = Vector3(-2.6, 0.1, 3.6)
	for _i in range(210):
		await get_tree().physics_frame
	_assert(skel.alert_count == 0 and skel.global_position.y >= 1.15, "Leashed Skeleton returns smoothly up stairs without thrashing")

	ow.queue_free()
	await get_tree().process_frame


func _test_abyss_layer1_push_block_and_sealed_gate() -> void:
	print("-- Abyss Layer 1 PushBlock, PressurePlate, CrystalSwitch & BossBarrierGate test --")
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
	_assert(not gate.is_open and gate.collision_layer == 1, "BossBarrierGate starts locked with active collision")

	var block: PushBlock = ab.puzzles_root.get_node("RunePushBlock") as PushBlock
	var plate: PressurePlate = ab.puzzles_root.get_node("WestPressurePlate") as PressurePlate
	var crystal: CrystalSwitch = ab.puzzles_root.get_node("EastCrystalSwitch") as CrystalSwitch

	# Push block 1 step north, verify reset_to_start works
	var start_z := block.global_position.z
	var pushed1 := await block.try_push_from(block.global_position + Vector3(0.0, 0.0, 1.1), ab.player.get_rid())
	_assert(pushed1 and absf(block.global_position.z - (start_z - 1.0)) < 0.05, "PushBlock slides 1.0m north cleanly")
	ab.reset_push_block()
	_assert(absf(block.global_position.z - start_z) < 0.05, "ResetAltar restores PushBlock to starting tile")

	# Push block 3 times north onto PressurePlate (-4.2, -2.0)
	for _s in range(3):
		await block.try_push_from(block.global_position + Vector3(0.0, 0.0, 1.1), ab.player.get_rid())
	await get_tree().physics_frame
	_assert(plate.is_pressed and block.locked, "PushBlock snaps onto PressurePlate and locks")

	party.set_flag("abyss1_plate_lit", true)
	ab.sync_world_from_party(party)
	_assert(not gate.is_open, "BossBarrierGate remains closed with only 1 of 2 switches active")

	# Activate East CrystalSwitch -> opens BossBarrierGate!
	crystal.activate()
	party.set_flag("abyss1_crystal_lit", true)
	ab.sync_world_from_party(party)
	await get_tree().physics_frame
	_assert(gate.is_open and gate.collision_layer == 0, "BossBarrierGate opens and disables collider once both mechanisms are lit")

	# Walk Player straight through the now-open Sanctum doorway to the Boss altar!
	ab.player.control_enabled = false
	ab.player.global_position = Vector3(0.0, 0.1, -2.5)
	await get_tree().physics_frame
	for _i in range(70):
		ab.player.velocity.x = 0.0
		ab.player.velocity.z = -ab.player.move_speed
		ab.player.move_and_slide()
		await get_tree().physics_frame
	_assert(ab.player.global_position.z < -6.0, "Player walks freely through unsealed BossBarrierGate to central altar")

	# Test Camera Occlusion Fade when standing behind SanctumWallL
	var wall_mesh := ab.get_node("CavernAndTemple/SanctumWallL/Mesh") as MeshInstance3D
	ab.player.global_position = Vector3(-4.2, 0.1, -5.6)
	for _i in range(45):
		await get_tree().process_frame
	_assert(wall_mesh.transparency > 0.5, "FollowCamera fades occluding SanctumWallL behind player (transparency=%.2f)" % wall_mesh.transparency)

	ab.player.global_position = Vector3(0.0, 0.1, 2.5)
	for _i in range(45):
		await get_tree().process_frame
	_assert(wall_mesh.transparency < 0.05, "FollowCamera restores SanctumWallL to opaque when unoccluded (transparency=%.2f)" % wall_mesh.transparency)

	ab.queue_free()
	await get_tree().process_frame


func _test_town_and_follower_spawn() -> void:
	print("-- Town spawn & CompanionFollower visibility test --")
	var town: OverworldZone = (load("res://scenes/overworld/AbyssEdgeTown.tscn") as PackedScene).instantiate() as OverworldZone
	add_child(town)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))
	town.place_party_at_spawn("home_start", party)
	town.sync_world_from_party(party)
	_assert(not town.follower.visible, "CompanionFollower Eira stays hidden before awakening")

	party.recruit_companion(load("res://data/combatants/eira.tres"))
	town.sync_world_from_party(party)
	_assert(town.follower.visible, "CompanionFollower Eira appears immediately upon recruiting")

	town.queue_free()
	await get_tree().process_frame

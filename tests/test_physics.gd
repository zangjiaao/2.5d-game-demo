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
	print("=== Running Overworld Jolt Physics Regression Tests ===")
	var ps: PackedScene = load("res://scenes/overworld/RuinsCampOverworld.tscn")
	var ow: RuinsCampOverworld = ps.instantiate() as RuinsCampOverworld
	add_child(ow)
	await get_tree().physics_frame

	var party := PartyState.new()
	party.initialize_from_hero(load("res://data/combatants/hero.tres"))

	# Simulate luring Skeleton boss right onto the stairs entrance and defeating both enemies
	var skel: OverworldEnemy = ow.enemies_root.get_node("SkeletonEnemy") as OverworldEnemy
	skel.global_position = Vector3(0.0, 0.25, -1.6)
	party.mark_enemy_defeated("enemy_slime_01")
	party.mark_enemy_defeated("enemy_skeleton_01")
	ow.sync_world_from_party(party)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_assert(skel.collision_layer == 0 and skel.body_collider.disabled, "Defeated boss disables physics collision layer and collider")
	_assert(not skel.trigger_area.monitoring, "Defeated boss disables encounter trigger area")

	# Walk Player straight north from (0, 0.1, 0.5) across stairs onto ruins terrace & down again
	var player: PlayerController = ow.player
	player.control_enabled = false
	player.global_position = Vector3(0.0, 0.1, 0.5)
	player.velocity = Vector3.ZERO
	await get_tree().physics_frame

	for _i in range(110):
		player.velocity.x = 0.0
		player.velocity.z = -player.move_speed
		player.move_and_slide()
		await get_tree().physics_frame

	print("  Player pos after walking north onto terrace: ", player.global_position)
	_assert(player.global_position.z < -5.5, "Player passes defeated boss position and enters ruins terrace (z < -5.5)")
	_assert(player.global_position.y >= 1.15, "Player climbs stairs smoothly onto elevated ruins terrace (y >= 1.15)")

	# Also test walking along left/right edges of stairs (x = -1.4 and x = +1.4)
	for test_x in [-1.4, 1.4]:
		player.global_position = Vector3(test_x, 0.1, 0.5)
		player.velocity = Vector3.ZERO
		await get_tree().physics_frame
		for _i in range(110):
			player.velocity.x = 0.0
			player.velocity.z = -player.move_speed
			player.move_and_slide()
			await get_tree().physics_frame
		print("  Player pos at x=%.1f after climbing: " % test_x, player.global_position)
		_assert(player.global_position.z < -5.5 and player.global_position.y >= 1.15, "Player climbs smoothly along stairs at x=%.1f" % test_x)

	# Test leash boundary stability: lure Skeleton to edge of leash while player stands nearby
	# Verify it commits to RETURN, climbs back up stairs, and does NOT thrash alert state!
	skel.set_defeated(false)
	skel.reset_to_home()
	skel.global_position = Vector3(-1.4, 0.1, 1.65) # dist_home ~= 8.17 >= leash_radius (8.0)
	skel.ai_state = OverworldEnemy.AiState.CHASE
	skel.alert_count = 0
	player.global_position = Vector3(-2.6, 0.1, 3.6) # Within detect_radius (~2.3m away), just like user screenshot!
	await get_tree().physics_frame

	for _i in range(210):
		await get_tree().physics_frame

	print("  Skeleton pos after leash return: ", skel.global_position, " state=", skel.ai_state, " alerts=", skel.alert_count)
	_assert(skel.alert_count == 0, "Leashed enemy does not thrash/re-aggro while returning home")
	_assert(skel.global_position.z < -4.5 and skel.global_position.y >= 1.15, "Leashed Skeleton climbs stairs cleanly back onto ruins terrace")

	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

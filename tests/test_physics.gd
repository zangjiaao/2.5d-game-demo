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

	print("=== Physics Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

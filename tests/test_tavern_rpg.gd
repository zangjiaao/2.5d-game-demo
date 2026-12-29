extends Node

var game: GameRoot
var errors := 0


func _ready() -> void:
	game = preload("res://scenes/main/GameRoot.tscn").instantiate()
	game.save_path = "user://test_inn_%s.json" % Time.get_ticks_usec()
	add_child(game)
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1
	else:
		print("PASS ", message)


func _interact(at: Vector3, id: String) -> void:
	var player := game.current_zone.player
	player.position = at
	player.velocity = Vector3.ZERO
	for i in 8:
		await get_tree().physics_frame
	var target := player._current_target as OverworldInteractable
	_check(target != null and target.interact_id == id, "E targets %s at %s" % [id, player.position])
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_viewport().push_input(event)


func _run() -> void:
	game._on_title_new_game()
	game._mount_zone("town", "from_tavern")
	var party := game.party
	var box := game.dialogue_box
	var town := game.current_zone
	var weather := town.get_node("WeatherController") as Hd2dWeatherController
	weather.set_weather_preset(Hd2dWeatherController.Preset.RAINY_DUSK, true)
	await get_tree().create_timer(1.0).timeout
	_check(weather.global_position.distance_to(town.player.global_position) < 0.2, "weather follows upper terrace")
	Input.action_press("move_up")
	for i in 35:
		await get_tree().physics_frame
		if game.state == GameRoot.State.TRANSITION:
			break
	Input.action_release("move_up")
	await get_tree().create_timer(0.7).timeout
	_check(party.current_zone_id == "tavern", "town portal mounts RPG tavern")
	if party.current_zone_id != "tavern":
		get_tree().quit(1)
		return
	_check(game.current_zone.get_node("TavernExitDoorPortal").get_script() == null, "no standalone scene change")
	_check(Hd2dWeatherController.live_rain_intensity > 0.8, "rain survives door")
	_check(not game.current_zone.get_node("Architecture/Floor1/NoaByHearth").visible, "Noa absent before recruitment")
	await _interact(Vector3(-4, 0.02, -1), "tavern_barkeep")
	_check(game.state == GameRoot.State.DIALOGUE, "barkeep dialogue")
	box._finish_all()
	await _interact(Vector3(2.6, 0.02, -1.2), "npc_bark")
	_check(party.get_flag("bark_letter_seen"), "Bark hands over letter")
	box._finish_all()
	party.set_quest_stage(2)
	party.set_flag("has_luminous_core", true)
	await _interact(Vector3(-3.8, 3.22, -2.45), "inn_apothecary")
	box._on_choice_picked(0)
	_check(party.get_flag("has_conductive_solution") and party.quest_stage == 3, "medicine advances prologue")
	box._finish_all()
	var before := party.get_item_count("herb_potion")
	await _interact(Vector3(-3.8, 3.22, -2.45), "inn_apothecary")
	box._on_choice_picked(0)
	_check(game.state == GameRoot.State.SHOP and party.get_item_count("herb_potion") == before, "repeat visit opens real shop")
	game.shop_overlay.hide()
	game.shop_overlay.shop_closed.emit()
	await _interact(Vector3(-5.65, 3.22, -2), "tavern_supply")
	_check(party.is_chest_opened("tavern_supply") and party.get_item_count("herb_potion") == before + 2, "one chest reward")
	box._finish_all()
	var dew := party.get_item_count("azure_dew")
	await _interact(Vector3(2.95, 3.22, 0.25), "inn_luggage")
	_check(party.get_item_count("azure_dew") == dew + 1, "hallway chest reward")
	box._finish_all()
	party.hp = 1
	party.mp = 0
	await _interact(Vector3(0.6, 3.22, -2.7), "inn_bed")
	box._on_choice_picked(1)
	_check(party.hp == 1 and not SaveManager.has_save(game.save_path), "declining rest leaves save untouched")
	await _interact(Vector3(0.6, 3.22, -2.7), "inn_bed")
	box._on_choice_picked(0)
	_check(party.hp == party.max_hp and party.mp == party.max_mp and SaveManager.has_save(game.save_path), "rest heals and saves")
	box._finish_all()
	await _interact(Vector3(0, 0.02, 4.2), "inn_exit")
	await get_tree().create_timer(0.7).timeout
	_check(party.current_zone_id == "town" and party.current_spawn_id == "from_tavern", "return to city")
	await game._on_load_save_requested()
	_check(party.current_zone_id == "tavern" and game.current_zone.player.position.y > 3, "load on upper floor")
	_check(not game.current_zone.find_actor_node("tavern_supply").can_interact(), "opened chest persists")
	_check(not game.current_zone.find_actor_node("inn_luggage").can_interact(), "hallway chest persists")
	_check(party.get_flag("bark_letter_seen") and party.quest_stage == 3, "quest and letter persist")
	if SaveManager.has_save(game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	get_tree().quit(1 if errors else 0)

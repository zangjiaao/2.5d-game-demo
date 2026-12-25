class_name BattleController
extends Node3D

signal battle_finished(result: Dictionary)

@export var battle_unit_scene: PackedScene
@export var damage_popup_scene: PackedScene

@onready var camera: Camera3D = $BattleCamera
@onready var units_root: Node3D = $Units
@onready var popups_root: Node3D = $Popups
@onready var battle_hud: BattleHud = $BattleHudLayer/BattleHud

var engine: BattleEngine = BattleEngine.new()
var _party: PartyState
var _encounter: EncounterData
var _unit_map: Dictionary = {} # uid -> BattleUnit
var _active_actor: BattleEngine.BattleActor = null
var _awaiting_player: bool = false
var _camera_base_pos: Vector3 = Vector3(0.2, 2.75, 8.6)
var _shake_strength: float = 0.0


func _ready() -> void:
	if camera != null:
		_camera_base_pos = camera.position
	if battle_hud != null:
		battle_hud.command_attack.connect(_on_player_attack)
		battle_hud.command_skill.connect(_on_player_skill)
		battle_hud.command_defend.connect(_on_player_defend)
		battle_hud.command_item.connect(_on_player_item)
		battle_hud.target_hovered.connect(_on_target_hovered)
		battle_hud.victory_confirmed.connect(_on_victory_confirmed)


func _process(delta: float) -> void:
	if _shake_strength > 0.001 and camera != null:
		_shake_strength = lerpf(_shake_strength, 0.0, 1.0 - exp(-16.0 * delta))
		camera.position = _camera_base_pos + Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength),
			0.0
		)
	elif camera != null and camera.position != _camera_base_pos:
		camera.position = _camera_base_pos


func start_battle(party: PartyState, encounter: EncounterData) -> void:
	_party = party
	_encounter = encounter
	engine.setup(party, encounter)
	_spawn_units()
	if camera != null:
		camera.current = true
	if battle_hud != null:
		battle_hud.bind_state(engine, _party)
		battle_hud.set_banner("遭遇【%s】！战斗开始！" % encounter.title)
		battle_hud.set_commands_enabled(false)
	await get_tree().create_timer(0.65).timeout
	_advance_turn()


func _spawn_units() -> void:
	for child in units_root.get_children():
		child.queue_free()
	_unit_map.clear()

	var hero_unit: BattleUnit = battle_unit_scene.instantiate() as BattleUnit
	units_root.add_child(hero_unit)
	hero_unit.setup(engine.hero, Vector3(2.45, 0.05, 0.15))
	_unit_map[engine.hero.uid] = hero_unit

	var enemy_slots := [
		Vector3(-2.35, 0.05, -0.55),
		Vector3(-2.75, 0.05, 1.15),
		Vector3(-3.55, 0.05, 0.25),
	]
	if engine.enemies.size() == 1:
		enemy_slots[0] = Vector3(-2.45, 0.05, 0.15)

	for i in range(engine.enemies.size()):
		var enemy_actor := engine.enemies[i]
		var eu: BattleUnit = battle_unit_scene.instantiate() as BattleUnit
		units_root.add_child(eu)
		var slot: Vector3 = enemy_slots[mini(i, enemy_slots.size() - 1)]
		eu.setup(enemy_actor, slot)
		_unit_map[enemy_actor.uid] = eu


func _advance_turn() -> void:
	if not is_inside_tree():
		return
	var status := engine.get_status()
	if status == BattleEngine.BattleStatus.VICTORY:
		_handle_victory()
		return
	if status == BattleEngine.BattleStatus.DEFEAT:
		_handle_defeat()
		return

	_active_actor = engine.pop_next_actor()
	if _active_actor == null:
		return

	_refresh_all_ui()
	if _active_actor.is_player:
		_awaiting_player = true
		battle_hud.set_banner("轮到 %s 行动，请选择指令。" % _active_actor.display_name)
		battle_hud.open_player_menu()
	else:
		_awaiting_player = false
		battle_hud.set_commands_enabled(false)
		battle_hud.set_banner("%s 正在行动……" % _active_actor.display_name)
		await get_tree().create_timer(0.45).timeout
		var res := engine.execute_enemy_ai(_active_actor)
		await _play_action_sequence(res)
		_advance_turn()


func _on_player_attack(target: BattleEngine.BattleActor) -> void:
	if not _awaiting_player:
		return
	_awaiting_player = false
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_attack(engine.hero, target)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_skill(skill: SkillData, target: BattleEngine.BattleActor) -> void:
	if not _awaiting_player:
		return
	if not engine.can_use_skill(engine.hero, skill):
		AudioManager.play_sfx("ui_cancel")
		battle_hud.set_banner("MP 不足，无法施放【%s】！" % skill.display_name)
		return
	_awaiting_player = false
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_skill(engine.hero, skill, target)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_defend() -> void:
	if not _awaiting_player:
		return
	_awaiting_player = false
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_defend(engine.hero)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_item(item_id: String) -> void:
	if not _awaiting_player:
		return
	if not engine.can_use_item(item_id):
		AudioManager.play_sfx("ui_cancel")
		return
	_awaiting_player = false
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_item(engine.hero, item_id)
	await _play_action_sequence(res)
	_advance_turn()


func _on_target_hovered(target: BattleEngine.BattleActor) -> void:
	for uid in _unit_map.keys():
		var unit: BattleUnit = _unit_map[uid]
		unit.set_selected(target != null and unit.actor == target)


func _clear_target_selection() -> void:
	_on_target_hovered(null)


func _play_action_sequence(res: Dictionary) -> void:
	if not res.get("ok", false):
		return
	battle_hud.set_banner(res.get("message", ""))
	var actor: BattleEngine.BattleActor = res.get("actor")
	var target: BattleEngine.BattleActor = res.get("target")
	var actor_unit: BattleUnit = _unit_map.get(actor.uid) if actor != null else null
	var target_unit: BattleUnit = _unit_map.get(target.uid) if target != null else null
	var action_type: BattleEngine.ActionType = res.get("action", BattleEngine.ActionType.ATTACK)

	if action_type == BattleEngine.ActionType.DEFEND:
		AudioManager.play_sfx("defend")
		if actor_unit != null:
			await actor_unit.play_defend_pulse()
			if int(res.get("mp_restored", 0)) > 0:
				_spawn_popup(actor_unit.position + Vector3(0, 1.5, 0), "+%d MP" % int(res["mp_restored"]), Color(0.45, 0.85, 1.0))
	elif int(res.get("damage", 0)) > 0:
		var is_skill := action_type == BattleEngine.ActionType.SKILL
		AudioManager.play_sfx("skill" if is_skill else "slash")
		if actor_unit != null and target_unit != null:
			await actor_unit.play_dash_to(target_unit.position)
		if target_unit != null:
			target_unit.play_vfx(res.get("vfx", SkillData.VfxType.SLASH))
			AudioManager.play_sfx("hit")
			var is_crit: bool = res.get("is_crit", false)
			_shake_strength = 0.24 if is_crit else 0.13
			var dmg_text := "%d!" % int(res["damage"]) if is_crit else "%d" % int(res["damage"])
			var dmg_col := Color(1.0, 0.86, 0.25) if is_crit else Color(1.0, 0.96, 0.92)
			_spawn_popup(target_unit.position + Vector3(0, 1.55, 0), dmg_text, dmg_col, is_crit)
			await target_unit.play_hit_flash(is_crit)
			target_unit.refresh_status()
			if not target.is_alive():
				await target_unit.play_death()
		if actor_unit != null:
			await actor_unit.play_return_home()
	else:
		# Heal or item
		AudioManager.play_sfx("heal")
		if target_unit != null:
			target_unit.play_vfx(SkillData.VfxType.HEAL)
			if int(res.get("heal", 0)) > 0:
				_spawn_popup(target_unit.position + Vector3(0, 1.55, 0), "+%d HP" % int(res["heal"]), Color(0.45, 1.0, 0.62))
			if int(res.get("mp_restored", 0)) > 0:
				_spawn_popup(target_unit.position + Vector3(0, 1.85, 0), "+%d MP" % int(res["mp_restored"]), Color(0.45, 0.88, 1.0))
			await get_tree().create_timer(0.45).timeout

	_refresh_all_ui()
	await get_tree().create_timer(0.35).timeout


func _spawn_popup(pos: Vector3, text_val: String, color: Color, is_crit: bool = false) -> void:
	if damage_popup_scene == null:
		return
	var popup: DamagePopup = damage_popup_scene.instantiate() as DamagePopup
	popups_root.add_child(popup)
	popup.position = pos
	popup.setup(text_val, color, is_crit)
	popup.play_and_free()


func _refresh_all_ui() -> void:
	for uid in _unit_map.keys():
		(_unit_map[uid] as BattleUnit).refresh_status()
	if battle_hud != null:
		battle_hud.refresh_all(_active_actor)


func _handle_victory() -> void:
	AudioManager.play_sfx("victory")
	var rewards := engine.compute_victory_rewards()
	battle_hud.show_victory(rewards)


func _on_victory_confirmed() -> void:
	battle_finished.emit({
		"victory": true,
		"encounter_id": _encounter.encounter_id,
	})


func _handle_defeat() -> void:
	AudioManager.play_sfx("defeat")
	_party.sync_after_battle(0, engine.hero.mp)
	battle_hud.set_banner("%s 倒下了……" % engine.hero.display_name)
	await get_tree().create_timer(0.9).timeout
	battle_finished.emit({
		"victory": false,
		"encounter_id": _encounter.encounter_id,
	})

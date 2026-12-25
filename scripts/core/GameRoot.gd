class_name GameRoot
extends Node

enum State { EXPLORING, DIALOGUE, TRANSITION, BATTLE, GAME_OVER }

@export var hero_data: CombatantData
@export var starting_potion: ItemData
@export var starting_dew: ItemData
@export var battle_arena_scene: PackedScene

@onready var overworld: RuinsCampOverworld = $RuinsCampOverworld
@onready var battle_holder: Node = $BattleHolder
@onready var overworld_hud: OverworldHud = $UiLayer/OverworldHud
@onready var dialogue_box: DialogueBox = $UiLayer/DialogueBox
@onready var game_over_panel: PanelContainer = $UiLayer/GameOverPanel
@onready var respawn_btn: Button = $UiLayer/GameOverPanel/VBox/RespawnBtn
@onready var transition: TransitionOverlay = $TransitionOverlay

var party: PartyState = PartyState.new()
var state: State = State.EXPLORING
var _active_battle: BattleController = null
var _pending_enemy_id: String = ""


func _ready() -> void:
	if hero_data != null:
		party.initialize_from_hero(hero_data)
	if starting_potion != null:
		party.add_item(starting_potion, 2)
	if starting_dew != null:
		party.add_item(starting_dew, 1)

	party.stats_changed.connect(_on_party_stats_changed)
	_on_party_stats_changed()

	if overworld != null:
		overworld.encounter_triggered.connect(_on_encounter_triggered)
		overworld.interactable_activated.connect(_on_interactable_activated)
		overworld.sync_world_from_party(party)

	if dialogue_box != null:
		dialogue_box.dialogue_finished.connect(_on_dialogue_finished)

	if game_over_panel != null:
		game_over_panel.add_theme_stylebox_override("panel", UiThemeHelper.make_panel_style(Color(0.08, 0.06, 0.12, 0.95), Color(0.85, 0.35, 0.35, 0.95), 2, 6))
		game_over_panel.visible = false
	if respawn_btn != null:
		UiThemeHelper.style_button(respawn_btn)
		respawn_btn.pressed.connect(_on_respawn_pressed)

	_set_state(State.EXPLORING)


func _on_party_stats_changed() -> void:
	if overworld_hud != null:
		overworld_hud.update_from_party(party)


func _set_state(next: State) -> void:
	state = next
	if overworld != null:
		overworld.set_active_exploration(state == State.EXPLORING)
	if overworld_hud != null:
		overworld_hud.visible = (state == State.EXPLORING)


func _on_interactable_activated(target: OverworldInteractable) -> void:
	if state != State.EXPLORING:
		return
	AudioManager.play_sfx("ui_confirm", -8.0)

	if target.kind == OverworldInteractable.Kind.CAMPFIRE:
		party.full_restore()
		AudioManager.play_sfx("heal", -7.0)
		var lines := target.dialogue.lines if target.dialogue != null else PackedStringArray(["你在温暖的篝火旁歇息片刻，生命与魔力完全恢复！"])
		var spk := target.dialogue.speaker_name if target.dialogue != null else "篝火"
		_start_dialogue(spk, lines)
	elif target.kind == OverworldInteractable.Kind.CHEST:
		if not target.can_interact():
			return
		target.set_chest_opened(true)
		party.mark_chest_opened(target.interact_id)
		var gained_parts: PackedStringArray = PackedStringArray()
		if target.chest_item_1 != null and target.chest_count_1 > 0:
			party.add_item(target.chest_item_1, target.chest_count_1)
			gained_parts.append("%s ×%d" % [target.chest_item_1.display_name, target.chest_count_1])
		if target.chest_item_2 != null and target.chest_count_2 > 0:
			party.add_item(target.chest_item_2, target.chest_count_2)
			gained_parts.append("%s ×%d" % [target.chest_item_2.display_name, target.chest_count_2])
		AudioManager.play_sfx("victory", -9.0)
		_start_dialogue("遗迹宝箱", PackedStringArray(["打开了布满青苔的旧时代宝箱！", "获得补给：" + "、".join(gained_parts) + "。"]))
	elif target.dialogue != null:
		_start_dialogue(target.dialogue.speaker_name, target.dialogue.lines)


func _start_dialogue(speaker: String, lines: PackedStringArray) -> void:
	_set_state(State.DIALOGUE)
	dialogue_box.start_dialogue(speaker, lines)


func _on_dialogue_finished() -> void:
	if state == State.DIALOGUE:
		_set_state(State.EXPLORING)


func _on_encounter_triggered(encounter: EncounterData, enemy_id: String) -> void:
	if state != State.EXPLORING or battle_arena_scene == null:
		return
	_pending_enemy_id = enemy_id
	_set_state(State.TRANSITION)
	AudioManager.play_sfx("alert", -6.0)
	await transition.fade_to_black(0.28)

	overworld.visible = false
	overworld.process_mode = Node.PROCESS_MODE_DISABLED

	_active_battle = battle_arena_scene.instantiate() as BattleController
	battle_holder.add_child(_active_battle)
	_active_battle.battle_finished.connect(_on_battle_finished)

	await transition.fade_from_black(0.25)
	_set_state(State.BATTLE)
	_active_battle.start_battle(party, encounter)


func _on_battle_finished(result: Dictionary) -> void:
	if result.get("victory", false):
		_set_state(State.TRANSITION)
		await transition.fade_to_black(0.25)
		if is_instance_valid(_active_battle):
			_active_battle.queue_free()
			_active_battle = null
		party.mark_enemy_defeated(_pending_enemy_id)
		overworld.process_mode = Node.PROCESS_MODE_INHERIT
		overworld.visible = true
		overworld.sync_world_from_party(party)
		overworld.grant_encounter_immunity(1.6)
		if overworld.overworld_camera != null:
			overworld.overworld_camera.current = true
		await transition.fade_from_black(0.25)
		_set_state(State.EXPLORING)
	else:
		_set_state(State.GAME_OVER)
		if game_over_panel != null:
			game_over_panel.visible = true
		if respawn_btn != null:
			respawn_btn.grab_focus()


func _on_respawn_pressed() -> void:
	if state != State.GAME_OVER:
		return
	AudioManager.play_sfx("heal", -6.0)
	if game_over_panel != null:
		game_over_panel.visible = false
	_set_state(State.TRANSITION)
	await transition.fade_to_black(0.28)
	if is_instance_valid(_active_battle):
		_active_battle.queue_free()
		_active_battle = null
	party.full_restore()
	overworld.process_mode = Node.PROCESS_MODE_INHERIT
	overworld.visible = true
	overworld.sync_world_from_party(party)
	overworld.respawn_at_campfire(party)
	if overworld.overworld_camera != null:
		overworld.overworld_camera.current = true
	await transition.fade_from_black(0.28)
	_set_state(State.EXPLORING)

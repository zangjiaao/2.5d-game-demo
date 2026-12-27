class_name BattleController
extends Node3D

signal battle_finished(result: Dictionary)

@export var battle_unit_scene: PackedScene
@export var damage_popup_scene: PackedScene

@onready var camera: Camera3D = $BattleCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var moon_light: DirectionalLight3D = $MoonLight
@onready var units_root: Node3D = $Units
@onready var popups_root: Node3D = $Popups
@onready var battle_hud: BattleHud = $BattleHudLayer/BattleHud

var engine: BattleEngine = BattleEngine.new()
var _party: PartyState
var _encounter: EncounterData
var _unit_map: Dictionary = {} # uid -> BattleUnit
var _active_actor: BattleEngine.BattleActor = null
var _awaiting_player: bool = false
var _player_turns_taken: int = 0
var _rescue_triggered: bool = false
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
		battle_hud.command_flee.connect(_on_player_flee)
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


func apply_battle_theme(theme: String) -> void:
	if theme == "abyss_sunlit" or theme == "abyss":
		# Layer 1: Sunlit open-air highland canyon (Edge of the Abyss)
		if world_env != null and world_env.environment != null:
			var env := world_env.environment.duplicate() as Environment
			if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
				var sky_mat := (env.sky.sky_material as ProceduralSkyMaterial).duplicate() as ProceduralSkyMaterial
				sky_mat.sky_top_color = Color(0.24, 0.56, 0.88)
				sky_mat.sky_horizon_color = Color(0.72, 0.90, 0.96)
				sky_mat.ground_horizon_color = Color(0.55, 0.74, 0.62)
				var sky := Sky.new()
				sky.sky_material = sky_mat
				env.sky = sky
			env.ambient_light_color = Color(0.76, 0.88, 0.82)
			env.ambient_light_energy = 0.95
			env.fog_light_color = Color(0.72, 0.88, 0.94)
			env.fog_density = 0.0055
			world_env.environment = env
		if moon_light != null:
			moon_light.light_color = Color(1.0, 0.95, 0.82)
			moon_light.light_energy = 1.05
		_swap_battle_ground_textures("res://assets/textures/sunlit_grass.png", "res://assets/textures/stone_floor.png")
	elif theme == "abyss_inverted":
		# Layer 2: Surreal twilight violet-emerald Inverted Forest (Forest of Temptation)
		if world_env != null and world_env.environment != null:
			var env := world_env.environment.duplicate() as Environment
			if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
				var sky_mat := (env.sky.sky_material as ProceduralSkyMaterial).duplicate() as ProceduralSkyMaterial
				sky_mat.sky_top_color = Color(0.08, 0.05, 0.16)
				sky_mat.sky_horizon_color = Color(0.24, 0.14, 0.38)
				sky_mat.ground_horizon_color = Color(0.14, 0.12, 0.24)
				var sky := Sky.new()
				sky.sky_material = sky_mat
				env.sky = sky
			env.ambient_light_color = Color(0.36, 0.26, 0.58)
			env.ambient_light_energy = 0.78
			env.fog_light_color = Color(0.20, 0.14, 0.34)
			env.fog_density = 0.015
			world_env.environment = env
		if moon_light != null:
			moon_light.light_color = Color(0.76, 0.56, 1.0)
			moon_light.light_energy = 0.78
		_swap_battle_ground_textures("res://assets/textures/inverted_moss.png", "res://assets/textures/inverted_moss.png")


func _swap_battle_ground_textures(backdrop_tex: String, stage_tex: String) -> void:
	for pair in [["Environment/MeadowBackdrop/Mesh", backdrop_tex], ["Environment/StoneStage/Mesh", stage_tex]]:
		var mnode := get_node_or_null(pair[0]) as MeshInstance3D
		if mnode != null and mnode.mesh is BoxMesh and ResourceLoader.exists(pair[1]):
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = load(pair[1])
			var norm_path: String = pair[1].replace(".png", "_normal.png")
			if ResourceLoader.exists(norm_path):
				mat.normal_enabled = true
				mat.normal_texture = load(norm_path)
				mat.normal_scale = 0.90
			var rough_path: String = pair[1].replace(".png", "_roughness.png")
			if ResourceLoader.exists(rough_path):
				mat.roughness_texture = load(rough_path)
				mat.roughness = 1.0
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.34, 0.34, 0.34)
			var bm := mnode.mesh.duplicate() as BoxMesh
			bm.material = mat
			mnode.mesh = bm


func start_battle(party: PartyState, encounter: EncounterData, guest_ally: CombatantData = null) -> void:
	_party = party
	_encounter = encounter
	_player_turns_taken = 0
	_rescue_triggered = false
	apply_battle_theme(encounter.battle_theme)
	engine.setup(party, encounter, 0, guest_ally)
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

	var ally_slots := [Vector3(2.45, 0.05, 0.15)]
	if engine.allies.size() >= 2:
		ally_slots = [Vector3(2.35, 0.05, -0.55), Vector3(2.80, 0.05, 1.05)]

	for i in range(engine.allies.size()):
		var a := engine.allies[i]
		var au: BattleUnit = battle_unit_scene.instantiate() as BattleUnit
		units_root.add_child(au)
		au.setup(a, ally_slots[mini(i, ally_slots.size() - 1)])
		_unit_map[a.uid] = au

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


func _should_trigger_scripted_rescue() -> bool:
	if _rescue_triggered or _encounter == null or not _encounter.is_scripted_rescue:
		return false
	if _player_turns_taken >= 2:
		return true
	for a in engine.allies:
		if float(a.hp) <= float(a.max_hp) * 0.55:
			return true
	return false


func _play_scripted_eira_rescue() -> void:
	_rescue_triggered = true
	_awaiting_player = false
	battle_hud.set_commands_enabled(false)

	battle_hud.set_banner("千钧一发！怪物正欲扑下，一道银白身影突然从神庙上方疾落！")
	AudioManager.play_sfx("alert", -5.0)
	await get_tree().create_timer(1.25).timeout

	# Materialize Mechanical Girl Eira on the battlefield
	var eira_data: CombatantData = load("res://data/combatants/eira.tres")
	var eira_actor := BattleEngine.BattleActor.new()
	eira_actor.uid = "scripted_eira"
	eira_actor.data = eira_data
	eira_actor.display_name = "神秘机械少女"
	eira_actor.is_player = true
	eira_actor.max_hp = 70
	eira_actor.hp = 70

	var eira_unit: BattleUnit = battle_unit_scene.instantiate() as BattleUnit
	units_root.add_child(eira_unit)
	eira_unit.setup(eira_actor, Vector3(1.1, 3.6, 0.2))
	var drop_tw := create_tween()
	drop_tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
	drop_tw.tween_property(eira_unit, "position", Vector3(1.1, 0.05, 0.2), 0.42)
	await drop_tw.finished

	battle_hud.set_banner("神秘机械少女举起泛着青蓝光芒的手臂：『星骸破灭炮——解放！』")
	await eira_unit.play_charge_glow()
	AudioManager.play_sfx("skill", -3.0)
	await get_tree().create_timer(0.55).timeout

	# Massive beam strike on the Abyssal Beast!
	var beast := engine.enemies[0]
	var beast_unit: BattleUnit = _unit_map.get(beast.uid)
	if beast_unit != null:
		beast_unit.play_vfx(SkillData.VfxType.BEAM)
		AudioManager.play_sfx("hit", -2.0)
		_shake_strength = 0.34
		_spawn_popup(beast_unit.position + Vector3(0, 1.8, 0), "999!", Color(0.45, 0.98, 1.0), true)
		await beast_unit.play_hit_flash(true)
		beast.hp = 0
		await beast_unit.play_death()

	battle_hud.set_banner("深渊暴走兽哀嚎着逃入了森林深处！但机械少女因能量耗尽倒了下来……")
	AudioManager.play_sfx("victory", -7.0)
	await get_tree().create_timer(1.5).timeout

	_party.sync_members_after_battle(engine.allies)
	_party.grant_exp(25)
	_party.add_gold(25)
	battle_finished.emit({
		"victory": true,
		"scripted_rescue": true,
		"encounter_id": _encounter.encounter_id,
	})


func _advance_turn() -> void:
	if not is_inside_tree():
		return
	if _should_trigger_scripted_rescue():
		await _play_scripted_eira_rescue()
		return

	var status := engine.get_status()
	if status == BattleEngine.BattleStatus.FLED:
		battle_finished.emit({
			"victory": false,
			"fled": true,
			"encounter_id": _encounter.encounter_id,
		})
		return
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
		battle_hud.open_player_menu(_active_actor)
	else:
		_awaiting_player = false
		battle_hud.set_commands_enabled(false)
		battle_hud.set_banner("%s 正在行动……" % _active_actor.display_name)
		await get_tree().create_timer(0.45).timeout
		var res := engine.execute_enemy_ai(_active_actor)
		await _play_action_sequence(res)
		_advance_turn()


func _on_player_attack(target: BattleEngine.BattleActor) -> void:
	if not _awaiting_player or _active_actor == null:
		return
	_awaiting_player = false
	_player_turns_taken += 1
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_attack(_active_actor, target)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_skill(skill: SkillData, target: BattleEngine.BattleActor) -> void:
	if not _awaiting_player or _active_actor == null:
		return
	if not engine.can_use_skill(_active_actor, skill):
		AudioManager.play_sfx("ui_cancel")
		battle_hud.set_banner("MP 不足，无法施放【%s】！" % skill.display_name)
		return
	_awaiting_player = false
	_player_turns_taken += 1
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_skill(_active_actor, skill, target)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_defend() -> void:
	if not _awaiting_player or _active_actor == null:
		return
	_awaiting_player = false
	_player_turns_taken += 1
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_defend(_active_actor)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_item(item_id: String) -> void:
	if not _awaiting_player or _active_actor == null:
		return
	if not engine.can_use_item(item_id):
		AudioManager.play_sfx("ui_cancel")
		return
	_awaiting_player = false
	_player_turns_taken += 1
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	var res := engine.execute_item(_active_actor, item_id, _active_actor)
	await _play_action_sequence(res)
	_advance_turn()


func _on_player_flee() -> void:
	if not _awaiting_player or _active_actor == null:
		return
	var res := engine.execute_flee(_active_actor)
	if not res.get("ok", false):
		AudioManager.play_sfx("ui_cancel")
		battle_hud.set_banner(String(res.get("message", "无法逃跑！")))
		return
	_awaiting_player = false
	_clear_target_selection()
	battle_hud.set_commands_enabled(false)
	AudioManager.play_sfx("ui_cancel", -6.0)
	battle_hud.set_banner(String(res.get("message", "成功脱离战斗！")))
	await get_tree().create_timer(0.55).timeout
	battle_finished.emit({
		"victory": false,
		"fled": true,
		"encounter_id": _encounter.encounter_id,
	})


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

	if action_type == BattleEngine.ActionType.CHARGE:
		AudioManager.play_sfx("alert", -5.0)
		if actor_unit != null:
			await actor_unit.play_charge_glow()
	elif action_type == BattleEngine.ActionType.DEFEND:
		AudioManager.play_sfx("defend")
		if actor_unit != null:
			await actor_unit.play_defend_pulse()
			if int(res.get("mp_restored", 0)) > 0:
				_spawn_popup(actor_unit.position + Vector3(0, 1.5, 0), "+%d MP" % int(res["mp_restored"]), Color(0.45, 0.85, 1.0))
	elif res.has("hits"):
		# Multi-target AoE attack (e.g., Boss AoE)
		AudioManager.play_sfx("skill", -4.0)
		if actor_unit != null:
			await actor_unit.play_dash_to(Vector3(0.4, 0.05, 0.15))
		_shake_strength = 0.28
		AudioManager.play_sfx("hit")
		for h in res["hits"]:
			var ht: BattleEngine.BattleActor = h["target"]
			var hu: BattleUnit = _unit_map.get(ht.uid)
			if hu != null:
				hu.play_vfx(res.get("vfx", SkillData.VfxType.EMBER))
				var is_c: bool = h["is_crit"]
				_spawn_popup(hu.position + Vector3(0, 1.55, 0), "%d!" % int(h["damage"]) if is_c else "%d" % int(h["damage"]), Color(1.0, 0.85, 0.25) if is_c else Color(1.0, 0.96, 0.92), is_c)
				hu.play_hit_flash(is_c)
				hu.refresh_status()
		await get_tree().create_timer(0.32).timeout
		for h in res["hits"]:
			var ht: BattleEngine.BattleActor = h["target"]
			var hu: BattleUnit = _unit_map.get(ht.uid)
			if hu != null and not ht.is_alive():
				await hu.play_death()
		if actor_unit != null:
			await actor_unit.play_return_home()
	elif res.has("heals"):
		# Party-wide heal
		AudioManager.play_sfx("heal")
		for hl in res["heals"]:
			var ht: BattleEngine.BattleActor = hl["target"]
			var hu: BattleUnit = _unit_map.get(ht.uid)
			if hu != null:
				hu.play_vfx(SkillData.VfxType.HEAL)
				if int(hl["amount"]) > 0:
					_spawn_popup(hu.position + Vector3(0, 1.55, 0), "+%d HP" % int(hl["amount"]), Color(0.45, 1.0, 0.62))
		await get_tree().create_timer(0.5).timeout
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
		AudioManager.play_sfx("heal")
		if target_unit != null:
			target_unit.play_vfx(SkillData.VfxType.HEAL)
			if int(res.get("heal", 0)) > 0:
				_spawn_popup(target_unit.position + Vector3(0, 1.55, 0), "+%d HP" % int(res["heal"]), Color(0.45, 1.0, 0.62))
			if int(res.get("mp_restored", 0)) > 0:
				_spawn_popup(target_unit.position + Vector3(0, 1.85, 0), "+%d MP" % int(res["mp_restored"]), Color(0.45, 0.88, 1.0))
			await get_tree().create_timer(0.45).timeout

	_refresh_all_ui()
	await get_tree().create_timer(0.32).timeout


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
		"fled": false,
		"encounter_id": _encounter.encounter_id,
	})


func _handle_defeat() -> void:
	AudioManager.play_sfx("defeat")
	_party.sync_members_after_battle(engine.allies)
	battle_hud.set_banner("小队全员力竭倒下……")
	await get_tree().create_timer(0.9).timeout
	battle_finished.emit({
		"victory": false,
		"fled": false,
		"encounter_id": _encounter.encounter_id,
	})

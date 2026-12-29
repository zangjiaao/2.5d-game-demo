class_name OverworldZone
extends Node3D

signal encounter_triggered(encounter: EncounterData, enemy_id: String)
signal interactable_activated(interactable: Node)
signal portal_entered(target_zone_id: String, target_spawn_id: String)
signal puzzle_flag_triggered(flag_id: String, message: String)
signal puzzle_feedback(message: String)

@export var zone_id: String = "forest"
@export var display_name: String = "镇外森林与神庙"
@export var battle_theme: String = "forest"

@onready var player: PlayerController = $Player
@onready var follower: CompanionFollower = get_node_or_null("CompanionFollower") as CompanionFollower
@onready var overworld_camera: FollowCamera = $OverworldCamera
@onready var enemies_root: Node3D = get_node_or_null("Enemies") as Node3D
@onready var interactables_root: Node3D = get_node_or_null("Interactables") as Node3D
@onready var portals_root: Node3D = get_node_or_null("Portals") as Node3D
@onready var spawns_root: Node3D = get_node_or_null("Spawns") as Node3D
@onready var puzzles_root: Node3D = get_node_or_null("Puzzles") as Node3D

var _spawn_pos: Vector3 = Vector3(0.0, 0.1, 7.6)
var _encounter_immunity: float = 0.0
var _rune_puzzle: RuneSequencePuzzle = null
var _push_block: PushBlock = null
var _pressure_plate: PressurePlate = null


func _ready() -> void:
	if player != null:
		_spawn_pos = player.global_position
		player.interact_pressed.connect(_on_player_interact)
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				child.set_player_ref(player)
				child.player_caught.connect(_on_enemy_caught_player)
	if portals_root != null:
		for child in portals_root.get_children():
			if child is ZonePortal:
				child.portal_triggered.connect(_on_portal_triggered)
			elif child is CameraVistaZone and overworld_camera != null:
				child.bind_camera(overworld_camera)
	var vistas := get_node_or_null("Vistas")
	if vistas != null and overworld_camera != null:
		for child in vistas.get_children():
			if child is CameraVistaZone:
				child.bind_camera(overworld_camera)
	_wire_puzzles()
	_setup_visuals()


func _setup_visuals() -> void:
	# Apply Scheme D unified screen-space depth-aware Bayer occlusion to all town/overworld occluders!
	Hd2dOcclusionSetup.apply_to_scene(self)


func _wire_puzzles() -> void:
	if puzzles_root == null:
		return
	for child in puzzles_root.get_children():
		if child is RuneSequencePuzzle:
			_rune_puzzle = child
			_rune_puzzle.puzzle_solved.connect(func(fid: String, msg: String) -> void:
				puzzle_flag_triggered.emit(fid, msg)
			)
			_rune_puzzle.puzzle_feedback.connect(func(msg: String) -> void:
				puzzle_feedback.emit(msg)
			)
		elif child is PushBlock:
			_push_block = child
		elif child is PressurePlate:
			_pressure_plate = child
			_pressure_plate.plate_activated.connect(func(fid: String) -> void:
				puzzle_flag_triggered.emit(fid, "符文石块稳稳压住了地面压力板！浅渊神庙传来沉重的机关共鸣声！")
			)
		elif child is CrystalSwitch:
			child.crystal_activated.connect(func(fid: String) -> void:
				var msg := "共鸣晶柱绽放出耀眼星光！古代遗迹的机关力量正流向祭坛！"
				if fid.begins_with("abyss2_beacon_"):
					msg = "远古遗物共鸣灯塔点亮了！紫金光芒驱散了林间一阵浓重瘴气！"
				puzzle_flag_triggered.emit(fid, msg)
			)

	if _rune_puzzle != null and interactables_root != null:
		for child in interactables_root.get_children():
			if child is RuneBrazier:
				_rune_puzzle.register_brazier(child)
	if _push_block != null and _pressure_plate != null:
		_push_block.block_moved.connect(func(_pos: Vector3) -> void:
			_pressure_plate.check_block(_push_block)
		)


func _process(delta: float) -> void:
	if _encounter_immunity > 0.0:
		_encounter_immunity = maxf(0.0, _encounter_immunity - delta)


func place_party_at_spawn(spawn_id: String, party: PartyState) -> void:
	var target_pos := _spawn_pos
	if spawns_root != null and not spawn_id.is_empty():
		var sp := spawns_root.get_node_or_null(spawn_id) as Node3D
		if sp != null:
			target_pos = sp.global_position
	if player != null:
		player.global_position = target_pos
		player.velocity = Vector3.ZERO
		player.facing_row = 0
	if follower != null:
		var has_eira := party != null and party.has_companion("eira")
		follower.set_follow_target(player, has_eira)
	if portals_root != null:
		for p in portals_root.get_children():
			if p is ZonePortal:
				p.arm_cooldown(0.9)
	if overworld_camera != null:
		overworld_camera.current = true
		overworld_camera.snap_to_target()


func set_active_exploration(active: bool) -> void:
	if player != null:
		player.control_enabled = active
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				child.ai_enabled = active


func grant_encounter_immunity(seconds: float = 1.6) -> void:
	_encounter_immunity = maxf(_encounter_immunity, seconds)


func sync_world_from_party(party: PartyState, animate_gates: bool = false) -> void:
	if party == null:
		return
	if follower != null:
		var should_follow := party.has_companion("eira")
		if follower.visible != should_follow:
			follower.set_follow_target(player, should_follow)

	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				var dead := party.is_enemy_defeated(child.enemy_id)
				# Hide normal ruins skeleton during Stage 1 rescue crisis so player faces the Crisis Beast cleanly
				if child.enemy_id == "enemy_skeleton_01" and party.quest_stage == 1:
					child.set_defeated(true)
				else:
					child.set_defeated(dead)

	if interactables_root != null:
		for child in interactables_root.get_children():
			if child is OverworldInteractable:
				if child.kind == OverworldInteractable.Kind.CHEST:
					child.set_chest_opened(party.is_chest_opened(child.interact_id))
				_sync_story_actor_visibility(child, party)

	if _rune_puzzle != null:
		_rune_puzzle.sync_solved(party.get_flag(_rune_puzzle.flag_id))

	if puzzles_root != null:
		for child in puzzles_root.get_children():
			if child is SealedGate:
				child.sync_from_party(party, animate_gates)
			elif child is PressurePlate:
				var pressed := party.get_flag(child.flag_id)
				child.set_pressed(pressed)
				if pressed and _push_block != null:
					_push_block.set_locked(true, Vector3(child.global_position.x, _push_block.global_position.y, child.global_position.z))
			elif child is CrystalSwitch:
				child.set_lit(party.get_flag(child.flag_id))

	if portals_root != null:
		for child in portals_root.get_children():
			if child is ZonePortal and not child.required_flag.is_empty():
				child.set_locked(not party.get_flag(child.required_flag))


func _sync_story_actor_visibility(actor: OverworldInteractable, party: PartyState) -> void:
	match actor.interact_id:
		"npc_friend_a":
			# Friend A stands in Town at all stages except during active rescue stage 1? Keep him in Town at 0, >=2
			actor.visible = (party.quest_stage != 1)
		"npc_friend_b_town":
			# Friend B returns to town once rescued (quest_stage >= 2)
			actor.visible = (party.quest_stage >= 2)
		"npc_eira_sleeping":
			# Unconscious mechanical girl rests in Town during stages 2 & 3 before awakening!
			actor.visible = (party.quest_stage == 2 or party.quest_stage == 3)
		"event_forest_crisis":
			# Crisis Beast + trapped Friend B on Forest Ruins Terrace ONLY during Stage 1!
			actor.visible = (party.quest_stage == 1)
		"boss_abyss_warden_npc":
			# Layer 1 Boss stands on central altar until defeated
			actor.visible = not party.is_enemy_defeated("boss_abyss_warden")
		"abyss_layer2_stairs", "abyss_layer2_lift":
			# Layer 2 descent rope-lift unlocks once Layer 1 Boss is defeated
			actor.visible = party.is_enemy_defeated("boss_abyss_warden")
		"boss_corpse_sovereign_npc":
			# Layer 2 Boss stands in North Clearing until defeated
			actor.visible = not party.is_enemy_defeated("boss_corpse_sovereign")
		"layer3_fault_monument":
			# Layer 3 Great Fault monument glows after Layer 2 Boss is defeated
			actor.visible = party.is_enemy_defeated("boss_corpse_sovereign")


func reset_push_block() -> void:
	if _push_block != null:
		_push_block.reset_to_start()


func respawn_at_campfire(party: PartyState) -> void:
	place_party_at_spawn("campfire_respawn" if (spawns_root != null and spawns_root.has_node("campfire_respawn")) else "", party)
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy and not party.is_enemy_defeated(child.enemy_id):
				child.reset_to_home()
	grant_encounter_immunity(1.8)


func _on_player_interact(target: Node) -> void:
	if target is PushBlock:
		var pb := target as PushBlock
		pb.try_push_from(player.global_position, player.get_rid())
		return
	if target is RuneBrazier:
		(target as RuneBrazier).activate()
		return
	if target is CrystalSwitch:
		(target as CrystalSwitch).activate()
		return
	interactable_activated.emit(target)


func _on_enemy_caught_player(encounter: EncounterData, enemy_id: String) -> void:
	if _encounter_immunity > 0.0:
		return
	encounter_triggered.emit(encounter, enemy_id)


func _on_portal_triggered(target_zone: String, target_spawn: String) -> void:
	portal_entered.emit(target_zone, target_spawn)


func find_actor_node(actor_id: String) -> Node3D:
	if actor_id.is_empty() or actor_id == "player":
		return player
	if actor_id == "companion":
		if follower != null and follower.visible:
			return follower
		return player
	if interactables_root != null:
		for child in interactables_root.get_children():
			if child is OverworldInteractable and (child as OverworldInteractable).interact_id == actor_id:
				return child as Node3D
	return null


func spawn_emotion_bubble(actor_id: String, emote_key: String) -> void:
	var target := find_actor_node(actor_id)
	if target != null:
		EmotionBubble.spawn_over(target, emote_key)

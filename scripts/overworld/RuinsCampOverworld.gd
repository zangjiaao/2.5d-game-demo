class_name RuinsCampOverworld
extends Node3D

signal encounter_triggered(encounter: EncounterData, enemy_id: String)
signal interactable_activated(interactable: OverworldInteractable)

@onready var player: PlayerController = $Player
@onready var overworld_camera: FollowCamera = $OverworldCamera
@onready var enemies_root: Node3D = $Enemies
@onready var interactables_root: Node3D = $Interactables

var _spawn_pos: Vector3 = Vector3(0.0, 0.25, 7.6)
var _encounter_immunity: float = 0.0


func _ready() -> void:
	if player != null:
		_spawn_pos = player.global_position
		player.interact_pressed.connect(_on_player_interact)
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				child.set_player_ref(player)
				child.player_caught.connect(_on_enemy_caught_player)


func _process(delta: float) -> void:
	if _encounter_immunity > 0.0:
		_encounter_immunity = maxf(0.0, _encounter_immunity - delta)


func set_active_exploration(active: bool) -> void:
	if player != null:
		player.control_enabled = active
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				child.ai_enabled = active


func grant_encounter_immunity(seconds: float = 1.5) -> void:
	_encounter_immunity = maxf(_encounter_immunity, seconds)


func sync_world_from_party(party: PartyState) -> void:
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy:
				var dead := party.is_enemy_defeated(child.enemy_id)
				child.visible = not dead
				child.process_mode = Node.PROCESS_MODE_DISABLED if dead else Node.PROCESS_MODE_INHERIT
	if interactables_root != null:
		for child in interactables_root.get_children():
			if child is OverworldInteractable and child.kind == OverworldInteractable.Kind.CHEST:
				child.set_chest_opened(party.is_chest_opened(child.interact_id))


func respawn_at_campfire(party: PartyState) -> void:
	if player != null:
		player.global_position = _spawn_pos
		player.velocity = Vector3.ZERO
		player.facing_row = 0
	if enemies_root != null:
		for child in enemies_root.get_children():
			if child is OverworldEnemy and not party.is_enemy_defeated(child.enemy_id):
				child.reset_to_home()
	grant_encounter_immunity(1.5)


func _on_player_interact(target: Node) -> void:
	if target is OverworldInteractable:
		interactable_activated.emit(target)


func _on_enemy_caught_player(encounter: EncounterData, enemy_id: String) -> void:
	if _encounter_immunity > 0.0:
		return
	encounter_triggered.emit(encounter, enemy_id)

extends ZonePortal
## Standalone F6 traversal only. GameRoot owns transitions in the RPG.
const TOWN := "res://scenes/overworld/AbyssEdgeTownV2.tscn"
const FOREST := "res://scenes/overworld/RuinsCampOverworld.tscn"


func _ready() -> void:
	super._ready()
	var town := get_node("../..")
	var plan := town.get_node("Plan")
	position = plan.points.south_gate + Vector3.UP * 0.8
	town.get_node("Spawns/from_forest").position = plan.points.from_forest + Vector3.UP * 0.04
	portal_triggered.connect(_depart)


func _process(delta: float) -> void:
	super._process(delta)
	$Sign.pixel_size = 0.043 if $"../../Overview".current else 0.016


func _depart(zone: String, spawn: String) -> void:
	if get_tree().current_scene == get_node("../..") and zone == "forest":
		_travel.call_deferred(get_tree(), FOREST, spawn)


static func _travel(tree: SceneTree, path: String, spawn: String) -> void:
	if tree.change_scene_to_file(path) == OK:
		tree.scene_changed.connect(_arrive.bind(tree, spawn), CONNECT_ONE_SHOT)
	else:
		push_error("Cannot open " + path)


static func _arrive(tree: SceneTree, spawn: String) -> void:
	var scene := tree.current_scene
	var marker := scene.get_node("Spawns/" + spawn) as Marker3D
	var player := scene.get_node("Player") as PlayerController
	player.global_position = marker.global_position
	player.velocity = Vector3.ZERO
	if scene is OverworldZone:
		# New forest instance, outside the return trigger. Allow immediate backtracking.
		scene.portal_entered.connect(_return_to_town.bind(tree))
		scene.overworld_camera._process(1.0)
	else:
		player.facing_row = 2
		scene.get_node("Camera")._process(1.0)


static func _return_to_town(zone: String, spawn: String, tree: SceneTree) -> void:
	if zone == "town":
		_travel.call_deferred(tree, TOWN, spawn)

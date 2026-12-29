extends Node3D
## The manifest uses Godot X/Z metres. All facade sockets are relative to the doorway.
const KIT := "res://generated/town/"
var layout: Dictionary
var doors: Dictionary = {}
var _plants: Dictionary = {}


func _enter_tree() -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(KIT + "layout.json"))
	var road: Array = layout.road
	$Player.position = Vector3((road[0]+road[2])/2, 0.02, (road[1]+road[3])/2)
	# Set the local position before the follow camera initializes on a return trip.
	if BeautyCornerDoorLink.has_pending_spawn:
		$Player.position = BeautyCornerDoorLink.pending_spawn_pos
		$Player.facing_row = BeautyCornerDoorLink.pending_facing_row
		BeautyCornerDoorLink.has_pending_spawn = false


func _ready() -> void:
	var bounds: Array = layout.bounds
	var road: Array = layout.road
	$Player.step_sound = "stone"
	_plane([bounds[0]-30, bounds[1]-45, bounds[2]+30, bounds[3]+20], preload("res://assets/textures/sunlit_grass.png"), -0.015)
	_plane(road, preload("res://assets/textures/beauty_corner/bc_cobble_calm_albedo.png"), 0.0)
	# A broad street with planted verges and closed ends.
	_block("Floor", [road[0], 0, road[2], road[3]], -0.3, 0.3)
	_block("North", [road[0], -1, road[2], 0], 0, 2)
	_block("South", [road[0], road[3], road[2], road[3]+1], 0, 2)
	for x: float in [road[0]-1, road[2]]:
		_block("End", [x, 0, x+1, road[3]], 0, 2)
	for b in layout.buildings:
		_lot(b)
	for p in layout.scatter:
		_plant(p)



func _plane(rect: Array, texture: Texture2D, height: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(rect[2]-rect[0], rect[3]-rect[1])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(plane.size.x/3.2, plane.size.y/3.2, 1)
	plane.material = mat
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = Vector3((rect[0]+rect[2])/2, height, (rect[1]+rect[3])/2)
	add_child(node)


func _block(key: String, rect: Array, y: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = key
	body.position = Vector3((rect[0]+rect[2])/2, y+height/2, (rect[1]+rect[3])/2)
	_box(body, Vector3(rect[2]-rect[0], height, rect[3]-rect[1]))
	add_child(body)


func _box(body: CollisionObject3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)


func _lot(b: Dictionary) -> void:
	var facade := (load(KIT + b.id + ".gltf") as PackedScene).instantiate() as Node3D
	facade.position = Vector3(b.x, 0, -b.depth/2)
	facade.name = "House_" + b.id
	add_child(facade)
	Hd2dOcclusionSetup.apply_to_scene(facade)
	_plane(b.door, preload("res://assets/textures/dirt_path.png"), -0.005)
	for key in b.sockets:
		var s: Array = b.sockets[key]
		var anchor := Marker3D.new()
		anchor.name = key
		anchor.position = Vector3(s[0], s[1], s[2]+b.depth/2)
		facade.add_child(anchor)
	if "barrel" in b.decor:
		var x: float = b.x + b.sockets.barrel[0]
		var z: float = b.sockets.barrel[2]
		_block("Barrel", [x-.35, z-.35, x+.35, z+.35], 0, 1)
	var door := BeautyCornerDoorLink.new()
	door.name = b.id + "_door"
	door.prompt_text = "[E] 进入" + b.label
	door.target_scene_path = KIT + b.id + "_inside.tscn"
	door.target_spawn_pos = Vector3(0, 0.02, 3.65)
	door.target_facing_row = 2
	door.position = Vector3(b.x, 0, 1)
	_box(door, Vector3(1.9, 2.6, 1.5))
	add_child(door)
	doors[b.id] = door


func _plant(p: Dictionary) -> void:
	var path := "res://assets/models/kits/shared/SM_Shared_%s.glb" % p.kind
	var plant: Node3D
	if not _plants.has(p.kind):
		plant = (load(path) as PackedScene).instantiate()
		_plants[p.kind] = plant
	else:
		plant = _plants[p.kind].duplicate(0)
		plant.scale = Vector3.ONE
	plant.name = p.kind + "_" + str(get_child_count())
	plant.position = Vector3.ZERO
	add_child(plant)
	if plant == _plants[p.kind]:
		Hd2dOcclusionSetup.apply_to_scene(plant)
	plant.rotation.y = p.yaw
	# Fit the rotated visual bounds, including off-centre mesh pivots, to the footprint.
	var radius := 0.001
	for mesh: MeshInstance3D in plant.find_children("*", "MeshInstance3D", true, false):
		var bounds := mesh.global_transform * mesh.get_aabb()
		radius = maxf(radius, absf(bounds.position.x))
		radius = maxf(radius, maxf(absf(bounds.end.x), maxf(absf(bounds.position.z), absf(bounds.end.z))))
	plant.scale *= float(layout.vegetation[p.kind].radius) / radius
	plant.position = Vector3(p.x, 0, p.z)
	if p.footprint[3] > 0 and p.footprint[1] < layout.road[1]:
		_block(p.kind, p.footprint, 0, 1.2)

extends Node3D

var kit = preload("res://scripts/overworld/TownAssetKit.gd").new()
var ids: Array = kit.entries.keys()
var index := 0
var model: Node3D
var height := 0.0
var yaw := 0.4
var elevation := 0.32
var zoom := 1.0

func _ready() -> void:
	show_asset(ids.front())

func show_asset(id: String) -> void:
	if model:
		model.free()
	index = ids.find(id)
	model = kit.create(id)
	add_child(model)
	var spec: Dictionary = kit.entries[id]
	height = spec.bounds[4]
	var size: Vector2 = kit.footprint(id).size
	var base := BoxMesh.new()
	base.size = Vector3(size.x, 0, size.y) + Vector3(.38, .15, .38)
	$Base.mesh = base
	var center: Vector2 = kit.footprint(id).get_center()
	$Base.position = Vector3(center.x, -.075, center.y)
	$Title.text = "%02d / %02d    %s   ·   %s" % [index+1, ids.size(), spec.group, spec.label]
	$Info.text = "%s\n%.2f × %.2f m    高 %.2f m" % [id, size.x, size.y, spec.bounds[4]]
	if spec.sockets.has("Cliff"):
		$Info.text += "\n崖缘挂点    %.2f m" % spec.sockets.Cliff[1]
	_frame()

func compare_trees() -> void:
	_lineup("林冠", ["hero_pine", "fir", "sapling", "windswept", "hero_oak"])

func compare_props(group: String) -> void:
	var members := ids.filter(func(id): return kit.entries[id].group == group)
	index = ids.find(members.front()) - 1
	_lineup(group, members)

func _lineup(group: String, members: Array) -> void:
	model.free()
	model = Node3D.new()
	add_child(model)
	height = 0.0
	var x := 0.0
	var depth := 0.0
	var labels := PackedStringArray()
	for id in members:
		labels.append(kit.entries[id].label)
		var rect: Rect2 = kit.footprint(id)
		var prop: Node3D = kit.create(id)
		model.add_child(prop)
		prop.position.x = x - rect.position.x
		x += rect.size.x + .35
		height = maxf(height, kit.entries[id].bounds[4])
		depth = maxf(depth, maxf(absf(rect.position.y), rect.end.y)*2)
	model.position.x = -(x-.35)/2
	$Base.mesh.size = Vector3(x, .15, depth+.38)
	$Base.position = Vector3(0, -.075, 0)
	$Title.text = "同尺度对照    ·    " + group
	$Info.text = "     ".join(labels)
	yaw = 0
	elevation = .16
	zoom = 1
	_frame()

func _frame() -> void:
	var target := Vector3($Base.position.x, height * .45, $Base.position.z)
	var direction := Vector3(sin(yaw)*cos(elevation), sin(elevation), cos(yaw)*cos(elevation))
	$Camera.position = target + direction * 25
	$Camera.look_at(target)
	var diagonal := Vector2($Base.mesh.size.x, $Base.mesh.size.z).length()
	$Camera.size = maxf(height*cos(elevation) + diagonal*sin(elevation) + .2, diagonal*.68)*1.23*zoom

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT, KEY_RIGHT:
				show_asset(ids[wrapi(index + (1 if event.keycode == KEY_RIGHT else -1), 0, ids.size())])
			KEY_1, KEY_2, KEY_3, KEY_4:
				var group: String = ["建筑", "探窟设施", "街具", "自然"][event.keycode-KEY_1]
				for id in ids:
					if kit.entries[id].group == group:
						show_asset(id)
						break
			KEY_5:
				compare_trees()
			KEY_6, KEY_7:
				compare_props("生活装饰" if event.keycode == KEY_6 else "探窟装备")
			KEY_R:
				yaw = .4
				elevation = .32
				zoom = 1
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x*.009
		elevation = clampf(elevation+event.relative.y*.006, .02, 1.53)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(.32, zoom*.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(2, zoom/.9)
	else:
		return
	_frame()

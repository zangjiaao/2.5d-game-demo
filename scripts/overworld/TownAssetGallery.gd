extends Node3D

var kit = preload("res://scripts/overworld/TownAssetKit.gd").new()
var ids: Array = kit.entries.keys()
var index := 0
var model: Node3D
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
	var size: Vector2 = kit.footprint(id).size
	var base := BoxMesh.new()
	base.size = Vector3(size.x, 0, size.y) + Vector3(.38, .15, .38)
	$Base.mesh = base
	var center: Vector2 = kit.footprint(id).get_center()
	$Base.position = Vector3(center.x, -.075, center.y)
	$Title.text = "%02d / %02d    %s   ·   %s" % [index+1, ids.size(), spec.group, spec.label]
	$Info.text = "%s\n%.2f × %.2f m    高 %.2f m" % [id, size.x, size.y, spec.bounds[4]]
	_frame()

func _frame() -> void:
	var height: float = kit.entries[ids[index]].bounds[4]
	var target := Vector3.UP * height * .45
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

extends Node3D
## Overlay only. Flat road and entrance reservations are in world XZ metres.
const PLAN := preload("res://data/town/terrace_plan.json")
const ENTRY_WIDTH := 1.6
var points := {}
var links := {}
var lots := {}
var reservations: Array[Dictionary] = []
var labels: Array[Label3D] = []


func _ready() -> void:
	var data: Dictionary = PLAN.data
	for district in data.districts.values():
		var row := Label.new()
		row.text = "  " + district.label + "   %.1f m  " % district.height
		var style := StyleBoxFlat.new()
		style.bg_color = Color(district.color)
		row.add_theme_stylebox_override("normal", style)
		row.add_theme_font_size_override("font_size", 15)
		$Legend/Key.add_child(row)
	for id in data.junctions:
		var j: Array = data.junctions[id]
		_point(id, Vector3(j[1], data.districts[j[0]].height, j[2]))
	for street in data.streets:
		for i in range(1, street.path.size()):
			_road(street.path[i-1], street.path[i], street.width)
	var terrain := get_parent()
	if terrain.temporary_crossings:
		for i in terrain.CROSSINGS.size():
			var c: Vector4 = terrain.CROSSINGS[i]
			var pair: Array = data.crossings[i]
			var low := "base_%d" % i
			var high := "lip_%d" % i
			_point(low, Vector3(c.x, terrain._base_height(c), c.z+c.w))
			_point(high, Vector3(c.x, c.y, c.z))
			_road(pair[0], low, 2.0)
			_road(high, pair[1], 2.0)
			_link(low, high)
			_strip(points[low], points[high], 2.4, Color("ecb855a0"), 0.045)
	for plot in data.plots:
		_plot(plot, data.districts[data.junctions[plot.access][0]])
	visibility_changed.connect(func(): $Legend.visible = visible)


func _point(id: String, pos: Vector3) -> void:
	points[id] = pos
	links[id] = []


func _link(a: String, b: String) -> void:
	links[a].append(b)
	links[b].append(a)


func _road(a: String, b: String, width: float) -> void:
	_link(a, b)
	var start: Vector3 = points[a]
	var end: Vector3 = points[b]
	_reserve(a + "/" + b, start, end, width, Color("e9b452be"), 0.035)


func _reserve(id: String, a: Vector3, b: Vector3, width: float, color: Color, lift: float) -> void:
	assert(is_equal_approx(a.y, b.y) and (is_equal_approx(a.x, b.x) or is_equal_approx(a.z, b.z)), id)
	var size := Vector2(absf(a.x-b.x), absf(a.z-b.z))
	var center := Vector2(a.x+b.x, a.z+b.z)*0.5
	if size.x < 0.001:
		size.x = width
	else:
		size.y = width
	reservations.append({"id":id, "rect":Rect2(center-size/2, size), "height":a.y})
	_strip(a, b, width, color, lift)


func _plot(plot: Dictionary, district: Dictionary) -> void:
	assert(not lots.has(plot.id) and plot.width > 0 and plot.depth > 0, plot.id)
	var road: Vector3 = points[plot.access]
	var door := Vector3(road.x, road.y, plot.front)
	assert(road.distance_to(door) >= 1.2, plot.id)
	var normal := (road-door).normalized()
	var center: Vector3 = door - normal*plot.depth*0.5
	var size := Vector2(plot.width, plot.depth)
	var rect := Rect2(Vector2(center.x, center.z)-size/2, size)
	lots[plot.id] = {"rect":rect, "height":road.y, "door":door, "normal":normal}
	var stop: String = "door_" + plot.id
	_point(stop, door + normal*0.75)
	_link(plot.access, stop)
	_reserve(stop, road, door, ENTRY_WIDTH, Color("6cf4daeb"), 0.065)
	var a := center - Vector3.FORWARD*size.y/2
	var b := center + Vector3.FORWARD*size.y/2
	_strip(a, b, size.x, Color("ffe8b8"), 0.045)
	_strip(a+Vector3.FORWARD*0.09, b-Vector3.FORWARD*0.09, size.x-0.18, Color(district.color), 0.06)
	var label := Label3D.new()
	label.text = plot.label
	label.position = center + Vector3.UP*0.48
	label.font_size = 40
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("fff4d6")
	add_child(label)
	labels.append(label)


func _strip(a: Vector3, b: Vector3, width: float, color: Color, lift: float) -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(width, a.distance_to(b))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.render_priority = 2 if lift > 0.05 else 1
	mesh.material = mat
	var tile := MeshInstance3D.new()
	tile.mesh = mesh
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var along := (b-a).normalized()
	var right := along.cross(Vector3.UP).normalized()
	tile.transform = Transform3D(Basis(right, along, right.cross(along)), (a+b)*0.5 + Vector3.UP*lift)
	add_child(tile)


func _process(_delta: float) -> void:
	var overview: bool = $"../Overview".current
	$Legend/Key.visible = overview
	for label in labels:
		label.no_depth_test = overview
		label.pixel_size = 0.046 if overview else 0.016


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_P and event.pressed and not event.echo:
		visible = not visible
		get_viewport().set_input_as_handled()

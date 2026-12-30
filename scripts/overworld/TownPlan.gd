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
	if terrain.crossings_enabled:
		for i in terrain.crossings.size():
			var c: Array = terrain.crossings[i]
			var pair: Array = data.crossings[i].access
			var low := "base_%d" % i
			var high := "lip_%d" % i
			var pier: bool = data.crossings[i].kind == "pier"
			if pier:
				# The outer end has a rail. Stop one metre short of the edge.
				low = pair[0]
			_point(low, c[1].move_toward(c[0], 1.0) if pier else c[1])
			_point(high, c[0])
			if not pier:
				_road(pair[0], low, 2.0)
			_road(high, pair[1], 2.0)
			_link(low, high)
			_strip(points[low], points[high], data.crossing_width, Color("ecb855a0"), 0.13)
	for id in data.plazas:
		var pos: Vector3 = points[id]
		var ring := PackedVector2Array()
		for i in 40:
			ring.append(Vector2(pos.x,pos.z) + Vector2.RIGHT.rotated(i*TAU/40)*data.plazas[id])
		_reserve_polygon(id, ring, pos.y, Color("e9b452be"), 0.035)
	for plot in data.plots:
		_plot(plot, data.districts[data.junctions[plot.access][0]])
	visibility_changed.connect(func(): $Legend.visible = visible)
	visible = false


func _point(id: String, pos: Vector3) -> void:
	points[id] = pos
	links[id] = []


func _link(a: String, b: String) -> void:
	links[a].append(b)
	links[b].append(a)


func _road(a: String, b: String, width: float) -> void:
	var start: Vector3 = points[a]
	var end: Vector3 = points[b]
	var id := a + "/" + b
	if not PLAN.data.bends.has(id):
		_link(a, b)
		_reserve(id, start, end, width, Color("e9b452be"), 0.035)
		return
	var control: Array = PLAN.data.bends[id]
	var handle := Vector3(control[0], start.y, control[1])
	var line := PackedVector2Array([Vector2(start.x, start.z)])
	var previous := a
	for i in range(1, 13):
		var t := i/12.0
		var pos := start.lerp(handle,t).lerp(handle.lerp(end,t),t)
		line.append(Vector2(pos.x, pos.z))
		if i == 6:
			_point(id, pos)
			_link(previous, id)
			previous = id
	_link(previous, b)
	var polygon := Geometry2D.offset_polyline(line, width/2, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)[0]
	_reserve_polygon(id, polygon, start.y, Color("e9b452be"), 0.035)


func _reserve(id: String, a: Vector3, b: Vector3, width: float, color: Color, lift: float) -> void:
	var line := PackedVector2Array([Vector2(a.x,a.z), Vector2(b.x,b.z)])
	var poly := Geometry2D.offset_polyline(line, width/2, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)[0]
	_reserve_polygon(id, poly, a.y, color, lift)


func _reserve_polygon(id: String, poly: PackedVector2Array, height: float, color: Color, lift: float) -> void:
	var rect := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		rect = rect.expand(p)
	var preview := SurfaceTool.new()
	preview.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in Geometry2D.triangulate_polygon(poly):
		preview.add_vertex(Vector3(poly[idx].x, height+lift, poly[idx].y))
	var tile := MeshInstance3D.new()
	tile.mesh = preview.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 2 if lift > .05 else 1
	tile.material_override = mat
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	reservations.append({"id":id, "rect":rect, "height":height, "polygon":poly})


func _plot(plot: Dictionary, district: Dictionary) -> void:
	var road: Vector3 = points[plot.access]
	var normal := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(plot.yaw))
	var center := Vector3(plot.center[0], road.y, plot.center[1])
	var door: Vector3 = center + normal*plot.depth*0.5
	var size := Vector2(plot.width, plot.depth)
	var rect := Rect2(Vector2(center.x, center.z)-size/2, size)
	var polygon := PackedVector2Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		polygon.append(rect.get_center() + (corner*size*.5).rotated(-deg_to_rad(plot.yaw)))
	lots[plot.id] = {"polygon":polygon,"rect":rect, "height":road.y, "door":door, "normal":normal}
	var stop: String = "door_" + plot.id
	_point(stop, door + normal*0.75)
	_link(plot.access, stop)
	_reserve(stop, road, points[stop], ENTRY_WIDTH, Color("6cf4daeb"), 0.065)
	_reserve(stop, points[stop], door, ENTRY_WIDTH, Color("6cf4daeb"), 0.065)
	var a := center - normal*size.y/2
	var b := center + normal*size.y/2
	_strip(a, b, size.x, Color("ffe8b8"), 0.045)
	_strip(a+normal*0.09, b-normal*0.09, size.x-0.18, Color(district.color), 0.06)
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
	var overview: bool = not $"../Camera".current
	$Legend/Key.visible = overview
	for label in labels:
		label.no_depth_test = overview
		label.pixel_size = 0.039 if overview else 0.016


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_P and event.pressed and not event.echo:
		visible = not visible
		get_viewport().set_input_as_handled()

extends Node3D
## Blender and collision proxies share one set of endpoints in Godot metres.
@export var buildings_enabled := true
@export var crossings_enabled := true
const PLAN := preload("res://data/town/terrace_plan.json")
var frontage_labels: Array[Label3D] = []
var crossings: Array[Array] = []
var half_width: float = PLAN.data.crossing_width / 2.0


func _init() -> void:
	for spec in PLAN.data.crossings:
		crossings.append([Vector3(spec.high[0], spec.high[1], spec.high[2]),
			Vector3(spec.low[0], spec.low[1], spec.low[2])])


func _ready() -> void:
	$Blueprint.look_at(Vector3(-2, 0, 0), Vector3.FORWARD)
	$Sketch.look_at(Vector3(-6, 4, 0))
	$Overview.look_at(Vector3(3, 0, 1))
	for plate: MeshInstance3D in $Terrain.find_children("Plateau_*", "MeshInstance3D", true, false):
		plate.create_trimesh_collision()
		_guard_plate(plate)
	$Infrastructure.visible = crossings_enabled
	if crossings_enabled:
		Hd2dOcclusionSetup.apply_to_scene($Infrastructure)
	_southern_woods()
	$Roads.build($Plan.reservations)
	if buildings_enabled:
		_place_buildings()
		$Plan.visibility_changed.connect(_sync_plan)
		_sync_plan()
	if crossings_enabled:
		for i in crossings.size():
			_ramp(crossings[i][0], crossings[i][1], PLAN.data.crossings[i].kind in ["arch", "pier"])
			if PLAN.data.crossings[i].kind == "pier":
				var end: Vector3 = crossings[i][1]
				var offset := (end - Vector3(crossings[i][0])).cross(Vector3.UP).normalized()*half_width
				_guard(end-offset, end+offset)


func _guard_plate(plate: MeshInstance3D) -> void:
	# Cancel interior triangle edges. All meshes are exported in world coordinates.
	var top := plate.get_aabb().end.y
	var faces := plate.mesh.get_faces()
	var edges := {}
	for i in range(0, faces.size(), 3):
		if minf(faces[i].y, minf(faces[i+1].y, faces[i+2].y)) < top - 0.01:
			continue
		for j in 3:
			var a := faces[i+j]
			var b := faces[i+(j+1)%3]
			var key := [a, b] if a < b else [b, a]
			if not edges.erase(key):
				edges[key] = true
	for edge in edges:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var cut := false
		if crossings_enabled:
			for i in crossings.size():
				var c := crossings[i]
				# Stairs sit on the lower terrace. Only a free span crosses two separate lips.
				var bridge: bool = PLAN.data.crossings[i].kind == "arch"
				var lip: Vector3 = c[1] if bridge and absf(c[1].y-top) < 0.01 else c[0]
				var axis := (b-a).normalized()
				if absf(lip.y-top) > 0.01 and absf(c[1].y-top) > 0.01:
					continue
				var mid := a + axis * axis.dot(lip-a)
				if mid.distance_to(Vector3(lip.x, top, lip.z)) > 0.01:
					continue
				if (mid-a).dot(axis) >= half_width and (b-mid).dot(axis) >= half_width:
					_guard(a, mid-axis*half_width)
					_guard(mid+axis*half_width, b)
					cut = true
					break
		if not cut:
			_guard(a, b)


func _guard(a: Vector3, b: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.12, 1.6 + absf(a.y-b.y), Vector2(a.x-b.x, a.z-b.z).length() + 0.08)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = (a+b)*0.5 + Vector3.UP*0.78
	col.rotation.y = atan2(b.x-a.x, b.z-a.z)
	$EdgeGuards.add_child(col)


func _ramp(high: Vector3, low: Vector3, bridge: bool) -> void:
	var lateral := (high-low).cross(Vector3.UP).normalized()
	var base := Vector3(high.x, low.y, high.z)
	var points := PackedVector3Array()
	for side in [-half_width, half_width]:
		var offset: Vector3 = lateral * side
		if bridge:
			# A thin deck leaves the ravine accessible below the arch.
			points.append_array([low+offset, high+offset, low+offset-Vector3.UP*0.4, high+offset-Vector3.UP*0.4])
		else:
			points.append_array([low+offset, high+offset, base+offset])
		_guard(low+offset, high+offset)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var col := CollisionShape3D.new()
	col.shape = hull
	$CrossingCollisions.add_child(col)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode in [KEY_B, KEY_C] and event.pressed and not event.echo:
		var view: Camera3D = $Sketch if event.keycode == KEY_B else $Blueprint
		if view.current:
			$Camera.make_current()
		else:
			view.make_current()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.keycode == KEY_F and event.pressed and not event.echo:
		$ForestPreview.visible = not $ForestPreview.visible
		$ForestPreview.collision_layer = 1 if $ForestPreview.visible else 0
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed and not event.echo:
		if $Overview.current:
			$Camera.make_current()
		else:
			$Overview.make_current()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var camera := $Camera as FollowCamera
	for label in frontage_labels:
		var distance: float = $Player.global_position.distance_to(label.get_parent().global_position)
		label.visible = camera.current and distance < 2.4
		label.modulate.a = 1.0 - smoothstep(1.5, 2.4, distance)
	var descending: bool = $Player.position.x > 10 and $Player.position.z > 25.5 and crossings_enabled
	if descending and not camera.is_in_vista():
		camera.enter_vista(Vector3(3, 18, 14), Vector3(1.5, -1.4, -1), 38)
	elif not descending and camera.is_in_vista():
		camera.exit_vista()


func _physics_process(_delta: float) -> void:
	$Player.step_sound = surface_sound($Player.position)


func surface_sound(pos: Vector3) -> String:
	if crossings_enabled:
		var deck: Dictionary = PLAN.data.planks
		if absf(pos.y) < .15 and pos.x >= deck.low[0] and pos.x <= deck.high[0] and absf(pos.z-deck.low[2]) < 1.04:
			return "wood"
		for i in crossings.size():
			var high: Vector3 = crossings[i][0]
			var low: Vector3 = crossings[i][1]
			var t := (pos-low).dot(high-low) / high.distance_squared_to(low)
			if t >= 0 and t <= 1 and pos.distance_to(low.lerp(high, t)) < half_width:
				return "wood" if PLAN.data.crossings[i].kind in ["wood", "pier"] else "stone"
	for area in $Plan.reservations:
		if absf(area.height-pos.y) < 0.15 and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), area.polygon):
			return "stone"
	return "step"


func _sync_plan() -> void:
	# The planning overlay replaces visuals only. Keep the live street collisions.
	$Buildings.visible = not $Plan.visible


func _place_buildings() -> void:
	var kit := preload("res://scripts/overworld/TownAssetKit.gd").new()
	for plot in PLAN.data.plots:
		var id: String = plot.id
		var lot: Dictionary = $Plan.lots[id]
		var normal: Vector3 = lot.normal
		var rect: Rect2 = lot.rect
		var body := StaticBody3D.new()
		body.name = id
		body.position = Vector3(rect.get_center().x, lot.height, rect.get_center().y)
		body.rotation.y = atan2(normal.x, normal.z)
		$Buildings.add_child(body)
		var visual := kit.create(id)
		visual.name = "Exterior"
		body.add_child(visual)
		for mesh in visual.find_children("*", "MeshInstance3D", true, false):
			Hd2dOcclusionSetup.equip_building(mesh)
		var spec: Dictionary = kit.entries[id]
		var footprint := kit.footprint(id)
		var size := footprint.size
		var center := footprint.get_center()
		if spec.sockets.has("Door"):
			# Exclude roof overhangs. Match the stone plinth and the door plane.
			size = Vector2(rect.size.x - .94, spec.sockets.Door[2]*2)
			center = Vector2.ZERO
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x, minf(spec.bounds[4], 2.5), size.y)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(center.x, shape.size.y/2, center.y)
		body.add_child(collision)
		var approach := Marker3D.new()
		approach.name = "Approach"
		body.add_child(approach)
		approach.global_position = $Plan.points["door_"+id]

		var socket := visual.get_node("Door" if spec.sockets.has("Door") else "Operate") as Marker3D
		var label := Label3D.new()
		label.text = spec.label + "\n▾"
		label.position.y = 2.85
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = .00085
		label.font_size = 30
		label.outline_size = 8
		label.modulate = Color("ffe5a2")
		label.visible = false
		socket.add_child(label)
		frontage_labels.append(label)

func _southern_woods() -> void:
	var kit := preload("res://scripts/overworld/TownAssetKit.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var trunk := CylinderShape3D.new()
	trunk.radius = .22
	trunk.height = 1.6
	# Stagger the rows, leaving a clear corridor either side of the south road.
	var templates := {}
	for row in 6:
		for column in 15:
			var x := -29.0 + column*3.45 + rng.randf_range(-.68,.68)
			var z := 31.5 + row*2.24 + rng.randf_range(-.62,.62)
			if x > 11 or (x > 4 and z > 41) or (x < -19 and z > 34) or (x < -16 and z > 40):
				continue
			if absf(x+13) < 2.65 or (x > -13 and z > 34 and z < 41.5):
				continue
			if absf(x+4) < 6 and z < 39:
				continue
			if row < 2 and rng.randf() < .36:
				continue
			var id := "hero_oak" if rng.randf() < .53 else "hero_pine"
			var tree: Node3D
			if templates.has(id):
				tree = templates[id].duplicate()
			else:
				tree = kit.create(id)
				templates[id] = tree
			tree.position = Vector3(x,PLAN.data.districts.Woodland.height,z)
			tree.rotation.y = rng.randf_range(-PI, PI)
			tree.scale = Vector3.ONE * rng.randf_range(.62,1.0)
			$ForestPreview.add_child(tree)
			var col := CollisionShape3D.new()
			col.shape = trunk
			col.position = tree.position + Vector3.UP*.8
			$ForestPreview.add_child(col)

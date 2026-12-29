extends Node3D
## M1 traversal sandbox. Plateau lips and safety walls come from the imported mesh.
@export var temporary_crossings := true
# High lip and low foot, in Godot metres. Pairs match terrace_plan.json.
const CROSSINGS := [
	[Vector3(-19, 4.6, 3.4), Vector3(-19, 0, 10.9)],
	[Vector3(-4, 5.2, 0.8), Vector3(-4, 0, 8.8)],
	[Vector3(-7.85, 10.2, -11), Vector3(-7.85, 5.2, -4.8)],
	[Vector3(3.08, 6.6, -10.1), Vector3(3.08, 5.2, -6.9)],
	[Vector3(12, 0, 12.5), Vector3(19, -4, 12.5)],
	[Vector3(21, -4, 10.5), Vector3(21, -8, 3.5)],
	[Vector3(23, -8, 1.5), Vector3(30, -12, 1.5)],
]
const HALF_WIDTH := 1.2


func _ready() -> void:
	$Overview.look_at(Vector3(3, 0, 1))
	for plate: MeshInstance3D in $Terrain.find_children("Plateau_*", "MeshInstance3D", true, false):
		plate.create_trimesh_collision()
		_guard_plate(plate)
	if temporary_crossings:
		for crossing in CROSSINGS:
			_ramp(crossing[0], crossing[1])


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
		if temporary_crossings:
			for c in CROSSINGS:
				var lip: Vector3 = c[0]
				var axis := (b-a).normalized()
				if absf(lip.y-top) > 0.01 and absf(c[1].y-top) > 0.01:
					continue
				var mid := a + axis * axis.dot(lip-a)
				if mid.distance_to(Vector3(lip.x, top, lip.z)) > 0.01:
					continue
				if (mid-a).dot(axis) >= HALF_WIDTH and (b-mid).dot(axis) >= HALF_WIDTH:
					_guard(a, mid-axis*HALF_WIDTH)
					_guard(mid+axis*HALF_WIDTH, b)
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


func _ramp(high: Vector3, low: Vector3) -> void:
	var lateral := (high-low).cross(Vector3.UP).normalized()
	var base := Vector3(high.x, low.y, high.z)
	var points := PackedVector3Array()
	for side in [-HALF_WIDTH, HALF_WIDTH]:
		var offset: Vector3 = lateral * side
		points.append_array([low+offset, high+offset, base+offset])
		_guard(low+offset, high+offset)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var col := CollisionShape3D.new()
	col.shape = hull
	$TemporaryRamps.add_child(col)
	var visual := MeshInstance3D.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := [0, 1, 4, 0, 4, 3, 0, 2, 1, 3, 4, 5]
	for i in triangles.size():
		var p := points[triangles[i]]
		var uv := Vector2(p.dot(lateral), (p-low).dot((high-low).normalized())) if i < 6 else Vector2(p.dot(lateral.cross(Vector3.UP)), p.y)
		surface.set_uv(uv / 1.6)
		surface.add_vertex(p)
	surface.generate_normals()
	visual.mesh = surface.commit()
	var soil := StandardMaterial3D.new()
	soil.albedo_texture = preload("res://assets/textures/dirt_path.png")
	soil.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	soil.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override = soil
	$TemporaryRamps.add_child(visual)


func _unhandled_key_input(event: InputEvent) -> void:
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
	var descending: bool = $Player.position.x > 8.5 and temporary_crossings
	if descending and not camera.is_in_vista():
		camera.enter_vista(Vector3(3, 18, 14), Vector3(1.5, -1.4, -1), 38)
	elif not descending and camera.is_in_vista():
		camera.exit_vista()

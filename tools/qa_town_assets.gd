extends SceneTree

var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _run() -> void:
	var gallery = load("res://scenes/overworld/TownAssetGallery.tscn").instantiate()
	root.add_child(gallery)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town/terrace_plan.json"))
	var plots := {}
	var covered := {}
	for plot in plan.plots:
		plots[plot.id] = plot
	for id in gallery.ids:
		gallery.show_asset(id)
		var spec: Dictionary = gallery.kit.entries[id]
		var parts: Array = gallery.model.find_children("*", "MeshInstance3D", true, false)
		check(not parts.is_empty(), id + " missing geometry")
		var actual := AABB()
		for part in parts:
			var box: AABB = part.global_transform * part.get_aabb()
			actual = actual.merge(box) if actual.has_volume() else box
		var rect := Rect2(actual.position.x, actual.position.z, actual.size.x, actual.size.z)
		var expected: Rect2 = gallery.kit.footprint(id)
		check(absf(actual.position.y) < .002 and absf(actual.end.y-spec.bounds[4]) < .002, id+" ground/height")
		check(rect.position.distance_to(expected.position) < .002 and rect.end.distance_to(expected.end) < .002, id+" footprint")
		if spec.has("plot"):
			var plot: Dictionary = plots[spec.plot]
			covered[spec.plot] = true
			var extent := Vector2(plot.width, plot.depth)
			check(Rect2(-extent/2, extent).encloses(rect), id+" exceeds plot")
			var access := "Door" if spec.group == "建筑" else "Operate"
			var point = gallery.model.get_node_or_null(access)
			check(point is Marker3D and point.position.z > 0 and is_zero_approx(point.position.y), id+" access")
			for key in spec.sockets:
				var p: Vector3 = gallery.model.get_node(key).position
				check(absf(p.x) <= extent.x/2 and absf(p.z) <= extent.y/2, id+" socket "+key)
	for key in plots:
		check(covered.has(key), "Missing plot "+key)
	print("Town kit %d assets, %d plots, %d errors" % [gallery.ids.size(), covered.size(), failures])
	quit(1 if failures else 0)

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
		if spec.get("vegetation", false):
			var cards := 0
			for part in parts:
				for i in part.mesh.get_surface_count():
					var mat = part.get_active_material(i)
					check(mat is ShaderMaterial, id+" wind shader")
					check((part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0, id+" wind weights")
					if mat is ShaderMaterial and mat.shader == preload("res://assets/shaders/hd2d_bayer_occlusion_foliage.gdshader"):
						cards += 1
						check(mat.get_shader_parameter("albedo_tex") != null, id+" leaf texture")
			if id not in ["roots", "snag"]:
				check(cards > 0, id+" missing leaf cards")
			if id in ["ivy", "roots", "cliff_bush"]:
				var anchor = gallery.model.get_node_or_null("Cliff")
				check(anchor is Marker3D and anchor.position.y >= 0 and anchor.position.y <= actual.end.y+.002, id+" cliff anchor")
				if id != "cliff_bush":
					check(actual.size.y > 1 and anchor.position.y > 1, id+" hanging depth")
		if spec.group == "探窟装备" or id == "stall":
			var operate = gallery.model.get_node_or_null("Operate")
			check(operate is Marker3D and operate.position.z >= actual.end.z+.59, id+" approach")
		if id == "cage":
			var lift = gallery.model.get_node_or_null("Lift")
			check(lift is Marker3D and actual.has_point(lift.position) and lift.position.y > actual.end.y-.1, "cage lift")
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
	for group in ["生活装饰", "探窟装备"]:
		gallery.compare_props(group)
		check(gallery.model.get_child_count() == 4, group)
	gallery.compare_trees()
	check(gallery.model.get_child_count() == 5, "Tree comparison")
	gallery.show_asset("fir")
	for key in plots:
		check(covered.has(key), "Missing plot "+key)
	print("Town kit %d assets, %d plots, %d errors" % [gallery.ids.size(), covered.size(), failures])
	quit(1 if failures else 0)

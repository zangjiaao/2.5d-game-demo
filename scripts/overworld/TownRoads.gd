extends MeshInstance3D
## Union angled streets and plazas at each elevation before triangulating.
const TILE := 3.2


func build(reservations: Array[Dictionary]) -> void:
	var layers := {}
	for area in reservations:
		if not layers.has(area.height):
			layers[area.height] = []
		layers[area.height].append(area.polygon)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in layers:
		_pave(surface, y, layers[y])
	if layers.is_empty():
		mesh = null
		return
	surface.index()
	surface.generate_tangents()
	mesh = surface.commit()
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = preload("res://assets/textures/beauty_corner/bc_cobble_calm_albedo.png")
	stone.vertex_color_use_as_albedo = true
	stone.normal_enabled = true
	stone.normal_scale = .45
	stone.roughness = .9
	stone.normal_texture = preload("res://assets/textures/beauty_corner/bc_cobble_calm_normal.png")
	stone.roughness_texture = preload("res://assets/textures/beauty_corner/bc_cobble_calm_roughness.png")
	stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	material_override = stone
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pave(surface: SurfaceTool, y: float, strips: Array) -> void:
	var regions: Array[PackedVector2Array] = []
	for strip in strips:
		var outline: PackedVector2Array = strip
		for i in range(regions.size()-1, -1, -1):
			var merged := Geometry2D.merge_polygons(outline, regions[i])
			if merged.size() == 1:
				outline = merged[0]
				regions.remove_at(i)
		regions.append(outline)
	# A ring around a house cannot merge into a single simple polygon.
	# Remove shared junctions once so the two paved surfaces never flicker.
	var paved: Array[PackedVector2Array] = []
	for region in regions:
		var pieces := [region]
		for previous in paved:
			var remaining := []
			for piece in pieces:
				remaining.append_array(Geometry2D.clip_polygons(piece, previous))
			pieces = remaining
		paved.append_array(pieces)
	for polygon in paved:
		var indices := Geometry2D.triangulate_polygon(polygon)
		assert(not indices.is_empty(), "Invalid paving at elevation %s" % y)
		for idx in indices:
			var p := polygon[idx]
			surface.set_color(Color(.74, .74, .74))
			surface.set_normal(Vector3.UP)
			surface.set_uv(p/TILE)
			surface.add_vertex(Vector3(p.x, y+0.015, p.y))

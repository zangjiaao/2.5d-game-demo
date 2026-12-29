extends MeshInstance3D
## Union axis-aligned strips per elevation. Subdivide at every boundary so that
## intersections share one paving surface, including the short door approaches.
const TILE := 3.2
const BORDER := 0.14


func build(reservations: Array[Dictionary]) -> void:
	var layers := {}
	for area in reservations:
		if not layers.has(area.height):
			layers[area.height] = []
		layers[area.height].append(area.rect)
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
	stone.normal_texture = preload("res://assets/textures/beauty_corner/bc_cobble_calm_normal.png")
	stone.roughness_texture = preload("res://assets/textures/beauty_corner/bc_cobble_calm_roughness.png")
	stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	material_override = stone
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pave(surface: SurfaceTool, y: float, strips: Array) -> void:
	var xs := {}
	var zs := {}
	for rect: Rect2 in strips:
		var inner := rect.grow(-BORDER)
		for corner in [rect.position, rect.end, inner.position, inner.end]:
			xs[snappedf(corner.x, 0.001)] = true
			zs[snappedf(corner.y, 0.001)] = true
	var x := xs.keys()
	var z := zs.keys()
	x.sort()
	z.sort()
	for i in range(1, x.size()):
		for j in range(1, z.size()):
			var a := Vector2(x[i-1], z[j-1])
			var b := Vector2(x[i], z[j])
			var center := (a+b)/2
			for rect: Rect2 in strips:
				if not rect.has_point(center):
					continue
				var tint := Color.WHITE
				for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
					var sample: Vector2 = center + direction*BORDER
					if not strips.any(func(r: Rect2): return r.has_point(sample)):
						tint = Color(0.56, 0.48, 0.39)
						break
				for p: Vector2 in [a, Vector2(b.x,a.y), b, a, b, Vector2(a.x,b.y)]:
					surface.set_color(tint)
					surface.set_normal(Vector3.UP)
					surface.set_uv(p/TILE)
					surface.add_vertex(Vector3(p.x, y+0.015, p.y))
				break

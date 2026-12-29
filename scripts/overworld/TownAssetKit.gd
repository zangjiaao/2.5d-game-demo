extends RefCounted

const CATALOG = "res://data/town/catalog.json"
var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))

func footprint(id: String) -> Rect2:
	var b: Array = entries[id].bounds
	return Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1])

func create(id: String) -> Node3D:
	var entry: Dictionary = entries[id]
	var scene: PackedScene = load(entry.scene)
	var model := scene.instantiate() as Node3D
	model.name = id
	for key in entry.sockets:
		var point: Array = entry.sockets[key]
		var marker := Marker3D.new()
		marker.name = key
		marker.position = Vector3(point[0], point[1], point[2])
		model.add_child(marker)
	for part in model.find_children("*", "MeshInstance3D", true, false):
		if entry.get("vegetation", false):
			Hd2dOcclusionSetup.equip_plant(part, entry.bounds[4] > 1.5 and not entry.sockets.has("Cliff"))
			continue
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return model

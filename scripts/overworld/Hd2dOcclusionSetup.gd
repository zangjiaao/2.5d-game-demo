class_name Hd2dOcclusionSetup
extends RefCounted
## Unified Scheme D HD-2D Screen-Space Depth-Aware Occlusion Setup.
## Equips marked occluders across ANY overworld scene (BeautyCornerDemo, AbyssEdgeTown, etc.):
##  - Solid architecture (buildings, roofs, walls, windows, doors, beams, signs, arches, bridges):
##      hd2d_bayer_occlusion_solid.gdshader (cull_back -> ZERO hollow interior backfaces!)
##  - Double-sided pixel foliage (trees, bushes, ferns, ivy):
##      hd2d_bayer_occlusion_foliage.gdshader (cull_disabled)
##  - Ground roads, stairs, cliffs, terrain & ground grass:
##      Protected (never clipped, never tagged as occluder!)
##  - Walkable bridges (ArchBridge, WharfCrane):
##      min_clip_height_offset = +0.12 (protects bridge road under feet; clips arch when walking beneath!)
##  - Disables golden OccludedSilhouette on Player per Scheme D spec.

const SOLID_SHADER := preload("res://assets/shaders/hd2d_bayer_occlusion_solid.gdshader")
const FOLIAGE_SHADER := preload("res://assets/shaders/hd2d_bayer_occlusion_foliage.gdshader")
const WINDMILL_SPIN_SCRIPT := preload("res://scripts/overworld/WindmillRotorSpin.gd")

# Node-name substrings that identify non-occludable ground/terrain/stairs (NEVER clip!)
const PROTECTED_TERRAIN_KEYS: Array[String] = [
	"market", "alley", "strip", "approach", "overlookbase", "overlookpaving", "woodenbridge",
	"grass", "promenade", "paving", "terrace", "bastion", "stair", "cliff", "abyss",
	"ocean", "cloud", "slope", "floor", "ground", "buttress", "wallgrass", "fountain",
	"depthdofquad", "contactshadow", "occludedsilhouette", "bunting"
]

# Node-name substrings that identify occludable buildings, arches, gates, pillars & trees
const OCCLUDER_SOLID_KEYS: Array[String] = [
	"tavern", "orphanage", "clocktower", "guildhall", "shophouse", "house", "forge",
	"apothecary", "townGate", "towngate", "archbridge", "wharfcrane", "windmill",
	"marketstall", "lamppost", "bench", "cargo", "fgwall", "fgpillar", "rail", "parapet",
	"upperbghouse", "upperbgwindmill", "upperbgcargo", "upperbglamp"
]

const OCCLUDER_BRIDGE_KEYS: Array[String] = [
	"archbridge", "wharfcrane"
]

const OCCLUDER_FOLIAGE_KEYS: Array[String] = [
	"tree", "oak", "pine", "broadleaf", "cypress", "bush", "fern", "ivy"
]


static func apply_to_scene(root: Node, cobble_normal: float = 0.44, wall_normal: float = 0.50, roof_normal: float = 0.58) -> int:
	# Scheme D Req 2: disable golden silhouette overlay on Player
	var sil := root.get_node_or_null("Player/OccludedSilhouette") as Node3D
	if sil != null:
		sil.visible = false

	var tagged_count := 0
	tagged_count += _walk_node(root, root, cobble_normal, wall_normal, roof_normal)
	return tagged_count


static func _walk_node(node: Node, root: Node, cobble_n: float, wall_n: float, roof_n: float) -> int:
	var count := 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name == "DepthDofQuad" or mi.name == "ContactShadow" or mi.name == "OccludedSilhouette":
			return 0
		if mi.mesh != null:
			# Auto-attach global-wind rotational script to every split Windmill_Rotor in any scene!
			if mi.name == "Windmill_Rotor" and mi.get_script() == null and not Engine.is_editor_hint():
				mi.set_script(WINDMILL_SPIN_SCRIPT)
				mi.set_process(true)
				if mi.has_method("_ready"):
					mi.call("_ready")
			var role := _classify_mesh(mi, root)
			if role == "solid" or role == "bridge" or role == "foliage" or role == "foliage_no_occ":
				count += _equip_occluder(mi, role, wall_n, roof_n)
			elif role == "terrace_mixed":
				# SM_BC_DioramaTerrace contains both Cobble/Cliff (protected) and StoneWall/FgWall/Lamp/Bench (occludable)
				count += _equip_mixed_terrace(mi, cobble_n, wall_n)
			else:
				_tune_protected_mesh(mi, cobble_n, wall_n)
	for child in node.get_children():
		count += _walk_node(child, root, cobble_n, wall_n, roof_n)
	return count


static func _ancestor_names_lower(node: Node, root: Node) -> Array[String]:
	var out: Array[String] = []
	var cur: Node = node
	while cur != null and cur != root:
		out.append(cur.name.to_lower())
		cur = cur.get_parent()
	return out


static func _any_key_match(names: Array[String], keys: Array[String]) -> bool:
	for n in names:
		for k in keys:
			if k in n:
				return true
	return false


static func _classify_mesh(mi: MeshInstance3D, root: Node) -> String:
	var names := _ancestor_names_lower(mi, root)
	# Special case: Beauty Corner combined terrace GLB (has both cobble floor and foreground stone pillars/walls)
	for n in names:
		if "dioramaterrace" in n:
			return "terrace_mixed"
	# Explicitly protect ground-hugging wall grass from occlusion (still gets gentle wind sway!)
	for n in names:
		if "wallgrass" in n:
			return "foliage_no_occ"
	if _any_key_match(names, OCCLUDER_BRIDGE_KEYS):
		return "bridge"
	if _any_key_match(names, OCCLUDER_FOLIAGE_KEYS):
		return "foliage"
	# Check buildings/arches/gates/stalls/pillars BEFORE generic terrace/market keywords (e.g. SouthMarketHouse, WestTavernTerrace)
	for n in names:
		if "westtavernterrace" in n or "westtavernpaving" in n or "westtavernstairs" in n:
			return "protected"
	if _any_key_match(names, OCCLUDER_SOLID_KEYS):
		return "solid"
	if _any_key_match(names, PROTECTED_TERRAIN_KEYS):
		return "protected"
	return "protected"


# Catalog models have stable semantic tags independent of node names.
static func equip_building(mesh: MeshInstance3D) -> void:
	_equip_occluder(mesh, "solid", 0.50, 0.58)


static func equip_plant(mesh: MeshInstance3D, can_occlude: bool) -> void:
	_equip_occluder(mesh, "foliage" if can_occlude else "foliage_no_occ", 0.50, 0.58)


static func _equip_occluder(mi: MeshInstance3D, role: String, wall_n: float, roof_n: float) -> int:
	var scount := mi.mesh.get_surface_count()
	var is_bridge := (role == "bridge")
	var is_foliage_node := (role == "foliage" or role == "foliage_no_occ")
	var occ_enabled := (role != "foliage_no_occ")
	var equipped_any := false

	for i in range(scount):
		var mat := mi.get_active_material(i)
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var is_alpha_card := is_foliage_node and (sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or "foliage" in sm.resource_name.to_lower() or "card" in sm.resource_name.to_lower())
			if is_alpha_card:
				var fmat := _make_foliage_occ_mat(sm)
				fmat.set_shader_parameter("occlusion_enabled", occ_enabled)
				mi.set_surface_override_material(i, fmat)
			else:
				var rad_scale := 1.12 if is_foliage_node else 1.0
				var min_h := 0.12 if is_bridge else -0.35
				var smat := _make_solid_occ_mat(sm, wall_n, roof_n, rad_scale, min_h)
				smat.set_shader_parameter("occlusion_enabled", occ_enabled)
				if is_foliage_node:
					# Tree trunk COLOR_0 stores wind-flex weight (NOT vertex albedo AO!), so disable albedo multiply & enable trunk flex!
					smat.set_shader_parameter("use_vertex_color", false)
					smat.set_shader_parameter("wind_bend_scale", 0.34)
				mi.set_surface_override_material(i, smat)
			equipped_any = true

	if equipped_any and occ_enabled and not mi.is_in_group("hd2d_occluder"):
		mi.add_to_group("hd2d_occluder")
		if is_bridge:
			mi.set_meta("hd2d_is_bridge", true)
	return 1 if (equipped_any and occ_enabled) else 0


static func _equip_mixed_terrace(mi: MeshInstance3D, cobble_n: float, wall_n: float) -> int:
	var scount := mi.mesh.get_surface_count()
	var equipped_any := false
	for i in range(scount):
		var mat := mi.get_active_material(i)
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var mname := sm.resource_name.to_lower()
			if "cobble" in mname or "cliff" in mname:
				var dup := sm.duplicate() as StandardMaterial3D
				_tune_standard_mat(dup, cobble_n, wall_n)
				mi.set_surface_override_material(i, dup)
			else:
				# Foreground walls, pillars, streetlamp & bench on terrace: protect anything <= player feet (+0.10)
				mi.set_surface_override_material(i, _make_solid_occ_mat(sm, wall_n, 0.58, 1.0, 0.10))
				equipped_any = true
	if equipped_any and not mi.is_in_group("hd2d_occluder"):
		mi.add_to_group("hd2d_occluder")
		mi.set_meta("hd2d_is_mixed_terrace", true)
	return 1 if equipped_any else 0


static func _make_solid_occ_mat(sm: StandardMaterial3D, wall_n: float, roof_n: float, rad_scale: float, min_h_off: float) -> ShaderMaterial:
	var mname := sm.resource_name.to_lower()
	var sh := ShaderMaterial.new()
	sh.shader = SOLID_SHADER
	sh.set_shader_parameter("occlusion_enabled", true)
	sh.set_shader_parameter("occlusion_radius_scale", rad_scale)
	sh.set_shader_parameter("min_clip_height_offset", min_h_off)
	sh.set_shader_parameter("albedo_color", sm.albedo_color)

	if sm.albedo_texture != null:
		sh.set_shader_parameter("use_albedo_tex", true)
		sh.set_shader_parameter("albedo_tex", sm.albedo_texture)
	else:
		sh.set_shader_parameter("use_albedo_tex", false)

	if sm.normal_enabled and sm.normal_texture != null:
		sh.set_shader_parameter("use_normal_tex", true)
		sh.set_shader_parameter("normal_tex", sm.normal_texture)
	else:
		sh.set_shader_parameter("use_normal_tex", false)

	if sm.roughness_texture != null:
		sh.set_shader_parameter("use_roughness_tex", true)
		sh.set_shader_parameter("roughness_tex", sm.roughness_texture)
	else:
		sh.set_shader_parameter("use_roughness_tex", false)

	sh.set_shader_parameter("metallic_val", sm.metallic)
	sh.set_shader_parameter("specular_val", 0.14)

	# Handle emissive windows, lantern glass, rose glass & forge embers uniformly!
	if "windowleaded" in mname or "windowglow" in mname or "roseglass" in mname or "lanternglass" in mname or "ember" in mname or sm.emission_enabled:
		sh.set_shader_parameter("use_vertex_color", false)
		sh.set_shader_parameter("use_emission", true)
		sh.set_shader_parameter("roughness_val", 0.24)
		sh.set_shader_parameter("specular_val", 0.42)
		if sm.emission_texture != null:
			sh.set_shader_parameter("use_emission_tex", true)
			sh.set_shader_parameter("emission_tex", sm.emission_texture)
			var boost := 3.6 if "lantern" in mname else 2.4
			sh.set_shader_parameter("emission_energy", boost)
		else:
			sh.set_shader_parameter("use_emission_tex", false)
			sh.set_shader_parameter("emission_color", sm.emission if sm.emission_enabled else sm.albedo_color)
			sh.set_shader_parameter("emission_energy", maxf(sm.emission_energy_multiplier, 1.5))
	elif "tavernsign" in mname or "banner" in mname or "awning" in mname:
		sh.set_shader_parameter("use_vertex_color", false)
		sh.set_shader_parameter("roughness_val", 0.86)
	else:
		sh.set_shader_parameter("use_vertex_color", true)
		if "roof" in mname:
			sh.set_shader_parameter("normal_scale", roof_n)
			sh.set_shader_parameter("roughness_val", 0.86)
		elif "stone" in mname:
			sh.set_shader_parameter("normal_scale", wall_n)
			sh.set_shader_parameter("roughness_val", 0.88)
		elif "plaster" in mname:
			sh.set_shader_parameter("normal_scale", 0.34)
			sh.set_shader_parameter("roughness_val", 0.92)
		else:
			sh.set_shader_parameter("normal_scale", 0.52)
			sh.set_shader_parameter("roughness_val", 0.86)
	return sh


static func _make_foliage_occ_mat(sm: StandardMaterial3D) -> ShaderMaterial:
	var sh := ShaderMaterial.new()
	sh.shader = FOLIAGE_SHADER
	sh.set_shader_parameter("occlusion_enabled", true)
	sh.set_shader_parameter("occlusion_radius_scale", 1.14)
	sh.set_shader_parameter("min_clip_height_offset", -0.20)
	sh.set_shader_parameter("albedo_color", sm.albedo_color)
	if sm.albedo_texture != null:
		sh.set_shader_parameter("albedo_tex", sm.albedo_texture)
	sh.set_shader_parameter("alpha_scissor_threshold", 0.55)
	sh.set_shader_parameter("roughness_val", 0.92)
	sh.set_shader_parameter("specular_val", 0.06)
	sh.set_shader_parameter("backlight_color", Color(0.32, 0.44, 0.18))
	sh.set_shader_parameter("wind_amplitude", 0.34)
	return sh


static func _tune_protected_mesh(mi: MeshInstance3D, cobble_n: float, wall_n: float) -> void:
	var scount := mi.mesh.get_surface_count()
	for i in range(scount):
		var mat := mi.get_active_material(i)
		if mat is StandardMaterial3D:
			var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			_tune_standard_mat(dup, cobble_n, wall_n)
			mi.set_surface_override_material(i, dup)


static func _tune_standard_mat(sm: StandardMaterial3D, cobble_n: float, wall_n: float) -> void:
	var mname := sm.resource_name.to_lower()
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sm.alpha_scissor_threshold = 0.55
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.roughness = 0.92
		sm.metallic_specular = 0.06
		return
	sm.metallic_specular = 0.14
	if "cobble" in mname:
		sm.vertex_color_use_as_albedo = true
		sm.normal_scale = cobble_n
		sm.roughness = maxf(sm.roughness, 0.78)
		sm.metallic_specular = 0.20
	elif "cliff" in mname:
		sm.vertex_color_use_as_albedo = true
		sm.normal_scale = wall_n
		sm.roughness = maxf(sm.roughness, 0.90)

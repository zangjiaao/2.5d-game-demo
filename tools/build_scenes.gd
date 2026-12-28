extends SceneTree

const PIXEL_SIZE := 0.025
const FOOT_OFFSET_Y := 26.0


func _initialize() -> void:
	print("=== Building Monumental Milestone 3 HD-2D Abyss World ===")
	_ensure_dirs()
	_build_transition_overlay()
	_build_title_overlay()
	_build_overworld_hud()
	_build_dialogue_box()
	_build_pause_menu()
	_build_shop_overlay()
	_build_blacksmith_overlay()
	_build_guild_overlay()
	_build_battle_hud()
	_build_damage_popup()
	_build_battle_unit()
	_build_battle_arena()
	_build_town_zone()
	_build_orphanage_interior_zone()
	_build_tavern_interior_zone()
	_build_forest_zone()
	_build_abyss_layer1_zone()
	_build_abyss_layer2_zone()
	_build_game_root()
	print("=== All Dual-Layer Open-World Abyss scenes saved successfully ===")
	quit(0)


func _ensure_dirs() -> void:
	for d in ["res://scenes/main", "res://scenes/overworld", "res://scenes/battle", "res://scenes/ui"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))


func _set_owners(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path.is_empty():
			_set_owners(child, root)


func _save_scene(root: Node, path: String) -> void:
	_set_owners(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("Failed to pack scene %s: %d" % [path, err])
		return
	err = ResourceSaver.save(ps, path)
	if err != OK:
		push_error("Failed to save scene %s: %d" % [path, err])
	else:
		print("  Saved: ", path)
	root.free()


func _make_pixel_mat(tex_path: String, uv_scale: Vector3 = Vector3(1, 1, 1), triplanar: bool = true, roughness: float = 0.92, normal_scale: float = 0.80, use_normal: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	if use_normal:
		var norm_path := tex_path.replace("_albedo.png", "_normal.png") if tex_path.ends_with("_albedo.png") else tex_path.replace(".png", "_normal.png")
		if ResourceLoader.exists(norm_path):
			mat.normal_enabled = true
			mat.normal_texture = load(norm_path)
			mat.normal_scale = clampf(normal_scale * 1.32, 0.2, 2.0)
	var rough_path := tex_path.replace("_albedo.png", "_roughness.png") if tex_path.ends_with("_albedo.png") else tex_path.replace(".png", "_roughness.png")
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path)
	mat.roughness = maxf(roughness, 0.90)
	mat.metallic_specular = 0.12
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = triplanar
	mat.uv1_scale = uv_scale
	return mat


func _add_prop_sprite(parent: Node3D, tex_path: String, pos: Vector3, px_size: float, offset_y: float, scale_f: float = 1.0, flip_h: bool = false, shaded: bool = true, tint: Color = Color.WHITE, cast_shadow: bool = true) -> Sprite3D:
	var sp := _make_sprite3d(tex_path, 1, 1, px_size, offset_y, shaded)
	sp.position = pos
	sp.scale = Vector3(scale_f, scale_f, scale_f)
	sp.flip_h = flip_h
	sp.modulate = tint
	if not cast_shadow:
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)
	return sp


func _configure_dir_light_shadows(light: DirectionalLight3D, max_dist: float = 48.0) -> void:
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = max_dist
	light.directional_shadow_fade_start = 0.82


func _make_water_shader_mat(tint: Color, emission_col: Color, emission_str: float, scroll: Vector2) -> ShaderMaterial:
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/water_flow.gdshader")
	if ResourceLoader.exists("res://assets/textures/waterfall_water.png"):
		smat.set_shader_parameter("albedo_tex", load("res://assets/textures/waterfall_water.png"))
	if ResourceLoader.exists("res://assets/textures/waterfall_water_normal.png"):
		smat.set_shader_parameter("normal_tex", load("res://assets/textures/waterfall_water_normal.png"))
	smat.set_shader_parameter("tint_color", tint)
	smat.set_shader_parameter("emission_color", emission_col)
	smat.set_shader_parameter("emission_strength", emission_str)
	smat.set_shader_parameter("scroll_speed", scroll)
	smat.set_shader_parameter("uv_scale", Vector2(0.32, 0.32))
	return smat


func _add_cloud_sea_layer(parent: Node3D, node_name: String, pos: Vector3, diameter: float, crest_col: Color, valley_col: Color, opacity: float, scale_f: float, speed_f: float, phase_f: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter, diameter)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/abyss_cloud_sea.gdshader")
	smat.set_shader_parameter("crest_color", crest_col)
	smat.set_shader_parameter("valley_color", valley_col)
	smat.set_shader_parameter("cloud_opacity", opacity)
	smat.set_shader_parameter("cloud_scale", scale_f)
	smat.set_shader_parameter("drift_speed", speed_f)
	smat.set_shader_parameter("phase_offset", phase_f)
	smat.set_shader_parameter("edge_fade_start", 0.34)
	pm.material = smat
	mi.mesh = pm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _make_emissive_window_mat(col: Color = Color(1.0, 0.72, 0.34), energy: float = 1.15) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	return mat


func _add_storybook_building(parent: Node3D, node_name: String, base_pos: Vector3, size: Vector3, mat_plinth: Material, mat_wall: Material, mat_roof: Material, mat_wood: Material, plaque_text: String = "", has_door: bool = true, has_chimney: bool = true) -> Node3D:
	"""Build a true Made-in-Abyss / Ghibli gabled storybook cliffside house with stone plinth, half-timbered walls, pitched PrismMesh terracotta roof, glowing mullioned windows, timber doorway & chimney!"""
	var house := Node3D.new()
	house.name = node_name
	house.position = base_pos
	parent.add_child(house)

	var w := size.x
	var h := size.y
	var d := size.z
	var plinth_h := 0.50

	# 1. Stone foundation plinth
	_add_box_static(house, "Plinth", Vector3(w + 0.24, plinth_h, d + 0.24), Vector3(0.0, plinth_h * 0.5, 0.0), mat_plinth, Vector3.ZERO, false)
	# 2. Half-timbered plaster main body (solid collider)
	_add_box_static(house, "Walls", Vector3(w, h, d), Vector3(0.0, plinth_h + h * 0.5, 0.0), mat_wall, Vector3.ZERO, true)
	# 3. Dark oak corner timber posts & horizontal eaves trim (pushed +0.02m clear of walls to eliminate Z-fighting!)
	for cx in [-w * 0.5 - 0.02, w * 0.5 + 0.02]:
		for cz in [-d * 0.5 - 0.02, d * 0.5 + 0.02]:
			_add_box_static(house, "TimberPost_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(0.24, h + 0.08, 0.24), Vector3(cx, plinth_h + h * 0.5, cz), mat_wood, Vector3.ZERO, false)
	_add_box_static(house, "EavesBeamS", Vector3(w + 0.55, 0.22, 0.28), Vector3(0.0, plinth_h + h, d * 0.5 + 0.12), mat_wood, Vector3.ZERO, false)
	_add_box_static(house, "EavesBeamN", Vector3(w + 0.55, 0.22, 0.28), Vector3(0.0, plinth_h + h, -d * 0.5 - 0.12), mat_wood, Vector3.ZERO, false)

	# 4. True Pitched Gabled Terracotta Roof (PrismMesh!) + top ridge beam
	var roof_h := clampf(w * 0.34, 1.35, 2.35)
	var roof_mi := MeshInstance3D.new()
	roof_mi.name = "GabledRoof"
	var pm := PrismMesh.new()
	pm.left_to_right = 0.5
	pm.size = Vector3(d + 0.95, roof_h, w + 0.95)
	pm.material = mat_roof
	roof_mi.mesh = pm
	roof_mi.position = Vector3(0.0, plinth_h + h + roof_h * 0.5 - 0.06, 0.0)
	roof_mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	house.add_child(roof_mi)
	_add_box_static(house, "RoofRidge", Vector3(w + 1.05, 0.20, 0.24), Vector3(0.0, plinth_h + h + roof_h - 0.06, 0.0), mat_wood, Vector3.ZERO, false)

	# 5. Cozy Stone Chimney
	if has_chimney:
		_add_box_static(house, "Chimney", Vector3(0.68, roof_h + 0.95, 0.68), Vector3(w * 0.28, plinth_h + h + roof_h * 0.55, -d * 0.18), mat_plinth, Vector3.ZERO, false)
		_add_box_static(house, "ChimneyCap", Vector3(0.86, 0.16, 0.86), Vector3(w * 0.28, plinth_h + h + roof_h + 0.45, -d * 0.18), mat_wood, Vector3.ZERO, false)

	# 6. Warm Glowing Mullioned Windows on South Facade (with 3D cross-mullions for crisp Octopath detail!)
	var mat_win := _make_emissive_window_mat()
	var win_offsets: Array = [-w * 0.28, w * 0.28] if has_door else [-w * 0.26, 0.0, w * 0.26]
	for widx in range(win_offsets.size()):
		var wx: float = win_offsets[widx]
		var wy := plinth_h + h * 0.56
		var wz := d * 0.5 + 0.03
		_add_box_static(house, "WinFrame_%d" % widx, Vector3(0.92, 0.98, 0.12), Vector3(wx, wy, wz), mat_wood, Vector3.ZERO, false)
		_add_box_static(house, "WinGlass_%d" % widx, Vector3(0.72, 0.78, 0.14), Vector3(wx, wy, wz + 0.01), mat_win, Vector3.ZERO, false)
		_add_box_static(house, "WinMullionV_%d" % widx, Vector3(0.08, 0.82, 0.06), Vector3(wx, wy, wz + 0.08), mat_wood, Vector3.ZERO, false)
		_add_box_static(house, "WinMullionH_%d" % widx, Vector3(0.76, 0.08, 0.06), Vector3(wx, wy, wz + 0.08), mat_wood, Vector3.ZERO, false)
		_add_box_static(house, "WinSill_%d" % widx, Vector3(1.06, 0.12, 0.24), Vector3(wx, wy - 0.52, wz + 0.06), mat_wood, Vector3.ZERO, false)

	# 7. Cozy Timber Doorway, Awning Porch & Plaque
	if has_door:
		var door_mat := StandardMaterial3D.new()
		door_mat.albedo_color = Color(0.24, 0.14, 0.09)
		door_mat.roughness = 0.88
		_add_box_static(house, "DoorFrame", Vector3(1.42, 1.98, 0.18), Vector3(0.0, plinth_h + 0.95, d * 0.5 + 0.03), mat_wood, Vector3.ZERO, false)
		_add_box_static(house, "DoorLeaf", Vector3(1.12, 1.78, 0.20), Vector3(0.0, plinth_h + 0.88, d * 0.5 + 0.05), door_mat, Vector3.ZERO, false)
		# Porch canopy awning over doorway
		_add_box_static(house, "PorchCanopy", Vector3(2.15, 0.16, 0.95), Vector3(0.0, plinth_h + 2.02, d * 0.5 + 0.44), mat_roof, Vector3(14.0, 0.0, 0.0), false)
		_add_box_static(house, "DoorStep", Vector3(1.85, 0.24, 0.65), Vector3(0.0, 0.12, d * 0.5 + 0.34), mat_plinth, Vector3.ZERO, false)
		# Warm doorway lantern glow
		var dl := OmniLight3D.new()
		dl.position = Vector3(0.0, plinth_h + 1.82, d * 0.5 + 0.72)
		dl.light_color = Color(1.0, 0.76, 0.38)
		dl.light_energy = 1.65
		dl.omni_range = 6.0
		house.add_child(dl)

	if not plaque_text.is_empty():
		var lbl := Label3D.new()
		lbl.name = "BuildingPlaque"
		lbl.text = plaque_text
		lbl.position = Vector3(0.0, plinth_h + h + roof_h + 0.55, d * 0.15)
		lbl.font_size = 42
		lbl.outline_size = 10
		lbl.modulate = Color(1.0, 0.93, 0.64)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.render_priority = 10
		house.add_child(lbl)
	return house


func _make_tinted_roof_mat(tint: Color) -> StandardMaterial3D:
	var mat := _make_pixel_mat("res://assets/textures/roof_tile.png", Vector3(0.36, 0.36, 0.36), true, 0.85, 0.95)
	mat.albedo_color = tint
	return mat


func _add_terraced_staircase(parent: Node3D, node_name: String, bottom_pos: Vector3, top_pos: Vector3, width: float, steps: int, mat_step: Material, mat_rail: Material) -> void:
	"""Build a smooth Jolt ramp collider + crisp visual stone steps + flanking low stone walls between two elevation tiers."""
	var stair := Node3D.new()
	stair.name = node_name
	parent.add_child(stair)

	var delta := top_pos - bottom_pos
	var horiz := Vector3(delta.x, 0.0, delta.z)
	var run := horiz.length()
	var rise := delta.y
	var slope_len := sqrt(run * run + rise * rise)
	var pitch := atan2(rise, run)
	var yaw := atan2(horiz.x, horiz.z) # +Z local points from bottom -> top

	# Smooth Jolt slope collider (local +Z goes up the ramp from bottom -> top)
	var ramp_pivot := Node3D.new()
	ramp_pivot.name = "RampPivot"
	ramp_pivot.position = (bottom_pos + top_pos) * 0.5
	ramp_pivot.rotation = Vector3(0.0, yaw, 0.0)
	stair.add_child(ramp_pivot)

	var rbody := StaticBody3D.new()
	rbody.name = "RampCollider"
	var thick := 0.36
	# In local space (+Z = uphill), rotating around X by -pitch raises +Z upward!
	rbody.rotation = Vector3(-pitch, 0.0, 0.0)
	rbody.position = Vector3(0.0, -cos(pitch) * (thick * 0.5) + 0.02, sin(pitch) * (thick * 0.5))
	var rcs := CollisionShape3D.new()
	var rsh := BoxShape3D.new()
	rsh.size = Vector3(width, thick, slope_len + 0.35)
	rcs.shape = rsh
	rbody.add_child(rcs)
	ramp_pivot.add_child(rbody)

	# Visual stone steps + solid sloped flanking cheek walls (non-overlapping dims -> ZERO Z-fighting!)
	var step_depth := run / float(steps)
	for i in range(steps):
		var sh := (rise / float(steps)) * float(i + 1)
		var local_z := -run * 0.5 + (float(i) + 0.5) * step_depth
		_add_box_static(ramp_pivot, "Step_%d" % i, Vector3(width - 0.04, sh, step_depth - 0.01), Vector3(0.0, -rise * 0.5 + sh * 0.5, local_z), mat_step, Vector3.ZERO, false)
	for side_val in [-1.0, 1.0]:
		var side: float = float(side_val)
		var rail_x: float = side * (width * 0.5 + 0.24)
		var rwall := _add_box_static(ramp_pivot, "CheekWall_%d" % int(side), Vector3(0.42, rise + 0.55, run - 0.10), Vector3(rail_x, 0.25, 0.0), mat_rail, Vector3.ZERO, true)
		var cap := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.50, 0.20, slope_len - 0.05)
		cbm.material = mat_step
		cap.mesh = cbm
		cap.position = Vector3(rail_x, 0.56, 0.0)
		cap.rotation = Vector3(-pitch, 0.0, 0.0)
		ramp_pivot.add_child(cap)
		rwall.scale.y = 0.52
		rwall.position.y = -rise * 0.12


func _add_orphanage_belltower(parent: Node3D, node_name: String, base_pos: Vector3, mat_stone: Material, mat_wall: Material, mat_roof_slate: Material, mat_roof_red: Material, mat_wood: Material) -> Node3D:
	"""Archetype 1: Belchero-inspired Morning Star Orphanage with wide stone hall, west dormitory wing & soaring 9.5m Gothic belltower spire!"""
	var root := Node3D.new()
	root.name = node_name
	root.position = base_pos
	parent.add_child(root)

	# Main stone & half-timbered orphanage hall (7.8m wide x 3.6m tall x 4.8m deep)
	_add_storybook_building(root, "MainHall", Vector3(0.0, 0.0, 0.0), Vector3(7.8, 3.6, 4.8), mat_stone, mat_wall, mat_roof_slate, mat_wood, "◆ 晨星孤儿院（推门进入）", true, false)
	# Attached West Dormitory Wing (angled/stepped L-wing with warm red pitched roof!)
	var wing := _add_storybook_building(root, "DormWing", Vector3(-4.9, 0.0, 1.8), Vector3(3.8, 2.9, 4.2), mat_stone, mat_wall, mat_roof_red, mat_wood, "", false, true)
	wing.rotation_degrees.y = 14.0
	# Soaring Central Belltower rising 9.6m above terrace!
	_add_box_static(root, "TowerBase", Vector3(2.8, 5.2, 2.8), Vector3(0.0, 4.4, -0.4), mat_stone, Vector3.ZERO, false)
	_add_box_static(root, "TowerTimberBelfry", Vector3(2.4, 2.0, 2.4), Vector3(0.0, 7.6, -0.4), mat_wall, Vector3.ZERO, false)
	# Tall steep conical/pyramid slate spire (4-sided CylinderMesh)
	var spire_mi := MeshInstance3D.new()
	spire_mi.name = "TowerSpire"
	var sm := CylinderMesh.new()
	sm.top_radius = 0.06
	sm.bottom_radius = 2.05
	sm.height = 3.2
	sm.radial_segments = 4
	sm.material = mat_roof_slate
	spire_mi.mesh = sm
	spire_mi.position = Vector3(0.0, 10.15, -0.4)
	spire_mi.rotation_degrees.y = 45.0
	root.add_child(spire_mi)
	# Warm antique circular Orphanage Clock Face with timber bezel & clock hands on south wall of belltower!
	var bezel_mi := MeshInstance3D.new()
	var bzm := CylinderMesh.new()
	bzm.top_radius = 0.78
	bzm.bottom_radius = 0.78
	bzm.height = 0.14
	bzm.radial_segments = 16
	bzm.material = mat_wood
	bezel_mi.mesh = bzm
	bezel_mi.position = Vector3(0.0, 7.55, 0.82)
	bezel_mi.rotation_degrees.x = 90.0
	root.add_child(bezel_mi)
	var clock_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.64
	cm.bottom_radius = 0.64
	cm.height = 0.16
	cm.radial_segments = 16
	cm.material = _make_emissive_window_mat(Color(1.0, 0.90, 0.62), 0.62)
	clock_mi.mesh = cm
	clock_mi.position = Vector3(0.0, 7.55, 0.85)
	clock_mi.rotation_degrees.x = 90.0
	root.add_child(clock_mi)
	# Crisp dark clock hands (minute + hour)
	var hand_mat := StandardMaterial3D.new()
	hand_mat.albedo_color = Color(0.10, 0.08, 0.08)
	_add_box_static(root, "ClockHandMin", Vector3(0.08, 0.46, 0.06), Vector3(0.0, 7.72, 0.96), hand_mat, Vector3.ZERO, false)
	_add_box_static(root, "ClockHandHr", Vector3(0.34, 0.08, 0.06), Vector3(0.15, 7.55, 0.96), hand_mat, Vector3.ZERO, false)
	# Flanking stone portico columns at orphanage entrance
	for px in [-1.5, 1.5]:
		_add_box_static(root, "PorchCol_%d" % int(px * 10), Vector3(0.32, 2.5, 0.32), Vector3(px, 1.35, 2.85), mat_stone, Vector3.ZERO, false)
	return root


func _add_guild_hall_landmark(parent: Node3D, node_name: String, base_pos: Vector3, rot_y: float, mat_stone: Material, mat_wall: Material, mat_roof_slate: Material, mat_wood: Material) -> Node3D:
	"""Archetype 2: Cave Raider Guild Headquarters (East District) with 2-story stone base, 4-column portico & wide slate roof."""
	var root := Node3D.new()
	root.name = node_name
	root.position = base_pos
	root.rotation_degrees.y = rot_y
	parent.add_child(root)

	_add_storybook_building(root, "GuildBody", Vector3(0.0, 0.0, 0.0), Vector3(6.8, 3.6, 4.4), mat_stone, mat_wall, mat_roof_slate, mat_wood, "◆ 探窟公会总部", true, true)
	# Monumental 4-column stone portico projecting south onto the Guild Courtyard
	_add_box_static(root, "PorticoDeck", Vector3(5.6, 0.36, 1.6), Vector3(0.0, 0.18, 2.85), mat_stone, Vector3.ZERO, false)
	_add_box_static(root, "PorticoRoof", Vector3(5.8, 0.22, 1.75), Vector3(0.0, 3.35, 2.85), mat_roof_slate, Vector3(10.0, 0.0, 0.0), false)
	for px in [-2.3, -0.95, 0.95, 2.3]:
		_add_box_static(root, "GuildCol_%d" % int(px * 10), Vector3(0.32, 3.15, 0.32), Vector3(px, 1.75, 3.45), mat_stone, Vector3.ZERO, false)
	return root


func _add_l_shaped_tavern(parent: Node3D, node_name: String, base_pos: Vector3, rot_y: float, mat_stone: Material, mat_wall: Material, mat_roof_red: Material, mat_roof_moss: Material, mat_wood: Material) -> Node3D:
	"""Archetype 3: L-Shaped 2-Wing Corner Delver's Tavern with 2nd-floor timber balcony & cozy barrel patio."""
	var root := Node3D.new()
	root.name = node_name
	root.position = base_pos
	root.rotation_degrees.y = rot_y
	parent.add_child(root)

	_add_storybook_building(root, "TavernMain", Vector3(0.0, 0.0, 0.0), Vector3(5.8, 3.4, 4.2), mat_stone, mat_wall, mat_roof_red, mat_wood, "◆ 探窟酒馆（推门进入）", true, true)
	var wing := _add_storybook_building(root, "TavernEastWing", Vector3(3.6, 0.0, 2.0), Vector3(3.6, 2.8, 4.6), mat_stone, mat_wall, mat_roof_moss, mat_wood, "", false, false)
	wing.rotation_degrees.y = -90.0
	# Overhanging 2nd-floor timber balcony wrapping the south corner
	_add_box_static(root, "BalconyFloor", Vector3(4.2, 0.18, 1.15), Vector3(0.4, 2.45, 2.65), mat_wood, Vector3.ZERO, false)
	_add_box_static(root, "BalconyRail", Vector3(4.2, 0.62, 0.14), Vector3(0.4, 2.82, 3.16), mat_wood, Vector3.ZERO, false)
	return root


func _add_blacksmith_forge_landmark(parent: Node3D, node_name: String, base_pos: Vector3, rot_y: float, mat_stone: Material, mat_wall: Material, mat_roof_slate: Material, mat_wood: Material) -> Node3D:
	"""Archetype 4: Open-Air Blacksmith Forge Pavilion with towering stone furnace chimney & timber smithy roof."""
	var root := Node3D.new()
	root.name = node_name
	root.position = base_pos
	root.rotation_degrees.y = rot_y
	parent.add_child(root)

	# Rear stone smithy house
	_add_storybook_building(root, "SmithyWorkshop", Vector3(0.0, 0.0, -1.2), Vector3(4.6, 2.6, 3.4), mat_stone, mat_wall, mat_roof_slate, mat_wood, "◆ 铁匠锻炉铺", true, false)
	# Towering stone blast-furnace chimney + fiery ember glow
	_add_box_static(root, "BlastFurnace", Vector3(1.5, 5.4, 1.5), Vector3(-2.6, 2.7, -0.6), mat_stone, Vector3.ZERO, true)
	var hearth_mat := _make_emissive_window_mat(Color(1.0, 0.45, 0.12), 2.0)
	_add_box_static(root, "FurnaceGlow", Vector3(0.85, 0.72, 0.25), Vector3(-2.6, 0.85, 0.15), hearth_mat, Vector3.ZERO, false)
	# Open-air wooden smithy awning covering anvil patio
	_add_box_static(root, "ForgeCanopy", Vector3(4.4, 0.18, 2.8), Vector3(-0.6, 2.65, 1.65), mat_roof_slate, Vector3(12.0, 0.0, 0.0), false)
	for px in [-2.6, 1.4]:
		_add_box_static(root, "ForgePost_%d" % int(px * 10), Vector3(0.24, 2.6, 0.24), Vector3(px, 1.3, 2.85), mat_wood, Vector3.ZERO, false)
	var forge_sp := _make_sprite3d("res://assets/sprites/props/forge_anvil.png", 1, 1, PIXEL_SIZE, 26.0, false)
	forge_sp.position = Vector3(-0.9, 0.02, 1.45)
	root.add_child(forge_sp)
	var forge_l := OmniLight3D.new()
	forge_l.position = Vector3(-1.8, 1.25, 1.2)
	forge_l.light_color = Color(1.0, 0.50, 0.16)
	forge_l.light_energy = 2.8
	forge_l.omni_range = 8.5
	root.add_child(forge_l)
	return root


func _add_orth_colossal_abyss(parent: Node3D, node_name: String, center: Vector3, radius: float, depth: float) -> void:
	"""Anime-grounded Orth Colossal 1km-scale Abyss Caldera: 24-segment sheer crater walls, swirling mist strata, aerial cross-chasm cables, opposite-rim Orth city silhouettes & distant windmills — ZERO flat green lawn behind it!"""
	var chasm := Node3D.new()
	chasm.name = node_name
	chasm.position = center
	parent.add_child(chasm)

	var mat_upper := _make_pixel_mat("res://assets/textures/canyon_cliff.png", Vector3(0.18, 0.18, 0.18), true, 0.92, 0.8, false)
	var mat_abyss := _make_pixel_mat("res://assets/textures/abyss_wall.png", Vector3(0.20, 0.20, 0.20), true, 0.92, 0.8, false)
	var mat_far_city := StandardMaterial3D.new()
	mat_far_city.albedo_color = Color(0.22, 0.20, 0.28)
	mat_far_city.roughness = 0.95
	var mat_far_roof := StandardMaterial3D.new()
	mat_far_roof.albedo_color = Color(0.36, 0.22, 0.22)
	mat_far_roof.roughness = 0.92
	var mat_cable := StandardMaterial3D.new()
	mat_cable.albedo_color = Color(0.18, 0.16, 0.20)

	# 24-segment colossal circular caldera walls descending 38m into the Abyss!
	var segs := 24
	for tier in range(3):
		var r := radius - tier * 2.4
		var h := depth / 3.0 + 2.0
		var y_mid := 2.2 - tier * (depth / 3.0) - h * 0.5
		var seg_w := (TAU * r / float(segs)) * 1.18
		var mat := mat_upper if tier == 0 else mat_abyss
		for i in range(segs):
			var ang := (float(i) / float(segs)) * TAU
			var ri := r + float(i % 2) * 0.08
			var sx := sin(ang) * ri
			var sz := cos(ang) * ri
			_add_box_static(chasm, "CraterWall_%d_%d" % [tier, i], Vector3(seg_w, h, 3.6), Vector3(sx, y_mid, sz), mat, Vector3(0.0, rad_to_deg(ang), 0.0), false)

	# Outer rocky crater slopes + OPPOSITE RIM ORTH SILHOUETTE CITY (miniature terraced cliff houses, glowing amber pinprick windows & windmills across the gulf!)
	var win_pin_mat := _make_emissive_window_mat(Color(1.0, 0.78, 0.42), 1.4)
	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		var cos_a := cos(ang)
		if cos_a > 0.62:
			continue # South playable Orth city sits here!
		var rim_r := radius + 4.4
		var rx := sin(ang) * rim_r
		var rz := cos(ang) * rim_r
		var seg_w := (TAU * rim_r / float(segs)) * 1.28
		# Craggy rocky caldera outer rim cliff sloping naturally into the ocean & city flanks!
		var rim_h := (7.8 + float(i % 3) * 1.5) * clampf(1.12 - maxf(0.0, cos_a) * 0.55, 0.55, 1.2)
		_add_box_static(chasm, "FarCraterRim_%d" % i, Vector3(seg_w, rim_h, 8.2), Vector3(rx, -1.0, rz), mat_upper, Vector3(0.0, rad_to_deg(ang), 0.0), false)
		# Stacked miniature opposite-rim Orth houses & glowing windows along the far horizon!
		if cos_a < 0.08:
			var hx := sin(ang) * (radius + 2.2)
			var hz := cos(ang) * (radius + 2.2)
			var hh := 2.2 + float((i * 5) % 4) * 0.9
			_add_box_static(chasm, "FarHouse_%d" % i, Vector3(4.2, hh, 3.2), Vector3(hx, 3.2 + hh * 0.5, hz), mat_far_city, Vector3(0.0, rad_to_deg(ang), 0.0), false)
			_add_box_static(chasm, "FarRoof_%d" % i, Vector3(4.6, 1.0, 3.6), Vector3(hx, 3.2 + hh + 0.5, hz), mat_far_roof, Vector3(0.0, rad_to_deg(ang), 0.0), false)
			_add_box_static(chasm, "FarWin_%d" % i, Vector3(0.65, 0.55, 0.15), Vector3(sin(ang) * (radius + 0.5), 3.6 + hh * 0.4, cos(ang) * (radius + 0.5)), win_pin_mat, Vector3(0.0, rad_to_deg(ang), 0.0), false)
			if i % 3 == 0:
				var fwm := _make_sprite3d("res://assets/sprites/props/windmill_prop.png", 1, 1, 0.055, 68.0, false)
				fwm.position = Vector3(sin(ang) * (radius + 3.6), 3.5, cos(ang) * (radius + 3.6))
				fwm.modulate = Color(0.55, 0.52, 0.62)
				chasm.add_child(fwm)
			elif i % 2 == 0:
				var ft := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.048, 60.0, false)
				ft.position = Vector3(sin(ang) * (radius + 4.4), 3.2, cos(ang) * (radius + 4.4))
				ft.modulate = Color(0.46, 0.54, 0.62)
				chasm.add_child(ft)

	# 3 Monumental Aerial Suspension Cables arcing across the entire Abyss chasm (signature Made-in-Abyss detail!)
	for cdef in [
		[Vector3(-18.0, 6.2, radius - 1.0), Vector3(14.0, 6.8, -radius + 2.0)],
		[Vector3(2.0, 5.8, radius - 0.5), Vector3(-16.0, 6.5, -radius + 2.0)],
		[Vector3(20.0, 5.6, radius - 2.0), Vector3(26.0, 6.2, -radius + 6.0)],
	]:
		var p1: Vector3 = cdef[0]
		var p2: Vector3 = cdef[1]
		var span := p2 - p1
		var cable := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.11, 0.11, span.length())
		cbm.material = mat_cable
		cable.mesh = cbm
		cable.look_at_from_position((p1 + p2) * 0.5, p2, Vector3.UP)
		chasm.add_child(cable)

	# 4 Soft Swirling Cloud-Sea Strata inside the colossal Abyss (sculpted Ghibli clouds + soft depth-fade, ZERO stiff tubes or flat gray!)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_0", Vector3(0.0, -5.8, 0.0), radius * 2.08, Color(0.96, 0.89, 0.78, 1.0), Color(0.46, 0.56, 0.66, 1.0), 0.42, 5.4, 0.032, 0.0)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_1", Vector3(0.0, -11.5, 0.0), radius * 2.04, Color(0.84, 0.80, 0.74, 1.0), Color(0.32, 0.46, 0.58, 1.0), 0.62, 4.4, -0.025, 2.1)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_2", Vector3(0.0, -18.5, 0.0), radius * 1.98, Color(0.56, 0.66, 0.74, 1.0), Color(0.20, 0.34, 0.46, 1.0), 0.82, 3.6, 0.020, 4.7)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_3", Vector3(0.0, -26.5, 0.0), radius * 1.92, Color(0.32, 0.46, 0.56, 1.0), Color(0.11, 0.20, 0.30, 1.0), 0.95, 3.0, -0.014, 7.3)

	var abyss_up := OmniLight3D.new()
	abyss_up.position = Vector3(0.0, -6.0, radius * 0.55)
	abyss_up.light_color = Color(0.76, 0.82, 0.84)
	abyss_up.light_energy = 2.4
	abyss_up.omni_range = 46.0
	chasm.add_child(abyss_up)

	var spores := _make_ember_particles(Color(0.95, 0.94, 0.86, 0.55), Color(0.84, 0.90, 0.88), 28, Vector3(radius * 0.65, 4.0, radius * 0.55), 0.095, 0.25, 0.65, 0.06, 4.4)
	spores.position = Vector3(0.0, -8.0, radius * 0.30)
	chasm.add_child(spores)


func _add_storybook_table(parent: Node3D, node_name: String, pos: Vector3, top_size: Vector3, mat_wood: Material, add_stools: bool = true) -> void:
	"""Build a crafted wooden table with overhanging tabletop, 4 legs, and optional stools."""
	var tbl := StaticBody3D.new()
	tbl.name = node_name
	tbl.position = pos
	parent.add_child(tbl)
	var th := top_size.y
	# Solid tabletop + collider
	_add_box_static(tbl, "Top", Vector3(top_size.x, 0.14, top_size.z), Vector3(0.0, th - 0.07, 0.0), mat_wood, Vector3.ZERO, false)
	for lx in [-top_size.x * 0.42, top_size.x * 0.42]:
		for lz in [-top_size.z * 0.38, top_size.z * 0.38]:
			_add_box_static(tbl, "Leg_%d_%d" % [int(lx * 10), int(lz * 10)], Vector3(0.14, th - 0.12, 0.14), Vector3(lx, (th - 0.12) * 0.5, lz), mat_wood, Vector3.ZERO, false)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(top_size.x, th, top_size.z)
	cs.shape = bs
	cs.position = Vector3(0.0, th * 0.5, 0.0)
	tbl.add_child(cs)
	if add_stools:
		for sx in [-top_size.x * 0.28, top_size.x * 0.28]:
			for sz in [-top_size.z * 0.72, top_size.z * 0.72]:
				_add_box_static(tbl, "Stool_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(0.42, 0.42, 0.42), Vector3(sx, 0.21, sz), mat_wood, Vector3.ZERO, false)


func _add_framed_rug(parent: Node3D, node_name: String, pos: Vector3, size: Vector2, outer_col: Color, trim_col: Color, inner_col: Color) -> void:
	var rug := Node3D.new()
	rug.name = node_name
	rug.position = pos
	parent.add_child(rug)
	for layer in [
		["Outer", size, 0.012, outer_col],
		["Trim", Vector2(size.x - 0.36, size.y - 0.36), 0.018, trim_col],
		["Inner", Vector2(size.x - 0.62, size.y - 0.62), 0.024, inner_col],
	]:
		var m := StandardMaterial3D.new()
		m.albedo_color = layer[3]
		m.roughness = 0.96
		_add_box_static(rug, layer[0], Vector3(layer[1].x, 0.012, layer[1].y), Vector3(0.0, layer[2], 0.0), m, Vector3.ZERO, false)


func _add_bunting_garland(parent: Node3D, node_name: String, start_p: Vector3, end_p: Vector3, flag_count: int = 7) -> void:
	"""String festive Orthland delver pennants fluttering gently in the Abyss breeze!"""
	var garland := Node3D.new()
	garland.name = node_name
	parent.add_child(garland)
	var span := end_p - start_p
	var length := span.length()
	var mid := (start_p + end_p) * 0.5
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.28, 0.20, 0.14)
	var rope := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.05, 0.05, length)
	rm.material = rope_mat
	rope.mesh = rm
	rope.position = mid
	rope.look_at_from_position(mid, end_p, Vector3.UP)
	garland.add_child(rope)

	var flag_colors := [Color(0.88, 0.28, 0.24), Color(0.96, 0.78, 0.26), Color(0.24, 0.74, 0.76), Color(0.95, 0.90, 0.76)]
	var sway_shader: Shader = load("res://assets/shaders/wind_sway.gdshader")
	for i in range(flag_count):
		var t := float(i + 1) / float(flag_count + 1)
		var sag := sin(t * PI) * 0.42
		var fpos := start_p.lerp(end_p, t) + Vector3(0.0, -sag - 0.18, 0.0)
		var fmi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 0.46)
		var smat := ShaderMaterial.new()
		smat.shader = sway_shader
		smat.set_shader_parameter("albedo_color", flag_colors[i % flag_colors.size()])
		smat.set_shader_parameter("sway_speed", 2.3 + float(i % 3) * 0.35)
		smat.set_shader_parameter("sway_strength", 0.07)
		smat.set_shader_parameter("phase_offset", float(i) * 0.9)
		qm.material = smat
		fmi.mesh = qm
		fmi.position = fpos
		fmi.rotation.y = atan2(span.x, span.z) + PI * 0.5
		garland.add_child(fmi)


func _make_sprite3d(tex_path: String, hframes: int = 1, vframes: int = 1, px_size: float = PIXEL_SIZE, offset_y: float = FOOT_OFFSET_Y, shaded: bool = true) -> Sprite3D:
	var sp := Sprite3D.new()
	if ResourceLoader.exists(tex_path):
		sp.texture = load(tex_path)
	sp.hframes = hframes
	sp.vframes = vframes
	sp.pixel_size = px_size
	sp.offset = Vector2(0.0, offset_y)
	sp.shaded = shaded
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shaded else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp


func _make_world_env(top: Color, horizon: Color, ambient: Color, ambient_e: float, fog_col: Color, fog_dens: float) -> WorldEnvironment:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_bottom_color = top * 0.7
	sky_mat.ground_horizon_color = horizon * 0.8
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_e
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_radius = 0.90
	env.ssao_intensity = 1.55
	env.ssao_power = 1.45
	env.glow_enabled = true
	env.glow_intensity = 0.62
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.90
	env.fog_enabled = true
	env.fog_light_color = fog_col
	env.fog_density = fog_dens
	env.fog_aerial_perspective = 0.24
	env.fog_sky_affect = 0.14
	env.fog_sun_scatter = 0.14
	we.environment = env
	return we


func _add_3d_pixel_pine(parent: Node3D, pos: Vector3, scale_f: float = 1.0, tint: Color = Color(0.84, 0.96, 0.82), cast_shadow: bool = true) -> Node3D:
	"""True 3D HD-2D tiered pixel pine tree (Octopath diorama style: staggered faceted foliage clusters + textured trunk, NEVER a flat 2D sticker!)."""
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3(scale_f, scale_f, scale_f)
	tree.rotation_degrees.y = fmod(absf(pos.x * 37.0 + pos.z * 53.0), 360.0)
	parent.add_child(tree)

	var mat_trunk := _make_pixel_mat("res://assets/textures/inverted_bark.png", Vector3(0.7, 0.7, 0.7), true, 0.96, 1.1)
	mat_trunk.albedo_color = Color(0.72, 0.58, 0.46)
	var mat_fol := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.85, 0.85, 0.85), true, 0.96, 1.15)
	mat_fol.albedo_color = tint

	# 3D bark trunk
	var trunk_mi := MeshInstance3D.new()
	var tr_c := CylinderMesh.new()
	tr_c.top_radius = 0.14
	tr_c.bottom_radius = 0.24
	tr_c.height = 1.45
	tr_c.radial_segments = 6
	tr_c.material = mat_trunk
	trunk_mi.mesh = tr_c
	trunk_mi.position = Vector3(0.0, 0.72, 0.0)
	trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.add_child(trunk_mi)

	# 5 staggered, slender Octopath alpine spruce tiers creating rich layered foliage silhouettes!
	var tiers := [
		[1.12, 0.24, 1.05, 1.25, 0.0],
		[0.96, 0.20, 1.02, 1.98, 28.0],
		[0.78, 0.16, 0.96, 2.68, 56.0],
		[0.58, 0.11, 0.88, 3.32, 14.0],
		[0.36, 0.03, 0.78, 3.88, 42.0],
	]
	for tdef in tiers:
		var mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.bottom_radius = float(tdef[0])
		cone.top_radius = float(tdef[1])
		cone.height = float(tdef[2])
		cone.radial_segments = 6
		cone.material = mat_fol
		mi.mesh = cone
		mi.position = Vector3(0.0, float(tdef[3]), 0.0)
		mi.rotation_degrees.y = float(tdef[4])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(mi)
	return tree


func _add_3d_street_lantern(parent: Node3D, pos: Vector3, light_col: Color = Color(1.0, 0.70, 0.30), energy: float = 2.6, range_m: float = 9.0) -> Node3D:
	"""True 3D HD-2D wrought-iron & timber glowing street lantern casting warm golden pools onto matte cobblestones."""
	var lamp := Node3D.new()
	lamp.position = pos
	parent.add_child(lamp)

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.16, 0.14, 0.16)
	mat_iron.roughness = 0.78
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.6, 0.6, 0.6), true, 0.95, 1.0)
	var mat_glass := _make_emissive_window_mat(light_col, 2.2)

	_add_box_static(lamp, "Plinth", Vector3(0.36, 0.32, 0.36), Vector3(0.0, 0.16, 0.0), mat_stone, Vector3.ZERO, false)
	_add_box_static(lamp, "Post", Vector3(0.11, 2.05, 0.11), Vector3(0.0, 1.32, 0.0), mat_iron, Vector3.ZERO, false)
	_add_box_static(lamp, "Arm", Vector3(0.46, 0.09, 0.09), Vector3(0.18, 2.28, 0.0), mat_iron, Vector3.ZERO, false)
	_add_box_static(lamp, "LanternCap", Vector3(0.34, 0.12, 0.34), Vector3(0.34, 2.16, 0.0), mat_iron, Vector3.ZERO, false)
	_add_box_static(lamp, "LanternGlow", Vector3(0.24, 0.34, 0.24), Vector3(0.34, 1.94, 0.0), mat_glass, Vector3.ZERO, false)

	var ll := OmniLight3D.new()
	ll.position = Vector3(0.34, 1.85, 0.05)
	ll.light_color = light_col
	ll.light_energy = energy
	ll.omni_range = range_m
	ll.shadow_enabled = false
	lamp.add_child(ll)
	return lamp


func _add_3d_picket_fence(parent: Node3D, node_name: String, start_p: Vector3, end_p: Vector3, mat_wood: Material, with_collision: bool = false) -> Node3D:
	"""Octopath-style handcrafted 3D wooden picket fence with organic picket height variation & twin rails."""
	var fence := Node3D.new()
	fence.name = node_name
	parent.add_child(fence)
	var span := end_p - start_p
	var length := span.length()
	if length < 0.3:
		return fence
	var mid := (start_p + end_p) * 0.5
	var yaw := atan2(span.x, span.z)
	fence.position = mid
	fence.rotation.y = yaw

	# Twin horizontal timber rails along local Z
	_add_box_static(fence, "RailTop", Vector3(0.10, 0.10, length), Vector3(0.0, 0.70, 0.0), mat_wood, Vector3.ZERO, false)
	_add_box_static(fence, "RailBot", Vector3(0.10, 0.10, length), Vector3(0.0, 0.32, 0.0), mat_wood, Vector3.ZERO, false)
	var count := maxi(2, int(round(length / 0.48)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1) - 0.5
		var ph := 0.92 + float((i * 7) % 3) * 0.05
		_add_box_static(fence, "Picket_%d" % i, Vector3(0.12, ph, 0.12), Vector3(0.0, ph * 0.5, t * length), mat_wood, Vector3.ZERO, false)
	if with_collision:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.28, 1.2, length)
		cs.shape = bs
		cs.position = Vector3(0.0, 0.6, 0.0)
		sb.add_child(cs)
		fence.add_child(sb)
	return fence


func _make_dof_attributes(far_dist: float = 28.0, far_amt: float = 0.06) -> CameraAttributesPractical:
	var attr := CameraAttributesPractical.new()
	# Keep Bokeh DoF disabled by default to prevent Retina/MoltenVK GPU timeouts on Intel Mac AMD GPUs
	attr.dof_blur_far_enabled = false
	attr.dof_blur_far_distance = far_dist
	attr.dof_blur_far_transition = 14.0
	attr.dof_blur_amount = far_amt
	return attr


func _make_particle_fade_ramp(col: Color) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.68, 1.0])
	grad.colors = PackedColorArray([
		Color(col.r, col.g, col.b, 0.0),
		col,
		Color(col.r, col.g, col.b, col.a * 0.85),
		Color(col.r, col.g, col.b, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	return gtex


func _make_soft_particle_quad(size_m: float, glow_boost: float = 1.6, sharpness: float = 2.2) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size_m, size_m)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("glow_boost", glow_boost)
	smat.set_shader_parameter("core_sharpness", sharpness)
	quad.material = smat
	return quad


func _make_ember_particles(col_main: Color = Color(1.0, 0.78, 0.34, 0.88), _col_em: Color = Color(1.0, 0.58, 0.15), amt: int = 14, spread_box: Vector3 = Vector3.ZERO, size_m: float = 0.062, vel_min: float = 0.45, vel_max: float = 1.10, grav_y: float = 0.12, life_s: float = 1.55) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "EmberParticles"
	gp.amount = amt
	gp.lifetime = life_s
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = Vector3(0.0, grav_y, 0.0)
	pm.damping_min = 0.18
	pm.damping_max = 0.42
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	pm.color = Color.WHITE
	pm.color_ramp = _make_particle_fade_ramp(col_main)
	if spread_box != Vector3.ZERO:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = spread_box
	gp.process_material = pm
	gp.draw_pass_1 = _make_soft_particle_quad(size_m, 1.55, 2.2)
	return gp


func _make_water_splash_particles(col_main: Color = Color(0.82, 0.96, 1.0, 0.72), amt: int = 18, spread_box: Vector3 = Vector3(0.16, 0.06, 0.16), size_m: float = 0.065, vel_min: float = 1.2, vel_max: float = 1.9, grav_y: float = -5.6, life_s: float = 0.78) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "WaterSplashParticles"
	gp.amount = amt
	gp.lifetime = life_s
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 36.0
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = Vector3(0.0, grav_y, 0.0)
	pm.scale_min = 0.55
	pm.scale_max = 1.10
	pm.color = Color.WHITE
	pm.color_ramp = _make_particle_fade_ramp(col_main)
	if spread_box != Vector3.ZERO:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = spread_box
	gp.process_material = pm
	gp.draw_pass_1 = _make_soft_particle_quad(size_m, 1.15, 1.9)
	return gp


func _add_box_static(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, with_collision: bool = true) -> Node3D:
	var root: Node3D = StaticBody3D.new() if with_collision else Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees = rot_deg
	parent.add_child(root)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	root.add_child(mi)

	if with_collision:
		var cs := CollisionShape3D.new()
		cs.name = "Collision"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		root.add_child(cs)
	return root


func _add_pillar(parent: Node3D, node_name: String, pos: Vector3, height: float, mat: Material, radius: float = 0.48) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos + Vector3(0.0, height * 0.5, 0.0)
	parent.add_child(body)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.9
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.material = mat
	mi.mesh = cm
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)


func _add_brazier(parent: Node3D, node_name: String, pos: Vector3, light_col: Color = Color(1.0, 0.62, 0.24), shadow: bool = false) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.set_script(load("res://scripts/overworld/Interactable.gd"))
	root.set("animate_sprite", true)
	root.set("anim_fps", 7.0)
	parent.add_child(root)

	var sp := _make_sprite3d("res://assets/sprites/props/brazier_sheet.png", 4, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
	sp.name = "Sprite3D"
	root.add_child(sp)

	var light := OmniLight3D.new()
	light.name = "FlameLight"
	light.position = Vector3(0.0, 1.0, 0.2)
	light.light_color = light_col
	light.light_energy = 2.6
	light.omni_range = 8.0
	light.shadow_enabled = shadow
	light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	light.set("base_energy", 2.6)
	light.set("flicker_amplitude", 0.45)
	root.add_child(light)

	var emb := _make_ember_particles(light_col, light_col, 10)
	emb.position = Vector3(0.0, 0.85, 0.0)
	root.add_child(emb)


func _add_colossal_abyss_chasm(parent: Node3D, node_name: String, center: Vector3, radius: float, depth: float, include_gondola_gantry: bool, rim_z: float) -> void:
	"""Construct a truly monumental 3D circular Abyss chasm: tiered cliff rings, glowing mist strata, volumetric light shafts & rising spores."""
	var chasm := Node3D.new()
	chasm.name = node_name
	chasm.position = center
	parent.add_child(chasm)

	var mat_upper := _make_pixel_mat("res://assets/textures/canyon_cliff.png", Vector3(0.22, 0.22, 0.22), true, 0.92, 0.8, false)
	var mat_abyss := _make_pixel_mat("res://assets/textures/abyss_wall.png", Vector3(0.25, 0.25, 0.25), true, 0.92, 0.8, false)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.36, 0.36, 0.36), true, 0.86, 0.80)
	var mat_rim_earth := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.35, 0.35, 0.35), true, 0.94, 0.8, false)

	# Outer Earth Plateau & Distant Rim Cliffs wrapping around the Abyss so it reads as a colossal pit carved INTO the world (never a floating ring!)
	var segs := 18
	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		var cos_a := cos(ang)
		# Skip the near south edge where the playable ground already connects to the rim
		if cos_a > 0.68:
			continue
		var skirt_r := radius + 11.5 + float(i % 2) * 0.04
		var sx := sin(ang) * skirt_r
		var sz := cos(ang) * skirt_r
		var skirt_w := (TAU * skirt_r / float(segs)) * 1.45
		_add_box_static(chasm, "OuterPlateau_%d" % i, Vector3(skirt_w, 1.4, 24.0), Vector3(sx, -0.35 - float(i % 3) * 0.015, sz), mat_rim_earth, Vector3(0.0, rad_to_deg(ang), 0.0), false)
		# Distant silhouetted cliffside pine clusters along the far Abyss rim for organic Made-in-Abyss scale
		if cos_a < -0.10:
			var ftree := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.044, 60.0, false)
			ftree.position = Vector3(sin(ang) * (radius + 2.8), 0.25, cos(ang) * (radius + 2.8))
			ftree.flip_h = (i % 2 == 0)
			ftree.modulate = Color(0.62, 0.72, 0.80)
			chasm.add_child(ftree)
			if i % 2 == 0:
				var ftree2 := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.056, 60.0, false)
				ftree2.position = Vector3(sin(ang) * (radius + 6.2), 0.25, cos(ang) * (radius + 6.2))
				ftree2.flip_h = (i % 4 == 0)
				ftree2.modulate = Color(0.50, 0.60, 0.70)
				chasm.add_child(ftree2)

	# 18-segment circular sunken cliff rings descending into the Abyss
	for tier in range(3):
		var r := radius - tier * 1.9
		var h := depth / 3.0 + 1.5
		var y_mid := -tier * (depth / 3.0) - h * 0.5 - 0.15
		var seg_w := (TAU * r / float(segs)) * 1.18
		var mat := mat_upper if tier == 0 else mat_abyss
		for i in range(segs):
			var ang := (float(i) / float(segs)) * TAU
			var ri := r + float(i % 2) * 0.04
			var sx := sin(ang) * ri
			var sz := cos(ang) * ri
			var seg_pos := Vector3(sx, y_mid - float(i % 2) * 0.01, sz)
			var rot_y := rad_to_deg(ang)
			_add_box_static(chasm, "ChasmWall_%d_%d" % [tier, i], Vector3(seg_w, h, 2.2), seg_pos, mat, Vector3(0.0, rot_y, 0.0), false)

	# Soft Swirling Bioluminescent Cloud-Sea Strata inside the Forest Abyss Chasm (zero hard discs or stiff tubes!)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_0", Vector3(0.0, -6.8, 0.0), radius * 2.02, Color(0.68, 0.84, 0.90, 1.0), Color(0.34, 0.54, 0.68, 1.0), 0.38, 2.8, 0.030, 0.5)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_1", Vector3(0.0, -13.8, 0.0), radius * 1.96, Color(0.46, 0.72, 0.82, 1.0), Color(0.20, 0.40, 0.54, 1.0), 0.64, 2.2, -0.022, 3.2)
	_add_cloud_sea_layer(chasm, "AbyssCloudSea_2", Vector3(0.0, -21.8, 0.0), radius * 1.88, Color(0.26, 0.50, 0.62, 1.0), Color(0.10, 0.24, 0.36, 1.0), 0.92, 1.7, 0.016, 6.4)

	# Deep Abyss up-glow light + rising bioluminescent spores
	var abyss_up := OmniLight3D.new()
	abyss_up.position = Vector3(0.0, -5.0, radius * 0.55)
	abyss_up.light_color = Color(0.48, 0.84, 0.88)
	abyss_up.light_energy = 3.2
	abyss_up.omni_range = 34.0
	chasm.add_child(abyss_up)

	var spores := _make_ember_particles(Color(0.62, 0.96, 0.92, 0.62), Color(0.32, 0.98, 0.88), 32, Vector3(radius * 0.55, 3.0, radius * 0.55), 0.088, 0.25, 0.65, 0.08, 3.8)
	spores.position = Vector3(0.0, -7.0, radius * 0.25)
	chasm.add_child(spores)

	# Overhanging Delver Wooden Gantry & Gondola Lift flush with surface Y = 0.0!
	if include_gondola_gantry:
		var gantry := Node3D.new()
		gantry.name = "DelverGondolaGantry"
		gantry.position = Vector3(0.0, -center.y, rim_z - center.z)
		chasm.add_child(gantry)
		# Overhanging timber deck flush with ground (top Y = +0.01, overlapping MeadowGround by 0.8m -> zero step/seam!)
		_add_box_static(gantry, "GondolaDeck", Vector3(6.2, 0.40, 4.4), Vector3(0.0, -0.19, -1.4), mat_wood, Vector3.ZERO, true)
		# Low visible wooden guardrails along left, right & north edges of the overhanging deck (flush corners, zero Z-fighting)
		_add_box_static(gantry, "GondolaRailL", Vector3(0.24, 0.55, 4.04), Vector3(-2.85, 0.28, -1.21), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "GondolaRailR", Vector3(0.24, 0.55, 4.04), Vector3(2.85, 0.28, -1.21), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "GondolaRailN", Vector3(5.94, 0.55, 0.24), Vector3(0.0, 0.28, -3.35), mat_wood, Vector3.ZERO, true)
		# Full-height invisible safety colliders around left/right/north of gantry so player can never clip off the rim
		for gbound in [
			["BoundGondolaL", Vector3(0.6, 4.0, 5.2), Vector3(-2.85, 2.0, -1.2)],
			["BoundGondolaR", Vector3(0.6, 4.0, 5.2), Vector3(2.85, 2.0, -1.2)],
			["BoundGondolaN", Vector3(6.4, 4.0, 0.6), Vector3(0.0, 2.0, -3.25)],
		]:
			var gb := StaticBody3D.new()
			gb.name = gbound[0]
			gb.position = gbound[2]
			var gcs := CollisionShape3D.new()
			var gsh := BoxShape3D.new()
			gsh.size = gbound[1]
			gcs.shape = gsh
			gb.add_child(gcs)
			gantry.add_child(gb)
		# Twin tall crane posts + crossbeam + hanging ropes into the Abyss
		_add_box_static(gantry, "CranePostL", Vector3(0.45, 5.0, 0.45), Vector3(-2.35, 2.5, -2.75), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "CranePostR", Vector3(0.45, 5.0, 0.45), Vector3(2.35, 2.5, -2.75), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "CraneTopBeam", Vector3(5.8, 0.45, 0.55), Vector3(0.0, 5.0, -2.75), mat_wood, Vector3.ZERO, false)
		_add_box_static(gantry, "CraneOverhangArm", Vector3(0.45, 0.45, 3.8), Vector3(0.0, 4.8, -4.05), mat_wood, Vector3.ZERO, false)
		# Suspended wooden gondola basket hanging right off the rim!
		_add_box_static(gantry, "GondolaBasketFloor", Vector3(2.8, 0.25, 2.6), Vector3(0.0, -0.55, -4.45), mat_wood, Vector3.ZERO, false)
		for cx in [-1.2, 1.2]:
			for cz in [-3.35, -5.45]:
				_add_box_static(gantry, "GondolaCable_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(0.10, 5.6, 0.10), Vector3(cx, 2.1, cz), mat_wood, Vector3.ZERO, false)
		# Warm crane lanterns
		for lx in [-2.35, 2.35]:
			var l := OmniLight3D.new()
			l.position = Vector3(lx, 3.3, -2.55)
			l.light_color = Color(1.0, 0.72, 0.34)
			l.light_energy = 2.4
			l.omni_range = 8.0
			gantry.add_child(l)


func _add_vista_zone(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, v_off: Vector3, v_look: Vector3, v_fov: float) -> void:
	var vz := Area3D.new()
	vz.name = node_name
	vz.position = pos
	vz.set_script(load("res://scripts/overworld/CameraVistaZone.gd"))
	vz.set("vista_offset", v_off)
	vz.set("vista_look_offset", v_look)
	vz.set("vista_fov", v_fov)
	parent.add_child(vz)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	vz.add_child(cs)


func _make_interact_trigger(radius: float = 1.45) -> Area3D:
	var area := Area3D.new()
	area.name = "TriggerArea"
	area.collision_layer = 2
	area.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	cs.shape = sph
	cs.position = Vector3(0.0, 0.7, 0.0)
	area.add_child(cs)
	return area


func _make_prompt_icon(height_y: float = 1.95) -> Sprite3D:
	var icon := _make_sprite3d("res://assets/sprites/props/icon_interact.png", 1, 1, 0.020, 0.0, false)
	icon.name = "PromptIcon"
	icon.position = Vector3(0.0, height_y, 0.0)
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.render_priority = 10
	icon.visible = false
	return icon


func _make_campfire(parent: Node3D, node_name: String, pos: Vector3, id_str: String) -> void:
	var cf := Node3D.new()
	cf.name = node_name
	cf.position = pos
	cf.set_script(load("res://scripts/overworld/Interactable.gd"))
	cf.set("kind", OverworldInteractable.Kind.CAMPFIRE)
	cf.set("interact_id", id_str)
	cf.set("animate_sprite", true)
	cf.set("anim_fps", 7.5)
	parent.add_child(cf)

	var sp := _make_sprite3d("res://assets/sprites/props/campfire_sheet.png", 4, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
	sp.name = "Sprite3D"
	cf.add_child(sp)
	cf.add_child(_make_prompt_icon())
	cf.add_child(_make_interact_trigger(1.8))

	var light := OmniLight3D.new()
	light.name = "CampfireLight"
	light.position = Vector3(0.0, 1.0, 0.15)
	light.light_color = Color(1.0, 0.64, 0.26)
	light.light_energy = 3.8
	light.omni_range = 12.0
	light.shadow_enabled = false
	light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	light.set("base_energy", 3.8)
	light.set("flicker_amplitude", 0.55)
	cf.add_child(light)

	var emb := _make_ember_particles()
	emb.position = Vector3(0.0, 0.45, 0.0)
	cf.add_child(emb)


func _make_npc(parent: Node3D, node_name: String, iid: String, tex: String, pos: Vector3, hf: int = 8, vf: int = 1, fps: float = 5.5, scale_f: float = 1.0, offset_y: float = FOOT_OFFSET_Y) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.set_script(load("res://scripts/overworld/Interactable.gd"))
	n.set("kind", OverworldInteractable.Kind.DIALOGUE)
	n.set("interact_id", iid)
	n.set("animate_sprite", hf > 1)
	n.set("anim_fps", fps)
	parent.add_child(n)

	var sp := _make_sprite3d(tex, hf, vf, PIXEL_SIZE, offset_y, true)
	sp.name = "Sprite3D"
	sp.scale = Vector3(scale_f, scale_f, scale_f)
	n.add_child(sp)
	n.add_child(_make_prompt_icon(1.95 * maxf(1.0, scale_f)))
	n.add_child(_make_interact_trigger(1.65))
	return n


func _make_chest(parent: Node3D, node_name: String, cid: String, pos: Vector3, item1: String, c1: int, item2: String, c2: int) -> void:
	var chest := Node3D.new()
	chest.name = node_name
	chest.position = pos
	chest.set_script(load("res://scripts/overworld/Interactable.gd"))
	chest.set("kind", OverworldInteractable.Kind.CHEST)
	chest.set("interact_id", cid)
	if not item1.is_empty():
		chest.set("chest_item_1", load(item1))
		chest.set("chest_count_1", c1)
	if not item2.is_empty():
		chest.set("chest_item_2", load(item2))
		chest.set("chest_count_2", c2)
	parent.add_child(chest)
	var csp := _make_sprite3d("res://assets/sprites/props/chest_sheet.png", 2, 1, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	csp.name = "Sprite3D"
	chest.add_child(csp)
	chest.add_child(_make_prompt_icon())
	chest.add_child(_make_interact_trigger(1.55))


func _add_player_and_follower(root: Node3D, spawn_pos: Vector3, min_b: Vector2, max_b: Vector2, cam_offset: Vector3 = Vector3(0.0, 10.6, 22.0), cam_fov: float = 29.0) -> void:
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = spawn_pos
	player.floor_max_angle = deg_to_rad(48.0)
	player.set_script(load("res://scripts/overworld/PlayerController.gd"))
	root.add_child(player)

	var pcs := CollisionShape3D.new()
	pcs.name = "CollisionShape3D"
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.34
	pcap.height = 1.2
	pcs.shape = pcap
	pcs.position = Vector3(0.0, 0.6, 0.0)
	player.add_child(pcs)

	var psp := _make_sprite3d("res://assets/sprites/characters/hero_walk.png", 8, 4, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	psp.name = "Sprite3D"
	player.add_child(psp)

	# Warm-gold X-Ray Silhouette visible ONLY when player walks behind solid 3D walls/houses (replaces vanishing walls!)
	var sil_mi := MeshInstance3D.new()
	sil_mi.name = "OccludedSilhouette"
	var sil_qm := QuadMesh.new()
	sil_qm.size = Vector2(64.0 * PIXEL_SIZE, 64.0 * PIXEL_SIZE)
	var sil_mat := ShaderMaterial.new()
	sil_mat.shader = load("res://assets/shaders/player_occluded_silhouette.gdshader")
	sil_mat.render_priority = 5
	if ResourceLoader.exists("res://assets/sprites/characters/hero_walk.png"):
		sil_mat.set_shader_parameter("sprite_tex", load("res://assets/sprites/characters/hero_walk.png"))
	sil_qm.material = sil_mat
	sil_mi.mesh = sil_qm
	sil_mi.position = Vector3(0.0, FOOT_OFFSET_Y * PIXEL_SIZE, 0.02)
	sil_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(sil_mi)

	var iarea := Area3D.new()
	iarea.name = "InteractArea"
	iarea.collision_layer = 0
	iarea.collision_mask = 2
	var ics := CollisionShape3D.new()
	var isph := SphereShape3D.new()
	isph.radius = 1.0
	ics.shape = isph
	ics.position = Vector3(0.0, 0.6, 0.0)
	iarea.add_child(ics)
	player.add_child(iarea)

	var fol := Node3D.new()
	fol.name = "CompanionFollower"
	fol.position = spawn_pos + Vector3(-0.8, 0.0, 0.8)
	fol.visible = false
	fol.set_script(load("res://scripts/overworld/CompanionFollower.gd"))
	root.add_child(fol)

	var fsp := _make_sprite3d("res://assets/sprites/characters/eira_walk.png", 8, 4, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	fsp.name = "Sprite3D"
	fol.add_child(fsp)

	var cam := Camera3D.new()
	cam.name = "OverworldCamera"
	cam.fov = cam_fov
	cam.current = true
	cam.attributes = _make_dof_attributes(32.0, 0.05)
	cam.set_script(load("res://scripts/overworld/FollowCamera.gd"))
	cam.set("target_path", NodePath("../Player"))
	cam.set("offset", cam_offset)
	cam.set("base_fov", cam_fov)
	cam.set("min_bounds", min_b)
	cam.set("max_bounds", max_b)
	root.add_child(cam)

	# True 3D Depth-Buffer Optical Defocus Post-Process Quad (focuses dynamically on Player 3D depth!)
	var dof_quad := MeshInstance3D.new()
	dof_quad.name = "DepthDofQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	var dmat := ShaderMaterial.new()
	dmat.shader = load("res://assets/shaders/hd2d_depth_dof.gdshader")
	dmat.render_priority = -10
	qm.material = dmat
	dof_quad.mesh = qm
	dof_quad.extra_cull_margin = 16384.0
	dof_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(dof_quad)


func _add_portal(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, target_zone: String, target_spawn: String, req_flag: String = "", glow_col: Color = Color(0.4, 0.9, 1.0), label_text: String = "") -> void:
	var p := Area3D.new()
	p.name = node_name
	p.position = pos
	p.set_script(load("res://scripts/overworld/ZonePortal.gd"))
	p.set("target_zone_id", target_zone)
	p.set("target_spawn_id", target_spawn)
	p.set("required_flag", req_flag)
	parent.add_child(p)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	p.add_child(cs)

	if not label_text.is_empty():
		var lbl := Label3D.new()
		lbl.name = "PortalLabel"
		lbl.text = label_text
		lbl.position = Vector3(0.0, 1.5, 0.0)
		lbl.font_size = 28
		lbl.outline_size = 8
		lbl.modulate = glow_col
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.render_priority = 10
		p.add_child(lbl)


func _add_spawn(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.name = node_name
	m.position = pos
	parent.add_child(m)


func _add_sealed_gate(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, req_flags: PackedStringArray, col: Color = Color(0.28, 0.85, 0.88, 0.82)) -> void:
	var gate := StaticBody3D.new()
	gate.name = node_name
	gate.position = pos
	gate.set_script(load("res://scripts/overworld/puzzles/SealedGate.gd"))
	gate.set("required_flags", req_flags)
	parent.add_child(gate)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 0.85
	bm.material = mat
	mi.mesh = bm
	gate.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	gate.add_child(cs)


func _make_overworld_enemy(node_name: String, eid: String, enc_path: String, tex_path: String, hf: int, vf: int, pos: Vector3, patrol: Array) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.name = node_name
	enemy.position = pos
	enemy.set_script(load("res://scripts/overworld/OverworldEnemy.gd"))
	enemy.set("enemy_id", eid)
	enemy.set("encounter", load(enc_path))
	var typed_patrol: Array[Vector3] = []
	for p in patrol:
		typed_patrol.append(p)
	enemy.set("patrol_offsets", typed_patrol)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.15
	cs.shape = cap
	cs.position = Vector3(0.0, 0.58, 0.0)
	enemy.add_child(cs)

	var sp := _make_sprite3d(tex_path, hf, vf, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	sp.name = "Sprite3D"
	enemy.add_child(sp)

	var alert := _make_sprite3d("res://assets/sprites/props/icon_alert.png", 1, 1, 0.022, 0.0, false)
	alert.name = "AlertIcon"
	alert.position = Vector3(0.0, 1.85, 0.0)
	alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert.no_depth_test = true
	alert.render_priority = 10
	alert.visible = false
	enemy.add_child(alert)

	var area := Area3D.new()
	area.name = "TriggerArea"
	var acs := CollisionShape3D.new()
	var asph := SphereShape3D.new()
	asph.radius = 0.85
	acs.shape = asph
	acs.position = Vector3(0.0, 0.6, 0.0)
	area.add_child(acs)
	enemy.add_child(area)
	return enemy


# ---------------------------------------------------------------------------
# UI Scenes
# ---------------------------------------------------------------------------

func _build_transition_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TransitionOverlay"
	layer.layer = 100
	layer.set_script(load("res://scripts/ui/TransitionOverlay.gd"))
	var rect := ColorRect.new()
	rect.name = "FadeRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.03, 0.04, 0.08, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	_save_scene(layer, "res://scenes/main/TransitionOverlay.tscn")


func _build_overworld_hud() -> void:
	var root := Control.new()
	root.name = "OverworldHud"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_script(load("res://scripts/ui/OverworldHud.gd"))

	var panel := PanelContainer.new()
	panel.name = "StatusPanel"
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(315, 96)
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var qpanel := PanelContainer.new()
	qpanel.name = "QuestPanel"
	qpanel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	qpanel.offset_left = -450
	qpanel.offset_right = -18
	qpanel.offset_top = 16
	qpanel.offset_bottom = 102
	root.add_child(qpanel)
	var qv := VBoxContainer.new()
	qv.name = "VBox"
	qv.add_theme_constant_override("separation", 4)
	qpanel.add_child(qv)
	var zlbl := Label.new()
	zlbl.name = "ZoneLabel"
	zlbl.text = "◆ 大渊畔镇"
	zlbl.add_theme_font_size_override("font_size", 15)
	zlbl.add_theme_color_override("font_color", Color(0.98, 0.85, 0.48))
	qv.add_child(zlbl)
	var qlbl := Label.new()
	qlbl.name = "QuestLabel"
	qlbl.text = ""
	qlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qlbl.add_theme_font_size_override("font_size", 14)
	qlbl.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98))
	qv.add_child(qlbl)

	var hint := PanelContainer.new()
	hint.name = "HintPanel"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -430
	hint.offset_top = -52
	hint.offset_right = -18
	hint.offset_bottom = -14
	root.add_child(hint)
	var hlbl := Label.new()
	hlbl.text = "WASD / 方向键移动  |  E / 空格 交互  |  Esc 背包与读档"
	hlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hlbl.add_theme_font_size_override("font_size", 14)
	hlbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
	hint.add_child(hlbl)

	_save_scene(root, "res://scenes/ui/OverworldHud.tscn")


func _build_title_overlay() -> void:
	var root := Control.new()
	root.name = "TitleOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://scripts/ui/TitleOverlay.gd"))

	var cover := TextureRect.new()
	cover.name = "CoverRect"
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/art/keyart/cover_keyart.jpg"):
		cover.texture = load("res://assets/art/keyart/cover_keyart.jpg")
	root.add_child(cover)

	# Subtle top & bottom dark atmospheric bands so golden title & buttons pop crisply over the 2K art
	var top_band := ColorRect.new()
	top_band.name = "TopShade"
	top_band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_band.offset_bottom = 170
	top_band.color = Color(0.03, 0.06, 0.12, 0.56)
	top_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_band)

	var bot_band := ColorRect.new()
	bot_band.name = "BottomShade"
	bot_band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_band.offset_top = -175
	bot_band.color = Color(0.03, 0.05, 0.10, 0.62)
	bot_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bot_band)

	var title_box := VBoxContainer.new()
	title_box.name = "TitleBox"
	title_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_box.offset_top = 34
	title_box.offset_bottom = 158
	title_box.add_theme_constant_override("separation", 6)
	root.add_child(title_box)

	var tlbl := Label.new()
	tlbl.text = "深 渊 的 呼 唤"
	tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tlbl.add_theme_font_size_override("font_size", 52)
	tlbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	tlbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.16, 0.96))
	tlbl.add_theme_constant_override("outline_size", 10)
	title_box.add_child(tlbl)

	var sub := Label.new()
	sub.text = "CALL OF THE ABYSS  ·  HD-2D 奇幻解谜探窟 RPG（第一章 · 双层异世界篇）"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	sub.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 0.95))
	sub.add_theme_constant_override("outline_size", 6)
	title_box.add_child(sub)

	var menu := HBoxContainer.new()
	menu.name = "MenuBox"
	menu.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	menu.offset_left = 340
	menu.offset_right = -340
	menu.offset_top = -112
	menu.offset_bottom = -52
	menu.add_theme_constant_override("separation", 24)
	root.add_child(menu)

	var sbtn := Button.new()
	sbtn.name = "StartBtn"
	sbtn.text = "✦  开始全新探窟冒险"
	sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sbtn.add_theme_font_size_override("font_size", 20)
	menu.add_child(sbtn)

	var cbtn := Button.new()
	cbtn.name = "ContinueBtn"
	cbtn.text = "◈  继续上次篝火存档"
	cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cbtn.add_theme_font_size_override("font_size", 20)
	menu.add_child(cbtn)

	_save_scene(root, "res://scenes/ui/TitleOverlay.tscn")


func _build_dialogue_box() -> void:
	var root := Control.new()
	root.name = "DialogueBox"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://scripts/ui/DialogueBox.gd"))

	# Fullscreen Story CG Cutscene Layer (displayed cleanly behind the dialogue box during key moments!)
	var cg_bg := ColorRect.new()
	cg_bg.name = "CgBackdrop"
	cg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cg_bg.color = Color(0.02, 0.03, 0.07, 0.92)
	cg_bg.visible = false
	cg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cg_bg)

	var cg_img := TextureRect.new()
	cg_img.name = "CgImage"
	cg_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	cg_img.offset_left = 36
	cg_img.offset_right = -36
	cg_img.offset_top = 18
	cg_img.offset_bottom = -205
	cg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cg_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg_bg.add_child(cg_img)

	var panel := PanelContainer.new()
	panel.name = "BoxPanel"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 72
	panel.offset_right = -72
	panel.offset_top = -196
	panel.offset_bottom = -20
	root.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.name = "HBox"
	hbox.add_theme_constant_override("separation", 16)
	panel.add_child(hbox)

	var ppanel := PanelContainer.new()
	ppanel.name = "PortraitPanel"
	ppanel.custom_minimum_size = Vector2(146, 146)
	ppanel.visible = false
	hbox.add_child(ppanel)

	var prect := TextureRect.new()
	prect.name = "PortraitRect"
	prect.custom_minimum_size = Vector2(138, 138)
	prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ppanel.add_child(prect)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	hbox.add_child(vbox)
	var spk := Label.new()
	spk.name = "SpeakerLabel"
	spk.add_theme_font_size_override("font_size", 20)
	spk.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	vbox.add_child(spk)
	var body := RichTextLabel.new()
	body.name = "BodyLabel"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 19)
	body.add_theme_color_override("default_color", Color(0.95, 0.95, 0.98))
	vbox.add_child(body)
	var prompt := Label.new()
	prompt.name = "PromptLabel"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.add_theme_color_override("font_color", Color(0.82, 0.78, 0.62))
	vbox.add_child(prompt)

	var cpanel := PanelContainer.new()
	cpanel.name = "ChoicesPanel"
	cpanel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cpanel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cpanel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cpanel.offset_left = -590
	cpanel.offset_right = -72
	cpanel.offset_top = -246
	cpanel.offset_bottom = -206
	cpanel.visible = false
	root.add_child(cpanel)
	var cbox := VBoxContainer.new()
	cbox.name = "ChoicesBox"
	cbox.add_theme_constant_override("separation", 8)
	cpanel.add_child(cbox)
	_save_scene(root, "res://scenes/ui/DialogueBox.tscn")


func _build_pause_menu() -> void:
	var root := Control.new()
	root.name = "PauseMenu"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	root.set_script(load("res://scripts/ui/PauseMenu.gd"))
	var panel := PanelContainer.new()
	panel.name = "CenterPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -390
	panel.offset_right = 390
	panel.offset_top = -275
	panel.offset_bottom = 275
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.name = "VBox"
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Label.new()
	title.text = "◆ 探窟小队菜单与任务手记"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
	v.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.name = "TabsRow"
	tabs.add_theme_constant_override("separation", 12)
	v.add_child(tabs)
	var tp_btn := Button.new()
	tp_btn.name = "TabPartyBtn"
	tp_btn.text = "◆ 小队与背包"
	tp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tp_btn)
	var tq_btn := Button.new()
	tq_btn.name = "TabQuestBtn"
	tq_btn.text = "✦ 任务日志与探窟手记"
	tq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tq_btn)

	var party_view := VBoxContainer.new()
	party_view.name = "PartyView"
	party_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_view.add_theme_constant_override("separation", 8)
	v.add_child(party_view)
	var stats := Label.new()
	stats.name = "StatsLabel"
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.add_theme_font_size_override("font_size", 15)
	party_view.add_child(stats)
	var inv_title := Label.new()
	inv_title.text = "— 随身背包 —"
	inv_title.add_theme_font_size_override("font_size", 15)
	inv_title.add_theme_color_override("font_color", Color(0.85, 0.82, 0.68))
	party_view.add_child(inv_title)
	var items := VBoxContainer.new()
	items.name = "ItemsList"
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 6)
	party_view.add_child(items)

	var quest_view := ScrollContainer.new()
	quest_view.name = "QuestView"
	quest_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quest_view.visible = false
	v.add_child(quest_view)
	var qlist := VBoxContainer.new()
	qlist.name = "QuestList"
	qlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qlist.add_theme_constant_override("separation", 8)
	quest_view.add_child(qlist)

	var fb := Label.new()
	fb.name = "FeedbackLabel"
	fb.add_theme_font_size_override("font_size", 14)
	fb.add_theme_color_override("font_color", Color(0.65, 0.92, 0.78))
	v.add_child(fb)
	var row := HBoxContainer.new()
	row.name = "ButtonsRow"
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var load_btn := Button.new()
	load_btn.name = "LoadSaveBtn"
	load_btn.text = "读取上次篝火存档"
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(load_btn)
	var res_btn := Button.new()
	res_btn.name = "ResumeBtn"
	res_btn.text = "继续冒险 [Esc]"
	res_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(res_btn)
	_save_scene(root, "res://scenes/ui/PauseMenu.tscn")


func _build_modal_list_overlay(scene_name: String, script_path: String, title_text: String, list_name: String, close_text: String, save_path: String) -> void:
	var root := Control.new()
	root.name = scene_name
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	root.set_script(load(script_path))
	var panel := PanelContainer.new()
	panel.name = "CenterPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -350
	panel.offset_right = 350
	panel.offset_top = -220
	panel.offset_bottom = 220
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.name = "VBox"
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
	v.add_child(title)
	var glbl := Label.new()
	glbl.name = "GoldLabel"
	glbl.add_theme_font_size_override("font_size", 16)
	glbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	v.add_child(glbl)
	var slist := VBoxContainer.new()
	slist.name = list_name
	slist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slist.add_theme_constant_override("separation", 8)
	v.add_child(slist)
	var mlbl := Label.new()
	mlbl.name = "MsgLabel"
	mlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mlbl.add_theme_font_size_override("font_size", 14)
	mlbl.add_theme_color_override("font_color", Color(0.75, 0.94, 0.82))
	v.add_child(mlbl)
	var cbtn := Button.new()
	cbtn.name = "CloseBtn"
	cbtn.text = close_text
	v.add_child(cbtn)
	_save_scene(root, save_path)


func _build_shop_overlay() -> void:
	_build_modal_list_overlay("ShopOverlay", "res://scripts/ui/ShopOverlay.gd", "◆ 渊畔镇 · 药师补给店", "StockList", "离开药店 [Esc]", "res://scenes/ui/ShopOverlay.tscn")


func _build_blacksmith_overlay() -> void:
	_build_modal_list_overlay("BlacksmithOverlay", "res://scripts/ui/BlacksmithOverlay.gd", "◆ 渊畔镇 · 探窟铁匠装备铺", "StockList", "离开铁匠铺 [Esc]", "res://scenes/ui/BlacksmithOverlay.tscn")


func _build_guild_overlay() -> void:
	_build_modal_list_overlay("GuildBoardOverlay", "res://scripts/ui/GuildBoardOverlay.gd", "◆ 探窟工会 · 悬赏告示板", "BountyList", "关闭悬赏板 [Esc]", "res://scenes/ui/GuildBoardOverlay.tscn")


func _build_battle_hud() -> void:
	var root := Control.new()
	root.name = "BattleHud"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://scripts/ui/BattleHud.gd"))
	var turn_panel := PanelContainer.new()
	turn_panel.name = "TurnOrderPanel"
	turn_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	turn_panel.offset_left = 24
	turn_panel.offset_right = -24
	turn_panel.offset_top = 14
	turn_panel.offset_bottom = 56
	root.add_child(turn_panel)
	var turn_lbl := Label.new()
	turn_lbl.name = "TurnOrderLabel"
	turn_lbl.add_theme_font_size_override("font_size", 16)
	turn_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65))
	turn_panel.add_child(turn_lbl)

	var banner := PanelContainer.new()
	banner.name = "BannerPanel"
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_left = 120
	banner.offset_right = -120
	banner.offset_top = 64
	banner.offset_bottom = 112
	root.add_child(banner)
	var banner_lbl := Label.new()
	banner_lbl.name = "BannerLabel"
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_lbl.add_theme_font_size_override("font_size", 17)
	banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	banner.add_child(banner_lbl)

	var bottom := HBoxContainer.new()
	bottom.name = "BottomRow"
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_top = -158
	bottom.offset_bottom = -16
	bottom.add_theme_constant_override("separation", 18)
	root.add_child(bottom)
	var hero_panel := PanelContainer.new()
	hero_panel.name = "HeroStatusPanel"
	hero_panel.custom_minimum_size = Vector2(390, 0)
	bottom.add_child(hero_panel)
	var hv := VBoxContainer.new()
	hv.name = "VBox"
	hv.add_theme_constant_override("separation", 6)
	hero_panel.add_child(hv)

	var cmd_panel := PanelContainer.new()
	cmd_panel.name = "CommandPanel"
	cmd_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(cmd_panel)
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	cmd_panel.add_child(grid)
	for bdef in [["AttackBtn", "⚔  攻击"], ["SkillBtn", "✦  技能"], ["DefendBtn", "⛨  防御 (+3 MP)"], ["ItemBtn", "✚  道具"], ["FleeBtn", "↩  逃跑"]]:
		var btn := Button.new()
		btn.name = bdef[0]
		btn.text = bdef[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(btn)

	var sub := PanelContainer.new()
	sub.name = "SubMenuPanel"
	sub.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sub.offset_left = -640
	sub.offset_right = -24
	sub.offset_top = -400
	sub.offset_bottom = -168
	root.add_child(sub)
	var sv := VBoxContainer.new()
	sv.name = "VBox"
	sv.add_theme_constant_override("separation", 8)
	sub.add_child(sv)
	var stitle := Label.new()
	stitle.name = "SubTitle"
	stitle.add_theme_font_size_override("font_size", 18)
	stitle.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50))
	sv.add_child(stitle)
	var slist := VBoxContainer.new()
	slist.name = "SubList"
	slist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slist.add_theme_constant_override("separation", 6)
	sv.add_child(slist)
	var back := Button.new()
	back.name = "BackBtn"
	back.text = "← 返回 [Esc]"
	sv.add_child(back)

	var vic := PanelContainer.new()
	vic.name = "VictoryPanel"
	vic.set_anchors_preset(Control.PRESET_CENTER)
	vic.offset_left = -270
	vic.offset_right = 270
	vic.offset_top = -135
	vic.offset_bottom = 135
	root.add_child(vic)
	var vv := VBoxContainer.new()
	vv.name = "VBox"
	vv.add_theme_constant_override("separation", 14)
	vic.add_child(vv)
	var vtitle := Label.new()
	vtitle.text = "★  战斗胜利  ★"
	vtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vtitle.add_theme_font_size_override("font_size", 26)
	vtitle.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vv.add_child(vtitle)
	var vtxt := Label.new()
	vtxt.name = "RewardText"
	vtxt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vtxt.add_theme_font_size_override("font_size", 17)
	vv.add_child(vtxt)
	var vbtn := Button.new()
	vbtn.name = "ContinueBtn"
	vbtn.text = "继续冒险 [Enter]"
	vv.add_child(vbtn)
	_save_scene(root, "res://scenes/ui/BattleHud.tscn")


# ---------------------------------------------------------------------------
# Battle 3D Scenes
# ---------------------------------------------------------------------------

func _build_damage_popup() -> void:
	var lbl := Label3D.new()
	lbl.name = "DamagePopup"
	lbl.set_script(load("res://scripts/battle/DamagePopup.gd"))
	_save_scene(lbl, "res://scenes/battle/DamagePopup.tscn")


func _build_battle_unit() -> void:
	var root := Node3D.new()
	root.name = "BattleUnit"
	root.set_script(load("res://scripts/battle/BattleUnit.gd"))
	var sp := _make_sprite3d("res://assets/sprites/characters/hero_walk.png", 8, 4, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	sp.name = "Sprite3D"
	root.add_child(sp)
	var vfx := _make_sprite3d("res://assets/sprites/vfx/vfx_slash.png", 4, 1, 0.032, 0.0, false)
	vfx.name = "VfxSprite"
	vfx.position = Vector3(0.0, 0.82, 0.35)
	vfx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	vfx.visible = false
	root.add_child(vfx)
	var hp := Label3D.new()
	hp.name = "HpLabel"
	hp.position = Vector3(0.0, 1.72, 0.0)
	hp.font_size = 28
	hp.outline_size = 8
	hp.outline_modulate = Color(0.05, 0.07, 0.14, 0.95)
	hp.modulate = Color(0.96, 0.95, 0.90)
	hp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp.no_depth_test = true
	root.add_child(hp)
	var arrow := Label3D.new()
	arrow.name = "TargetArrow"
	arrow.text = "▼"
	arrow.position = Vector3(0.0, 2.08, 0.0)
	arrow.font_size = 42
	arrow.outline_size = 8
	arrow.modulate = Color(1.0, 0.85, 0.30)
	arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	arrow.no_depth_test = true
	arrow.visible = false
	root.add_child(arrow)
	_save_scene(root, "res://scenes/battle/BattleUnit.tscn")


func _build_battle_arena() -> void:
	var root := Node3D.new()
	root.name = "BattleArena"
	root.set_script(load("res://scripts/battle/BattleController.gd"))
	root.set("battle_unit_scene", load("res://scenes/battle/BattleUnit.tscn"))
	root.set("damage_popup_scene", load("res://scenes/battle/DamagePopup.tscn"))

	root.add_child(_make_world_env(Color(0.04, 0.06, 0.14), Color(0.11, 0.16, 0.28), Color(0.24, 0.32, 0.50), 0.55, Color(0.12, 0.17, 0.30), 0.012))
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-42, 28, 0)
	moon.light_color = Color(0.55, 0.72, 1.0)
	moon.light_energy = 0.65
	_configure_dir_light_shadows(moon, 32.0)
	root.add_child(moon)
	var cam := Camera3D.new()
	cam.name = "BattleCamera"
	cam.fov = 32.0
	cam.position = Vector3(0.2, 2.75, 8.6)
	cam.rotation_degrees = Vector3(-13.5, 1.5, 0.0)
	cam.attributes = _make_dof_attributes(13.5, 0.10)
	root.add_child(cam)

	var env_root := Node3D.new()
	env_root.name = "Environment"
	root.add_child(env_root)
	var mat_stone_floor := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.34, 0.34, 0.34), true, 0.90, 0.95)
	var mat_grass := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.45, 0.45, 0.45))
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.32, 0.32, 0.32), true, 0.92, 1.05)
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)

	_add_box_static(env_root, "MeadowBackdrop", Vector3(36, 0.4, 28), Vector3(0, -0.4, -2), mat_grass, Vector3.ZERO, false)
	_add_box_static(env_root, "StoneStage", Vector3(11.5, 0.4, 6.4), Vector3(0, -0.2, 0.0), mat_stone_floor, Vector3.ZERO, false)
	_add_box_static(env_root, "RearRuinsWallL", Vector3(4.5, 2.2, 0.7), Vector3(-4.2, 1.1, -3.4), mat_wall, Vector3.ZERO, false)
	_add_box_static(env_root, "RearRuinsWallR", Vector3(4.5, 1.6, 0.7), Vector3(4.2, 0.8, -3.4), mat_wall, Vector3.ZERO, false)
	_add_pillar(env_root, "PillarFL", Vector3(-5.2, 0.0, -2.7), 3.6, mat_pillar)
	_add_pillar(env_root, "PillarML", Vector3(-1.9, 0.0, -3.1), 2.3, mat_pillar)
	_add_pillar(env_root, "PillarMR", Vector3(1.9, 0.0, -3.1), 3.4, mat_pillar)
	_add_pillar(env_root, "PillarFR", Vector3(5.2, 0.0, -2.7), 2.1, mat_pillar)
	_add_brazier(env_root, "BrazierL", Vector3(-3.6, 0.0, -2.4), Color(1.0, 0.62, 0.24), false)
	_add_brazier(env_root, "BrazierR", Vector3(3.6, 0.0, -2.4), Color(1.0, 0.62, 0.24), false)
	for tidx in range(5):
		var p_pos: Vector3 = [Vector3(-7.2, -0.2, -5.8), Vector3(-4.8, -0.2, -6.4), Vector3(0.0, -0.2, -6.8), Vector3(4.5, -0.2, -6.1), Vector3(7.4, -0.2, -5.5)][tidx]
		_add_prop_sprite(env_root, "res://assets/sprites/props/pine_tree.png", p_pos, 0.030, 60.0, 0.92 + float(tidx % 3) * 0.12, tidx % 2 == 1, true, Color.WHITE, false)
	_add_prop_sprite(env_root, "res://assets/sprites/props/prop_boulders.png", Vector3(-6.1, -0.18, -3.2), 0.025, 24.0, 1.05, false, true, Color.WHITE, false)
	_add_prop_sprite(env_root, "res://assets/sprites/props/prop_boulders.png", Vector3(6.2, -0.18, -3.1), 0.025, 24.0, 0.95, true, true, Color.WHITE, false)
	_add_prop_sprite(env_root, "res://assets/sprites/props/bush.png", Vector3(-5.5, -0.18, -3.9), 0.024, 24.0, 0.95, true, true, Color.WHITE, false)
	_add_prop_sprite(env_root, "res://assets/sprites/props/bush.png", Vector3(5.4, -0.18, -3.8), 0.024, 24.0, 1.05, false, true, Color.WHITE, false)

	var units := Node3D.new()
	units.name = "Units"
	root.add_child(units)
	var popups := Node3D.new()
	popups.name = "Popups"
	root.add_child(popups)
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "BattleHudLayer"
	hud_layer.layer = 10
	root.add_child(hud_layer)
	hud_layer.add_child((load("res://scenes/ui/BattleHud.tscn") as PackedScene).instantiate())
	_save_scene(root, "res://scenes/battle/BattleArena.tscn")


# ---------------------------------------------------------------------------
# Zone 0: 环渊之城 · 欧尔特兰 (Route B: Airtight 3-Tier Godot Metric Terrain + 13 Modular Blender GLB Kit Assets!)
# ---------------------------------------------------------------------------

func _add_kit_piece(parent: Node3D, node_name: String, glb_path: String, pos: Vector3, rot_y_deg: float = 0.0, scale_f: float = 1.0, box_colliders: Array = [], cyl_colliders: Array = [], plaque_text: String = "", plaque_height: float = 7.6) -> Node3D:
	"""Route B modular Blender GLB instancer: pure visual GLB mesh + clean primitive Godot colliders (Box/Cylinder)."""
	var wrapper := Node3D.new()
	wrapper.name = node_name
	wrapper.position = pos
	wrapper.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(wrapper)

	var packed := load(glb_path) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		inst.name = "VisualGLB"
		inst.scale = Vector3(scale_f, scale_f, scale_f)
		wrapper.add_child(inst)
	else:
		push_warning("Missing modular kit GLB: " + glb_path)

	for i in range(box_colliders.size()):
		var bdef: Array = box_colliders[i] # [size: Vector3, local_pos: Vector3]
		var sb := StaticBody3D.new()
		sb.name = "BoxCol_%d" % i
		sb.position = bdef[1]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bdef[0]
		cs.shape = bs
		sb.add_child(cs)
		wrapper.add_child(sb)

	for i in range(cyl_colliders.size()):
		var cdef: Array = cyl_colliders[i] # [radius: float, height: float, local_pos: Vector3]
		var sb := StaticBody3D.new()
		sb.name = "CylCol_%d" % i
		sb.position = cdef[2]
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = float(cdef[0])
		cy.height = float(cdef[1])
		cs.shape = cy
		sb.add_child(cs)
		wrapper.add_child(sb)

	if not plaque_text.is_empty():
		var lbl := Label3D.new()
		lbl.name = "BuildingPlaque"
		lbl.text = plaque_text
		lbl.position = Vector3(0.0, plaque_height, 0.4)
		lbl.font_size = 42
		lbl.outline_size = 10
		lbl.modulate = Color(1.0, 0.93, 0.64)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.render_priority = 10
		wrapper.add_child(lbl)
	return wrapper


func _add_invisible_wall(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var wb := StaticBody3D.new()
	wb.name = node_name
	wb.position = pos
	wb.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var wcs := CollisionShape3D.new()
	var wsh := BoxShape3D.new()
	wsh.size = size
	wcs.shape = wsh
	wb.add_child(wcs)
	parent.add_child(wb)


func _build_town_zone() -> void:
	var root := Node3D.new()
	root.name = "AbyssEdgeTown"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "town")
	root.set("display_name", "环渊之城 · 欧尔特兰")
	root.set("battle_theme", "forest")

	# Golden Afternoon Orth Atmosphere matching TapNow 3-View Blueprint (01 / 01B / 01C)
	root.add_child(_make_world_env(Color(0.28, 0.42, 0.62), Color(0.95, 0.80, 0.60), Color(0.52, 0.48, 0.52), 0.56, Color(0.90, 0.78, 0.64), 0.0022))

	var dusk_sun := DirectionalLight3D.new()
	dusk_sun.name = "DuskSun"
	dusk_sun.rotation_degrees = Vector3(-34, -46, 0)
	dusk_sun.light_color = Color(1.0, 0.88, 0.68)
	dusk_sun.light_energy = 1.40
	_configure_dir_light_shadows(dusk_sun, 90.0)
	root.add_child(dusk_sun)

	var geo := Node3D.new()
	geo.name = "OrthThreeTierCity"
	root.add_child(geo)

	var mat_cobble := _make_pixel_mat("res://assets/textures/hd2d_pbr/hd2d_cobble_albedo.png", Vector3(0.36, 0.36, 0.36), true, 0.90, 0.95)
	var mat_stone := _make_pixel_mat("res://assets/textures/hd2d_pbr/hd2d_stone_wall_albedo.png", Vector3(0.34, 0.34, 0.34), true, 0.91, 0.95)
	var mat_wall := _make_pixel_mat("res://assets/textures/hd2d_pbr/hd2d_stone_wall_albedo.png", Vector3(0.30, 0.30, 0.30), true, 0.92, 1.05)
	var mat_cliff := _make_pixel_mat("res://assets/textures/hd2d_pbr/hd2d_cliff_albedo.png", Vector3(0.22, 0.22, 0.22), true, 0.93, 1.00)
	var mat_wood := _make_pixel_mat("res://assets/textures/hd2d_pbr/hd2d_wood_albedo.png", Vector3(0.40, 0.40, 0.40), true, 0.89, 0.88)
	var mat_grass := _make_pixel_mat("res://assets/textures/sunlit_grass.png", Vector3(0.28, 0.28, 0.28), true, 0.92, 0.85)

	# -----------------------------------------------------------------------
	# 1. EAST COLOSSAL ABYSS CHASM, AERIAL CABLES & WEST/NW SUNLIT CLIFF BLUFFS (TapNow 01/01B/01C!)
	# -----------------------------------------------------------------------
	var abyss_pivot := Node3D.new()
	abyss_pivot.name = "EastAbyssPivot"
	abyss_pivot.position = Vector3(54.0, 0.0, -4.0)
	abyss_pivot.rotation_degrees = Vector3(0.0, -90.0, 0.0) # Rotates open mouth to -X (facing Orth city) & opposite rim + cables to +X East!
	geo.add_child(abyss_pivot)
	_add_orth_colossal_abyss(abyss_pivot, "OrthColossalAbyss", Vector3.ZERO, 40.0, 42.0)

	# Deep craggy limestone cliff foundations beneath all 3 terraces + scenic West/NW sunlit bluffs (ZERO gray void!)
	_add_box_static(geo, "CliffMass_Main", Vector3(44.0, 14.0, 48.0), Vector3(-6.0, -7.2, -1.0), mat_cliff, Vector3.ZERO, false)
	_add_box_static(geo, "CliffBluff_NW_Back", Vector3(36.0, 22.0, 14.0), Vector3(-12.0, 4.5, -31.0), mat_cliff, Vector3(0.0, 6.0, 0.0), false)
	_add_box_static(geo, "CliffBluff_W_Upper", Vector3(14.0, 20.0, 28.0), Vector3(-31.5, 3.5, -14.0), mat_cliff, Vector3(0.0, -8.0, 0.0), false)
	_add_box_static(geo, "CliffBluff_W_Lower", Vector3(14.0, 16.0, 26.0), Vector3(-31.5, 0.5, 11.0), mat_cliff, Vector3(0.0, 10.0, 0.0), false)
	_add_box_static(geo, "CliffCap_GrassNW", Vector3(34.0, 0.6, 12.0), Vector3(-12.0, 15.6, -31.0), mat_grass, Vector3(0.0, 6.0, 0.0), false)
	_add_box_static(geo, "CliffCap_GrassW", Vector3(12.0, 0.6, 26.0), Vector3(-31.5, 13.6, -14.0), mat_grass, Vector3(0.0, -8.0, 0.0), false)
	# South forest edge grassy slope extending smoothly past the Town Gate
	_add_box_static(geo, "SouthForestSlope", Vector3(42.0, 4.0, 24.0), Vector3(-10.0, -2.2, 31.5), mat_grass, Vector3.ZERO, false)

	# -----------------------------------------------------------------------
	# 2. AIRTIGHT 3-TIER TAPNOW BLUEPRINT TERRAIN SLABS (Zero cracks, zero gaps!)
	#    Tier 1 Lower = 0.0m | Tier 2 Middle = +3.6m | Tier 3 Upper = +7.2m
	# -----------------------------------------------------------------------
	# TIER 1 (Y = 0.0m): Lower Market Street, Arch Alley, SW Forge, SE Fountain Plaza & SE Cliff Balcony
	_add_box_static(geo, "LowerMainMarket", Vector3(37.0, 0.6, 17.9), Vector3(-6.0, -0.30, 10.55), mat_cobble, Vector3.ZERO, true)
	_add_box_static(geo, "LowerArchAlley", Vector3(12.6, 0.6, 8.2), Vector3(-8.8, -0.30, -2.0), mat_cobble, Vector3.ZERO, true)
	_add_box_static(geo, "LowerEastStrip", Vector3(14.2, 0.6, 2.8), Vector3(4.5, -0.30, 0.7), mat_cobble, Vector3.ZERO, true)
	_add_box_static(geo, "SWGateApproach", Vector3(8.4, 0.6, 6.4), Vector3(-17.4, -0.30, 21.8), mat_stone, Vector3.ZERO, true)
	# SE Abyss Overlook Cliff Balcony + flush wooden footbridge (matching TapNow 01, 01B, 01C & Sheet 01B!)
	_add_box_static(geo, "SEOverlookBase", Vector3(4.8, 6.0, 4.6), Vector3(14.4, -3.00, 11.4), mat_wall, Vector3.ZERO, true)
	_add_box_static(geo, "SEOverlookPaving", Vector3(4.6, 0.04, 4.4), Vector3(14.4, 0.01, 11.4), mat_stone, Vector3.ZERO, false)
	_add_box_static(geo, "SEWoodenBridge", Vector3(2.4, 0.14, 2.6), Vector3(12.2, -0.05, 11.4), mat_wood, Vector3.ZERO, true)
	# Decorative sunlit grass garden strips around Fountain Plaza & Upper Terrace (zero collision, recessed flush)
	_add_box_static(geo, "FountainGrassL", Vector3(2.8, 0.05, 3.2), Vector3(4.6, 0.01, 15.8), mat_grass, Vector3.ZERO, false)
	_add_box_static(geo, "FountainGrassR", Vector3(2.8, 0.05, 3.2), Vector3(10.2, 0.01, 15.8), mat_grass, Vector3.ZERO, false)

	# TIER 2 (Y = +3.6m): Center Guild Promenade + West Tavern Terrace (linked by SM_Orth_ArchBridge!)
	_add_box_static(geo, "MidGuildPromenade", Vector3(15.8, 3.6, 12.6), Vector3(-1.5, 1.80, -6.7), mat_wall, Vector3.ZERO, true)
	_add_box_static(geo, "MidGuildPaving", Vector3(15.6, 0.04, 12.4), Vector3(-1.5, 3.61, -6.7), mat_stone, Vector3.ZERO, false)
	_add_box_static(geo, "WestTavernTerrace", Vector3(9.6, 3.6, 13.2), Vector3(-19.8, 1.80, -5.0), mat_wall, Vector3.ZERO, true)
	_add_box_static(geo, "WestTavernPaving", Vector3(9.4, 0.04, 13.0), Vector3(-19.8, 3.61, -5.0), mat_cobble, Vector3.ZERO, false)
	# Under-Arch scenic stone back wall (closes LowerArchAlley neatly at Z=-5.8 beneath the Stone Arch Bridge!)
	_add_box_static(geo, "UnderArchBackWall", Vector3(6.8, 3.6, 0.6), Vector3(-12.2, 1.80, -5.8), mat_wall, Vector3.ZERO, true)
	var cellar_wood := StandardMaterial3D.new()
	cellar_wood.albedo_color = Color(0.24, 0.15, 0.10)
	cellar_wood.roughness = 0.90
	_add_box_static(geo, "ArchTunnelDoor", Vector3(2.1, 2.2, 0.20), Vector3(-12.2, 1.10, -5.45), cellar_wood, Vector3.ZERO, false)
	_add_box_static(geo, "ArchTunnelLintel", Vector3(2.6, 0.28, 0.34), Vector3(-12.2, 2.30, -5.42), mat_stone, Vector3.ZERO, false)

	# TIER 3 (Y = +7.2m): Upper Crown Terrace — Morning Star Orphanage (Left) & Gothic Clocktower (Right)!
	_add_box_static(geo, "UpperCrownBastion", Vector3(26.0, 7.2, 11.2), Vector3(-9.0, 3.60, -18.6), mat_wall, Vector3.ZERO, true)
	_add_box_static(geo, "UpperCrownPaving", Vector3(25.8, 0.04, 11.0), Vector3(-9.0, 7.21, -18.6), mat_stone, Vector3.ZERO, false)
	_add_box_static(geo, "UpperGardenGrassL", Vector3(4.2, 0.05, 2.4), Vector3(-19.2, 7.22, -14.6), mat_grass, Vector3.ZERO, false)
	_add_box_static(geo, "UpperGardenGrassR", Vector3(3.6, 0.05, 2.4), Vector3(-10.8, 7.22, -14.6), mat_grass, Vector3.ZERO, false)
	for bx in [-20.5, -14.5, -3.0, 2.5]:
		_add_box_static(geo, "UpperButtress_%d" % int(bx * 10), Vector3(1.1, 7.0, 1.1), Vector3(bx, 3.5, -12.8), mat_stone, Vector3.ZERO, false)

	# -----------------------------------------------------------------------
	# 3. THREE WIDE SMOOTH JOLT STAIRCASES (<= 26.5 deg, ZERO snags, TapNow 01B circulation!)
	# -----------------------------------------------------------------------
	# (a) Central Grand Staircase: Lower Market Square (0.0m) -> Middle Guild Promenade (+3.6m)
	_add_terraced_staircase(geo, "CentralGrandStairs", Vector3(-4.8, 0.0, 6.8), Vector3(-4.8, 3.6, -0.4), 4.0, 14, mat_stone, mat_wall)
	# (b) West Tavern Staircase: Lower Market Forge/Stall Alley (0.0m) -> West Tavern Terrace (+3.6m)
	_add_terraced_staircase(geo, "WestTavernStairs", Vector3(-16.6, 0.0, 8.8), Vector3(-16.6, 3.6, 1.6), 3.2, 14, mat_stone, mat_wall)
	# (c) Upper Crown Staircase: Middle Guild Promenade (+3.6m) -> Upper Orphanage & Clocktower (+7.2m)
	_add_terraced_staircase(geo, "UpperCrownStairs", Vector3(-7.2, 3.6, -5.8), Vector3(-7.2, 7.2, -13.0), 3.6, 14, mat_stone, mat_wall)

	# -----------------------------------------------------------------------
	# 4. ALL 16 MODULAR BLENDER GLB KIT ASSETS (100% TapNow 01/01B/01C & Sheet 01A/01B Placement!)
	# -----------------------------------------------------------------------
	var kits := Node3D.new()
	kits.name = "OrthModularKits"
	geo.add_child(kits)

	# [TIER 3 UPPER-LEFT] Morning Star Orphanage
	_add_kit_piece(kits, "MorningStarOrphanage", "res://assets/models/kits/orth/SM_Orth_Orphanage.glb",
		Vector3(-14.6, 7.20, -19.2), 0.0, 0.86,
		[
			[Vector3(9.3, 6.0, 5.0), Vector3(0.0, 3.0, 0.0)],
			[Vector3(3.3, 6.0, 1.4), Vector3(2.24, 3.0, 3.15)],
		], [], "◆ 晨星孤儿院（推门进入）", 8.2)

	# [TIER 3 UPPER-RIGHT] Upgraded Gothic Clocktower + Side Chapel Annex + Blue Guild Flag!
	_add_kit_piece(kits, "OrthClocktower", "res://assets/models/kits/orth/SM_Orth_Clocktower.glb",
		Vector3(-1.6, 7.20, -18.8), -8.0, 0.78,
		[
			[Vector3(3.2, 10.0, 3.2), Vector3(0.0, 5.0, 0.0)],
			[Vector3(3.1, 5.0, 3.4), Vector3(2.0, 2.5, 0.8)],
			[Vector3(1.7, 3.5, 2.2), Vector3(-2.0, 1.75, 0.3)],
		])

	# [TIER 2 MIDDLE-CENTER] Hero Rose-Window Cave Raider Guild Hall!
	_add_kit_piece(kits, "GuildHallHQ", "res://assets/models/kits/orth/SM_Orth_GuildHall.glb",
		Vector3(-0.4, 3.60, -8.8), -6.0, 0.78,
		[[Vector3(6.4, 6.0, 4.8), Vector3(0.0, 3.0, 0.0)]], [], "◆ 探窟公会总部", 8.2)

	# [TIER 2 MIDDLE-EAST] Upgraded Sleek Cantilevered Official Guild Wharf & Roofed Gondola (jutting EAST over Abyss!)
	# Rotated -90 deg: entrance at X=+6.3 flush with Promenade, pier tip rail at X=+16.54, roofed gondola over X=+18.85!
	_add_kit_piece(kits, "OfficialWharfCrane", "res://assets/models/kits/orth/SM_Orth_WharfCrane.glb",
		Vector3(10.8, 3.60, -6.2), -90.0, 1.0,
		[
			# Walkable deck slab flush at Y=+3.60 (in local space before -90 rot: X width=5.0, Z len=10.6 centered at Z=-0.7)
			[Vector3(5.0, 0.36, 10.6), Vector3(0.0, -0.18, -0.7)],
			# Checkpoint Booth collider (local X=-1.75, Z=+1.2)
			[Vector3(1.45, 2.8, 1.95), Vector3(-1.75, 1.4, 1.2)],
			# Jib Winch collider (local X=+1.75, Z=-1.2)
			[Vector3(1.10, 2.4, 1.25), Vector3(1.75, 1.2, -1.2)],
		], [], "◆ 探窟公会官方主吊台", 5.8)

	# [TIER 2 MIDDLE-BRIDGE] Sculpted Masonry Stone Arch Bridge linking Guild Promenade <-> West Tavern Terrace!
	_add_kit_piece(kits, "OrthStoneArchBridge", "res://assets/models/kits/orth/SM_Orth_ArchBridge.glb",
		Vector3(-12.2, 3.60, -3.8), 0.0, 1.0,
		[
			# Solid flush walkable roadway at Y=+3.60
			[Vector3(7.2, 0.44, 3.4), Vector3(0.0, -0.22, 0.0)],
			# 4m airtight North & South bridge parapet walls (ZERO fall-off!)
			[Vector3(6.6, 4.0, 0.48), Vector3(0.0, 2.0, -1.68)],
			[Vector3(6.6, 4.0, 0.48), Vector3(0.0, 2.0,  1.68)],
		])

	# [TIER 2 MIDDLE-WEST] Cozy L-Shaped Delver's Tavern + Twin Cliffside Updraft Windmills behind it!
	_add_kit_piece(kits, "DelverTavern", "res://assets/models/kits/orth/SM_Orth_Tavern.glb",
		Vector3(-20.4, 3.60, -4.6), 16.0, 0.80,
		[
			[Vector3(6.2, 6.0, 4.5), Vector3(-0.2, 3.0, -0.2)],
			[Vector3(2.5, 5.0, 3.0), Vector3(2.5, 2.5, 1.1)],
		], [], "◆ 探窟酒馆（推门进入）", 7.6)
	_add_kit_piece(kits, "WindmillWest1", "res://assets/models/kits/orth/SM_Orth_Windmill.glb",
		Vector3(-23.0, 3.60, -9.8), 28.0, 0.84, [], [[1.35, 4.0, Vector3(0.0, 2.0, 0.0)]])
	_add_kit_piece(kits, "WindmillWest2", "res://assets/models/kits/orth/SM_Orth_Windmill.glb",
		Vector3(-18.2, 3.60, -10.8), 18.0, 0.90, [], [[1.40, 4.0, Vector3(0.0, 2.0, 0.0)]])

	# [TIER 1 LOWER-SOUTHWEST] Upgraded Gabled Open-Air Blacksmith Forge + Apothecary Corner Shop!
	_add_kit_piece(kits, "BlacksmithForge", "res://assets/models/kits/orth/SM_Orth_Forge.glb",
		Vector3(-19.2, 0.0, 13.0), 14.0, 0.84,
		[[Vector3(5.6, 4.5, 3.8), Vector3(0.0, 2.25, -0.2)]], [], "◆ 铁匠锻炉铺", 5.8)
	_add_kit_piece(kits, "ApothecaryShop", "res://assets/models/kits/orth/SM_Orth_ShopHouse.glb",
		Vector3(-22.2, 0.0, 7.2), 48.0, 0.80,
		[[Vector3(4.6, 5.0, 3.6), Vector3(0.0, 2.5, 0.0)]], [], "◆ 药师草药铺", 6.4)

	# [TIER 1 LOWER-MID & SOUTH] Exact Shop Houses framing the Central Stairs & Fountain Plaza (TapNow 01B!)
	_add_kit_piece(kits, "MidEastShopHouse", "res://assets/models/kits/orth/SM_Orth_ShopHouse.glb",
		Vector3(1.4, 0.0, 4.4), -14.0, 0.84,
		[[Vector3(4.9, 5.0, 3.8), Vector3(0.0, 2.5, 0.0)]])
	_add_kit_piece(kits, "SouthMarketHouse", "res://assets/models/kits/orth/SM_Orth_ShopHouse.glb",
		Vector3(-6.6, 0.0, 16.8), 166.0, 0.80,
		[[Vector3(4.6, 5.0, 3.6), Vector3(0.0, 2.5, 0.0)]])

	# [TIER 1 LOWER-SOUTHEAST] Iconic 3-Tier Octagonal Stone Fountain overlooking the East Abyss!
	_add_kit_piece(kits, "MarketOctagonalFountain", "res://assets/models/kits/orth/SM_Orth_Fountain.glb",
		Vector3(7.4, 0.0, 11.6), 0.0, 0.88,
		[], [[2.40, 1.8, Vector3(0.0, 0.9, 0.0)]])
	var fsplash := _make_water_splash_particles(Color(0.82, 0.96, 1.0, 0.78), 22, Vector3(0.16, 0.05, 0.16), 0.072, 1.15, 1.95, -5.8, 0.78)
	fsplash.name = "FountainSplashParticles"
	fsplash.position = Vector3(7.4, 3.05, 11.6)
	geo.add_child(fsplash)

	# [TIER 1 LOWER-SOUTHWEST FOREST EXIT] UNMISTAKABLE Grand Arched Stone Town Gatehouse!
	# Clear 4.2m wide walk-through arch along Z straight South into EastGatePortal -> Map 2 Forest!
	_add_kit_piece(kits, "OrthSouthWestTownGate", "res://assets/models/kits/orth/SM_Orth_TownGate.glb",
		Vector3(-17.4, 0.0, 19.2), 0.0, 1.0,
		[
			[Vector3(2.6, 5.0, 3.4), Vector3(-3.4, 2.5, 0.0)],
			[Vector3(2.6, 5.0, 3.4), Vector3( 3.4, 2.5, 0.0)],
		], [], "↓ 镇外森林城门（出镇入口）", 7.8)

	# [TIER 1 LOWER MARKET] 3 Striped-Awning Market Stalls lining the curved cobblestone street!
	for sdef in [
		["MarketStallW", Vector3(-12.4, 0.0, 10.6), 34.0],
		["MarketStallMid", Vector3(-10.6, 0.0, 13.6), 44.0],
		["MarketStallS", Vector3(-1.8, 0.0, 16.4), 164.0],
	]:
		_add_kit_piece(kits, sdef[0], "res://assets/models/kits/orth/SM_Orth_MarketStall.glb",
			sdef[1], float(sdef[2]), 0.96,
			[[Vector3(2.7, 2.2, 1.5), Vector3(0.0, 1.1, 0.0)]])

	# [SHARED STREET FURNITURE] Crafted Wood & Iron Benches + Expedition Cargo Crate/Barrel Clusters!
	for bdef in [
		["Bench_FountainN", Vector3(7.4, 0.0, 7.6), 0.0],
		["Bench_Campfire",  Vector3(-11.2, 0.0, 8.2), 78.0],
		["Bench_GuildPlaza",Vector3(3.6, 3.60, -1.6), 180.0],
		["Bench_Orphanage", Vector3(-10.8, 7.20, -14.2), 0.0],
	]:
		_add_kit_piece(kits, bdef[0], "res://assets/models/kits/shared/SM_Shared_Bench.glb",
			bdef[1], float(bdef[2]), 1.0,
			[[Vector3(1.95, 1.0, 0.65), Vector3(0.0, 0.5, 0.0)]])

	for cgdef in [
		["Cargo_Wharf",   Vector3(5.0, 3.60, -10.8), 22.0],
		["Cargo_Tavern",  Vector3(-17.0, 3.60, -7.8), -18.0],
		["Cargo_Forge",   Vector3(-15.0, 0.0, 11.4), 12.0],
		["Cargo_Fountain",Vector3(4.6, 0.0, 7.4), -26.0],
		["Cargo_Clock",   Vector3(-5.2, 7.20, -17.4), 15.0],
	]:
		_add_kit_piece(kits, cgdef[0], "res://assets/models/kits/shared/SM_Shared_CargoCluster.glb",
			cgdef[1], float(cgdef[2]), 1.0,
			[[Vector3(1.75, 1.5, 1.45), Vector3(0.0, 0.75, 0.0)]])

	# [SHARED STREET LIGHTING] 10 Wrought-Iron Streetlamps + Warm Golden Point Lights!
	for lidx in range(10):
		var ldefs := [
			[Vector3(-11.4, 7.20, -13.6), 0.0],
			[Vector3(-4.2, 7.20, -13.6), 0.0],
			[Vector3(-8.4, 3.60, -1.2), 15.0],
			[Vector3(5.4, 3.60, -2.8), -30.0],
			[Vector3(-15.8, 3.60, -0.6), 20.0],
			[Vector3(-7.4, 0.0, 7.0), 0.0],
			[Vector3(4.2, 0.0, 11.4), 90.0],
			[Vector3(11.4, 0.0, 8.8), -90.0],
			[Vector3(-19.8, 0.0, 17.6), 0.0],
			[Vector3(-15.0, 0.0, 17.6), 0.0],
		]
		var ld: Array = ldefs[lidx]
		_add_kit_piece(kits, "LampPost_%d" % lidx, "res://assets/models/kits/shared/SM_Shared_LampPost.glb",
			ld[0], float(ld[1]), 1.0, [], [[0.28, 3.0, Vector3(0.0, 1.5, 0.0)]])
		var ol := OmniLight3D.new()
		ol.name = "LampGlow_%d" % lidx
		ol.position = (ld[0] as Vector3) + Vector3(0.0, 3.0, 0.0)
		ol.light_color = Color(1.0, 0.74, 0.34)
		ol.light_energy = 2.0
		ol.omni_range = 9.5
		geo.add_child(ol)

	# Warm hero accent lights (Forge Furnace, SW Gate Tunnel, Fountain Shimmer, Wharf Tip)
	for aldef in [
		["Light_ForgeHearth", Vector3(-19.0, 1.35, 13.0), Color(1.0, 0.50, 0.16), 3.0, 10.0],
		["Light_GateTunnel",  Vector3(-17.4, 2.80, 19.2), Color(1.0, 0.86, 0.52), 2.5, 11.5],
		["Light_Fountain",    Vector3(7.4,   2.70, 11.6), Color(0.65, 0.92, 1.0), 1.5, 9.5],
		["Light_WharfTip",    Vector3(15.2,  5.60, -6.2), Color(1.0, 0.84, 0.54), 1.9, 12.0],
	]:
		var aol := OmniLight3D.new()
		aol.name = aldef[0]
		aol.position = aldef[1]
		aol.light_color = aldef[2]
		aol.light_energy = aldef[3]
		aol.omni_range = aldef[4]
		geo.add_child(aol)

	# [SHARED HD-2D PIXEL FOLIAGE] True Octopath Traveler Layered Pixel Trees, Bushes, Hanging Ivy & Wall Grass (ZERO cone trees!)
	for tidx in range(12):
		var tdefs := [
			["res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb", Vector3(-20.8, 7.20, -14.4), 0.92, true],
			["res://assets/models/kits/shared/SM_Shared_PineTree.glb",      Vector3(-9.8, 7.20, -22.2),  0.96, true],
			["res://assets/models/kits/shared/SM_Shared_Cypress.glb",       Vector3(2.8, 7.20, -14.4),   0.98, true],
			["res://assets/models/kits/shared/SM_Shared_PineTree.glb",      Vector3(-23.2, 3.60, 0.2),   0.94, true],
			["res://assets/models/kits/shared/SM_Shared_Cypress.glb",       Vector3(5.0, 3.60, -12.0),   0.92, true],
			["res://assets/models/kits/shared/SM_Shared_Cypress.glb",       Vector3(11.2, 0.0, 6.2),     1.04, true],
			["res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb", Vector3(10.8, 0.0, 17.0),    0.88, true],
			["res://assets/models/kits/shared/SM_Shared_PineTree.glb",      Vector3(-23.4, 0.0, 17.6),   1.02, true],
			["res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb", Vector3(-12.2, 0.0, 18.2),   0.82, true],
			["res://assets/models/kits/shared/SM_Shared_Cypress.glb",       Vector3(-0.2, 0.0, 18.4),    1.02, true],
			# Background NW & West cliff crown pines (rich Octopath cliff framing!)
			["res://assets/models/kits/shared/SM_Shared_PineTree.glb",      Vector3(-26.5, 13.8, -16.0), 1.35, false],
			["res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb", Vector3(-16.0, 15.8, -26.5), 1.40, false],
		]
		var td: Array = tdefs[tidx]
		var tcols := [[0.55, 3.0, Vector3(0.0, 1.5, 0.0)]] if bool(td[3]) else []
		_add_kit_piece(kits, "HD2DTree_%d" % tidx, td[0], td[1], float(tidx * 37), float(td[2]), [], tcols)

	# Lush Flowering Shrubs framing Orphanage gardens, Fountain Plaza & Tavern Terrace!
	for bidx in range(6):
		var fbdefs := [
			[Vector3(-19.2, 7.20, -14.6), 0.95],
			[Vector3(-10.8, 7.20, -14.6), 0.90],
			[Vector3(4.6, 0.0, 15.8), 1.02],
			[Vector3(10.2, 0.0, 15.8), 0.98],
			[Vector3(-22.8, 3.60, -1.8), 0.92],
			[Vector3(4.6, 3.60, -1.2), 0.88],
		]
		var fbd: Array = fbdefs[bidx]
		_add_kit_piece(kits, "FlowerBush_%d" % bidx, "res://assets/models/kits/shared/SM_Shared_FlowerBush.glb",
			fbd[0], float(bidx * 55), float(fbd[1]))

	# Cascading Hanging Ivy & Balcony Flower Vines draped down cliff walls & Stone Arch Bridge!
	for ividx in range(8):
		var ivdefs := [
			["res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(-16.5, 7.20, -12.90), 0.0, 1.05],
			["res://assets/models/kits/shared/SM_Shared_BalconyIvy.glb", Vector3(-12.5, 7.20, -12.90), 0.0, 1.00],
			["res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(-1.5,  7.20, -12.90), 0.0, 1.05],
			["res://assets/models/kits/shared/SM_Shared_BalconyIvy.glb", Vector3(-12.2, 3.65, -1.95),  0.0, 1.05],
			["res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(-8.2,  3.60, -0.35),  0.0, 1.00],
			["res://assets/models/kits/shared/SM_Shared_BalconyIvy.glb", Vector3(2.8,   3.60, -0.35),  0.0, 1.00],
			["res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(-21.2, 3.60,  1.65),  0.0, 1.05],
			["res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(12.55, 0.15,  7.60), -90.0, 1.15],
		]
		var ivd: Array = ivdefs[ividx]
		_add_kit_piece(kits, "HangingIvy_%d" % ividx, ivd[0], ivd[1], float(ivd[2]), float(ivd[3]))

	# Wall-Base Mossy Grass & Fern-Rock Transitions (eliminates hard 90-deg floor/wall seams!)
	for wgidx in range(6):
		var wgdefs := [
			[Vector3(-10.2, 0.0, 0.05), 0.0, 1.0],
			[Vector3(-0.8, 0.0, 0.05), 0.0, 1.05],
			[Vector3(5.6, 0.0, 0.05), 0.0, 1.0],
			[Vector3(-21.8, 0.0, 2.05), 0.0, 1.05],
			[Vector3(-19.5, 7.20, -13.35), 0.0, 1.0],
			[Vector3(-3.0, 7.20, -13.35), 0.0, 1.0],
		]
		var wgd: Array = wgdefs[wgidx]
		_add_kit_piece(kits, "WallGrass_%d" % wgidx, "res://assets/models/kits/shared/SM_Shared_WallGrass.glb",
			wgd[0], float(wgd[1]), float(wgd[2]))
	for fridx in range(5):
		var frdefs := [
			[Vector3(11.4, 0.0, 14.4), 0.95],
			[Vector3(11.6, 0.0, 8.6), 0.90],
			[Vector3(-23.2, 0.0, 14.6), 1.00],
			[Vector3(-14.2, 0.0, -4.6), 0.92],
			[Vector3(2.8, 7.20, -22.2), 0.96],
		]
		var frd: Array = frdefs[fridx]
		_add_kit_piece(kits, "FernRock_%d" % fridx, "res://assets/models/kits/shared/SM_Shared_FernRock.glb",
			frd[0], float(fridx * 63), float(frd[1]))

	# Festive Orth Bunting Garlands draped over the Arch Bridge, Guild Plaza & Market Street!
	_add_bunting_garland(geo, "BuntingArchBridge", Vector3(-16.2, 7.2, -3.8), Vector3(-6.2, 7.4, -4.6), 8)
	_add_bunting_garland(geo, "BuntingMarketStreet", Vector3(-15.5, 4.2, 10.2), Vector3(-1.2, 4.2, 8.6), 10)
	_add_bunting_garland(geo, "BuntingUpperCrown", Vector3(-10.8, 10.8, -16.8), Vector3(-3.8, 10.8, -16.8), 7)

	# -----------------------------------------------------------------------
	# 5. HERMETICALLY SEALED PARAPETS & 4m CONTINUOUS SAFETY WALLS (ZERO FALL-OFFS!)
	# -----------------------------------------------------------------------
	for par in [
		# Upper Crown Terrace stone parapets (leaving UpperCrownStairs X=-9.0..-5.4 completely open!)
		["RailUpperN", Vector3(26.0, 0.65, 0.30), Vector3(-9.0, 7.52, -24.05), mat_wall],
		["RailUpperW", Vector3(0.30, 0.65, 11.2), Vector3(-21.85, 7.52, -18.6), mat_wall],
		["RailUpperE", Vector3(0.30, 0.65, 11.2), Vector3(3.85, 7.52, -18.6), mat_wall],
		["RailUpperS_W", Vector3(13.0, 0.65, 0.30), Vector3(-15.5, 7.52, -13.10), mat_wall],
		["RailUpperS_E", Vector3(9.4, 0.65, 0.30), Vector3(-0.7, 7.52, -13.10), mat_wall],
		# Middle Guild Promenade parapets (leaving Wharf X=+6.4 Z=-8.7..-3.7, ArchBridge X=-9.4 Z=-5.4..-2.2, CentralStairs Z=-0.4 X=-6.8..-2.8 open!)
		["RailMidN_E", Vector3(11.8, 0.65, 0.30), Vector3(0.5, 3.92, -12.90), mat_wall],
		["RailMidW_N", Vector3(0.30, 0.65, 7.6), Vector3(-9.28, 3.92, -9.2), mat_wall],
		["RailMidW_S", Vector3(0.30, 0.65, 1.9), Vector3(-9.28, 3.92, -1.3), mat_wall],
		["RailMidE_N", Vector3(0.30, 0.65, 4.4), Vector3(6.28, 3.92, -10.8), mat_wall],
		["RailMidE_S", Vector3(0.30, 0.65, 3.4), Vector3(6.28, 3.92, -2.05), mat_wall],
		["RailMidS_W", Vector3(2.6, 0.65, 0.30), Vector3(-8.1, 3.92, -0.52), mat_wall],
		["RailMidS_E", Vector3(9.2, 0.65, 0.30), Vector3(1.8, 3.92, -0.52), mat_wall],
		# West Tavern Terrace parapets (leaving ArchBridge X=-15.0 Z=-5.4..-2.2 & WestTavernStairs Z=+1.6 X=-18.2..-15.0 open!)
		["RailTavN", Vector3(9.6, 0.65, 0.30), Vector3(-19.8, 3.92, -11.45), mat_wall],
		["RailTavW", Vector3(0.30, 0.65, 13.2), Vector3(-24.45, 3.92, -5.0), mat_wall],
		["RailTavE_N", Vector3(0.30, 0.65, 6.2), Vector3(-15.10, 3.92, -8.5), mat_wall],
		["RailTavE_S", Vector3(0.30, 0.65, 3.8), Vector3(-15.10, 3.92, -0.25), mat_wall],
		["RailTavS_W", Vector3(6.4, 0.65, 0.30), Vector3(-21.3, 3.92, 1.48), mat_wall],
		# Lower Tier East Abyss & South Parapets (leaving ONLY SEOverlook bridge Z=10.0..12.8 & SW TownGate arch X=-19.5..-15.3 open!)
		["RailLowE_N", Vector3(0.32, 0.72, 8.6), Vector3(12.35, 0.36, 5.75), mat_wall],
		["RailLowE_S", Vector3(0.32, 0.72, 6.8), Vector3(12.35, 0.36, 16.15), mat_wall],
		["RailLowS_W", Vector3(5.0, 0.72, 0.32), Vector3(-22.0, 0.36, 19.35), mat_wall],
		["RailLowS_E", Vector3(27.8, 0.72, 0.32), Vector3(-1.4, 0.36, 19.35), mat_wall],
		["RailLowW",   Vector3(0.32, 0.72, 18.0), Vector3(-24.35, 0.36, 10.5), mat_wall],
		# SE Abyss Overlook Balcony visible timber railings (3 sides, flush!)
		["RailSE_N", Vector3(4.6, 0.72, 0.24), Vector3(14.4, 0.38, 9.30), mat_wood],
		["RailSE_S", Vector3(4.6, 0.72, 0.24), Vector3(14.4, 0.38, 13.50), mat_wood],
		["RailSE_E", Vector3(0.24, 0.72, 4.4), Vector3(16.58, 0.38, 11.40), mat_wood],
	]:
		_add_box_static(geo, par[0], par[1], par[2], par[3], Vector3.ZERO, true)

	# Full-height 4.0m airtight invisible safety walls along EVERY outer cliff, Wharf edge & Balcony!
	var bounds := Node3D.new()
	bounds.name = "TownSafetyBounds"
	geo.add_child(bounds)
	for wdef in [
		# Official Wharf 3-sided airtight 4m walls (IMPOSSIBLE to walk onto crane booms or fall!)
		["BoundWharf_EastTip", Vector3(0.55, 4.0, 5.4), Vector3(16.50, 5.60, -6.20)],
		["BoundWharf_North",   Vector3(10.8, 4.0, 0.55), Vector3(11.50, 5.60, -8.65)],
		["BoundWharf_South",   Vector3(10.8, 4.0, 0.55), Vector3(11.50, 5.60, -3.75)],
		# Upper Crown outer 4m walls (leaving UpperCrownStairs X=-9.0..-5.4 open!)
		["BoundUpper_N",   Vector3(26.6, 4.0, 0.55), Vector3(-9.0, 9.20, -24.10)],
		["BoundUpper_W",   Vector3(0.55, 4.0, 11.8), Vector3(-21.95, 9.20, -18.6)],
		["BoundUpper_E",   Vector3(0.55, 4.0, 11.8), Vector3(3.95, 9.20, -18.6)],
		["BoundUpper_SW",  Vector3(13.2, 4.0, 0.55), Vector3(-15.5, 9.20, -13.10)],
		["BoundUpper_SE",  Vector3(9.6, 4.0, 0.55), Vector3(-0.7, 9.20, -13.10)],
		# Middle Guild Promenade 4m cliff walls
		["BoundMid_N_E",   Vector3(11.8, 4.0, 0.55), Vector3(0.5, 5.60, -12.95)],
		["BoundMid_E_N",   Vector3(0.55, 4.0, 4.6), Vector3(6.35, 5.60, -10.8)],
		["BoundMid_E_S",   Vector3(0.55, 4.0, 3.6), Vector3(6.35, 5.60, -2.05)],
		["BoundMid_W_N",   Vector3(0.55, 4.0, 7.6), Vector3(-9.35, 5.60, -9.2)],
		["BoundMid_W_S",   Vector3(0.55, 4.0, 1.9), Vector3(-9.35, 5.60, -1.3)],
		["BoundMid_S_W",   Vector3(2.6, 4.0, 0.55), Vector3(-8.1, 5.60, -0.52)],
		["BoundMid_S_E",   Vector3(9.4, 4.0, 0.55), Vector3(1.8, 5.60, -0.52)],
		# West Tavern Terrace 4m walls
		["BoundTav_N",     Vector3(10.0, 4.0, 0.55), Vector3(-19.8, 5.60, -11.50)],
		["BoundTav_W",     Vector3(0.55, 4.0, 13.6), Vector3(-24.50, 5.60, -5.0)],
		["BoundTav_E_N",   Vector3(0.55, 4.0, 6.2), Vector3(-15.08, 5.60, -8.5)],
		["BoundTav_E_S",   Vector3(0.55, 4.0, 3.8), Vector3(-15.08, 5.60, -0.25)],
		["BoundTav_S_W",   Vector3(6.5, 4.0, 0.55), Vector3(-21.3, 5.60, 1.50)],
		# Lower Market outer 4m walls (leaving ONLY SW TownGate arch X=-19.5..-15.3 & SE Balcony Z=10.0..12.8 open!)
		["BoundLow_W",     Vector3(0.65, 4.0, 18.6), Vector3(-24.45, 2.0, 10.5)],
		["BoundLow_E_N",   Vector3(0.65, 4.0, 9.0), Vector3(12.40, 2.0, 5.5)],
		["BoundLow_E_S",   Vector3(0.65, 4.0, 7.0), Vector3(12.40, 2.0, 16.2)],
		["BoundLow_S_W",   Vector3(5.2, 4.0, 0.65), Vector3(-22.0, 2.0, 19.40)],
		["BoundLow_S_E",   Vector3(28.0, 4.0, 0.65), Vector3(-1.4, 2.0, 19.40)],
		["BoundLow_GateBack", Vector3(7.0, 4.0, 0.65), Vector3(-17.4, 2.0, 22.8)],
		# SE Abyss Overlook Balcony 3-sided airtight 4m walls
		["BoundSE_N",      Vector3(5.0, 4.0, 0.55), Vector3(14.4, 2.0, 9.25)],
		["BoundSE_S",      Vector3(5.0, 4.0, 0.55), Vector3(14.4, 2.0, 13.55)],
		["BoundSE_E",      Vector3(0.55, 4.0, 4.8), Vector3(16.65, 2.0, 11.40)],
	]:
		_add_invisible_wall(bounds, wdef[0], wdef[1], wdef[2])

	# Whisper-fine warm golden sunset dust motes drifting across Orth's terraced streets
	var sunset_motes := _make_ember_particles(Color(1.0, 0.92, 0.70, 0.46), Color(1.0, 0.82, 0.50), 30, Vector3(22.0, 4.5, 18.0), 0.068, 0.08, 0.26, 0.02, 5.4)
	sunset_motes.position = Vector3(-4.0, 3.8, 2.0)
	geo.add_child(sunset_motes)

	# Decorative street flower patches
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	for fdef in [
		[Vector3(-19.2, 7.22, -14.6), 0.96, false],
		[Vector3(-10.8, 7.22, -14.6), 0.92, true],
		[Vector3(4.6, 0.02, 15.8), 0.96, false],
		[Vector3(10.2, 0.02, 15.8), 0.94, true],
		[Vector3(-13.8, 0.02, 7.8), 0.90, false],
		[Vector3(3.8, 3.62, -11.4), 0.92, true],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_flowers.png", fdef[0], 0.023, 21.0, fdef[1], fdef[2], true, Color.WHITE, false)

	# -----------------------------------------------------------------------
	# 6. Panoramic East Abyss Overlook Vista Zones (Official Wharf Pier & SE Fountain Balcony!)
	# -----------------------------------------------------------------------
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "TownWharfVista", Vector3(12.2, 4.8, -6.2), Vector3(8.8, 3.2, 4.6), Vector3(-8.5, 11.5, 15.5), Vector3(10.0, -3.5, -2.0), 48.0)
	_add_vista_zone(vistas, "SEBalconyVista", Vector3(14.4, 1.4, 11.4), Vector3(4.2, 3.0, 4.0), Vector3(-7.5, 10.5, 14.5), Vector3(11.0, -3.5, -2.0), 46.0)

	# -----------------------------------------------------------------------
	# 7. Spawns across all 3 TapNow tiers (aligned cleanly to every doorway & plaza!)
	# -----------------------------------------------------------------------
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "home_start", Vector3(-14.8, 7.32, -14.4))
	_add_spawn(spawns, "from_orphanage", Vector3(-14.8, 7.32, -14.4))
	_add_spawn(spawns, "from_tavern", Vector3(-18.6, 3.72, 0.0))
	_add_spawn(spawns, "town_hearth", Vector3(-8.8, 0.12, 10.2))
	_add_spawn(spawns, "from_forest", Vector3(-17.4, 0.12, 16.6))
	_add_spawn(spawns, "campfire_respawn", Vector3(-8.8, 0.12, 10.2))

	# -----------------------------------------------------------------------
	# 8. Interactables & NPCs (aligned to TapNow 01B landmarks + Official Lift Guard lore!)
	# -----------------------------------------------------------------------
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "TownCampfire", Vector3(-8.8, 0.02, 8.4), "town_campfire")
	_make_npc(inter, "ApothecaryNpc", "npc_apothecary", "res://assets/sprites/characters/npc_apothecary.png", Vector3(-19.2, 0.02, 9.4))
	_make_npc(inter, "BlacksmithNpc", "npc_blacksmith", "res://assets/sprites/characters/npc_blacksmith.png", Vector3(-16.2, 0.02, 14.2))
	_make_npc(inter, "GuildReceptionist", "npc_guild", "res://assets/sprites/characters/npc_guild.png", Vector3(-0.6, 3.62, -4.6))
	_make_npc(inter, "BountyBoard", "town_bounty_board", "res://assets/sprites/props/bounty_board.png", Vector3(2.8, 3.62, -4.6), 1, 1)
	_make_npc(inter, "FriendA", "npc_friend_a", "res://assets/sprites/characters/friend_a_idle.png", Vector3(-13.8, 0.02, 16.4))

	var v1 := _make_npc(inter, "VillagerOverlook", "villager_overlook", "res://assets/sprites/characters/npc_villager.png", Vector3(8.4, 3.62, -6.0))
	var vd1 := DialogueData.new()
	vd1.speaker_name = "公会主吊台守卫"
	vd1.lines = PackedStringArray([
		"站住！这里是探窟公会官方主吊台，只对苍笛以上的正式探窟家开放。赤笛实习生没导师带队可不准擅自下潜！",
		"……什么？你说穿过西南边大石门、到城外森林深处的旧悬崖上还有个没人管的废弃老绞盘？嘘，小声点，那种偷渡暗口我可什么都没听说过！"
	])
	v1.set("dialogue", vd1)

	var v2 := _make_npc(inter, "VillagerMarket", "villager_market", "res://assets/sprites/characters/npc_villager.png", Vector3(-6.2, 0.02, 11.4))
	var vd2 := DialogueData.new()
	vd2.speaker_name = "集市商旅"
	vd2.lines = PackedStringArray([
		"环渊之城依崖分三层：最顶上左边是晨星孤儿院、右边是哥特钟楼；中层居中是玫瑰窗公会大厅，往西过石拱桥是探窟酒馆和双风车，往东直出悬崖官方主吊台！",
		"下层西南边就是铁匠锻炉和出镇大石门，往东南则是八角喷泉广场与临渊观景台。"
	])
	v2.set("dialogue", vd2)

	var sign := _make_npc(inter, "TownGateSign", "town_sign", "res://assets/sprites/props/signpost.png", Vector3(-14.6, 0.02, 18.0), 1, 1)
	var sd := DialogueData.new()
	sd.speaker_name = "西南城门路牌"
	sd.lines = PackedStringArray(["↓ 穿过西南大石门：前往镇外广阔森林与大深渊绝壁旧吊台", "↑ 登中央石阶：中层玫瑰窗公会大厅、石拱桥酒馆 & 东侧官方主吊台", "↖ 登顶层高台：晨星孤儿院与哥特钟楼"])
	sign.set("dialogue", sd)

	for extra_v in [
		["TownsfolkFountainA", "townsfolk_fountain_a", Vector3(4.4, 0.02, 11.6), "在东南八角喷泉广场听着水声，再走上崖边木桥观景台，东边整片大深渊的云海和跨渊索道全都一览无余！"],
		["TownsfolkGuildA", "townsfolk_guild_a", Vector3(-8.2, 3.62, -3.6), "往西跨过这座石拱桥就是探窟酒馆，往东走到底就是悬挑在深渊上空的官方大吊台！"],
		["TownsfolkUpperA", "townsfolk_upper_a", Vector3(-6.4, 7.22, -15.4), "从晨星孤儿院和哥特钟楼往下看，三层崖城、石拱桥、双风车和跨渊索道层层叠叠真壮观啊。"],
	]:
		var ev := _make_npc(inter, extra_v[0], extra_v[1], "res://assets/sprites/characters/npc_villager.png", extra_v[2])
		var evd := DialogueData.new()
		evd.speaker_name = "环渊镇民"
		evd.lines = PackedStringArray([extra_v[3]])
		ev.set("dialogue", evd)

	# -----------------------------------------------------------------------
	# 9. Portals (Upper Orphanage Door, West Tavern Door, SW Grand TownGate Arch!)
	# -----------------------------------------------------------------------
	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)
	_add_portal(portals, "OrphanageDoorPortal", Vector3(-14.8, 7.9, -16.1), Vector3(2.2, 2.0, 1.1), "orphanage", "from_town", "", Color(1.0, 0.90, 0.58), "↑ 进入晨星孤儿院")
	_add_portal(portals, "TavernDoorPortal", Vector3(-19.6, 4.3, -1.6), Vector3(2.4, 2.0, 1.2), "tavern", "from_town", "", Color(1.0, 0.82, 0.45), "↑ 进入探窟酒馆")
	_add_portal(portals, "EastGatePortal", Vector3(-17.4, 0.7, 20.4), Vector3(4.2, 2.2, 1.8), "forest", "south_exit", "", Color(1.0, 0.88, 0.55), "↓ 穿过城门前往镇外森林")

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	_add_player_and_follower(root, Vector3(-14.8, 7.32, -14.4), Vector2(-24.5, -24.0), Vector2(18.0, 22.0))
	_save_scene(root, "res://scenes/overworld/AbyssEdgeTown.tscn")


# ---------------------------------------------------------------------------
# Indoor Zone A: 晨星孤儿院 · 室内 (Morning Star Orphanage Interior, 16m x 12m!)
# ---------------------------------------------------------------------------

func _build_orphanage_interior_zone() -> void:
	var root := Node3D.new()
	root.name = "OrphanageInterior"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "orphanage")
	root.set("display_name", "环渊之城 · 晨星孤儿院（室内）")
	root.set("battle_theme", "forest")

	root.add_child(_make_world_env(Color(0.08, 0.06, 0.10), Color(0.16, 0.12, 0.14), Color(0.58, 0.48, 0.38), 0.78, Color(0.14, 0.10, 0.12), 0.002))

	var warm_key := DirectionalLight3D.new()
	warm_key.name = "InteriorSun"
	warm_key.rotation_degrees = Vector3(-48, -22, 0)
	warm_key.light_color = Color(1.0, 0.88, 0.68)
	warm_key.light_energy = 0.75
	_configure_dir_light_shadows(warm_key, 26.0)
	root.add_child(warm_key)

	var geo := Node3D.new()
	geo.name = "OrphanageRoom"
	root.add_child(geo)

	var mat_floor := _make_pixel_mat("res://assets/textures/interior_wood_floor.png", Vector3(0.38, 0.38, 0.38), true, 0.82, 0.75)
	var mat_wall := _make_pixel_mat("res://assets/textures/interior_wood_wall.png", Vector3(0.24, 0.26, 0.24), true, 0.88, 0.80)
	mat_wall.uv1_offset = Vector3(0.0, 0.04, 0.0)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.42, 0.42, 0.42), true, 0.86, 0.75)
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.36, 0.36, 0.36), true, 0.90, 0.85)
	var mat_win := _make_emissive_window_mat(Color(1.0, 0.90, 0.62), 0.92)

	# Cozy Warm Honey-Oak Floor & 3 Walls (south open for HD-2D camera view!)
	_add_box_static(geo, "Floor", Vector3(16.0, 0.4, 12.0), Vector3(0.0, -0.2, 0.0), mat_floor)
	_add_box_static(geo, "BackWallN", Vector3(16.4, 3.6, 0.6), Vector3(0.0, 1.8, -5.8), mat_wall)
	_add_box_static(geo, "SideWallW", Vector3(0.6, 3.6, 12.0), Vector3(-7.8, 1.8, 0.0), mat_wall)
	_add_box_static(geo, "SideWallE", Vector3(0.6, 3.6, 12.0), Vector3(7.8, 1.8, 0.0), mat_wall)
	# Invisible south wall leaving center doorway open
	for sbound in [
		["BoundS_L", Vector3(6.8, 3.6, 0.6), Vector3(-4.5, 1.8, 5.7)],
		["BoundS_R", Vector3(6.8, 3.6, 0.6), Vector3(4.5, 1.8, 5.7)],
		["BoundS_Door", Vector3(2.8, 3.6, 0.5), Vector3(0.0, 1.8, 6.2)],
	]:
		var wb := StaticBody3D.new()
		wb.name = sbound[0]
		wb.position = sbound[2]
		var wcs := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = sbound[1]
		wcs.shape = wsh
		wb.add_child(wcs)
		geo.add_child(wb)

	# Cozy woven 3-tier framed tapestry rug + south exit doormat threshold
	_add_framed_rug(geo, "CenterCarpet", Vector3(-0.3, 0.0, 0.8), Vector2(5.2, 3.4), Color(0.32, 0.14, 0.14), Color(0.76, 0.58, 0.28), Color(0.50, 0.18, 0.18))
	_add_framed_rug(geo, "ExitDoormat", Vector3(0.0, 0.0, 5.1), Vector2(2.6, 1.0), Color(0.28, 0.20, 0.13), Color(0.62, 0.46, 0.26), Color(0.42, 0.30, 0.18))

	# 2 Sunlit Mullioned Casement Windows + Giant 7-Layer Abyss Classroom Chalkboard!
	for wx in [-4.6, 4.6]:
		_add_box_static(geo, "WinFrame_%d" % int(wx), Vector3(2.2, 1.7, 0.14), Vector3(wx, 2.25, -5.45), mat_wood, Vector3.ZERO, false)
		_add_box_static(geo, "WinGlow_%d" % int(wx), Vector3(1.9, 1.4, 0.16), Vector3(wx, 2.25, -5.42), mat_win, Vector3.ZERO, false)
		# Crisp cross mullions + sill
		_add_box_static(geo, "WinMullV_%d" % int(wx), Vector3(0.10, 1.46, 0.20), Vector3(wx, 2.25, -5.38), mat_wood, Vector3.ZERO, false)
		_add_box_static(geo, "WinMullH_%d" % int(wx), Vector3(1.96, 0.10, 0.20), Vector3(wx, 2.25, -5.38), mat_wood, Vector3.ZERO, false)
		_add_box_static(geo, "WinSill_%d" % int(wx), Vector3(2.4, 0.14, 0.30), Vector3(wx, 1.38, -5.35), mat_wood, Vector3.ZERO, false)
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.11, 0.22, 0.16)
	board_mat.roughness = 0.92
	_add_box_static(geo, "ChalkboardFrame", Vector3(3.6, 1.7, 0.14), Vector3(0.0, 2.25, -5.45), mat_wood, Vector3.ZERO, false)
	_add_box_static(geo, "ChalkboardSlate", Vector3(3.3, 1.4, 0.16), Vector3(0.0, 2.25, -5.42), board_mat, Vector3.ZERO, false)
	var blbl := Label3D.new()
	blbl.text = "星渊七层守则\n一层:眩晕 · 二层:反胃 · 四层:渗血"
	blbl.position = Vector3(0.0, 2.28, -5.28)
	blbl.font_size = 26
	blbl.outline_size = 5
	blbl.modulate = Color(0.96, 0.95, 0.84)
	geo.add_child(blbl)

	# West Side: Lino's Cozy Bed (with headboard, footboard & warm folded quilt) + Edwin's Study Desk + Bookshelf!
	var blanket_mat := StandardMaterial3D.new()
	blanket_mat.albedo_color = Color(0.68, 0.24, 0.22)
	blanket_mat.roughness = 0.94
	var sheet_mat := StandardMaterial3D.new()
	sheet_mat.albedo_color = Color(0.94, 0.90, 0.80)
	sheet_mat.roughness = 0.92
	_add_box_static(geo, "LinoBedFrame", Vector3(2.2, 0.48, 3.2), Vector3(-5.8, 0.24, -2.6), mat_wood, Vector3.ZERO, true)
	_add_box_static(geo, "LinoHeadboard", Vector3(2.3, 1.15, 0.18), Vector3(-5.8, 0.62, -4.15), mat_wood, Vector3.ZERO, false)
	_add_box_static(geo, "LinoFootboard", Vector3(2.3, 0.72, 0.16), Vector3(-5.8, 0.38, -1.02), mat_wood, Vector3.ZERO, false)
	_add_box_static(geo, "LinoSheet", Vector3(2.02, 0.14, 2.9), Vector3(-5.8, 0.54, -2.6), sheet_mat, Vector3.ZERO, false)
	_add_box_static(geo, "LinoBlanket", Vector3(2.06, 0.16, 2.05), Vector3(-5.8, 0.60, -2.1), blanket_mat, Vector3.ZERO, false)
	_add_box_static(geo, "LinoPillow", Vector3(1.42, 0.22, 0.62), Vector3(-5.8, 0.68, -3.65), sheet_mat, Vector3.ZERO, false)
	_add_storybook_table(geo, "EdwinDesk", Vector3(0.0, 0.0, -3.6), Vector3(2.8, 0.84, 1.25), mat_wood, false)
	_add_box_static(geo, "DeskParchment", Vector3(0.85, 0.03, 0.55), Vector3(-0.4, 0.86, -3.6), sheet_mat, Vector3(0.0, 8.0, 0.0), false)
	_add_box_static(geo, "BookshelfW", Vector3(0.8, 2.4, 2.8), Vector3(-7.0, 1.2, 1.8), mat_wood, Vector3.ZERO, true)

	# East Side: Curtained Secret Recharging Workshop Alcove (where Sleeping Noa rests!)
	_add_box_static(geo, "WorkshopDivider", Vector3(0.24, 2.2, 3.8), Vector3(2.8, 1.1, -3.2), mat_wood, Vector3.ZERO, true)
	_add_storybook_table(geo, "WorkshopTable", Vector3(5.4, 0.0, -4.4), Vector3(2.4, 0.82, 1.15), mat_wood, false)
	_add_prop_sprite(geo, "res://assets/sprites/props/prop_crates.png", Vector3(6.4, 0.02, 2.6), 0.024, 28.0, 1.0, false, true, Color.WHITE, false)
	_add_prop_sprite(geo, "res://assets/sprites/props/prop_crates.png", Vector3(-6.2, 0.02, 4.2), 0.024, 28.0, 0.92, true, true, Color.WHITE, false)

	# Warm hanging interior lamps
	for lpos in [Vector3(-4.2, 2.8, -1.5), Vector3(0.0, 3.0, -1.8), Vector3(5.0, 2.6, -1.8)]:
		var il := OmniLight3D.new()
		il.position = lpos
		il.light_color = Color(1.0, 0.82, 0.50)
		il.light_energy = 1.9
		il.omni_range = 9.5
		geo.add_child(il)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "lino_bed", Vector3(-3.6, 0.1, -1.8))
	_add_spawn(spawns, "from_town", Vector3(0.0, 0.1, 3.8))
	_add_spawn(spawns, "campfire_respawn", Vector3(0.0, 0.1, 2.2))

	# Interactables (Edwin by desk, Mila by map corner, Sleeping Noa in secret workshop!)
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_npc(inter, "ElderTown", "npc_elder_town", "res://assets/sprites/characters/elder_idle.png", Vector3(0.0, 0.02, -2.2))
	_make_npc(inter, "EiraSleeping", "npc_eira_sleeping", "res://assets/sprites/props/eira_sleeping.png", Vector3(5.2, 0.02, -2.2), 1, 1, 1.0, 1.05, 24.0)
	_make_npc(inter, "FriendBTown", "npc_friend_b_town", "res://assets/sprites/characters/friend_b_idle.png", Vector3(-4.2, 0.02, 1.8))

	# South Exit Door back out into Orthland Town!
	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)
	_add_portal(portals, "OrphanageExitPortal", Vector3(0.0, 0.6, 5.2), Vector3(2.6, 2.0, 1.0), "town", "from_orphanage", "", Color(1.0, 0.90, 0.56), "↓ 走出晨星孤儿院（环渊之城）")

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	_add_player_and_follower(root, Vector3(-3.6, 0.1, -1.8), Vector2(-4.5, -2.5), Vector2(4.5, 3.5), Vector3(0.0, 8.0, 12.2), 34.0)
	_save_scene(root, "res://scenes/overworld/OrphanageInterior.tscn")


# ---------------------------------------------------------------------------
# Indoor Zone B: 探窟酒馆 · 室内 (Delver's Tavern Interior — Black Whistle Bark!)
# ---------------------------------------------------------------------------

func _build_tavern_interior_zone() -> void:
	var root := Node3D.new()
	root.name = "DelverTavernInterior"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "tavern")
	root.set("display_name", "环渊之城 · 探窟酒馆（室内）")
	root.set("battle_theme", "forest")

	root.add_child(_make_world_env(Color(0.07, 0.05, 0.08), Color(0.18, 0.11, 0.09), Color(0.55, 0.40, 0.30), 0.72, Color(0.14, 0.09, 0.08), 0.0025))

	var hearth_dir := DirectionalLight3D.new()
	hearth_dir.name = "TavernKey"
	hearth_dir.rotation_degrees = Vector3(-45, 28, 0)
	hearth_dir.light_color = Color(1.0, 0.80, 0.56)
	hearth_dir.light_energy = 0.62
	_configure_dir_light_shadows(hearth_dir, 24.0)
	root.add_child(hearth_dir)

	var geo := Node3D.new()
	geo.name = "TavernRoom"
	root.add_child(geo)

	var mat_floor := _make_pixel_mat("res://assets/textures/interior_wood_floor.png", Vector3(0.38, 0.38, 0.38), true, 0.82, 0.75)
	var mat_wall := _make_pixel_mat("res://assets/textures/interior_wood_wall.png", Vector3(0.24, 0.26, 0.24), true, 0.88, 0.80)
	mat_wall.uv1_offset = Vector3(0.0, 0.04, 0.0)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.42, 0.42, 0.42), true, 0.86, 0.75)
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.34, 0.34, 0.34), true, 0.90, 0.95)

	_add_box_static(geo, "Floor", Vector3(16.0, 0.4, 12.0), Vector3(0.0, -0.2, 0.0), mat_floor)
	_add_box_static(geo, "BackWallN", Vector3(16.4, 3.6, 0.6), Vector3(0.0, 1.8, -5.8), mat_wall)
	_add_box_static(geo, "SideWallW", Vector3(0.6, 3.6, 12.0), Vector3(-7.8, 1.8, 0.0), mat_wall)
	_add_box_static(geo, "SideWallE", Vector3(0.6, 3.6, 12.0), Vector3(7.8, 1.8, 0.0), mat_wall)
	for sbound in [
		["BoundS_L", Vector3(6.8, 3.6, 0.6), Vector3(-4.5, 1.8, 5.7)],
		["BoundS_R", Vector3(6.8, 3.6, 0.6), Vector3(4.5, 1.8, 5.7)],
		["BoundS_Door", Vector3(2.8, 3.6, 0.5), Vector3(0.0, 1.8, 6.2)],
	]:
		var wb := StaticBody3D.new()
		wb.name = sbound[0]
		wb.position = sbound[2]
		var wcs := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = sbound[1]
		wcs.shape = wsh
		wb.add_child(wcs)
		geo.add_child(wb)

	# Framed tavern hearth rug & south exit doormat
	_add_framed_rug(geo, "HearthRug", Vector3(-3.8, 0.0, -2.4), Vector2(3.8, 2.4), Color(0.28, 0.16, 0.12), Color(0.70, 0.52, 0.24), Color(0.46, 0.22, 0.16))
	_add_framed_rug(geo, "ExitDoormat", Vector3(0.0, 0.0, 5.1), Vector2(2.6, 1.0), Color(0.26, 0.18, 0.12), Color(0.60, 0.44, 0.24), Color(0.38, 0.26, 0.16))

	# Roaring Stone Fireplace on North-West Wall (with dark soot hearth alcove & oak mantelpiece)!
	_add_box_static(geo, "FireplaceMantel", Vector3(3.2, 3.5, 1.2), Vector3(-4.4, 1.75, -5.1), mat_stone, Vector3.ZERO, true)
	var soot_mat := StandardMaterial3D.new()
	soot_mat.albedo_color = Color(0.09, 0.07, 0.07)
	soot_mat.roughness = 0.98
	_add_box_static(geo, "FireplaceHearth", Vector3(1.55, 1.25, 0.25), Vector3(-4.4, 0.62, -4.45), soot_mat, Vector3.ZERO, false)
	_add_box_static(geo, "FireplaceShelf", Vector3(3.55, 0.20, 1.48), Vector3(-4.4, 1.52, -4.98), mat_wood, Vector3.ZERO, false)
	var fire_sp := _make_sprite3d("res://assets/sprites/props/campfire_sheet.png", 4, 1, 0.028, 26.0, false)
	fire_sp.position = Vector3(-4.4, 0.05, -4.25)
	geo.add_child(fire_sp)
	var fire_emb := _make_ember_particles(Color(1.0, 0.72, 0.28, 0.92), Color(1.0, 0.52, 0.14), 14)
	fire_emb.position = Vector3(-4.4, 0.65, -4.25)
	geo.add_child(fire_emb)
	var fire_l := OmniLight3D.new()
	fire_l.position = Vector3(-4.4, 1.4, -3.6)
	fire_l.light_color = Color(1.0, 0.64, 0.26)
	fire_l.light_energy = 3.2
	fire_l.omni_range = 11.0
	fire_l.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	fire_l.set("base_energy", 3.2)
	fire_l.set("flicker_amplitude", 0.45)
	geo.add_child(fire_l)

	# Low Crafted Oak Tavern Bar Counter (0.76m so Barkeep is clearly visible!) + Bar Stools + Framed Tables & Barrels
	_add_box_static(geo, "BarCounterBase", Vector3(6.0, 0.66, 0.95), Vector3(3.4, 0.33, -3.2), mat_wood, Vector3.ZERO, true)
	_add_box_static(geo, "BarCounterTop", Vector3(6.4, 0.14, 1.28), Vector3(3.4, 0.72, -3.2), mat_wood, Vector3.ZERO, false)
	for bsx in [1.4, 3.0, 4.6]:
		_add_box_static(geo, "BarStool_%d" % int(bsx * 10), Vector3(0.45, 0.45, 0.45), Vector3(bsx, 0.225, -2.1), mat_wood, Vector3.ZERO, true)
	_add_storybook_table(geo, "TavernTableL", Vector3(-4.2, 0.0, 1.2), Vector3(2.4, 0.78, 1.45), mat_wood, true)
	_add_storybook_table(geo, "TavernTableR", Vector3(4.2, 0.0, 1.6), Vector3(2.4, 0.78, 1.45), mat_wood, true)
	_add_prop_sprite(geo, "res://assets/sprites/props/prop_crates.png", Vector3(6.2, 0.02, -4.5), 0.026, 28.0, 1.15, false, true, Color.WHITE, false)
	_add_prop_sprite(geo, "res://assets/sprites/props/prop_crates.png", Vector3(-6.4, 0.02, -3.5), 0.025, 28.0, 1.05, true, true, Color.WHITE, false)
	_add_prop_sprite(geo, "res://assets/sprites/props/prop_crates.png", Vector3(6.2, 0.02, 3.8), 0.024, 28.0, 0.96, false, true, Color.WHITE, false)

	var bar_l := OmniLight3D.new()
	bar_l.position = Vector3(3.4, 2.8, -1.8)
	bar_l.light_color = Color(1.0, 0.82, 0.48)
	bar_l.light_energy = 2.0
	bar_l.omni_range = 10.0
	geo.add_child(bar_l)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "from_town", Vector3(0.0, 0.1, 3.8))
	_add_spawn(spawns, "campfire_respawn", Vector3(0.0, 0.1, 2.2))

	# Interactables: Black Whistle Uncle Bark by the roaring fireplace + Tavern Keeper clearly visible behind bar!
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_npc(inter, "NpcBark", "npc_bark", "res://assets/sprites/characters/npc_bark.png", Vector3(-2.6, 0.02, -1.8))
	var keep := _make_npc(inter, "TavernBarkeep", "tavern_barkeep", "res://assets/sprites/characters/npc_villager.png", Vector3(3.4, 0.02, -4.05))
	var kdlg := DialogueData.new()
	kdlg.speaker_name = "探窟酒馆老板"
	kdlg.lines = PackedStringArray([
		"欢迎光临环渊之城最热闹的「探窟酒馆」！刚从深界四层回来的黑笛巴克大叔就在壁炉旁边等你呢。",
		"听说他带回了传说白笛「星陨卿 · 塞蕾娜」的遗物和封书，快去跟他聊聊吧！"
	])
	keep.set("dialogue", kdlg)

	# South Exit Door back out into Orthland Town!
	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)
	_add_portal(portals, "TavernExitPortal", Vector3(0.0, 0.6, 5.2), Vector3(2.6, 2.0, 1.0), "town", "from_tavern", "", Color(1.0, 0.86, 0.50), "↓ 走出探窟酒馆（环渊之城）")

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	_add_player_and_follower(root, Vector3(0.0, 0.1, 3.8), Vector2(-4.5, -2.5), Vector2(4.5, 3.5), Vector3(0.0, 8.0, 12.2), 34.0)
	_save_scene(root, "res://scenes/overworld/DelverTavernInterior.tscn")


# ---------------------------------------------------------------------------
# Zone 1: Branching Wilderness Forest + East Shrine + North Great Abyss Rim (54m x 48m!)
# ---------------------------------------------------------------------------

func _build_forest_zone() -> void:
	var root := Node3D.new()
	root.name = "RuinsCampOverworld"
	root.set_script(load("res://scripts/overworld/RuinsCampOverworld.gd"))
	root.set("zone_id", "forest")
	root.set("display_name", "镇外广阔森林 · 深渊大崖口")
	root.set("battle_theme", "forest")

	root.add_child(_make_world_env(Color(0.03, 0.05, 0.12), Color(0.11, 0.18, 0.32), Color(0.22, 0.32, 0.50), 0.36, Color(0.12, 0.18, 0.30), 0.0032))

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-38, -30, 0)
	moon.light_color = Color(0.62, 0.78, 1.0)
	moon.light_energy = 0.94
	_configure_dir_light_shadows(moon, 50.0)
	root.add_child(moon)

	var geo := Node3D.new()
	geo.name = "TerrainAndRuins"
	root.add_child(geo)

	var mat_grass := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.45, 0.45, 0.45))
	var mat_dirt := _make_pixel_mat("res://assets/textures/dirt_path.png", Vector3(0.48, 0.48, 0.48))
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.34, 0.34, 0.34), true, 0.90, 0.95)
	mat_stone.uv1_offset = Vector3(0.25, 0.0, 0.0)
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.32, 0.32, 0.32), true, 0.92, 1.05)
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.38, 0.38, 0.38), true, 0.88, 0.85)

	# Forest Meadow ENDS cleanly at z = -20.5 so the Colossal Great Abyss yawns open to the north!
	_add_box_static(geo, "MeadowGround", Vector3(84.0, 0.5, 52.0), Vector3(0.0, -0.25, 5.5), mat_grass)

	# COLOSSAL 3D GREAT ABYSS CHASM + OVERHANGING DELVER GONDOLA LIFT at North Rim (z = -20.5)!
	_add_colossal_abyss_chasm(geo, "GreatAbyssChasm", Vector3(0.0, -0.5, -43.0), 23.0, 30.0, true, -20.5)

	# Perimeter walls (airtight overlap with Gondola gantry side & north bounds!)
	for wall_def in [
		["BoundN_L", Vector3(22.4, 4.0, 0.8), Vector3(-13.8, 2.0, -20.2)],
		["BoundN_R", Vector3(22.4, 4.0, 0.8), Vector3(13.8, 2.0, -20.2)],
		["BoundN_GondolaEdge", Vector3(6.6, 4.0, 0.6), Vector3(0.0, 2.0, -23.7)],
		["BoundS_Far", Vector3(54.0, 4.0, 0.8), Vector3(0.0, 2.0, 22.0)],
		["BoundW", Vector3(0.8, 4.0, 46.0), Vector3(-24.2, 2.0, 1.0)],
		["BoundE", Vector3(0.8, 4.0, 46.0), Vector3(24.2, 2.0, 1.0)],
	]:
		var wb := StaticBody3D.new()
		wb.name = wall_def[0]
		wb.position = wall_def[2]
		var wcs := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = wall_def[1]
		wcs.shape = wsh
		wb.add_child(wcs)
		geo.add_child(wb)

	# Branching Forest Paths (flush non-overlapping edges — ZERO Z-fighting!)
	# 1. South Entry Camp + Main North Road to Great Abyss Rim
	_add_box_static(geo, "SouthCampClearing", Vector3(9.5, 0.04, 7.0), Vector3(0.0, 0.01, 15.8), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "MainNorthTrail", Vector3(3.8, 0.04, 25.3), Vector3(0.0, 0.012, -0.35), mat_dirt, Vector3.ZERO, false)
	# Wooden cliff approach boardwalk to the Abyss Rim (flush against GondolaDeck at z = -19.7)
	_add_box_static(geo, "AbyssRimBoardwalk", Vector3(7.4, 0.06, 6.7), Vector3(0.0, -0.01, -16.35), mat_wood, Vector3.ZERO, false)
	# 2. West Branch -> Winding Luminous Grove (flush between MainNorthTrail x=-1.9 and WestGroveClearing x=-10.75)
	_add_box_static(geo, "WestBranchRoad1", Vector3(8.85, 0.04, 3.4), Vector3(-6.325, 0.012, 6.2), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "WestGroveClearing", Vector3(10.5, 0.04, 11.5), Vector3(-16.0, 0.012, 1.5), mat_dirt, Vector3.ZERO, false)
	# 3. East Branch -> Starlight Forest Shrine Terrace (flush between MainNorthTrail x=+1.9 and RuinsTerrace x=+9.0)
	_add_box_static(geo, "EastBranchRoad", Vector3(7.1, 0.04, 3.6), Vector3(5.45, 0.014, 0.0), mat_stone, Vector3.ZERO, false)

	# East Elevated Starlight Forest Shrine Terrace (x: +9.0 .. +22.5, z: -8.5 .. +8.5, y = +1.2)
	_add_box_static(geo, "RuinsTerrace", Vector3(13.5, 1.2, 17.0), Vector3(15.75, 0.6, 0.0), mat_stone)
	_add_box_static(geo, "TerraceWestWallN", Vector3(0.6, 1.35, 6.2), Vector3(9.0, 0.675, -5.4), mat_wall)
	_add_box_static(geo, "TerraceWestWallS", Vector3(0.6, 1.35, 6.2), Vector3(9.0, 0.675, 5.4), mat_wall)
	# Smooth west-facing stone ramp at z = 0.0 bridging x = +6.1 (y=0) to x = +9.1 (y=1.22)!
	var framp := StaticBody3D.new()
	framp.name = "ShrineRampCollider"
	var r_ang := deg_to_rad(23.5)
	var r_thick := 0.30
	var r_top := Vector3(7.6, 0.61, 0.0)
	var r_norm := Vector3(-sin(r_ang), cos(r_ang), 0.0)
	framp.position = r_top - r_norm * (r_thick * 0.5)
	framp.rotation = Vector3(0.0, 0.0, r_ang)
	var fr_cs := CollisionShape3D.new()
	var fr_sh := BoxShape3D.new()
	fr_sh.size = Vector3(3.2, r_thick, 4.4)
	fr_cs.shape = fr_sh
	framp.add_child(fr_cs)
	geo.add_child(framp)
	for s in range(6):
		var sh := 0.2 * (s + 1)
		_add_box_static(geo, "ShrineStair_%d" % s, Vector3(0.45, sh, 4.4), Vector3(6.4 + s * 0.45, sh * 0.5, 0.0), mat_stone, Vector3.ZERO, false)

	# East Shrine architecture (pillars, rear stone wall, braziers)
	_add_box_static(geo, "ShrineBackWall", Vector3(0.7, 2.4, 11.0), Vector3(21.8, 2.4, 0.0), mat_wall)
	for ppos in [
		Vector3(10.5, 1.2, -6.5), Vector3(10.5, 1.2, 6.5),
		Vector3(20.5, 1.2, -6.5), Vector3(20.5, 1.2, 6.5),
		Vector3(10.5, 1.2, -2.5), Vector3(10.5, 1.2, 2.5),
		# Broken mossy pillars in West Luminous Grove
		Vector3(-13.5, 0.0, -3.2), Vector3(-19.0, 0.0, 6.2),
		# Rim entrance ancient monoliths
		Vector3(-4.2, 0.0, -14.2), Vector3(4.2, 0.0, -14.2),
	]:
		_add_pillar(geo, "ForestPillar_%d_%d" % [int(ppos.x), int(ppos.z)], ppos, 2.9, mat_pillar)

	_add_brazier(geo, "ShrineBrazierN", Vector3(12.2, 1.2, -3.0))
	_add_brazier(geo, "ShrineBrazierS", Vector3(12.2, 1.2, 3.0))
	_add_brazier(geo, "RimBrazierL", Vector3(-3.6, 0.05, -18.5), Color(0.35, 0.96, 0.88))
	_add_brazier(geo, "RimBrazierR", Vector3(3.6, 0.05, -18.5), Color(0.35, 0.96, 0.88))

	# Dense branching forest pine trees, bushes, boulders, wayfinder cairns & delver camp crates
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	var forest_trees := [
		Vector3(-8.5, 0, 17.5), Vector3(-6.2, 0, 12.2), Vector3(7.5, 0, 17.2), Vector3(6.8, 0, 11.5),
		Vector3(-5.8, 0, 2.2), Vector3(-6.5, 0, -4.5), Vector3(-6.0, 0, -10.5),
		Vector3(5.2, 0, -6.5), Vector3(6.5, 0, -11.5), Vector3(13.5, 0, -14.5), Vector3(-13.5, 0, -14.5),
		Vector3(-22.0, 0, 10.5), Vector3(-22.5, 0, 3.0), Vector3(-21.8, 0, -5.5), Vector3(-16.5, 0, -9.5),
		Vector3(16.5, 0, 13.5), Vector3(21.5, 0, 11.5), Vector3(-12.5, 0, 13.2),
		# Foreground framing pines near South Camp entry
		Vector3(-6.8, 0, 21.8), Vector3(6.8, 0, 21.8),
	]
	for idx in range(forest_trees.size()):
		_add_3d_pixel_pine(foliage, forest_trees[idx], 0.92 + float(idx % 3) * 0.16, Color(0.62, 0.80, 0.72), true)
	# Octopath-style 3D wooden picket fences & warm trail lanterns framing South Camp!
	_add_3d_picket_fence(geo, "CampFenceL", Vector3(-5.6, 0.0, 19.2), Vector3(-5.6, 0.0, 13.0), mat_wood, false)
	_add_3d_picket_fence(geo, "CampFenceR", Vector3(5.6, 0.0, 19.2), Vector3(5.6, 0.0, 13.0), mat_wood, false)
	_add_3d_street_lantern(geo, Vector3(-3.2, 0.0, 14.5), Color(1.0, 0.68, 0.30), 2.5, 9.0)
	_add_3d_street_lantern(geo, Vector3(3.2, 0.0, 10.2), Color(1.0, 0.68, 0.30), 2.2, 8.5)
	var forest_bushes := [
		Vector3(-4.2, 0, 14.2), Vector3(4.4, 0, 14.0), Vector3(-10.5, 0, 8.8),
		Vector3(-12.2, 0, 1.2), Vector3(-3.4, 0, -6.2), Vector3(3.6, 0, -8.5),
		Vector3(-8.4, 0, -17.2), Vector3(8.6, 0, -17.0),
	]
	for idx in range(forest_bushes.size()):
		_add_prop_sprite(foliage, "res://assets/sprites/props/bush.png", forest_bushes[idx], 0.024, 24.0, 0.90 + float(idx % 2) * 0.16, idx % 2 == 0, true, Color.WHITE, false)
	# Delver supply crates at South Camp & Great Abyss Rim Boardwalk
	for cdef in [
		[Vector3(-3.6, 0.02, 16.2), 0.95, false],
		[Vector3(3.8, 0.02, 16.6), 0.88, true],
		[Vector3(-3.2, 0.06, -15.4), 0.92, false],
		[Vector3(3.2, 0.06, -15.6), 0.95, true],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_crates.png", cdef[0], 0.024, 28.0, cdef[1], cdef[2], true, Color.WHITE, false)
	# Trail boulders, ancient cairns & forest flowers breaking up dirt/grass borders
	for rdef in [
		[Vector3(-5.2, 0.02, 9.8), 1.05, false],
		[Vector3(5.6, 0.02, 4.4), 1.15, true],
		[Vector3(-11.4, 0.02, -3.8), 1.10, false],
		[Vector3(8.0, 0.02, -3.5), 1.0, true],
		[Vector3(-7.6, 0.02, -18.5), 1.20, false],
		[Vector3(7.8, 0.02, -18.5), 1.15, true],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_boulders.png", rdef[0], 0.024, 24.0, rdef[1], rdef[2], true, Color.WHITE, false)
	for cairn_p in [Vector3(-2.6, 0.02, 8.8), Vector3(6.2, 0.02, 2.6), Vector3(-2.8, 0.02, -12.6), Vector3(2.8, 0.02, -12.6)]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_cairn.png", cairn_p, 0.024, 36.0, 0.95, cairn_p.x > 0.0, true, Color.WHITE, false)
	for fl_p in [Vector3(-4.6, 0.02, 13.2), Vector3(4.8, 0.02, 13.0), Vector3(-13.8, 0.02, 7.6), Vector3(-18.2, 0.02, -0.5), Vector3(4.2, 0.02, -4.8)]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_flowers.png", fl_p, 0.022, 21.0, 0.92, fl_p.x > 0.0, true, Color.WHITE, false)

	# Great Abyss Rim Panoramic Vista Zone!
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "GreatAbyssRimVista", Vector3(0.0, 1.0, -18.5), Vector3(14.0, 3.0, 9.5), Vector3(0.0, 11.4, 16.4), Vector3(0.0, -4.2, -11.5), 47.0)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "south_exit", Vector3(0.0, 0.1, 18.2))
	_add_spawn(spawns, "abyss_rim", Vector3(0.0, 0.1, -17.6))
	_add_spawn(spawns, "campfire_respawn", Vector3(0.8, 0.1, 17.5))

	# Interactables
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "Campfire", Vector3(0.0, 0.02, 15.2), "camp_fire")

	# Crossroads Signpost
	var csign := _make_npc(inter, "CrossroadsSign", "forest_crossroads_sign", "res://assets/sprites/props/signpost.png", Vector3(2.8, 0.02, 9.2), 1, 1)
	var cdlg := DialogueData.new()
	cdlg.speaker_name = "林间三岔路牌"
	cdlg.lines = PackedStringArray([
		"← 西行：微光古林（夜光史莱姆栖息地与林间秘宝）",
		"→ 东行：星辉森林神庙（高台遗迹与深渊升降机启钥机关）",
		"↑ 北行：大深渊绝壁崖口（探窟者升降吊台）"
	])
	csign.set("dialogue", cdlg)

	# East Shrine Stargazing Clue Stele
	var stele := _make_npc(inter, "StargazingStele", "forest_stele", "res://assets/sprites/props/signpost.png", Vector3(11.6, 1.22, 2.2), 1, 1)
	var stele_dlg := DialogueData.new()
	stele_dlg.speaker_name = "星象石碑"
	stele_dlg.lines = PackedStringArray([
		"石碑上刻着先辈探窟者留下的古老铭文：",
		"『欲唤醒北方崖口的深渊升降吊台，须依星轨引燃神庙三座符文火盆：先启西侧（左），次燃东侧（右），终归中央圣坛（中）。』"
	])
	stele.set("dialogue", stele_dlg)

	# 3 Rune Braziers on East Shrine Terrace
	for rdef in [
		["RuneBrazierLeft", "left", Vector3(13.2, 1.22, -4.6)],
		["RuneBrazierCenter", "center", Vector3(16.4, 1.22, -5.6)],
		["RuneBrazierRight", "right", Vector3(19.6, 1.22, -4.6)],
	]:
		var rb := Node3D.new()
		rb.name = rdef[0]
		rb.position = rdef[2]
		rb.set_script(load("res://scripts/overworld/puzzles/RuneBrazier.gd"))
		rb.set("brazier_id", rdef[1])
		rb.set("interact_id", "rune_" + rdef[1])
		inter.add_child(rb)
		var rsp := _make_sprite3d("res://assets/sprites/props/rune_brazier_sheet.png", 2, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
		rsp.name = "Sprite3D"
		rb.add_child(rsp)
		rb.add_child(_make_prompt_icon())
		rb.add_child(_make_interact_trigger(1.5))
		var rl := OmniLight3D.new()
		rl.name = "FlameLight"
		rl.position = Vector3(0.0, 1.0, 0.2)
		rl.light_color = Color(0.40, 0.92, 1.0)
		rl.light_energy = 2.6
		rl.omni_range = 6.5
		rl.visible = false
		rb.add_child(rl)

	# Scripted Crisis Event on East Shrine Terrace (visible ONLY during Stage 1)
	var crisis := _make_npc(inter, "ForestCrisisEvent", "event_forest_crisis", "res://assets/sprites/monsters/abyss_beast_sheet.png", Vector3(15.6, 1.22, 0.0), 4, 1, 5.0, 1.15, 38.0)
	var trapped_b := _make_sprite3d("res://assets/sprites/characters/friend_b_idle.png", 8, 1, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	trapped_b.name = "TrappedFriendB"
	trapped_b.position = Vector3(1.5, 0.0, -0.4)
	crisis.add_child(trapped_b)

	# Overhanging Great Abyss Rim Gondola Lift Control (interact to ride down into Abyss Layer 1!)
	var lift := _make_npc(inter, "AbyssGondolaLift", "abyss_gondola_lift", "res://assets/sprites/props/crystal_switch_sheet.png", Vector3(0.0, 0.08, -21.8), 2, 1, 3.0, 1.15)
	var lift_lbl := Label3D.new()
	lift_lbl.text = "↓ 大深渊升降吊台（下潜第一层）"
	lift_lbl.position = Vector3(0.0, 2.35, 0.0)
	lift_lbl.font_size = 28
	lift_lbl.outline_size = 8
	lift_lbl.modulate = Color(0.42, 0.98, 0.92)
	lift_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lift_lbl.no_depth_test = true
	lift_lbl.render_priority = 10
	lift.add_child(lift_lbl)

	# 2 Treasure Chests (Hidden West Grove + East Shrine)
	_make_chest(inter, "WestGroveChest", "forest_grove_chest", Vector3(-19.5, 0.02, 2.5), "res://data/items/herb_potion.tres", 2, "res://data/items/azure_dew.tres", 1)
	_make_chest(inter, "RuinsChest", "ruins_chest_01", Vector3(19.5, 1.22, 4.5), "res://data/items/herb_potion.tres", 2, "res://data/items/mega_potion.tres", 1)

	# Puzzles
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)
	var rpuz := Node.new()
	rpuz.name = "RuneSequencePuzzle"
	rpuz.set_script(load("res://scripts/overworld/puzzles/RuneSequencePuzzle.gd"))
	rpuz.set("flag_id", "forest_shrine_solved")
	puzzles.add_child(rpuz)

	# Portals (South exit back to Town)
	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)
	_add_portal(portals, "SouthTownPortal", Vector3(0.0, 0.6, 20.6), Vector3(4.2, 2.0, 1.4), "town", "from_forest", "", Color(1.0, 0.88, 0.55), "↓ 返回大渊畔镇")

	# Enemies (2 Luminous Slimes in West Grove + 1 Ruins Skeleton on East Shrine Terrace)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)

	for sdef in [
		["SlimeEnemy", "enemy_slime_01", Vector3(-13.0, 0.1, 5.4), [Vector3(-2.4, 0, 0.4), Vector3(2.4, 0, -0.6)]],
		["SlimeEnemyWest", "enemy_slime_02", Vector3(-16.5, 0.1, -1.8), [Vector3(-2.0, 0, -1.2), Vector3(2.2, 0, 1.2)]],
	]:
		var sl := _make_overworld_enemy(sdef[0], sdef[1], "res://data/encounters/encounter_slime.tres", "res://assets/sprites/monsters/slime_sheet.png", 4, 1, sdef[2], sdef[3])
		var sglow := OmniLight3D.new()
		sglow.position = Vector3(0.0, 0.65, 0.1)
		sglow.light_color = Color(0.28, 0.88, 0.95)
		sglow.light_energy = 1.4
		sglow.omni_range = 4.5
		sl.add_child(sglow)
		enemies.add_child(sl)

	var skel := _make_overworld_enemy("SkeletonEnemy", "enemy_skeleton_01", "res://data/encounters/encounter_skeleton.tres", "res://assets/sprites/characters/skeleton_walk.png", 8, 4, Vector3(15.4, 1.3, 0.2), [Vector3(0.0, 0, -2.8), Vector3(0.0, 0, 2.8)])
	enemies.add_child(skel)

	_add_player_and_follower(root, Vector3(0.0, 0.1, 18.2), Vector2(-21.0, -21.0), Vector2(21.0, 19.5))
	_save_scene(root, "res://scenes/overworld/RuinsCampOverworld.tscn")


# ---------------------------------------------------------------------------
# Zone 2: 深界一层 · 阿比斯之渊 (Sunlit Open-Air Highland Canyon, 56m x 48m!)
# ---------------------------------------------------------------------------

func _build_abyss_layer1_zone() -> void:
	var root := Node3D.new()
	root.name = "AbyssLayer1"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "abyss_1")
	root.set("display_name", "深界一层 · 阿比斯之渊 (0~1350m)")
	root.set("battle_theme", "abyss_sunlit")

	# Rich Octopath sunlit alpine contrast (crisp shadows, golden directional sun & delicate alpine mist!)
	root.add_child(_make_world_env(Color(0.16, 0.44, 0.82), Color(0.68, 0.86, 0.94), Color(0.50, 0.64, 0.62), 0.40, Color(0.66, 0.84, 0.90), 0.0024))

	var sun := DirectionalLight3D.new()
	sun.name = "AbyssSunLight"
	sun.rotation_degrees = Vector3(-34, -36, 0)
	sun.light_color = Color(1.0, 0.88, 0.66)
	sun.light_energy = 1.34
	_configure_dir_light_shadows(sun, 54.0)
	root.add_child(sun)

	var geo := Node3D.new()
	geo.name = "SunlitHighlandCanyon"
	root.add_child(geo)

	var mat_grass := _make_pixel_mat("res://assets/textures/sunlit_grass.png", Vector3(0.32, 0.32, 0.32), true, 0.92, 0.65)
	var mat_cliff := _make_pixel_mat("res://assets/textures/canyon_cliff.png", Vector3(0.22, 0.22, 0.22), true, 0.92, 0.95)
	var mat_cliff_far := _make_pixel_mat("res://assets/textures/canyon_cliff.png", Vector3(0.20, 0.20, 0.20), true, 0.94, 0.8, false)
	var mat_water := _make_water_shader_mat(Color(1.0, 1.0, 1.0, 1.0), Color(0.16, 0.56, 0.68), 0.24, Vector2(0.14, 0.03))
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.34, 0.34, 0.34), true, 0.90, 0.95)
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.30, 0.30, 0.30), true, 0.92, 1.05)
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_block := _make_pixel_mat("res://assets/textures/push_block.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.38, 0.38, 0.38), true, 0.88, 0.85)
	var mat_dirt := _make_pixel_mat("res://assets/textures/dirt_path.png", Vector3(0.45, 0.45, 0.45))

	# Lush sunlit emerald valley floor (ends cleanly at z = -19.5 so North Overlook gazes freely into Layer 2!)
	_add_box_static(geo, "MeadowGround", Vector3(54.0, 0.5, 42.0), Vector3(0.0, -0.25, 1.5), mat_grass)
	# Sunlit dirt trails connecting landing dock -> suspension bridge -> ruins -> burial altar (flush non-overlapping — ZERO Z-fighting!)
	_add_box_static(geo, "SouthTrail", Vector3(4.4, 0.04, 5.2), Vector3(0.0, 0.012, 12.5), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "CenterTrail", Vector3(4.4, 0.04, 9.1), Vector3(0.0, 0.012, -1.45), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "WestRuinPath", Vector3(5.1, 0.04, 3.2), Vector3(-4.75, 0.012, -1.0), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "EastRuinPath", Vector3(5.1, 0.04, 3.2), Vector3(4.75, 0.012, -1.0), mat_dirt, Vector3.ZERO, false)

	# Distant 1km-scale misty Abyss Rim Horizon Cliffs (placed FAR away at r = 56m, NEVER enclosing the north drop!)
	var far_segs := 16
	for i in range(far_segs):
		var ang := (float(i) / float(far_segs)) * TAU
		# Leave north view completely open toward Layer 2 violet mist canopy!
		if cos(ang) < -0.45:
			continue
		var r_far := 56.0
		var fx := sin(ang) * r_far
		var fz := cos(ang) * r_far
		var fh := 28.0 + float((i * 5) % 4) * 5.0
		_add_box_static(geo, "DistantHorizonCliff_%d" % i, Vector3(26.0, fh, 6.0), Vector3(fx, fh * 0.42 - 4.0, fz), mat_cliff_far, Vector3(0.0, rad_to_deg(ang), 0.0), false)

	# West Sunlit Cliff Waterfall & Sparkling Turquoise Canyon Stream!
	var mat_waterfall_vert := _make_pixel_mat("res://assets/textures/waterfall_water.png", Vector3(0.32, 0.32, 0.32), true, 0.24, 0.40)
	mat_waterfall_vert.emission_enabled = true
	mat_waterfall_vert.emission = Color(0.18, 0.58, 0.72)
	mat_waterfall_vert.emission_energy_multiplier = 0.28
	_add_box_static(geo, "WaterfallCliffW", Vector3(6.5, 14.0, 11.0), Vector3(-26.0, 6.8, 6.5), mat_cliff, Vector3.ZERO, false)
	_add_box_static(geo, "WaterfallSheet", Vector3(0.45, 13.0, 5.0), Vector3(-22.6, 6.4, 6.5), mat_waterfall_vert, Vector3.ZERO, false)
	var splash := _make_water_splash_particles(Color(0.86, 0.97, 1.0, 0.52), 28, Vector3(1.8, 0.45, 3.0), 0.14, 0.8, 1.6, -2.8, 1.25)
	splash.position = Vector3(-21.5, 0.5, 6.5)
	geo.add_child(splash)
	_add_box_static(geo, "CanyonStream", Vector3(48.0, 0.02, 4.4), Vector3(0.0, 0.006, 6.5), mat_water, Vector3.ZERO, false)
	# Invisible river bank colliders leaving the central Wooden Suspension Bridge wide open
	for rbank in [
		["BoundRiverW", Vector3(21.0, 2.5, 4.0), Vector3(-14.0, 1.25, 6.5)],
		["BoundRiverE", Vector3(21.0, 2.5, 4.0), Vector3(14.0, 1.25, 6.5)],
	]:
		var rb_b := StaticBody3D.new()
		rb_b.name = rbank[0]
		rb_b.position = rbank[2]
		var rcs := CollisionShape3D.new()
		var rsh := BoxShape3D.new()
		rsh.size = rbank[1]
		rcs.shape = rsh
		rb_b.add_child(rcs)
		geo.add_child(rb_b)

	# Wide Wooden Suspension Rope Bridge sitting crisply ABOVE the turquoise stream (top Y = +0.08)!
	_add_box_static(geo, "SuspensionBridgeDeck", Vector3(6.6, 0.24, 6.8), Vector3(0.0, -0.04, 6.5), mat_wood, Vector3.ZERO, true)
	_add_box_static(geo, "BridgeRailL", Vector3(0.22, 0.65, 6.8), Vector3(-3.2, 0.40, 6.5), mat_wood)
	_add_box_static(geo, "BridgeRailR", Vector3(0.22, 0.65, 6.8), Vector3(3.2, 0.40, 6.5), mat_wood)
	for bpost in [Vector3(-3.2, 0.9, 3.3), Vector3(3.2, 0.9, 3.3), Vector3(-3.2, 0.9, 9.7), Vector3(3.2, 0.9, 9.7)]:
		_add_box_static(geo, "BridgePost_%d_%d" % [int(bpost.x), int(bpost.z)], Vector3(0.32, 1.8, 0.32), bpost, mat_wood, Vector3.ZERO, false)

	# South Delver Gondola Landing Deck & Windmill Tower
	_add_box_static(geo, "GondolaLandingDeck", Vector3(8.2, 0.24, 4.8), Vector3(0.0, -0.09, 17.5), mat_wood, Vector3.ZERO, true)
	for cx in [-4.2, 4.2]:
		_add_box_static(geo, "LiftMooringPost_%d" % int(cx * 10), Vector3(0.38, 4.6, 0.38), Vector3(cx, 2.3, 18.2), mat_wood, Vector3.ZERO, false)
	var windmill := _make_sprite3d("res://assets/sprites/props/windmill_prop.png", 1, 1, 0.038, 68.0, true)
	windmill.position = Vector3(-7.4, 0.02, 15.8)
	geo.add_child(windmill)

	# West Mossy Cliffside Ruin Terrace (y = +1.2m, smooth east-facing ramp!)
	_add_box_static(geo, "WestRuinTerrace", Vector3(9.6, 1.2, 7.6), Vector3(-14.8, 0.6, -1.0), mat_cliff)
	_add_box_static(geo, "WestRuinFloorCap", Vector3(9.4, 0.06, 7.4), Vector3(-14.8, 1.21, -1.0), mat_stone, Vector3.ZERO, false)
	var wramp := StaticBody3D.new()
	wramp.name = "WestRuinRampCollider"
	var w_ang := deg_to_rad(23.5)
	var w_thick := 0.30
	var w_top := Vector3(-8.5, 0.61, -1.0)
	var w_norm := Vector3(sin(w_ang), cos(w_ang), 0.0)
	wramp.position = w_top - w_norm * (w_thick * 0.5)
	wramp.rotation = Vector3(0.0, 0.0, -w_ang)
	var wr_cs := CollisionShape3D.new()
	var wr_sh := BoxShape3D.new()
	wr_sh.size = Vector3(3.4, w_thick, 4.0)
	wr_cs.shape = wr_sh
	wramp.add_child(wr_cs)
	geo.add_child(wramp)
	for s in range(6):
		var sh := 0.2 * (s + 1)
		_add_box_static(geo, "WestStair_%d" % s, Vector3(0.48, sh, 4.0), Vector3(-7.3 - s * 0.48, sh * 0.5, -1.0), mat_stone, Vector3.ZERO, false)

	# East Sunlit Windmill Ruin Terrace (y = +1.2m, smooth west-facing ramp!)
	_add_box_static(geo, "EastRuinTerrace", Vector3(9.6, 1.2, 7.6), Vector3(14.8, 0.6, -1.0), mat_cliff)
	_add_box_static(geo, "EastRuinFloorCap", Vector3(9.4, 0.06, 7.4), Vector3(14.8, 1.21, -1.0), mat_stone, Vector3.ZERO, false)
	var eramp := StaticBody3D.new()
	eramp.name = "EastRuinRampCollider"
	var e_ang := deg_to_rad(23.5)
	var e_thick := 0.30
	var e_top := Vector3(8.5, 0.61, -1.0)
	var e_norm := Vector3(-sin(e_ang), cos(e_ang), 0.0)
	eramp.position = e_top - e_norm * (e_thick * 0.5)
	eramp.rotation = Vector3(0.0, 0.0, e_ang)
	var er_cs := CollisionShape3D.new()
	var er_sh := BoxShape3D.new()
	er_sh.size = Vector3(3.4, e_thick, 4.0)
	er_cs.shape = er_sh
	eramp.add_child(er_cs)
	geo.add_child(eramp)
	for s in range(6):
		var sh := 0.2 * (s + 1)
		_add_box_static(geo, "EastStair_%d" % s, Vector3(0.48, sh, 4.0), Vector3(7.3 + s * 0.48, sh * 0.5, -1.0), mat_stone, Vector3.ZERO, false)

	# North Open-Air Ancient Burial Altar (sunlit columns & low stone railings — ZERO dark dungeon walls!)
	_add_box_static(geo, "BurialAltarFloor", Vector3(16.0, 0.08, 9.6), Vector3(0.0, 0.02, -10.8), mat_stone, Vector3.ZERO, false)
	# Low weathered balustrade walls (height 1.15m) framing the open-air seal gate
	_add_box_static(geo, "AltarWallL", Vector3(10.5, 1.15, 0.65), Vector3(-7.4, 0.575, -6.2), mat_wall)
	_add_box_static(geo, "AltarWallR", Vector3(10.5, 1.15, 0.65), Vector3(7.4, 0.575, -6.2), mat_wall)
	for ppos in [
		Vector3(-2.3, 0, -6.2), Vector3(2.3, 0, -6.2),
		Vector3(-7.5, 0, -14.2), Vector3(7.5, 0, -14.2),
		Vector3(-18.5, 1.2, -3.8), Vector3(18.5, 1.2, -3.8),
	]:
		_add_pillar(geo, "SunlitPillar_%d_%d" % [int(ppos.x), int(ppos.z)], ppos, 3.8, mat_pillar, 0.48)
	_add_brazier(geo, "AltarBrazierL", Vector3(-3.6, 0.04, -7.2), Color(1.0, 0.72, 0.30))
	_add_brazier(geo, "AltarBrazierR", Vector3(3.6, 0.04, -7.2), Color(1.0, 0.72, 0.30))

	# North Cliff Overlook Deck gazing directly down into Layer 2's Violet-Emerald Mist Canopy (flush rails, zero Z-fighting!)
	_add_box_static(geo, "Layer2OverlookDeck", Vector3(11.4, 0.28, 4.6), Vector3(0.0, -0.11, -17.6), mat_wood, Vector3.ZERO, true)
	_add_box_static(geo, "OverlookRailN", Vector3(11.44, 0.55, 0.24), Vector3(0.0, 0.28, -19.7), mat_wood)
	_add_box_static(geo, "OverlookRailL", Vector3(0.24, 0.55, 4.28), Vector3(-5.6, 0.28, -17.44), mat_wood)
	_add_box_static(geo, "OverlookRailR", Vector3(0.24, 0.55, 4.28), Vector3(5.6, 0.28, -17.44), mat_wood)

	# Layer 2 Swirling Violet-Emerald Forest Canopy Vista clearly visible below the North Cliff (Staggered cliffs + mist + asymmetric depth silhouettes!)
	var l2_preview := Node3D.new()
	l2_preview.name = "Layer2CanopyDropVista"
	l2_preview.position = Vector3(0.0, -4.5, -34.0)
	geo.add_child(l2_preview)
	# Multi-tiered staggered rocky cliff shoulders framing the plunge into Layer 2 (NO flat rectangular blocks!)
	for cdef in [
		["DropCliffL_Near", Vector3(11.0, 16.0, 13.0), Vector3(-20.5, -2.5, 8.5), Vector3(0.0, 22.0, 0.0)],
		["DropCliffL_Mid", Vector3(13.0, 19.0, 15.0), Vector3(-25.5, -1.5, -1.5), Vector3(0.0, 11.0, 0.0)],
		["DropCliffL_Far", Vector3(14.0, 22.0, 14.0), Vector3(-23.0, -3.5, -12.5), Vector3(0.0, -14.0, 0.0)],
		["DropCliffR_Near", Vector3(11.0, 16.0, 13.0), Vector3(20.5, -2.5, 8.5), Vector3(0.0, -22.0, 0.0)],
		["DropCliffR_Mid", Vector3(13.0, 19.0, 15.0), Vector3(25.5, -1.5, -1.5), Vector3(0.0, -11.0, 0.0)],
		["DropCliffR_Far", Vector3(14.0, 22.0, 14.0), Vector3(23.0, -3.5, -12.5), Vector3(0.0, 14.0, 0.0)],
		["DropCliffShelfL", Vector3(6.5, 4.5, 7.5), Vector3(-16.2, -1.5, 5.2), Vector3(0.0, 32.0, 0.0)],
		["DropCliffShelfR", Vector3(6.5, 4.5, 7.5), Vector3(16.2, -1.5, 5.2), Vector3(0.0, -32.0, 0.0)],
	]:
		_add_box_static(l2_preview, cdef[0], cdef[1], cdef[2], mat_cliff, cdef[3], false)
	# Overhanging pines, shrubs & boulders crowning the drop-off cliff shoulders!
	for rim_tree in [
		[Vector3(-17.8, 5.4, 8.2), 1.15, false],
		[Vector3(-21.2, 7.8, 0.5), 1.35, true],
		[Vector3(17.8, 5.4, 8.2), 1.12, true],
		[Vector3(21.2, 7.8, 0.5), 1.30, false],
		[Vector3(-15.5, 0.6, 4.8), 0.95, false],
		[Vector3(15.5, 0.6, 4.8), 0.95, true],
		[Vector3(-24.2, 8.0, -7.5), 1.25, false],
		[Vector3(24.2, 8.0, -7.5), 1.25, true],
	]:
		_add_prop_sprite(l2_preview, "res://assets/sprites/props/pine_tree.png", rim_tree[0], 0.034, 60.0, rim_tree[1], rim_tree[2], true, Color(0.84, 0.90, 0.94), false)
	for rim_rock in [
		[Vector3(-16.2, 0.7, 5.8), 1.15, false],
		[Vector3(16.2, 0.7, 5.8), 1.15, true],
		[Vector3(-19.5, 5.5, 6.2), 1.25, true],
		[Vector3(19.5, 5.5, 6.2), 1.25, false],
	]:
		_add_prop_sprite(l2_preview, "res://assets/sprites/props/prop_boulders.png", rim_rock[0], 0.028, 24.0, rim_rock[1], rim_rock[2], true, Color(0.86, 0.90, 0.94), false)
	# 4 Soft Swirling Cloud-Sea Strata descending smoothly into Layer 2's twilight violet-emerald canopy!
	_add_cloud_sea_layer(l2_preview, "Layer2Cloud_0", Vector3(0.0, -1.8, -1.0), 58.0, Color(0.86, 0.90, 0.94, 1.0), Color(0.56, 0.68, 0.80, 1.0), 0.34, 2.8, 0.028, 1.0)
	_add_cloud_sea_layer(l2_preview, "Layer2Cloud_1", Vector3(0.0, -4.4, -1.0), 54.0, Color(0.64, 0.62, 0.84, 1.0), Color(0.36, 0.38, 0.64, 1.0), 0.56, 2.3, -0.024, 3.4)
	_add_cloud_sea_layer(l2_preview, "Layer2Cloud_2", Vector3(0.0, -7.2, -1.0), 50.0, Color(0.46, 0.36, 0.68, 1.0), Color(0.24, 0.18, 0.46, 1.0), 0.78, 1.9, 0.018, 5.8)
	_add_cloud_sea_layer(l2_preview, "Layer2Cloud_3", Vector3(0.0, -10.4, -1.0), 46.0, Color(0.28, 0.20, 0.48, 1.0), Color(0.14, 0.10, 0.30, 1.0), 0.94, 1.6, -0.014, 8.2)
	# Subtle, asymmetric, multi-scale mist-veiled silhouettes of Layer 2's colossal bioluminescent flora (deep below, NEVER lined up!)
	for dsh_def in [
		[Vector3(-12.2, -5.6, -2.5), 0.92, false, Color(0.56, 0.48, 0.80, 0.84)],
		[Vector3(-5.8, -7.2, -9.8), 1.12, true, Color(0.48, 0.44, 0.74, 0.78)],
		[Vector3(3.4, -7.8, -11.5), 0.76, false, Color(0.50, 0.46, 0.76, 0.72)],
		[Vector3(10.8, -5.9, -4.2), 1.02, true, Color(0.58, 0.50, 0.82, 0.84)],
		[Vector3(15.2, -6.6, -8.5), 0.68, false, Color(0.46, 0.42, 0.72, 0.74)],
	]:
		_add_prop_sprite(l2_preview, "res://assets/sprites/props/giant_mushroom.png", dsh_def[0], 0.056, 52.0, dsh_def[1], dsh_def[2], false, dsh_def[3])
	var l2_glow := OmniLight3D.new()
	l2_glow.position = Vector3(0.0, 2.0, 6.0)
	l2_glow.light_color = Color(0.56, 0.36, 0.96)
	l2_glow.light_energy = 3.8
	l2_glow.omni_range = 30.0
	l2_preview.add_child(l2_glow)
	var l2_spores := _make_ember_particles(Color(0.78, 0.66, 1.0, 0.62), Color(0.58, 0.42, 0.98), 36, Vector3(18.0, 3.0, 11.0), 0.082, 0.18, 0.52, 0.06, 4.2)
	l2_spores.position = Vector3(0.0, 2.2, 3.5)
	l2_preview.add_child(l2_spores)

	# Airtight Perimeter Safety Colliders
	for wdef in [
		["BoundN_L", Vector3(17.0, 4.0, 0.8), Vector3(-13.8, 2.0, -15.6)],
		["BoundN_R", Vector3(17.0, 4.0, 0.8), Vector3(13.8, 2.0, -15.6)],
		["BoundOverlookN", Vector3(12.0, 4.0, 0.6), Vector3(0.0, 2.0, -19.7)],
		["BoundOverlookL", Vector3(0.6, 4.0, 5.2), Vector3(-5.6, 2.0, -17.6)],
		["BoundOverlookR", Vector3(0.6, 4.0, 5.2), Vector3(5.6, 2.0, -17.6)],
		["BoundS", Vector3(52.0, 4.0, 0.8), Vector3(0.0, 2.0, 20.2)],
		["BoundW", Vector3(0.8, 4.0, 44.0), Vector3(-22.2, 2.0, 0.0)],
		["BoundE", Vector3(0.8, 4.0, 44.0), Vector3(22.2, 2.0, 0.0)],
	]:
		var wb := StaticBody3D.new()
		wb.name = wdef[0]
		wb.position = wdef[2]
		var wcs := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = wdef[1]
		wcs.shape = wsh
		wb.add_child(wcs)
		geo.add_child(wb)

	# Lush sunlit highland trees, Rule-of-3 rock/flower/shrub clusters, stone cairns & delver cargo!
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	var l1_trees := [
		Vector3(-14.5, 0, 16.5), Vector3(-18.5, 0, 12.2), Vector3(13.5, 0, 16.2), Vector3(18.5, 0, 11.8),
		Vector3(-19.5, 0, -9.5), Vector3(19.5, 0, -9.5), Vector3(-12.2, 0, -13.5), Vector3(12.2, 0, -13.5),
		Vector3(-8.2, 0, 2.2), Vector3(8.5, 0, 2.4), Vector3(-15.5, 0, -14.8), Vector3(15.5, 0, -14.8),
		# Foreground framing sunlit pines near Gondola Landing Deck
		Vector3(-9.4, 0, 19.6), Vector3(9.4, 0, 19.6),
	]
	for idx in range(l1_trees.size()):
		_add_3d_pixel_pine(foliage, l1_trees[idx], 0.94 + float(idx % 3) * 0.16, Color(0.84, 1.0, 0.78), true)
	# 3D wooden trail fences framing the sunlit highland valley & landing deck
	_add_3d_picket_fence(geo, "L1FenceW", Vector3(-10.5, 0.0, 9.6), Vector3(-4.0, 0.0, 9.6), mat_wood, false)
	_add_3d_picket_fence(geo, "L1FenceE", Vector3(4.0, 0.0, 9.6), Vector3(11.5, 0.0, 9.6), mat_wood, false)
	_add_3d_street_lantern(geo, Vector3(-3.8, 0.0, 13.8), Color(1.0, 0.74, 0.34), 2.4, 8.5)
	_add_3d_street_lantern(geo, Vector3(3.8, 0.0, 13.8), Color(1.0, 0.74, 0.34), 2.4, 8.5)
	var l1_bushes := [
		Vector3(-5.5, 0, 12.0), Vector3(5.8, 0, 12.5), Vector3(-11.2, 0, 10.5),
		Vector3(10.8, 0, 10.2), Vector3(-5.5, 0, -4.2), Vector3(5.5, 0, -4.2),
		Vector3(-8.6, 0, -14.8), Vector3(8.6, 0, -14.8), Vector3(-10.2, 0, -11.4), Vector3(10.2, 0, -11.4),
	]
	for idx in range(l1_bushes.size()):
		_add_prop_sprite(foliage, "res://assets/sprites/props/bush.png", l1_bushes[idx], 0.024, 24.0, 0.90 + float(idx % 3) * 0.14, idx % 2 == 0, true, Color.WHITE, false)
	# Organic boulder clusters lining the waterfall, turquoise riverbanks, ruin cliff bases & north cliff rim!
	for rdef in [
		[Vector3(-19.8, 0.02, 8.8), 1.35, false],
		[Vector3(-17.2, 0.02, 4.2), 1.15, true],
		[Vector3(-8.5, 0.02, 8.6), 1.05, false],
		[Vector3(-4.4, 0.02, 4.1), 0.95, true],
		[Vector3(4.6, 0.02, 4.2), 1.02, false],
		[Vector3(10.4, 0.02, 8.8), 1.18, true],
		[Vector3(16.8, 0.02, 4.1), 1.25, false],
		[Vector3(-9.2, 0.02, -4.6), 1.10, false],
		[Vector3(9.4, 0.02, -4.5), 1.08, true],
		[Vector3(-7.4, 0.02, -16.2), 1.15, false],
		[Vector3(7.4, 0.02, -16.2), 1.12, true],
		[Vector3(-11.5, 0.02, -16.4), 1.28, true],
		[Vector3(11.5, 0.02, -16.4), 1.22, false],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_boulders.png", rdef[0], 0.025, 24.0, rdef[1], rdef[2], true, Color.WHITE, false)
	# Sunlit wildflowers softening trail borders, altar edges & cliff overlooks
	for fdef in [
		[Vector3(-3.8, 0.02, 11.2), 0.95, false],
		[Vector3(4.2, 0.02, 10.8), 0.90, true],
		[Vector3(-6.2, 0.02, 3.6), 0.95, false],
		[Vector3(6.4, 0.02, 3.8), 0.92, true],
		[Vector3(-4.2, 0.02, -3.6), 0.88, false],
		[Vector3(4.4, 0.02, -3.5), 0.92, true],
		[Vector3(-8.8, 0.02, -13.2), 0.96, false],
		[Vector3(8.8, 0.02, -13.2), 0.92, true],
		[Vector3(-6.6, 0.02, -17.2), 0.90, true],
		[Vector3(6.6, 0.02, -17.2), 0.90, false],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_flowers.png", fdef[0], 0.023, 21.0, fdef[1], fdef[2], true, Color.WHITE, false)
	# Delver cargo crates beside Gondola Landing Deck, Campfire & Windmill
	for cdef in [
		[Vector3(-4.6, 0.02, 16.8), 0.98, false],
		[Vector3(4.6, 0.02, 17.8), 0.92, true],
		[Vector3(-5.8, 0.02, 15.2), 0.88, true],
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_crates.png", cdef[0], 0.024, 28.0, cdef[1], cdef[2], true, Color.WHITE, false)
	# Ancient explorer stone cairns framing the Burial Altar, ramps & Layer 2 Overlook Deck!
	for cairn_p in [
		Vector3(-4.8, 0.02, -15.4), Vector3(4.8, 0.02, -15.4),
		Vector3(-6.6, 0.02, 1.4), Vector3(6.6, 0.02, 1.4),
	]:
		_add_prop_sprite(foliage, "res://assets/sprites/props/prop_cairn.png", cairn_p, 0.024, 36.0, 0.96, cairn_p.x > 0.0, true, Color.WHITE, false)

	# Panoramic Vista Zone at North Layer 2 Overlook!
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "Layer2CanopyVista", Vector3(0.0, 1.0, -17.4), Vector3(11.6, 3.0, 5.2), Vector3(0.0, 10.8, 15.8), Vector3(0.0, -3.8, -11.0), 46.0)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "surface_lift", Vector3(0.0, 0.1, 15.2))
	_add_spawn(spawns, "layer2_return", Vector3(0.0, 0.1, -15.8))
	_add_spawn(spawns, "campfire_respawn", Vector3(3.2, 0.1, 15.2))

	# Interactables
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "AbyssCampfire", Vector3(5.4, 0.02, 16.0), "abyss_campfire")

	var rlift := _make_npc(inter, "AbyssReturnLift", "abyss_return_lift", "res://assets/sprites/props/crystal_switch_sheet.png", Vector3(0.0, 0.06, 18.2), 2, 1, 3.0, 1.1)
	var rlbl := Label3D.new()
	rlbl.text = "↑ 乘坐吊台返回森林绝壁"
	rlbl.position = Vector3(0.0, 2.25, 0.0)
	rlbl.font_size = 26
	rlbl.outline_size = 8
	rlbl.modulate = Color(1.0, 0.92, 0.56)
	rlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rlbl.no_depth_test = true
	rlbl.render_priority = 10
	rlift.add_child(rlbl)

	var clue := _make_npc(inter, "AbyssPrayerStele", "abyss_stele", "res://assets/sprites/props/signpost.png", Vector3(-3.0, 0.02, 13.5), 1, 1)
	var cdlg := DialogueData.new()
	cdlg.speaker_name = "阿比斯之渊 · 探窟祈祷石碑"
	cdlg.lines = PackedStringArray([
		"『深界一层 · 阿比斯之渊（0~1350米）：阳光普照的高原秘境，上升负荷为轻度眩晕与恶心，乃赤笛探窟家的试炼之地。』",
		"『跨越瀑布木吊桥后，先登西侧青苔高台推石压住压力板，再登东侧风车遗迹触碰共鸣晶柱。』",
		"『双契同辉，北侧露天祈祷祭坛与通往深界二层「诱惑之森」的索道便会解封！』"
	])
	clue.set("dialogue", cdlg)

	_make_npc(inter, "ResetAltar", "abyss_reset_altar", "res://assets/sprites/props/signpost.png", Vector3(-17.8, 1.22, 1.0), 1, 1)
	_make_chest(inter, "AbyssSecretChest", "abyss_chest_01", Vector3(17.5, 1.22, 1.2), "res://data/items/mega_potion.tres", 2, "res://data/items/azure_dew.tres", 2)

	var boss_npc := _make_npc(inter, "AbyssalWardenBoss", "boss_abyss_warden_npc", "res://assets/sprites/characters/boss_warden.png", Vector3(0.0, 0.04, -11.4), 8, 1, 5.0, 1.38)
	var bglow := OmniLight3D.new()
	bglow.position = Vector3(0.0, 1.4, 0.3)
	bglow.light_color = Color(0.42, 0.98, 0.78)
	bglow.light_energy = 2.4
	bglow.omni_range = 7.0
	boss_npc.add_child(bglow)

	var lift2 := _make_npc(inter, "AbyssLayer2Lift", "abyss_layer2_lift", "res://assets/sprites/props/relic_beacon_sheet.png", Vector3(0.0, 0.06, -18.4), 2, 1, 3.0, 1.25)
	var l2lbl := Label3D.new()
	l2lbl.text = "↓ 乘索道下潜 · 深界二层「诱惑之森」"
	l2lbl.position = Vector3(0.0, 2.35, 0.0)
	l2lbl.font_size = 28
	l2lbl.outline_size = 8
	l2lbl.modulate = Color(0.84, 0.62, 1.0)
	l2lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l2lbl.no_depth_test = true
	l2lbl.render_priority = 10
	lift2.add_child(l2lbl)

	# Puzzles (West Ruin PushBlock + Plate, East Ruin Crystal, North Open-Air BossBarrierGate)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	var pb := StaticBody3D.new()
	pb.name = "RunePushBlock"
	pb.position = Vector3(-14.5, 1.21, 1.0)
	pb.set_script(load("res://scripts/overworld/puzzles/PushBlock.gd"))
	puzzles.add_child(pb)
	var pb_mesh := MeshInstance3D.new()
	var pb_bm := BoxMesh.new()
	pb_bm.size = Vector3(0.95, 0.95, 0.95)
	pb_bm.material = mat_block
	pb_mesh.mesh = pb_bm
	pb_mesh.position = Vector3(0.0, 0.48, 0.0)
	pb.add_child(pb_mesh)
	var pb_cs := CollisionShape3D.new()
	var pb_sh := BoxShape3D.new()
	pb_sh.size = Vector3(0.95, 0.95, 0.95)
	pb_cs.shape = pb_sh
	pb_cs.position = Vector3(0.0, 0.48, 0.0)
	pb.add_child(pb_cs)
	pb.add_child(_make_prompt_icon(1.45))
	pb.add_child(_make_interact_trigger(1.35))

	var plate := Node3D.new()
	plate.name = "WestPressurePlate"
	plate.position = Vector3(-14.5, 1.25, -2.0)
	plate.set_script(load("res://scripts/overworld/puzzles/PressurePlate.gd"))
	plate.set("flag_id", "abyss1_plate_lit")
	puzzles.add_child(plate)
	var pad := MeshInstance3D.new()
	pad.name = "PadMesh"
	var pbm := BoxMesh.new()
	pbm.size = Vector3(1.25, 0.08, 1.25)
	pad.mesh = pbm
	plate.add_child(pad)
	var pl := OmniLight3D.new()
	pl.name = "GlowLight"
	pl.position = Vector3(0.0, 0.6, 0.0)
	pl.light_color = Color(0.32, 1.0, 0.84)
	pl.light_energy = 2.4
	pl.omni_range = 5.0
	pl.visible = false
	plate.add_child(pl)

	var crys := Node3D.new()
	crys.name = "EastCrystalSwitch"
	crys.position = Vector3(14.8, 1.22, -1.0)
	crys.set_script(load("res://scripts/overworld/puzzles/CrystalSwitch.gd"))
	crys.set("flag_id", "abyss1_crystal_lit")
	crys.set("interact_id", "abyss_crystal_east")
	puzzles.add_child(crys)
	var crys_sp := _make_sprite3d("res://assets/sprites/props/crystal_switch_sheet.png", 2, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
	crys_sp.name = "Sprite3D"
	crys.add_child(crys_sp)
	crys.add_child(_make_prompt_icon())
	crys.add_child(_make_interact_trigger(1.5))
	var cl := OmniLight3D.new()
	cl.name = "GlowLight"
	cl.position = Vector3(0.0, 1.0, 0.2)
	cl.light_color = Color(0.35, 1.0, 0.88)
	cl.light_energy = 2.6
	cl.omni_range = 6.5
	cl.visible = false
	crys.add_child(cl)

	_add_sealed_gate(puzzles, "BossBarrierGate", Vector3(0.0, 1.3, -6.2), Vector3(4.2, 2.6, 0.6), PackedStringArray(["abyss1_plate_lit", "abyss1_crystal_lit"]), Color(0.24, 0.86, 0.80, 0.48))

	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)

	# Made-in-Abyss Layer 1 Fauna: 丝牙蛇 (Silkfang) + 锤喙鸟 (Hammerbeak)!
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var sf := _make_overworld_enemy("SilkfangEnemy", "enemy_abyss_silkfang_01", "res://data/encounters/encounter_silkfang.tres", "res://assets/sprites/monsters/silkfang_sheet.png", 4, 1, Vector3(-9.2, 0.1, 11.6), [Vector3(-2.6, 0.0, 0.8), Vector3(2.6, 0.0, -0.8)])
	enemies.add_child(sf)
	var hb := _make_overworld_enemy("HammerbeakEnemy", "enemy_abyss_hammerbeak_01", "res://data/encounters/encounter_hammerbeak.tres", "res://assets/sprites/monsters/hammerbeak_sheet.png", 4, 1, Vector3(6.2, 0.1, -1.8), [Vector3(-2.4, 0.0, -1.4), Vector3(2.4, 0.0, 1.4)])
	enemies.add_child(hb)

	_add_player_and_follower(root, Vector3(0.0, 0.1, 15.2), Vector2(-19.0, -18.0), Vector2(19.0, 18.0))
	_save_scene(root, "res://scenes/overworld/AbyssLayer1.tscn")


# ---------------------------------------------------------------------------
# Zone 3: 深界二层 · 诱惑之森 / 逆之森 (Surreal Violet-Emerald Inverted Forest, 56m x 48m!)
# ---------------------------------------------------------------------------

func _add_inverted_giant_tree(parent: Node3D, node_name: String, pos: Vector3, mat_bark: StandardMaterial3D) -> void:
	"""Build a Made-in-Abyss Inverted Tree visibly hanging downward into the HD-2D camera frame!"""
	var tree := Node3D.new()
	tree.name = node_name
	tree.position = pos
	parent.add_child(tree)

	# Massive gnarled inverted trunk descending from high canopy (y=+12m) right down to y=+3.2m (clearly in camera view!)
	_add_box_static(tree, "TrunkMain", Vector3(1.5, 8.5, 1.5), Vector3(0.0, 7.6, 0.0), mat_bark, Vector3(0.0, 18.0, 0.0), false)
	# Flared crown boughs branching outward & downward
	_add_box_static(tree, "InvertedBranchL", Vector3(2.8, 0.75, 0.85), Vector3(-1.3, 4.1, 0.0), mat_bark, Vector3(0.0, 0.0, -24.0), false)
	_add_box_static(tree, "InvertedBranchR", Vector3(2.8, 0.75, 0.85), Vector3(1.3, 4.1, 0.0), mat_bark, Vector3(0.0, 0.0, 24.0), false)
	# Hanging bioluminescent emerald-violet foliage & vine curtains dangling downward right into the mid-ground!
	for foff in [Vector3(0.0, 4.3, 0.25), Vector3(-1.5, 3.8, -0.15), Vector3(1.5, 3.8, -0.15)]:
		var fol := _make_sprite3d("res://assets/sprites/props/hanging_foliage.png", 1, 1, 0.036, -48.0, false)
		fol.position = foff
		fol.flip_h = foff.x > 0.0
		fol.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		tree.add_child(fol)


func _build_abyss_layer2_zone() -> void:
	var root := Node3D.new()
	root.name = "AbyssLayer2"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "abyss_2")
	root.set("display_name", "深界二层 · 诱惑之森 / 逆之森 (1350~2600m)")
	root.set("battle_theme", "abyss_inverted")

	# Surreal deep violet-indigo twilight sky & delicate twilight bioluminescent mist!
	root.add_child(_make_world_env(Color(0.06, 0.03, 0.14), Color(0.26, 0.14, 0.42), Color(0.28, 0.22, 0.46), 0.44, Color(0.18, 0.11, 0.30), 0.0042))

	var canopy_light := DirectionalLight3D.new()
	canopy_light.name = "InvertedForestLight"
	canopy_light.rotation_degrees = Vector3(-40, 28, 0)
	canopy_light.light_color = Color(0.80, 0.62, 1.0)
	canopy_light.light_energy = 1.06
	_configure_dir_light_shadows(canopy_light, 50.0)
	root.add_child(canopy_light)

	var geo := Node3D.new()
	geo.name = "InvertedForestWorld"
	root.add_child(geo)

	var mat_moss := _make_pixel_mat("res://assets/textures/inverted_moss.png", Vector3(0.32, 0.32, 0.32), true, 0.90, 0.85)
	var mat_bark := _make_pixel_mat("res://assets/textures/inverted_bark.png", Vector3(0.24, 0.24, 0.24), true, 0.92, 1.15)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.38, 0.38, 0.38), true, 0.88, 0.85)
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.34, 0.34, 0.34), true, 0.90, 0.95)

	# Main bioluminescent moss forest floor (ends at z = -19.5 for Layer 3 Great Fault cliff!)
	_add_box_static(geo, "InvertedForestFloor", Vector3(54.0, 0.5, 42.0), Vector3(0.0, -0.25, 1.5), mat_moss)

	# Glowing rippled animated violet-indigo liquid mist ravine bisecting z = +2.0 (crossed cleanly via Central Root Bridge!)
	var mat_mist_ravine := _make_water_shader_mat(Color(0.46, 0.22, 0.80, 1.0), Color(0.34, 0.14, 0.64), 0.58, Vector2(0.07, -0.02))
	_add_box_static(geo, "MiasmaRavineVisual", Vector3(48.0, 0.02, 4.2), Vector3(0.0, 0.006, 2.0), mat_mist_ravine, Vector3.ZERO, false)
	for rbank in [
		["BoundRavineW", Vector3(17.5, 2.5, 3.8), Vector3(-12.5, 1.25, 2.0)],
		["BoundRavineE", Vector3(17.5, 2.5, 3.8), Vector3(12.5, 1.25, 2.0)],
	]:
		var rb_b := StaticBody3D.new()
		rb_b.name = rbank[0]
		rb_b.position = rbank[2]
		var rcs := CollisionShape3D.new()
		var rsh := BoxShape3D.new()
		rsh.size = rbank[1]
		rcs.shape = rsh
		rb_b.add_child(rcs)
		geo.add_child(rb_b)

	# Central Suspended Root Walkway Bridge sitting crisply ABOVE the violet mist ravine (top Y = +0.08)!
	_add_box_static(geo, "RootBridgeDeck", Vector3(7.0, 0.24, 6.8), Vector3(0.0, -0.04, 2.0), mat_bark, Vector3.ZERO, true)
	_add_box_static(geo, "RootBridgeRailL", Vector3(0.28, 0.55, 6.8), Vector3(-3.35, 0.35, 2.0), mat_bark)
	_add_box_static(geo, "RootBridgeRailR", Vector3(0.28, 0.55, 6.8), Vector3(3.35, 0.35, 2.0), mat_bark)

	# South-West 「门之大树 · 树洞监视基地」 (Seeker Camp Outpost built inside colossal hollowed tree!)
	_add_box_static(geo, "SeekerCampDeck", Vector3(10.5, 0.24, 8.2), Vector3(-11.2, -0.09, 11.2), mat_wood, Vector3.ZERO, true)
	# Hollowed giant tree trunk walls wrapping back & west of Seeker Camp (explicitly fadeable when inside!)
	var seeker_back := _add_box_static(geo, "SeekerTrunkBack", Vector3(11.0, 6.5, 1.4), Vector3(-11.2, 3.25, 6.8), mat_bark)
	seeker_back.add_to_group("occlusion_fadeable", true)
	_add_box_static(geo, "SeekerTrunkWest", Vector3(1.6, 6.5, 8.6), Vector3(-16.6, 3.25, 11.2), mat_bark)
	_add_box_static(geo, "SeekerCanopyRoof", Vector3(12.0, 1.4, 9.0), Vector3(-11.4, 7.0, 11.0), mat_bark, Vector3.ZERO, false)
	# Warm cozy Seeker Camp outpost lantern lights
	for sl_pos in [Vector3(-14.2, 2.2, 8.2), Vector3(-7.2, 2.2, 8.2), Vector3(-14.2, 2.2, 14.2)]:
		var sl := OmniLight3D.new()
		sl.position = sl_pos
		sl.light_color = Color(1.0, 0.72, 0.34)
		sl.light_energy = 2.6
		sl.omni_range = 9.0
		geo.add_child(sl)

	# South Arrival Rope-Lift Deck (back to Layer 1)
	_add_box_static(geo, "ArrivalLiftDeck", Vector3(7.4, 0.24, 4.4), Vector3(0.0, -0.09, 17.5), mat_wood, Vector3.ZERO, true)

	# COLOSSAL INVERTED TREES (逆之森 — visibly flanking the root bridge, trails & boss clearing!)
	var inv_positions := [
		Vector3(-6.2, 0.0, -1.8), Vector3(6.2, 0.0, -1.8),
		Vector3(-14.5, 0.0, -6.5), Vector3(14.5, 0.0, -6.5),
		Vector3(-18.5, 0.0, -12.5), Vector3(18.5, 0.0, -12.5),
		Vector3(11.0, 0.0, 8.5), Vector3(17.5, 0.0, 5.5),
		Vector3(-6.5, 0.0, -13.5), Vector3(6.5, 0.0, -13.5),
	]
	for idx in range(inv_positions.size()):
		_add_inverted_giant_tree(geo, "InvertedTree_%d" % idx, inv_positions[idx], mat_bark)

	# Drifting violet-cyan bioluminescent spores filling the Inverted Forest!
	var forest_spores := _make_ember_particles(Color(0.78, 0.64, 1.0, 0.58), Color(0.36, 0.96, 0.88), 38, Vector3(22.0, 5.0, 18.0), 0.078, 0.12, 0.36, 0.04, 4.8)
	forest_spores.position = Vector3(0.0, 2.8, 0.0)
	geo.add_child(forest_spores)

	# Giant Bioluminescent Mushroom Clusters (multi-scale, asymmetric Rule-of-3) + Seeker Camp crates & mossy rocks!
	var flora := Node3D.new()
	flora.name = "InvertedFlora"
	root.add_child(flora)
	var shroom_defs := [
		[Vector3(-5.2, 0.02, -3.2), 1.05, false, Color(1.0, 0.96, 1.04)],
		[Vector3(-6.4, 0.02, -2.5), 0.72, true, Color(0.86, 0.98, 1.05)],
		[Vector3(5.2, 0.02, -3.2), 1.12, true, Color(0.95, 0.92, 1.05)],
		[Vector3(6.5, 0.02, -2.4), 0.76, false, Color(0.84, 1.0, 1.02)],
		[Vector3(-5.8, 0.02, 5.8), 0.96, false, Color(1.0, 0.95, 1.05)],
		[Vector3(5.8, 0.02, 5.8), 1.08, true, Color(0.88, 0.98, 1.05)],
		[Vector3(11.5, 0.02, -5.2), 1.18, false, Color(1.02, 0.92, 1.06)],
		[Vector3(12.8, 0.02, -4.4), 0.74, true, Color(0.85, 1.0, 1.02)],
		[Vector3(17.5, 0.02, -1.8), 1.24, true, Color(0.96, 0.90, 1.06)],
		[Vector3(15.2, 0.02, -8.5), 1.02, false, Color(0.88, 0.98, 1.04)],
		[Vector3(9.5, 0.02, 7.2), 0.94, true, Color(1.0, 0.92, 1.05)],
		[Vector3(-12.5, 0.02, -4.5), 1.16, false, Color(0.90, 0.96, 1.06)],
		[Vector3(-18.2, 0.02, -1.2), 1.22, true, Color(1.02, 0.90, 1.05)],
		[Vector3(-16.5, 0.02, -9.2), 0.98, false, Color(0.86, 1.0, 1.04)],
		[Vector3(7.5, 0.02, 13.5), 1.04, true, Color(0.96, 0.94, 1.04)],
	]
	for sdef in shroom_defs:
		_add_prop_sprite(flora, "res://assets/sprites/props/giant_mushroom.png", sdef[0], 0.032, 52.0, sdef[1], sdef[2], true, sdef[3])
	# Seeker Camp outpost cargo crates & Arrival Lift supplies
	for cdef in [
		[Vector3(-14.6, 0.04, 9.2), 0.98, false],
		[Vector3(-7.4, 0.04, 9.4), 0.90, true],
		[Vector3(-14.2, 0.04, 13.8), 0.94, true],
		[Vector3(-3.8, 0.04, 17.6), 0.92, false],
		[Vector3(3.8, 0.04, 17.6), 0.95, true],
	]:
		_add_prop_sprite(flora, "res://assets/sprites/props/prop_crates.png", cdef[0], 0.024, 28.0, cdef[1], cdef[2], true, Color.WHITE, false)
	# Twilight mossy boulders & ancient cairns framing the Miasma Ravine, Root Bridge & Great Fault Overlook
	var twilight_tint := Color(0.76, 0.72, 0.90)
	for rdef in [
		[Vector3(-5.0, 0.02, 4.4), 1.10, false],
		[Vector3(5.0, 0.02, 4.4), 1.08, true],
		[Vector3(-5.2, 0.02, -0.4), 1.02, true],
		[Vector3(5.2, 0.02, -0.4), 1.05, false],
		[Vector3(-9.2, 0.02, -13.2), 1.15, false],
		[Vector3(9.2, 0.02, -13.2), 1.12, true],
		[Vector3(-7.6, 0.02, -16.4), 1.18, true],
		[Vector3(7.6, 0.02, -16.4), 1.15, false],
	]:
		_add_prop_sprite(flora, "res://assets/sprites/props/prop_boulders.png", rdef[0], 0.025, 24.0, rdef[1], rdef[2], true, twilight_tint, false)
	for cairn_p in [Vector3(-4.2, 0.02, 6.2), Vector3(4.2, 0.02, 6.2), Vector3(-4.8, 0.02, -15.4), Vector3(4.8, 0.02, -15.4)]:
		_add_prop_sprite(flora, "res://assets/sprites/props/prop_cairn.png", cairn_p, 0.024, 36.0, 0.96, cairn_p.x > 0.0, true, twilight_tint, false)
	# Soft glowing cyan-purple accent lights in East Mushroom Hollow & West Trail
	for ml_pos in [Vector3(15.0, 1.8, -3.5), Vector3(-15.0, 1.8, -3.5), Vector3(0.0, 1.8, 2.0)]:
		var ml := OmniLight3D.new()
		ml.position = ml_pos
		ml.light_color = Color(0.45, 0.94, 0.92) if ml_pos.x > 0 else Color(0.72, 0.44, 1.0)
		ml.light_energy = 2.4
		ml.omni_range = 10.5
		geo.add_child(ml)

	# North Boss Clearing & Miasma Barrier framing
	_add_box_static(geo, "BossClearingStone", Vector3(15.0, 0.06, 9.0), Vector3(0.0, 0.015, -11.5), mat_stone, Vector3.ZERO, false)
	_add_box_static(geo, "MiasmaArchL", Vector3(9.5, 1.2, 0.65), Vector3(-7.0, 0.6, -7.2), mat_bark)
	_add_box_static(geo, "MiasmaArchR", Vector3(9.5, 1.2, 0.65), Vector3(7.0, 0.6, -7.2), mat_bark)

	# North 「深界三层 · 大断层」 Overlook Deck (flush & airtight, zero rail corner Z-fighting!)
	_add_box_static(geo, "GreatFaultDeck", Vector3(11.4, 0.28, 4.6), Vector3(0.0, -0.11, -17.6), mat_wood, Vector3.ZERO, true)
	_add_box_static(geo, "FaultRailN", Vector3(11.44, 0.55, 0.24), Vector3(0.0, 0.28, -19.7), mat_wood)
	_add_box_static(geo, "FaultRailL", Vector3(0.24, 0.55, 4.28), Vector3(-5.6, 0.28, -17.44), mat_wood)
	_add_box_static(geo, "FaultRailR", Vector3(0.24, 0.55, 4.28), Vector3(5.6, 0.28, -17.44), mat_wood)

	# Colossal Sheer Drop of Layer 3 (大断层) beyond z = -20!
	_add_colossal_abyss_chasm(geo, "Layer3GreatFaultChasm", Vector3(0.0, -0.8, -42.0), 21.0, 32.0, false, -19.8)

	# Airtight Perimeter Safety Bounds
	for wdef in [
		["BoundN_L", Vector3(17.0, 4.0, 0.8), Vector3(-13.8, 2.0, -15.6)],
		["BoundN_R", Vector3(17.0, 4.0, 0.8), Vector3(13.8, 2.0, -15.6)],
		["BoundFaultN", Vector3(12.0, 4.0, 0.6), Vector3(0.0, 2.0, -19.7)],
		["BoundFaultL", Vector3(0.6, 4.0, 5.2), Vector3(-5.6, 2.0, -17.6)],
		["BoundFaultR", Vector3(0.6, 4.0, 5.2), Vector3(5.6, 2.0, -17.6)],
		["BoundS", Vector3(52.0, 4.0, 0.8), Vector3(0.0, 2.0, 20.2)],
		["BoundW", Vector3(0.8, 4.0, 44.0), Vector3(-22.2, 2.0, 0.0)],
		["BoundE", Vector3(0.8, 4.0, 44.0), Vector3(22.2, 2.0, 0.0)],
	]:
		var wb := StaticBody3D.new()
		wb.name = wdef[0]
		wb.position = wdef[2]
		var wcs := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = wdef[1]
		wcs.shape = wsh
		wb.add_child(wcs)
		geo.add_child(wb)

	# Panoramic Vista Zone at North Layer 3 Great Fault Overlook!
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "GreatFaultVista", Vector3(0.0, 1.0, -17.4), Vector3(11.6, 3.0, 5.2), Vector3(0.0, 11.2, 16.0), Vector3(0.0, -4.0, -11.5), 47.0)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "layer1_arrival", Vector3(0.0, 0.1, 15.0))
	_add_spawn(spawns, "campfire_respawn", Vector3(-8.5, 0.1, 12.2))

	# Interactables
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "SeekerCampfire", Vector3(-9.4, 0.04, 11.0), "abyss2_campfire")
	_make_npc(inter, "WatcherWillNpc", "npc_watcher_will", "res://assets/sprites/characters/npc_watcher.png", Vector3(-12.6, 0.04, 11.4))

	var rlift2 := _make_npc(inter, "Abyss2ReturnLift", "abyss2_return_lift", "res://assets/sprites/props/relic_beacon_sheet.png", Vector3(0.0, 0.06, 18.0), 2, 1, 3.0, 1.15)
	var rlbl2 := Label3D.new()
	rlbl2.text = "↑ 沿索道返回深界一层（注意上升负荷）"
	rlbl2.position = Vector3(0.0, 2.25, 0.0)
	rlbl2.font_size = 26
	rlbl2.outline_size = 8
	rlbl2.modulate = Color(0.84, 0.72, 1.0)
	rlbl2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rlbl2.no_depth_test = true
	rlbl2.render_priority = 10
	rlift2.add_child(rlbl2)

	var sign2 := _make_npc(inter, "SeekerCampSign", "abyss2_sign", "res://assets/sprites/props/signpost.png", Vector3(-4.5, 0.02, 12.5), 1, 1)
	var sd2 := DialogueData.new()
	sd2.speaker_name = "门之大树 · 监视基地路牌"
	sd2.lines = PackedStringArray([
		"← 西南树洞：监视基地（黑笛守望者维尔 · 安全篝火与补给）",
		"↑ 跨过中央树根桥，点亮西、中、东三座【遗物共鸣灯塔】，即可驱散北侧紫瘴屏障！"
	])
	sign2.set("dialogue", sd2)

	_make_chest(inter, "Abyss2ChestWest", "abyss2_chest_west", Vector3(-18.5, 0.02, -5.8), "res://data/items/mega_potion.tres", 2, "res://data/items/azure_dew.tres", 2)
	_make_chest(inter, "Abyss2ChestEast", "abyss2_chest_east", Vector3(18.5, 0.02, -5.8), "res://data/items/mega_potion.tres", 2, "res://data/items/herb_potion.tres", 3)

	# Layer 2 Boss: 逆森泣尸巨枭 (Sovereign Corpse-Weeper!)
	var boss2 := _make_npc(inter, "CorpseSovereignBoss", "boss_corpse_sovereign_npc", "res://assets/sprites/monsters/boss_corpse_sovereign.png", Vector3(0.0, 0.05, -11.8), 4, 1, 5.5, 1.48, 38.0)
	var b2glow := OmniLight3D.new()
	b2glow.position = Vector3(0.0, 1.6, 0.3)
	b2glow.light_color = Color(0.88, 0.32, 0.96)
	b2glow.light_energy = 3.2
	b2glow.omni_range = 8.5
	boss2.add_child(b2glow)

	# North Layer 3 Great Fault Monument
	var mon3 := _make_npc(inter, "Layer3FaultMonument", "layer3_fault_monument", "res://assets/sprites/props/relic_beacon_sheet.png", Vector3(0.0, 0.06, -18.2), 2, 1, 3.0, 1.35)
	var m3lbl := Label3D.new()
	m3lbl.text = "◆ 深界三层「大断层」先辈纪念碑"
	m3lbl.position = Vector3(0.0, 2.35, 0.0)
	m3lbl.font_size = 28
	m3lbl.outline_size = 8
	m3lbl.modulate = Color(1.0, 0.86, 0.52)
	m3lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	m3lbl.no_depth_test = true
	m3lbl.render_priority = 10
	mon3.add_child(m3lbl)

	# Puzzles: 3 Hanging Relic Beacons + MiasmaBarrierGate!
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)
	for bdef in [
		["RelicBeaconWest", "abyss2_beacon_west", Vector3(-14.2, 0.02, -4.2)],
		["RelicBeaconCenter", "abyss2_beacon_center", Vector3(0.0, 0.05, -0.5)],
		["RelicBeaconEast", "abyss2_beacon_east", Vector3(14.2, 0.02, -4.2)],
	]:
		var bc := Node3D.new()
		bc.name = bdef[0]
		bc.position = bdef[2]
		bc.set_script(load("res://scripts/overworld/puzzles/CrystalSwitch.gd"))
		bc.set("flag_id", bdef[1])
		bc.set("interact_id", bdef[1])
		puzzles.add_child(bc)
		var bsp := _make_sprite3d("res://assets/sprites/props/relic_beacon_sheet.png", 2, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
		bsp.name = "Sprite3D"
		bc.add_child(bsp)
		bc.add_child(_make_prompt_icon())
		bc.add_child(_make_interact_trigger(1.55))
		var bl := OmniLight3D.new()
		bl.name = "GlowLight"
		bl.position = Vector3(0.0, 1.1, 0.2)
		bl.light_color = Color(0.84, 0.56, 1.0)
		bl.light_energy = 2.8
		bl.omni_range = 7.5
		bl.visible = false
		bc.add_child(bl)

	_add_sealed_gate(puzzles, "MiasmaBarrierGate", Vector3(0.0, 1.35, -7.2), Vector3(4.6, 2.7, 0.65), PackedStringArray(["abyss2_beacon_west", "abyss2_beacon_center", "abyss2_beacon_east"]), Color(0.38, 0.14, 0.68, 0.66))

	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)

	# Made-in-Abyss Layer 2 Predators: 泣尸鸟 (Corpse-Weeper) & 暗影茵必幼 (Inbyo)!
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var cw := _make_overworld_enemy("CorpseWeeperEnemy", "enemy_abyss2_weeper_01", "res://data/encounters/encounter_corpse_weeper.tres", "res://assets/sprites/monsters/corpse_weeper_sheet.png", 4, 1, Vector3(-10.0, 0.1, -3.5), [Vector3(-2.6, 0.0, -1.2), Vector3(2.6, 0.0, 1.2)])
	enemies.add_child(cw)
	var inb := _make_overworld_enemy("InbyoEnemy", "enemy_abyss2_inbyo_01", "res://data/encounters/encounter_inbyo.tres", "res://assets/sprites/monsters/inbyo_sheet.png", 4, 1, Vector3(10.5, 0.1, -3.5), [Vector3(-2.4, 0.0, 1.2), Vector3(2.6, 0.0, -1.2)])
	enemies.add_child(inb)

	_add_player_and_follower(root, Vector3(0.0, 0.1, 15.0), Vector2(-19.0, -18.0), Vector2(19.0, 18.0))
	_save_scene(root, "res://scenes/overworld/AbyssLayer2.tscn")


# ---------------------------------------------------------------------------
# Main GameRoot Scene
# ---------------------------------------------------------------------------

func _build_game_root() -> void:
	var root := Node.new()
	root.name = "GameRoot"
	root.set_script(load("res://scripts/core/GameRoot.gd"))
	root.set("hero_data", load("res://data/combatants/hero.tres"))
	root.set("eira_data", load("res://data/combatants/eira.tres"))
	root.set("kain_data", load("res://data/combatants/kain.tres"))
	root.set("starting_potion", load("res://data/items/herb_potion.tres"))
	root.set("starting_dew", load("res://data/items/azure_dew.tres"))
	root.set("mega_potion", load("res://data/items/mega_potion.tres"))
	root.set("battle_arena_scene", load("res://scenes/battle/BattleArena.tscn"))

	var zholder := Node.new()
	zholder.name = "ZoneHolder"
	root.add_child(zholder)
	var bholder := Node.new()
	bholder.name = "BattleHolder"
	root.add_child(bholder)

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UiLayer"
	ui_layer.layer = 5
	root.add_child(ui_layer)
	ui_layer.add_child((load("res://scenes/ui/OverworldHud.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/DialogueBox.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/PauseMenu.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/ShopOverlay.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/BlacksmithOverlay.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/GuildBoardOverlay.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/TitleOverlay.tscn") as PackedScene).instantiate())

	var gop := PanelContainer.new()
	gop.name = "GameOverPanel"
	gop.set_anchors_preset(Control.PRESET_CENTER)
	gop.offset_left = -240
	gop.offset_right = 240
	gop.offset_top = -110
	gop.offset_bottom = 110
	gop.visible = false
	ui_layer.add_child(gop)
	var gv := VBoxContainer.new()
	gv.name = "VBox"
	gv.add_theme_constant_override("separation", 16)
	gop.add_child(gv)
	var gtitle := Label.new()
	gtitle.text = "旅途暂歇……"
	gtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gtitle.add_theme_font_size_override("font_size", 28)
	gtitle.add_theme_color_override("font_color", Color(0.95, 0.45, 0.42))
	gv.add_child(gtitle)
	var gsub := Label.new()
	gsub.text = "小队在深渊的夜色中力竭倒下，篝火的微光仍在等待你们苏醒。"
	gsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(gsub)
	var rbtn := Button.new()
	rbtn.name = "RespawnBtn"
	rbtn.text = "在篝火处苏醒（全队恢复满状态）"
	gv.add_child(rbtn)

	root.add_child((load("res://scenes/main/TransitionOverlay.tscn") as PackedScene).instantiate())
	_save_scene(root, "res://scenes/main/GameRoot.tscn")

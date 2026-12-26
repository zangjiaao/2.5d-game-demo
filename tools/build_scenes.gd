extends SceneTree

const PIXEL_SIZE := 0.025
const FOOT_OFFSET_Y := 26.0


func _initialize() -> void:
	print("=== Building Monumental Milestone 3 HD-2D Abyss World ===")
	_ensure_dirs()
	_build_transition_overlay()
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
	_build_forest_zone()
	_build_abyss_layer1_zone()
	_build_game_root()
	print("=== All Monumental Milestone 3 scenes saved successfully ===")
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


func _make_pixel_mat(tex_path: String, uv_scale: Vector3 = Vector3(1, 1, 1), triplanar: bool = true, roughness: float = 0.92) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = roughness
	mat.uv1_triplanar = triplanar
	mat.uv1_scale = uv_scale
	return mat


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
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.90
	env.fog_enabled = true
	env.fog_light_color = fog_col
	env.fog_density = fog_dens
	we.environment = env
	return we


func _make_dof_attributes(far_dist: float = 28.0, far_amt: float = 0.06) -> CameraAttributesPractical:
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = far_dist
	attr.dof_blur_far_transition = 14.0
	attr.dof_blur_amount = far_amt
	return attr


func _make_ember_particles(col_main: Color = Color(1.0, 0.78, 0.30, 0.95), col_em: Color = Color(1.0, 0.58, 0.15), amt: int = 16, spread_box: Vector3 = Vector3.ZERO) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "EmberParticles"
	gp.amount = amt
	gp.lifetime = 2.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.9
	pm.gravity = Vector3(0.0, 0.25, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.color = col_main
	if spread_box != Vector3.ZERO:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = spread_box
	gp.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col_main
	mat.emission_enabled = true
	mat.emission = col_em
	mat.emission_energy_multiplier = 2.4
	quad.material = mat
	gp.draw_pass_1 = quad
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

	var mat_upper := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.25, 0.25, 0.25))
	var mat_abyss := _make_pixel_mat("res://assets/textures/abyss_wall.png", Vector3(0.25, 0.25, 0.25))
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.5, 0.5, 0.5))
	var mat_rim_earth := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.35, 0.35, 0.35))

	# Outer Earth Plateau & Distant Rim Cliffs wrapping around the Abyss so it reads as a colossal pit carved INTO the world (never a floating ring!)
	var segs := 18
	for i in range(segs):
		var ang := (float(i) / float(segs)) * TAU
		var cos_a := cos(ang)
		# Skip the near south edge where the playable ground already connects to the rim
		if cos_a > 0.68:
			continue
		var skirt_r := radius + 11.5
		var sx := sin(ang) * skirt_r
		var sz := cos(ang) * skirt_r
		var skirt_w := (TAU * skirt_r / float(segs)) * 1.45
		_add_box_static(chasm, "OuterPlateau_%d" % i, Vector3(skirt_w, 1.4, 24.0), Vector3(sx, -0.35, sz), mat_rim_earth, Vector3(0.0, rad_to_deg(ang), 0.0), false)
		# Distant silhouetted rocky ridges along the far Abyss rim for monumental Made-in-Abyss scale
		if cos_a < -0.15 and (i % 2 == 0):
			var ridge_r := radius + 4.8
			var ridge_h := 3.2 + float((i * 7) % 4) * 1.2
			_add_box_static(chasm, "FarRidge_%d" % i, Vector3(skirt_w * 0.72, ridge_h, 4.5), Vector3(sin(ang) * ridge_r, ridge_h * 0.5 - 0.3, cos(ang) * ridge_r), mat_upper, Vector3(0.0, rad_to_deg(ang), 0.0), false)
			var ftree := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.038, 56.0, false)
			ftree.position = Vector3(sin(ang) * (radius + 2.6), 0.25, cos(ang) * (radius + 2.6))
			chasm.add_child(ftree)

	# 18-segment circular sunken cliff rings descending into the Abyss
	for tier in range(3):
		var r := radius - tier * 1.9
		var h := depth / 3.0 + 1.5
		var y_mid := -tier * (depth / 3.0) - h * 0.5 - 0.15
		var seg_w := (TAU * r / float(segs)) * 1.18
		var mat := mat_upper if tier == 0 else mat_abyss
		for i in range(segs):
			var ang := (float(i) / float(segs)) * TAU
			var sx := sin(ang) * r
			var sz := cos(ang) * r
			var seg_pos := Vector3(sx, y_mid, sz)
			var rot_y := rad_to_deg(ang)
			_add_box_static(chasm, "ChasmWall_%d_%d" % [tier, i], Vector3(seg_w, h, 2.2), seg_pos, mat, Vector3(0.0, rot_y, 0.0), false)

	# Glowing bioluminescent mist strata inside the chasm!
	var mist_layers := [
		[-7.5, Color(0.20, 0.72, 0.74, 0.22), radius * 0.92],
		[-14.5, Color(0.14, 0.62, 0.68, 0.38), radius * 0.86],
		[-22.5, Color(0.08, 0.42, 0.50, 0.82), radius * 0.82],
	]
	for idx in range(mist_layers.size()):
		var ml = mist_layers[idx]
		var mi := MeshInstance3D.new()
		mi.name = "AbyssMist_%d" % idx
		var cyl := CylinderMesh.new()
		cyl.top_radius = ml[2]
		cyl.bottom_radius = ml[2]
		cyl.height = 0.25
		cyl.radial_segments = 24
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = ml[1]
		mat.emission_enabled = true
		mat.emission = Color(ml[1].r, ml[1].g, ml[1].b)
		mat.emission_energy_multiplier = 1.4
		cyl.material = mat
		mi.mesh = cyl
		mi.position = Vector3(0.0, ml[0], 0.0)
		chasm.add_child(mi)

	# 3 Volumetric diagonal light shafts piercing seamlessly from high sky down into the colossal Abyss!
	for sdef in [
		[Vector3(-6.2, 2.0, 1.5), Vector3(11, 0, -14), 2.5],
		[Vector3(1.8, 1.5, -2.5), Vector3(9, 0, -10), 3.2],
		[Vector3(8.5, 2.0, 3.2), Vector3(13, 0, -16), 2.1],
	]:
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = sdef[2] * 0.62
		bm.bottom_radius = sdef[2] * 1.45
		bm.height = 56.0
		bm.radial_segments = 16
		bm.cap_top = false
		bm.cap_bottom = false
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.albedo_color = Color(0.32, 0.86, 0.84, 0.085)
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.material = bmat
		beam.mesh = bm
		beam.position = sdef[0]
		beam.rotation_degrees = sdef[1]
		chasm.add_child(beam)

	# Deep Abyss up-glow light + rising bioluminescent spores
	var abyss_up := OmniLight3D.new()
	abyss_up.position = Vector3(0.0, -5.0, radius * 0.55)
	abyss_up.light_color = Color(0.28, 0.94, 0.86)
	abyss_up.light_energy = 5.5
	abyss_up.omni_range = 34.0
	chasm.add_child(abyss_up)

	var spores := _make_ember_particles(Color(0.55, 1.0, 0.92, 0.85), Color(0.32, 0.98, 0.88), 36, Vector3(radius * 0.55, 3.0, radius * 0.55))
	spores.position = Vector3(0.0, -7.0, radius * 0.25)
	spores.lifetime = 3.6
	chasm.add_child(spores)

	# Overhanging Delver Wooden Gantry & Gondola Lift over the cliff edge!
	if include_gondola_gantry:
		var gantry := Node3D.new()
		gantry.name = "DelverGondolaGantry"
		gantry.position = Vector3(0.0, 0.0, rim_z - center.z)
		chasm.add_child(gantry)
		# Overhanging timber deck jutting 3.2m over the Abyss!
		_add_box_static(gantry, "GondolaDeck", Vector3(5.4, 0.35, 3.8), Vector3(0.0, -0.1, -1.3), mat_wood, Vector3.ZERO, true)
		# Twin tall crane posts + crossbeam + hanging ropes into the Abyss
		_add_box_static(gantry, "CranePostL", Vector3(0.45, 5.2, 0.45), Vector3(-2.3, 2.5, -2.7), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "CranePostR", Vector3(0.45, 5.2, 0.45), Vector3(2.3, 2.5, -2.7), mat_wood, Vector3.ZERO, true)
		_add_box_static(gantry, "CraneTopBeam", Vector3(5.8, 0.45, 0.55), Vector3(0.0, 5.1, -2.7), mat_wood, Vector3.ZERO, false)
		_add_box_static(gantry, "CraneOverhangArm", Vector3(0.45, 0.45, 3.8), Vector3(0.0, 4.9, -4.0), mat_wood, Vector3.ZERO, false)
		# Suspended wooden gondola basket hanging right off the rim!
		_add_box_static(gantry, "GondolaBasketFloor", Vector3(2.8, 0.25, 2.6), Vector3(0.0, -0.35, -4.4), mat_wood, Vector3.ZERO, false)
		for cx in [-1.2, 1.2]:
			for cz in [-3.3, -5.4]:
				_add_box_static(gantry, "GondolaCable_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(0.10, 5.6, 0.10), Vector3(cx, 2.2, cz), mat_wood, Vector3.ZERO, false)
		# Warm crane lanterns
		for lx in [-2.3, 2.3]:
			var l := OmniLight3D.new()
			l.position = Vector3(lx, 3.4, -2.5)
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
	light.shadow_enabled = true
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


func _add_player_and_follower(root: Node3D, spawn_pos: Vector3, min_b: Vector2, max_b: Vector2) -> void:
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
	cam.fov = 35.0
	cam.current = true
	cam.attributes = _make_dof_attributes(32.0, 0.05)
	cam.set_script(load("res://scripts/overworld/FollowCamera.gd"))
	cam.set("target_path", NodePath("../Player"))
	cam.set("min_bounds", min_b)
	cam.set("max_bounds", max_b)
	root.add_child(cam)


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
	mat.emission_energy_multiplier = 1.6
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


func _build_dialogue_box() -> void:
	var root := Control.new()
	root.name = "DialogueBox"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://scripts/ui/DialogueBox.gd"))
	var panel := PanelContainer.new()
	panel.name = "BoxPanel"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 80
	panel.offset_right = -80
	panel.offset_top = -195
	panel.offset_bottom = -24
	root.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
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
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -245
	panel.offset_bottom = 245
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.name = "VBox"
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Label.new()
	title.text = "◆ 探窟小队菜单"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48))
	v.add_child(title)
	var stats := Label.new()
	stats.name = "StatsLabel"
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.add_theme_font_size_override("font_size", 15)
	v.add_child(stats)
	var inv_title := Label.new()
	inv_title.text = "— 随身背包 —"
	inv_title.add_theme_font_size_override("font_size", 15)
	inv_title.add_theme_color_override("font_color", Color(0.85, 0.82, 0.68))
	v.add_child(inv_title)
	var items := VBoxContainer.new()
	items.name = "ItemsList"
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 6)
	v.add_child(items)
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
	moon.shadow_enabled = true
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
	var mat_stone_floor := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.5, 0.5, 0.5))
	var mat_grass := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.5, 0.5, 0.5))
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.5, 0.5, 0.5))
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)

	_add_box_static(env_root, "MeadowBackdrop", Vector3(36, 0.4, 28), Vector3(0, -0.4, -2), mat_grass, Vector3.ZERO, false)
	_add_box_static(env_root, "StoneStage", Vector3(11.5, 0.4, 6.4), Vector3(0, -0.2, 0.0), mat_stone_floor, Vector3.ZERO, false)
	_add_box_static(env_root, "RearRuinsWallL", Vector3(4.5, 2.2, 0.7), Vector3(-4.2, 1.1, -3.4), mat_wall, Vector3.ZERO, false)
	_add_box_static(env_root, "RearRuinsWallR", Vector3(4.5, 1.6, 0.7), Vector3(4.2, 0.8, -3.4), mat_wall, Vector3.ZERO, false)
	_add_pillar(env_root, "PillarFL", Vector3(-5.2, 0.0, -2.7), 3.6, mat_pillar)
	_add_pillar(env_root, "PillarML", Vector3(-1.9, 0.0, -3.1), 2.3, mat_pillar)
	_add_pillar(env_root, "PillarMR", Vector3(1.9, 0.0, -3.1), 3.4, mat_pillar)
	_add_pillar(env_root, "PillarFR", Vector3(5.2, 0.0, -2.7), 2.1, mat_pillar)
	_add_brazier(env_root, "BrazierL", Vector3(-3.6, 0.0, -2.4), Color(1.0, 0.62, 0.24), true)
	_add_brazier(env_root, "BrazierR", Vector3(3.6, 0.0, -2.4), Color(1.0, 0.62, 0.24), true)
	for p_pos in [Vector3(-7.2, -0.2, -5.8), Vector3(-4.8, -0.2, -6.4), Vector3(0.0, -0.2, -6.8), Vector3(4.5, -0.2, -6.1), Vector3(7.4, -0.2, -5.5)]:
		var tree := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.032, 56.0, true)
		tree.position = p_pos
		env_root.add_child(tree)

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
# Zone 0: Grand Abyss Edge Town (44m x 36m + North Abyss Cliff Overlook!)
# ---------------------------------------------------------------------------

func _build_town_zone() -> void:
	var root := Node3D.new()
	root.name = "AbyssEdgeTown"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "town")
	root.set("display_name", "大渊畔镇 · 探窟者之城")
	root.set("battle_theme", "forest")

	root.add_child(_make_world_env(Color(0.14, 0.13, 0.25), Color(0.46, 0.30, 0.25), Color(0.55, 0.45, 0.38), 0.72, Color(0.24, 0.22, 0.28), 0.0055))

	var dusk_sun := DirectionalLight3D.new()
	dusk_sun.name = "DuskSun"
	dusk_sun.rotation_degrees = Vector3(-36, -40, 0)
	dusk_sun.light_color = Color(1.0, 0.78, 0.54)
	dusk_sun.light_energy = 0.85
	dusk_sun.shadow_enabled = true
	root.add_child(dusk_sun)

	var geo := Node3D.new()
	geo.name = "TerrainAndHouses"
	root.add_child(geo)

	var mat_grass := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.5, 0.5, 0.5))
	var mat_cobble := _make_pixel_mat("res://assets/textures/cobble_town.png", Vector3(0.5, 0.5, 0.5))
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.5, 0.5, 0.5))
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.5, 0.5, 0.5))
	var mat_house := _make_pixel_mat("res://assets/textures/house_wall.png", Vector3(0.35, 0.35, 0.35), false)
	var mat_roof := _make_pixel_mat("res://assets/textures/roof_tile.png", Vector3(0.5, 0.5, 0.5))
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.6, 0.6, 0.6))

	# Ground ENDS cleanly at z = -14.2 so the colossal Abyss Chasm gapes open right to the north!
	_add_box_static(geo, "MeadowGround", Vector3(72.0, 0.5, 42.0), Vector3(0.0, -0.25, 6.8), mat_grass)
	# Grand Central Cobblestone Market Plaza + avenues
	_add_box_static(geo, "MarketPlaza", Vector3(22.0, 0.05, 18.0), Vector3(1.0, 0.015, 2.0), mat_cobble, Vector3.ZERO, false)
	_add_box_static(geo, "SouthResRoad", Vector3(12.0, 0.05, 9.0), Vector3(0.0, 0.015, 12.0), mat_cobble, Vector3.ZERO, false)
	_add_box_static(geo, "EastGateRoad", Vector3(11.0, 0.05, 4.4), Vector3(15.5, 0.015, 0.5), mat_cobble, Vector3.ZERO, false)
	_add_box_static(geo, "NorthOverlookAvenue", Vector3(8.5, 0.05, 8.0), Vector3(0.0, 0.015, -9.5), mat_stone, Vector3.ZERO, false)

	# North Cliff Wooden Observation Deck overlooking the Colossal Abyss!
	_add_box_static(geo, "OverlookDeck", Vector3(14.5, 0.26, 4.4), Vector3(0.0, 0.05, -13.6), mat_wood, Vector3.ZERO, true)
	# Low wooden guardrails along the north cliff edge (low so they never block the Abyss view!)
	_add_box_static(geo, "OverlookRailN", Vector3(14.5, 0.55, 0.22), Vector3(0.0, 0.45, -15.6), mat_wood)
	_add_box_static(geo, "OverlookRailL", Vector3(0.22, 0.55, 4.4), Vector3(-7.2, 0.45, -13.6), mat_wood)
	_add_box_static(geo, "OverlookRailR", Vector3(0.22, 0.55, 4.4), Vector3(7.2, 0.45, -13.6), mat_wood)

	# COLOSSAL 3D ABYSS CHASM visible right beyond Town's North Overlook!
	_add_colossal_abyss_chasm(geo, "TownAbyssChasm", Vector3(0.0, -0.5, -36.5), 22.0, 28.0, false, -15.8)

	# Perimeter invisible walls (leaving East Gate open to Forest!)
	for wdef in [
		["BoundN_L", Vector3(15.0, 4.0, 0.8), Vector3(-14.5, 2.0, -13.6)],
		["BoundN_R", Vector3(15.0, 4.0, 0.8), Vector3(14.5, 2.0, -13.6)],
		["BoundS", Vector3(44.0, 4.0, 0.8), Vector3(0.0, 2.0, 16.5)],
		["BoundW", Vector3(0.8, 4.0, 32.0), Vector3(-20.2, 2.0, 1.5)],
		["BoundE_N", Vector3(0.8, 4.0, 14.0), Vector3(20.2, 2.0, -8.5)],
		["BoundE_S", Vector3(0.8, 4.0, 14.0), Vector3(20.2, 2.0, 9.8)],
		["BoundE_Far", Vector3(0.8, 4.0, 6.0), Vector3(22.2, 2.0, 0.5)],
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

	# West Elevated Elder Research Terrace (y = +1.0, x = -19.5 .. -10.5, z = -6.5 .. +5.5)
	_add_box_static(geo, "ElderResearchTerrace", Vector3(9.0, 1.0, 12.0), Vector3(-15.0, 0.5, -0.5), mat_stone)
	# Smooth east-facing ramp from x = -8.2 (y=0) up to x = -10.6 (y=1.02)
	var eramp := StaticBody3D.new()
	eramp.name = "ElderRampCollider"
	var e_ang := deg_to_rad(23.0)
	var e_thick := 0.28
	var e_top := Vector3(-9.4, 0.51, 0.5)
	var e_norm := Vector3(sin(e_ang), cos(e_ang), 0.0)
	eramp.position = e_top - e_norm * (e_thick * 0.5)
	eramp.rotation = Vector3(0.0, 0.0, -e_ang)
	var er_cs := CollisionShape3D.new()
	var er_sh := BoxShape3D.new()
	er_sh.size = Vector3(2.8, e_thick, 3.8)
	er_cs.shape = er_sh
	eramp.add_child(er_cs)
	geo.add_child(eramp)
	for s in range(5):
		var sh := 0.2 * (s + 1)
		_add_box_static(geo, "ElderStair_%d" % s, Vector3(0.48, sh, 3.8), Vector3(-8.4 - s * 0.48, sh * 0.5, 0.5), mat_stone, Vector3.ZERO, false)

	# Town Buildings (Houses, Shops, Guild Hall, Elder Research Hall)
	for hdef in [
		["ElderHall", Vector3(-16.2, 2.6, -4.2), Vector3(5.0, 3.2, 4.0)],
		["GuildHall", Vector3(-9.2, 1.7, -7.2), Vector3(5.4, 3.4, 3.8)],
		["BlacksmithHouse", Vector3(13.2, 1.5, -6.2), Vector3(4.8, 3.0, 4.0)],
		["ApothecaryHouse", Vector3(13.2, 1.5, 6.2), Vector3(4.8, 3.0, 4.0)],
		["HeroCottage", Vector3(-10.5, 1.4, 11.8), Vector3(4.4, 2.8, 3.8)],
		["FriendsCottage", Vector3(10.5, 1.4, 12.2), Vector3(4.4, 2.8, 3.8)],
		["TownInn", Vector3(-15.5, 1.6, 8.2), Vector3(4.8, 3.2, 3.8)],
	]:
		_add_box_static(geo, hdef[0], hdef[2], hdef[1], mat_house)
		_add_box_static(geo, hdef[0] + "_Roof", Vector3(hdef[2].x + 0.7, 0.65, hdef[2].z + 0.7), hdef[1] + Vector3(0, hdef[2].y * 0.5 + 0.28, 0), mat_roof, Vector3.ZERO, false)

	# East Forest Gate Arch
	_add_box_static(geo, "EastGatePostN", Vector3(0.5, 3.4, 0.5), Vector3(18.6, 1.7, -1.8), mat_wood)
	_add_box_static(geo, "EastGatePostS", Vector3(0.5, 3.4, 0.5), Vector3(18.6, 1.7, 2.8), mat_wood)
	_add_box_static(geo, "EastGateBeam", Vector3(0.55, 0.45, 5.4), Vector3(18.6, 3.4, 0.5), mat_wood, Vector3.ZERO, false)

	# Forge Anvil prop & warm furnace light
	var forge_sp := _make_sprite3d("res://assets/sprites/props/forge_anvil.png", 1, 1, PIXEL_SIZE, 26.0, false)
	forge_sp.position = Vector3(10.0, 0.02, -5.8)
	geo.add_child(forge_sp)
	var forge_l := OmniLight3D.new()
	forge_l.position = Vector3(10.0, 1.1, -5.4)
	forge_l.light_color = Color(1.0, 0.52, 0.18)
	forge_l.light_energy = 2.6
	forge_l.omni_range = 7.5
	geo.add_child(forge_l)

	# Town Street Lanterns (no shadow casting to keep FPS silky smooth)
	for lpos in [
		Vector3(-4.2, 0.02, 5.2), Vector3(5.2, 0.02, 5.2),
		Vector3(-4.8, 0.02, -3.5), Vector3(5.5, 0.02, -3.5),
		Vector3(-5.8, 0.02, -12.2), Vector3(5.8, 0.02, -12.2),
		Vector3(16.8, 0.02, -1.8), Vector3(16.8, 0.02, 2.8),
	]:
		var lp := _make_sprite3d("res://assets/sprites/props/lantern_post.png", 1, 1, PIXEL_SIZE, 26.0, false)
		lp.position = lpos
		geo.add_child(lp)
		var ll := OmniLight3D.new()
		ll.position = lpos + Vector3(0.0, 1.25, 0.1)
		ll.light_color = Color(1.0, 0.72, 0.34)
		ll.light_energy = 1.6
		ll.omni_range = 7.0
		geo.add_child(ll)

	# Foliage framing
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	for tpos in [
		Vector3(-18.5, 0, 14.5), Vector3(-4.5, 0, 15.2), Vector3(4.5, 0, 15.2), Vector3(17.5, 0, 14.5),
		Vector3(-19.0, 0, -11.5), Vector3(18.5, 0, -11.5), Vector3(16.5, 0, 9.5), Vector3(-14.5, 0, -12.0),
	]:
		var t := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.028, 56.0, true)
		t.position = tpos
		foliage.add_child(t)

	# Panoramic Abyss Overlook Vista Zone!
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "TownOverlookVista", Vector3(0.0, 1.0, -12.8), Vector3(15.0, 3.0, 5.4), Vector3(0.0, 10.8, 15.6), Vector3(0.0, -3.5, -10.0), 46.0)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "home_start", Vector3(-6.2, 0.1, 11.4))
	_add_spawn(spawns, "town_hearth", Vector3(0.6, 0.1, 3.6))
	_add_spawn(spawns, "from_forest", Vector3(16.4, 0.1, 0.5))
	_add_spawn(spawns, "campfire_respawn", Vector3(0.6, 0.1, 3.6))

	# Interactables
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "TownCampfire", Vector3(0.0, 0.02, 1.6), "town_campfire")
	_make_npc(inter, "ElderTown", "npc_elder_town", "res://assets/sprites/characters/elder_idle.png", Vector3(-13.2, 1.02, -0.5))
	_make_npc(inter, "EiraSleeping", "npc_eira_sleeping", "res://assets/sprites/props/eira_sleeping.png", Vector3(-12.6, 1.02, 1.8), 1, 1, 1.0, 1.0, 24.0)
	_make_npc(inter, "FriendBTown", "npc_friend_b_town", "res://assets/sprites/characters/friend_b_idle.png", Vector3(-15.0, 1.02, 1.6))

	_make_npc(inter, "ApothecaryNpc", "npc_apothecary", "res://assets/sprites/characters/npc_apothecary.png", Vector3(8.5, 0.02, 5.2))
	_make_npc(inter, "BlacksmithNpc", "npc_blacksmith", "res://assets/sprites/characters/npc_blacksmith.png", Vector3(8.2, 0.02, -4.6))
	_make_npc(inter, "GuildReceptionist", "npc_guild", "res://assets/sprites/characters/npc_guild.png", Vector3(-6.2, 0.02, -4.4))
	_make_npc(inter, "BountyBoard", "town_bounty_board", "res://assets/sprites/props/bounty_board.png", Vector3(-3.2, 0.02, -5.2), 1, 1)
	_make_npc(inter, "FriendA", "npc_friend_a", "res://assets/sprites/characters/friend_a_idle.png", Vector3(15.2, 0.02, -1.6))

	# Townsfolk NPCs bringing the grand town to life
	var v1 := _make_npc(inter, "VillagerOverlook", "villager_overlook", "res://assets/sprites/characters/npc_villager.png", Vector3(3.4, 0.18, -13.2))
	var vd1 := DialogueData.new()
	vd1.speaker_name = "眺望深渊的镇民"
	vd1.lines = PackedStringArray([
		"站在这座观景台上往下看，每次都会被那片深不见底的巨大深渊震撼到呢。",
		"传说只要穿过东边的广阔森林，就能抵达架设着探窟升降吊台的『大深渊绝壁崖口』……你以后也要成为伟大的探窟家吗？"
	])
	v1.set("dialogue", vd1)

	var v2 := _make_npc(inter, "VillagerMarket", "villager_market", "res://assets/sprites/characters/npc_villager.png", Vector3(4.2, 0.02, 8.8))
	var vd2 := DialogueData.new()
	vd2.speaker_name = "集市商旅"
	vd2.lines = PackedStringArray([
		"大渊畔镇越来越热闹了！北边是探窟工会悬赏板和铁匠铺，南边药师店补给很全，西边高台是老学者的研究所。",
		"出门前记得在工会悬赏板看看有没有顺路的悬赏，赚了金币赶紧去铁匠铺打把好剑！"
	])
	v2.set("dialogue", vd2)

	var sign := _make_npc(inter, "TownGateSign", "town_sign", "res://assets/sprites/props/signpost.png", Vector3(15.8, 0.02, 3.0), 1, 1)
	var sd := DialogueData.new()
	sd.speaker_name = "东门路牌"
	sd.lines = PackedStringArray(["→ 东出镇门：前往镇外广阔森林、森林神庙与大深渊绝壁崖口", "↑ 镇北悬崖：大深渊全景观景台"])
	sign.set("dialogue", sd)

	# Portals (East Gate -> Forest South Entry)
	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)
	_add_portal(portals, "EastGatePortal", Vector3(19.6, 0.6, 0.5), Vector3(1.4, 2.0, 4.4), "forest", "south_exit", "", Color(1.0, 0.88, 0.55), "→ 前往镇外广阔森林")

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	_add_player_and_follower(root, Vector3(-6.2, 0.1, 11.4), Vector2(-17.5, -13.0), Vector2(17.5, 14.0))
	_save_scene(root, "res://scenes/overworld/AbyssEdgeTown.tscn")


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

	root.add_child(_make_world_env(Color(0.04, 0.06, 0.14), Color(0.11, 0.17, 0.29), Color(0.25, 0.34, 0.52), 0.58, Color(0.11, 0.18, 0.30), 0.0075))

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-46, -28, 0)
	moon.light_color = Color(0.56, 0.74, 1.0)
	moon.light_energy = 0.58
	moon.shadow_enabled = true
	root.add_child(moon)

	var geo := Node3D.new()
	geo.name = "TerrainAndRuins"
	root.add_child(geo)

	var mat_grass := _make_pixel_mat("res://assets/textures/grass_night.png", Vector3(0.5, 0.5, 0.5))
	var mat_dirt := _make_pixel_mat("res://assets/textures/dirt_path.png", Vector3(0.5, 0.5, 0.5))
	var mat_stone := _make_pixel_mat("res://assets/textures/stone_floor.png", Vector3(0.5, 0.5, 0.5))
	mat_stone.uv1_offset = Vector3(0.25, 0.0, 0.0)
	var mat_wall := _make_pixel_mat("res://assets/textures/stone_wall.png", Vector3(0.5, 0.5, 0.5))
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.6, 0.6, 0.6))

	# Forest Meadow ENDS cleanly at z = -20.5 so the Colossal Great Abyss yawns open to the north!
	_add_box_static(geo, "MeadowGround", Vector3(84.0, 0.5, 52.0), Vector3(0.0, -0.25, 5.5), mat_grass)

	# COLOSSAL 3D GREAT ABYSS CHASM + OVERHANGING DELVER GONDOLA LIFT at North Rim (z = -20.5)!
	_add_colossal_abyss_chasm(geo, "GreatAbyssChasm", Vector3(0.0, -0.5, -43.0), 23.0, 30.0, true, -20.5)

	# Perimeter walls (leaving Rim boardwalk open up to cliff rail at z=-22.5)
	for wall_def in [
		["BoundN_L", Vector3(22.0, 4.0, 0.8), Vector3(-14.0, 2.0, -20.2)],
		["BoundN_R", Vector3(22.0, 4.0, 0.8), Vector3(14.0, 2.0, -20.2)],
		["BoundN_GondolaEdge", Vector3(6.2, 1.2, 0.5), Vector3(0.0, 0.6, -23.4)],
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

	# Branching Forest Paths!
	# 1. South Entry Camp + Main North Road to Great Abyss Rim
	_add_box_static(geo, "SouthCampClearing", Vector3(9.5, 0.04, 7.0), Vector3(0.0, 0.01, 15.8), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "MainNorthTrail", Vector3(3.8, 0.04, 34.0), Vector3(0.0, 0.012, -2.5), mat_dirt, Vector3.ZERO, false)
	# Wooden cliff approach boardwalk to the Abyss Rim
	_add_box_static(geo, "AbyssRimBoardwalk", Vector3(7.4, 0.08, 7.6), Vector3(0.0, 0.03, -16.8), mat_wood, Vector3.ZERO, false)
	# 2. West Branch -> Winding Luminous Grove
	_add_box_static(geo, "WestBranchRoad1", Vector3(14.0, 0.04, 3.4), Vector3(-8.5, 0.012, 6.2), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "WestGroveClearing", Vector3(10.5, 0.04, 11.5), Vector3(-16.0, 0.012, 1.5), mat_dirt, Vector3.ZERO, false)
	# 3. East Branch -> Starlight Forest Shrine Terrace
	_add_box_static(geo, "EastBranchRoad", Vector3(10.0, 0.04, 3.6), Vector3(4.5, 0.014, 0.0), mat_stone, Vector3.ZERO, false)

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

	# Dense branching forest pine trees & bushes
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	for tpos in [
		Vector3(-8.5, 0, 17.5), Vector3(-6.2, 0, 12.2), Vector3(7.5, 0, 17.2), Vector3(6.8, 0, 11.5),
		Vector3(-5.8, 0, 2.2), Vector3(-6.5, 0, -4.5), Vector3(-6.0, 0, -10.5),
		Vector3(5.2, 0, -6.5), Vector3(6.5, 0, -11.5), Vector3(13.5, 0, -14.5), Vector3(-13.5, 0, -14.5),
		Vector3(-22.0, 0, 10.5), Vector3(-22.5, 0, 3.0), Vector3(-21.8, 0, -5.5), Vector3(-16.5, 0, -9.5),
		Vector3(16.5, 0, 13.5), Vector3(21.5, 0, 11.5), Vector3(-12.5, 0, 13.2),
	]:
		var t := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.030, 56.0, true)
		t.position = tpos
		foliage.add_child(t)
	for bpos in [
		Vector3(-4.2, 0, 14.2), Vector3(4.4, 0, 14.0), Vector3(-10.5, 0, 8.8),
		Vector3(-12.2, 0, 1.2), Vector3(-3.4, 0, -6.2), Vector3(3.6, 0, -8.5),
	]:
		var b := _make_sprite3d("res://assets/sprites/props/bush.png", 1, 1, 0.026, 14.0, true)
		b.position = bpos
		foliage.add_child(b)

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
# Zone 2: Monumental Abyss Layer 1 — Towering Chasm Interior (40m x 34m!)
# ---------------------------------------------------------------------------

func _build_abyss_layer1_zone() -> void:
	var root := Node3D.new()
	root.name = "AbyssLayer1"
	root.set_script(load("res://scripts/overworld/OverworldZone.gd"))
	root.set("zone_id", "abyss_1")
	root.set("display_name", "深渊第一层 · 翠影浅渊")
	root.set("battle_theme", "abyss")

	root.add_child(_make_world_env(Color(0.02, 0.10, 0.12), Color(0.06, 0.23, 0.24), Color(0.18, 0.48, 0.44), 0.72, Color(0.06, 0.22, 0.23), 0.013))

	var abyss_light := DirectionalLight3D.new()
	abyss_light.name = "AbyssCanopyLight"
	abyss_light.rotation_degrees = Vector3(-56, 20, 0)
	abyss_light.light_color = Color(0.48, 0.96, 0.86)
	abyss_light.light_energy = 0.65
	abyss_light.shadow_enabled = true
	root.add_child(abyss_light)

	var geo := Node3D.new()
	geo.name = "CavernAndTemple"
	root.add_child(geo)

	var mat_floor := _make_pixel_mat("res://assets/textures/abyss_floor.png", Vector3(0.5, 0.5, 0.5))
	var mat_wall := _make_pixel_mat("res://assets/textures/abyss_wall.png", Vector3(0.4, 0.4, 0.4))
	var mat_pillar := _make_pixel_mat("res://assets/textures/stone_pillar.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_block := _make_pixel_mat("res://assets/textures/push_block.png", Vector3(1.0, 1.0, 1.0), false)
	var mat_wood := _make_pixel_mat("res://assets/textures/wood_planks.png", Vector3(0.6, 0.6, 0.6))

	# Floor stops at z = -14.8 where the Layer 2 secondary Abyss chasm drops deeper!
	_add_box_static(geo, "AbyssCavernFloor", Vector3(48.0, 0.5, 36.0), Vector3(0.0, -0.25, 3.2), mat_floor)

	# Towering 18m circular outer Abyss Chasm walls rising high above the player!
	var rim_segs := 16
	for i in range(rim_segs):
		var ang := (float(i) / float(rim_segs)) * TAU
		var sx := sin(ang) * 23.5
		var sz := cos(ang) * 21.5
		_add_box_static(geo, "ToweringChasmWall_%d" % i, Vector3(10.5, 18.0, 2.5), Vector3(sx, 8.5, sz), mat_wall, Vector3(0.0, rad_to_deg(ang), 0.0), false)

	# Descending Volumetric Surface Light Shafts piercing down smoothly without flat floor discs!
	for bdef in [
		[Vector3(-8.2, 12.0, 3.0), Vector3(10, 0, -12), 2.3],
		[Vector3(0.4, 13.0, -2.5), Vector3(8, 0, -8), 2.9],
		[Vector3(8.8, 12.0, 2.0), Vector3(12, 0, -14), 2.1],
	]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = bdef[2] * 0.55
		cyl.bottom_radius = bdef[2] * 1.35
		cyl.height = 38.0
		cyl.radial_segments = 16
		cyl.cap_top = false
		cyl.cap_bottom = false
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.albedo_color = Color(0.28, 0.88, 0.82, 0.068)
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cyl.material = bmat
		beam.mesh = cyl
		beam.position = bdef[0]
		beam.rotation_degrees = bdef[1]
		geo.add_child(beam)

	# Secondary Deep Abyss Layer 2 Chasm visible beyond north boss altar!
	_add_colossal_abyss_chasm(geo, "Layer2ChasmDrop", Vector3(0.0, -0.5, -31.0), 17.0, 24.0, false, -14.8)

	# Walkable perimeter bounds
	for wdef in [
		["BoundN", Vector3(34.0, 4.0, 0.8), Vector3(0.0, 2.0, -14.8)],
		["BoundS", Vector3(34.0, 4.0, 0.8), Vector3(0.0, 2.0, 14.8)],
		["BoundW", Vector3(0.8, 4.0, 32.0), Vector3(-16.5, 2.0, 0.0)],
		["BoundE", Vector3(0.8, 4.0, 32.0), Vector3(16.5, 2.0, 0.0)],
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

	# South Gondola Landing Deck & wide-set side winch posts (placed at flanks so they never obstruct the center camera!)
	_add_box_static(geo, "GondolaLandingDeck", Vector3(7.6, 0.22, 4.4), Vector3(0.0, 0.05, 12.2), mat_wood, Vector3.ZERO, false)
	for cx in [-4.2, 4.2]:
		_add_box_static(geo, "LiftMooringPost_%d" % int(cx * 10), Vector3(0.36, 4.6, 0.36), Vector3(cx, 2.3, 12.6), mat_wood, Vector3.ZERO, false)
		_add_box_static(geo, "LiftSideCable_%d" % int(cx * 10), Vector3(0.09, 18.0, 0.09), Vector3(cx, 11.0, 12.6), mat_wood, Vector3.ZERO, false)

	# Sanctum dividing walls at z = -4.2 (fade transparently via FollowCamera!)
	_add_box_static(geo, "SanctumWallL", Vector3(14.0, 2.6, 0.7), Vector3(-9.0, 1.3, -4.2), mat_wall)
	_add_box_static(geo, "SanctumWallR", Vector3(14.0, 2.6, 0.7), Vector3(9.0, 1.3, -4.2), mat_wall)

	for ppos in [
		Vector3(-11.0, 0, 7.5), Vector3(11.0, 0, 7.5),
		Vector3(-2.4, 0, -3.5), Vector3(2.4, 0, -3.5),
		Vector3(-7.8, 0, -10.5), Vector3(7.8, 0, -10.5),
	]:
		_add_pillar(geo, "AbyssPillar_%d_%d" % [int(ppos.x), int(ppos.z)], ppos, 4.2, mat_pillar, 0.54)

	_add_brazier(geo, "AbyssBrazierL", Vector3(-3.4, 0.0, -5.2), Color(0.32, 0.96, 0.84))
	_add_brazier(geo, "AbyssBrazierR", Vector3(3.4, 0.0, -5.2), Color(0.32, 0.96, 0.84))

	# Vista Zone at North Layer 2 Chasm Rim
	var vistas := Node3D.new()
	vistas.name = "Vistas"
	root.add_child(vistas)
	_add_vista_zone(vistas, "Layer2ChasmVista", Vector3(0.0, 1.0, -12.8), Vector3(12.0, 3.0, 4.4), Vector3(0.0, 10.6, 15.2), Vector3(0.0, -3.6, -9.5), 45.0)

	# Spawns
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)
	_add_spawn(spawns, "surface_lift", Vector3(0.0, 0.1, 10.0))
	_add_spawn(spawns, "campfire_respawn", Vector3(2.4, 0.1, 10.2))

	# Interactables
	var inter := Node3D.new()
	inter.name = "Interactables"
	root.add_child(inter)
	_make_campfire(inter, "AbyssCampfire", Vector3(4.5, 0.02, 10.5), "abyss_campfire")

	# Return Gondola Lift at South Deck
	var rlift := _make_npc(inter, "AbyssReturnLift", "abyss_return_lift", "res://assets/sprites/props/crystal_switch_sheet.png", Vector3(0.0, 0.15, 12.6), 2, 1, 3.0, 1.1)
	var rlbl := Label3D.new()
	rlbl.text = "↑ 乘坐吊台返回森林绝壁"
	rlbl.position = Vector3(0.0, 2.25, 0.0)
	rlbl.font_size = 26
	rlbl.outline_size = 8
	rlbl.modulate = Color(0.45, 0.96, 1.0)
	rlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rlbl.no_depth_test = true
	rlift.add_child(rlbl)

	var clue := _make_npc(inter, "AbyssTempleStele", "abyss_stele", "res://assets/sprites/props/signpost.png", Vector3(-2.8, 0.02, 6.2), 1, 1)
	var cdlg := DialogueData.new()
	cdlg.speaker_name = "浅渊神庙石碑"
	cdlg.lines = PackedStringArray([
		"『双契同辉，祭坛乃开：』",
		"『西侧：将符文石块推至地面压力板（站在石块南侧按 E 向前推动；若推偏可互动旁边的复位石碑）。』",
		"『东侧：触碰共鸣晶柱激活深渊星能。两者皆亮后，秘藏宝箱与中央守层祭坛即刻解封！』"
	])
	clue.set("dialogue", cdlg)

	_make_npc(inter, "ResetAltar", "abyss_reset_altar", "res://assets/sprites/props/signpost.png", Vector3(-9.5, 0.02, 1.0), 1, 1)
	_make_chest(inter, "AbyssSecretChest", "abyss_chest_01", Vector3(6.8, 0.02, -8.2), "res://data/items/mega_potion.tres", 2, "res://data/items/azure_dew.tres", 2)

	var boss_npc := _make_npc(inter, "AbyssalWardenBoss", "boss_abyss_warden_npc", "res://assets/sprites/characters/boss_warden.png", Vector3(0.0, 0.02, -8.8), 8, 1, 5.0, 1.38)
	var bglow := OmniLight3D.new()
	bglow.position = Vector3(0.0, 1.4, 0.3)
	bglow.light_color = Color(0.32, 1.0, 0.80)
	bglow.light_energy = 2.8
	bglow.omni_range = 7.5
	boss_npc.add_child(bglow)

	var stairs2 := _make_npc(inter, "AbyssLayer2Stairs", "abyss_layer2_stairs", "res://assets/sprites/props/crystal_switch_sheet.png", Vector3(0.0, 0.02, -13.2), 2, 1, 3.0, 1.35)
	var s2glow := OmniLight3D.new()
	s2glow.position = Vector3(0.0, 1.3, 0.2)
	s2glow.light_color = Color(0.68, 0.45, 1.0)
	s2glow.light_energy = 3.2
	s2glow.omni_range = 8.0
	stairs2.add_child(s2glow)

	# Puzzles (West PushBlock + Plate, East Crystal, Center BossBarrierGate)
	var puzzles := Node3D.new()
	puzzles.name = "Puzzles"
	root.add_child(puzzles)

	var pb := StaticBody3D.new()
	pb.name = "RunePushBlock"
	pb.position = Vector3(-6.5, 0.0, 1.0)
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
	plate.position = Vector3(-6.5, 0.03, -2.0)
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
	crys.position = Vector3(7.5, 0.02, -0.8)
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

	_add_sealed_gate(puzzles, "BossBarrierGate", Vector3(0.0, 1.3, -4.2), Vector3(3.8, 2.6, 0.6), PackedStringArray(["abyss1_plate_lit", "abyss1_crystal_lit"]), Color(0.24, 0.96, 0.78, 0.82))

	var portals := Node3D.new()
	portals.name = "Portals"
	root.add_child(portals)

	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)
	var cslime := _make_overworld_enemy("CrystalSlimeEnemy", "enemy_abyss_slime_01", "res://data/encounters/encounter_crystal_slime.tres", "res://assets/sprites/monsters/crystal_slime_sheet.png", 4, 1, Vector3(1.2, 0.1, 2.2), [Vector3(-2.6, 0.0, 0.5), Vector3(2.8, 0.0, -0.8)])
	var csglow := OmniLight3D.new()
	csglow.position = Vector3(0.0, 0.65, 0.1)
	csglow.light_color = Color(0.32, 1.0, 0.82)
	csglow.light_energy = 1.6
	csglow.omni_range = 4.5
	cslime.add_child(csglow)
	enemies.add_child(cslime)

	_add_player_and_follower(root, Vector3(0.0, 0.1, 10.0), Vector2(-14.0, -13.5), Vector2(14.0, 13.0))
	_save_scene(root, "res://scenes/overworld/AbyssLayer1.tscn")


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

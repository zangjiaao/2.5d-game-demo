extends SceneTree

const PIXEL_SIZE := 0.025
const FOOT_OFFSET_Y := 26.0 # studio_64: foot_y=58, cell=64 -> +(58-32)=+26px in Y-up 3D


func _initialize() -> void:
	print("=== Building native Godot 4.8 HD-2D scenes ===")
	_ensure_dirs()
	_build_transition_overlay()
	_build_overworld_hud()
	_build_dialogue_box()
	_build_battle_hud()
	_build_damage_popup()
	_build_battle_unit()
	_build_battle_arena()
	_build_overworld()
	_build_game_root()
	print("=== All scenes saved successfully ===")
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


func _make_world_env() -> WorldEnvironment:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.06, 0.14)
	sky_mat.sky_horizon_color = Color(0.11, 0.16, 0.28)
	sky_mat.ground_bottom_color = Color(0.04, 0.05, 0.09)
	sky_mat.ground_horizon_color = Color(0.09, 0.12, 0.21)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.32, 0.50)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.17, 0.30)
	env.fog_density = 0.012
	we.environment = env
	return we


func _make_dof_attributes(far_dist: float = 20.0, far_amt: float = 0.08) -> CameraAttributesPractical:
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = far_dist
	attr.dof_blur_far_transition = 8.0
	attr.dof_blur_amount = far_amt
	return attr


func _make_ember_particles() -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "EmberParticles"
	gp.amount = 18
	gp.lifetime = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0.0, 0.35, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.15
	pm.color = Color(1.0, 0.72, 0.25, 0.95)
	gp.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.78, 0.30, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.58, 0.15)
	mat.emission_energy_multiplier = 2.2
	quad.material = mat
	gp.draw_pass_1 = quad
	return gp


func _add_box_static(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, with_collision: bool = true) -> Node3D:
	var root: Node3D
	if with_collision:
		root = StaticBody3D.new()
	else:
		root = Node3D.new()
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


func _add_pillar(parent: Node3D, node_name: String, pos: Vector3, height: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos + Vector3(0.0, height * 0.5, 0.0)
	parent.add_child(body)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.48
	cm.height = height
	cm.radial_segments = 10
	cm.material = mat
	mi.mesh = cm
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var shape := CylinderShape3D.new()
	shape.radius = 0.48
	shape.height = height
	cs.shape = shape
	body.add_child(cs)


func _add_brazier(parent: Node3D, node_name: String, pos: Vector3) -> void:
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
	light.light_color = Color(1.0, 0.62, 0.24)
	light.light_energy = 2.6
	light.omni_range = 7.5
	light.shadow_enabled = true
	light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	light.set("base_energy", 2.6)
	light.set("flicker_amplitude", 0.45)
	root.add_child(light)

	var emb := _make_ember_particles()
	emb.position = Vector3(0.0, 0.85, 0.0)
	emb.amount = 10
	root.add_child(emb)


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
	panel.position = Vector2(20, 18)
	panel.custom_minimum_size = Vector2(310, 102)
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.text = "流浪剑士   Lv.1"
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72))
	vbox.add_child(name_lbl)

	for row_def in [["HpRow", "HP", "HpBar", "HpValue"], ["MpRow", "MP", "MpBar", "MpValue"]]:
		var row := HBoxContainer.new()
		row.name = row_def[0]
		row.add_theme_constant_override("separation", 8)
		vbox.add_child(row)

		var tag := Label.new()
		tag.text = row_def[1]
		tag.custom_minimum_size = Vector2(28, 0)
		tag.add_theme_font_size_override("font_size", 14)
		row.add_child(tag)

		var bar := ProgressBar.new()
		bar.name = row_def[2]
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(160, 16)
		row.add_child(bar)

		var val := Label.new()
		val.name = row_def[3]
		val.text = "80 / 80"
		val.custom_minimum_size = Vector2(68, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 14)
		row.add_child(val)

	var hint := PanelContainer.new()
	hint.name = "HintPanel"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -360
	hint.offset_top = -54
	hint.offset_right = -18
	hint.offset_bottom = -16
	root.add_child(hint)

	var hlbl := Label.new()
	hlbl.text = "WASD / 方向键移动   |   E / 空格 交互对话"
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
	spk.text = "◆ 守火老学者"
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
	prompt.text = "▼ 按 [E / Enter / Space] 继续"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.add_theme_color_override("font_color", Color(0.82, 0.78, 0.62))
	vbox.add_child(prompt)

	_save_scene(root, "res://scenes/ui/DialogueBox.tscn")


func _build_battle_hud() -> void:
	var root := Control.new()
	root.name = "BattleHud"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.set_script(load("res://scripts/ui/BattleHud.gd"))

	# Top turn order bar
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
	turn_lbl.text = "回合 1  行动顺位"
	turn_lbl.add_theme_font_size_override("font_size", 16)
	turn_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65))
	turn_panel.add_child(turn_lbl)

	# Action banner
	var banner := PanelContainer.new()
	banner.name = "BannerPanel"
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_left = 180
	banner.offset_right = -180
	banner.offset_top = 64
	banner.offset_bottom = 110
	root.add_child(banner)

	var banner_lbl := Label.new()
	banner_lbl.name = "BannerLabel"
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_lbl.add_theme_font_size_override("font_size", 18)
	banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	banner.add_child(banner_lbl)

	# Bottom row: hero panel + 2x2 command grid
	var bottom := HBoxContainer.new()
	bottom.name = "BottomRow"
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 24
	bottom.offset_right = -24
	bottom.offset_top = -152
	bottom.offset_bottom = -18
	bottom.add_theme_constant_override("separation", 18)
	root.add_child(bottom)

	var hero_panel := PanelContainer.new()
	hero_panel.name = "HeroStatusPanel"
	hero_panel.custom_minimum_size = Vector2(360, 0)
	bottom.add_child(hero_panel)

	var hv := VBoxContainer.new()
	hv.name = "VBox"
	hv.add_theme_constant_override("separation", 8)
	hero_panel.add_child(hv)

	var hname := Label.new()
	hname.name = "HeroName"
	hname.text = "流浪剑士  Lv.1"
	hname.add_theme_font_size_override("font_size", 19)
	hname.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	hv.add_child(hname)

	for rdef in [["HpRow", "HP", "HpBar", "HpVal"], ["MpRow", "MP", "MpBar", "MpVal"]]:
		var r := HBoxContainer.new()
		r.name = rdef[0]
		r.add_theme_constant_override("separation", 8)
		hv.add_child(r)

		var t := Label.new()
		t.text = rdef[1]
		t.custom_minimum_size = Vector2(30, 0)
		r.add_child(t)

		var bar := ProgressBar.new()
		bar.name = rdef[2]
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(180, 18)
		r.add_child(bar)

		var v := Label.new()
		v.name = rdef[3]
		v.custom_minimum_size = Vector2(72, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(v)

	var cmd_panel := PanelContainer.new()
	cmd_panel.name = "CommandPanel"
	cmd_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(cmd_panel)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	cmd_panel.add_child(grid)

	for bdef in [["AttackBtn", "⚔  攻击"], ["SkillBtn", "✦  技能"], ["DefendBtn", "⛨  防御 (+3 MP)"], ["ItemBtn", "✚  道具"]]:
		var btn := Button.new()
		btn.name = bdef[0]
		btn.text = bdef[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(btn)

	# SubMenu panel (skills / items / targets)
	var sub := PanelContainer.new()
	sub.name = "SubMenuPanel"
	sub.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sub.offset_left = -640
	sub.offset_right = -24
	sub.offset_top = -395
	sub.offset_bottom = -164
	root.add_child(sub)

	var sv := VBoxContainer.new()
	sv.name = "VBox"
	sv.add_theme_constant_override("separation", 8)
	sub.add_child(sv)

	var stitle := Label.new()
	stitle.name = "SubTitle"
	stitle.text = "◆ 选择"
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

	# Victory Modal
	var vic := PanelContainer.new()
	vic.name = "VictoryPanel"
	vic.set_anchors_preset(Control.PRESET_CENTER)
	vic.offset_left = -260
	vic.offset_right = 260
	vic.offset_top = -130
	vic.offset_bottom = 130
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
	vtxt.add_theme_font_size_override("font_size", 18)
	vv.add_child(vtxt)

	var vbtn := Button.new()
	vbtn.name = "ContinueBtn"
	vbtn.text = "返回遗迹探索 [Enter]"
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

	root.add_child(_make_world_env())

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

	_add_brazier(env_root, "BrazierL", Vector3(-3.6, 0.0, -2.4))
	_add_brazier(env_root, "BrazierR", Vector3(3.6, 0.0, -2.4))

	# Silhouette pines in background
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

	var hud := (load("res://scenes/ui/BattleHud.tscn") as PackedScene).instantiate()
	hud_layer.add_child(hud)

	_save_scene(root, "res://scenes/battle/BattleArena.tscn")


# ---------------------------------------------------------------------------
# Overworld HD-2D Ruins Camp Scene
# ---------------------------------------------------------------------------

func _make_interact_trigger(radius: float = 1.35) -> Area3D:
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


func _make_prompt_icon() -> Sprite3D:
	var icon := _make_sprite3d("res://assets/sprites/props/icon_interact.png", 1, 1, 0.020, 0.0, false)
	icon.name = "PromptIcon"
	icon.position = Vector3(0.0, 1.95, 0.0)
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.visible = false
	return icon


func _build_overworld() -> void:
	var root := Node3D.new()
	root.name = "RuinsCampOverworld"
	root.set_script(load("res://scripts/overworld/RuinsCampOverworld.gd"))

	root.add_child(_make_world_env())

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-48, -28, 0)
	moon.light_color = Color(0.54, 0.71, 1.0)
	moon.light_energy = 0.55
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

	# Wide visual meadow ground (48 x 40) so screen edges never expose void/sky
	_add_box_static(geo, "MeadowGround", Vector3(48.0, 0.5, 40.0), Vector3(0.0, -0.25, 2.0), mat_grass)

	# Perimeter invisible walls so player stays cleanly inside the diorama
	for wall_def in [
		["BoundN", Vector3(28.0, 4.0, 0.8), Vector3(0.0, 2.0, -10.8)],
		["BoundS", Vector3(28.0, 4.0, 0.8), Vector3(0.0, 2.0, 10.8)],
		["BoundW", Vector3(0.8, 4.0, 22.0), Vector3(-13.2, 2.0, 0.0)],
		["BoundE", Vector3(0.8, 4.0, 22.0), Vector3(13.2, 2.0, 0.0)],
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

	# South Campfire clearing & flagstone path north (slight visual decals slightly above y=0)
	_add_box_static(geo, "CampClearing", Vector3(9.0, 0.04, 6.4), Vector3(0.0, 0.01, 6.2), mat_dirt, Vector3.ZERO, false)
	_add_box_static(geo, "NorthStonePath", Vector3(3.4, 0.05, 7.6), Vector3(0.0, 0.015, 0.6), mat_stone, Vector3.ZERO, false)

	# Camp log seats
	_add_box_static(geo, "CampLogL", Vector3(1.8, 0.34, 0.42), Vector3(-2.4, 0.17, 6.9), mat_wood, Vector3(0, 18, 0))
	_add_box_static(geo, "CampLogR", Vector3(1.8, 0.34, 0.42), Vector3(2.4, 0.17, 6.9), mat_wood, Vector3(0, -16, 0))

	# Elevated North Ruins Terrace (y = +1.2)
	_add_box_static(geo, "RuinsTerrace", Vector3(15.5, 1.2, 7.4), Vector3(0.0, 0.6, -7.0), mat_stone)
	# Retaining stone trim along front lip (left & right of stairs)
	_add_box_static(geo, "TerraceFrontWallL", Vector3(5.6, 1.35, 0.55), Vector3(-4.95, 0.675, -3.25), mat_wall)
	_add_box_static(geo, "TerraceFrontWallR", Vector3(5.6, 1.35, 0.55), Vector3(4.95, 0.675, -3.25), mat_wall)

	# Smooth walkable stone ramp seamlessly bridging y=0 (z=-0.8) to y=1.20 (z=-3.45)
	# Top surface equation: y(z) = 1.22 - (z + 3.40) * tan(24.5 deg) -> y(-3.30) = 1.174, y(-3.40) = 1.22, y(-0.73) = 0.0
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "StairsRampCollider"
	var ramp_angle := deg_to_rad(24.5)
	var ramp_len := 3.1
	var ramp_thick := 0.30
	# Place top surface center at (0, 0.61, -2.06) so top face goes cleanly from y=0 to y=1.22 into terrace
	var top_center := Vector3(0.0, 0.61, -2.06)
	var top_normal := Vector3(0.0, cos(ramp_angle), sin(ramp_angle))
	ramp_body.position = top_center - top_normal * (ramp_thick * 0.5)
	ramp_body.rotation = Vector3(ramp_angle, 0.0, 0.0)
	var ramp_cs := CollisionShape3D.new()
	var ramp_sh := BoxShape3D.new()
	ramp_sh.size = Vector3(4.2, ramp_thick, ramp_len)
	ramp_cs.shape = ramp_sh
	ramp_body.add_child(ramp_cs)
	geo.add_child(ramp_body)

	for s in range(6):
		var step_h := 0.2 * (s + 1)
		var step_z := -1.15 - s * 0.40
		_add_box_static(geo, "StairVisual_%d" % s, Vector3(4.2, step_h, 0.44), Vector3(0.0, step_h * 0.5, step_z), mat_stone, Vector3.ZERO, false)

	# Back ruins walls & ancient columns on terrace
	_add_box_static(geo, "RuinsBackWallL", Vector3(5.2, 2.3, 0.65), Vector3(-4.8, 2.35, -10.2), mat_wall)
	_add_box_static(geo, "RuinsBackWallR", Vector3(5.2, 1.8, 0.65), Vector3(4.8, 2.1, -10.2), mat_wall)
	_add_box_static(geo, "RuinsAltarBase", Vector3(3.2, 0.24, 2.2), Vector3(0.0, 1.32, -9.2), mat_stone, Vector3.ZERO, false)

	_add_pillar(geo, "PillarNW", Vector3(-6.2, 1.2, -9.4), 3.6, mat_pillar)
	_add_pillar(geo, "PillarNE", Vector3(6.2, 1.2, -9.4), 2.4, mat_pillar)
	_add_pillar(geo, "PillarSW", Vector3(-6.2, 1.2, -4.4), 2.2, mat_pillar)
	_add_pillar(geo, "PillarSE", Vector3(6.2, 1.2, -4.4), 3.2, mat_pillar)
	_add_pillar(geo, "PillarGateL", Vector3(-2.4, 1.2, -3.7), 2.8, mat_pillar)
	_add_pillar(geo, "PillarGateR", Vector3(2.4, 1.2, -3.7), 1.9, mat_pillar)

	# Braziers on ruins terrace
	_add_brazier(geo, "RuinsBrazierL", Vector3(-3.3, 1.2, -4.3))
	_add_brazier(geo, "RuinsBrazierR", Vector3(3.3, 1.2, -4.3))

	# 2.5D Foliage framing (pines & bushes)
	var foliage := Node3D.new()
	foliage.name = "Foliage"
	root.add_child(foliage)
	var tree_positions := [
		Vector3(-9.5, 0.0, 8.2), Vector3(-7.4, 0.0, 6.2), Vector3(-10.2, 0.0, 2.8),
		Vector3(-8.2, 0.0, 0.4), Vector3(-10.5, 0.0, -3.5), Vector3(-9.6, 0.0, -8.0),
		Vector3(9.4, 0.0, 8.0), Vector3(7.6, 0.0, 5.8), Vector3(10.0, 0.0, 2.2),
		Vector3(8.3, 0.0, -0.5), Vector3(10.4, 0.0, -4.2), Vector3(9.8, 0.0, -8.5),
		Vector3(-5.0, 0.0, 9.6), Vector3(5.2, 0.0, 9.4),
	]
	for i in range(tree_positions.size()):
		var t := _make_sprite3d("res://assets/sprites/props/pine_tree.png", 1, 1, 0.028, 56.0, true)
		t.name = "Pine_%d" % i
		t.position = tree_positions[i]
		foliage.add_child(t)

	var bush_positions := [
		Vector3(-4.5, 0.0, 7.6), Vector3(4.6, 0.0, 7.2), Vector3(-3.5, 0.0, 2.6),
		Vector3(3.4, 0.0, 2.0), Vector3(-4.2, 0.0, -1.4), Vector3(4.1, 0.0, -1.2),
	]
	for i in range(bush_positions.size()):
		var b := _make_sprite3d("res://assets/sprites/props/bush.png", 1, 1, 0.026, 14.0, true)
		b.name = "Bush_%d" % i
		b.position = bush_positions[i]
		foliage.add_child(b)

	# Interactables root
	var inter_root := Node3D.new()
	inter_root.name = "Interactables"
	root.add_child(inter_root)

	# 1. Central Campfire (heal + dialogue)
	var campfire := Node3D.new()
	campfire.name = "Campfire"
	campfire.position = Vector3(0.0, 0.02, 5.8)
	campfire.set_script(load("res://scripts/overworld/Interactable.gd"))
	campfire.set("kind", OverworldInteractable.Kind.CAMPFIRE)
	campfire.set("interact_id", "camp_fire")
	campfire.set("dialogue", load("res://data/dialogues/campfire_rest.tres"))
	campfire.set("animate_sprite", true)
	campfire.set("anim_fps", 7.5)
	inter_root.add_child(campfire)

	var cf_sp := _make_sprite3d("res://assets/sprites/props/campfire_sheet.png", 4, 1, PIXEL_SIZE, FOOT_OFFSET_Y, false)
	cf_sp.name = "Sprite3D"
	campfire.add_child(cf_sp)
	campfire.add_child(_make_prompt_icon())
	campfire.add_child(_make_interact_trigger(1.75))

	var cf_light := OmniLight3D.new()
	cf_light.name = "CampfireLight"
	cf_light.position = Vector3(0.0, 1.0, 0.15)
	cf_light.light_color = Color(1.0, 0.64, 0.26)
	cf_light.light_energy = 3.8
	cf_light.omni_range = 10.5
	cf_light.shadow_enabled = true
	cf_light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	cf_light.set("base_energy", 3.8)
	cf_light.set("flicker_amplitude", 0.6)
	campfire.add_child(cf_light)

	var cf_emb := _make_ember_particles()
	cf_emb.position = Vector3(0.0, 0.45, 0.0)
	campfire.add_child(cf_emb)

	# 2. Campfire Elder NPC (nb3 generated!)
	var elder := Node3D.new()
	elder.name = "CampfireElder"
	elder.position = Vector3(-2.0, 0.02, 5.1)
	elder.set_script(load("res://scripts/overworld/Interactable.gd"))
	elder.set("kind", OverworldInteractable.Kind.DIALOGUE)
	elder.set("interact_id", "npc_elder")
	elder.set("dialogue", load("res://data/dialogues/elder_intro.tres"))
	elder.set("animate_sprite", true)
	elder.set("anim_fps", 5.5)
	inter_root.add_child(elder)

	var elder_sp := _make_sprite3d("res://assets/sprites/characters/elder_idle.png", 8, 1, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	elder_sp.name = "Sprite3D"
	elder.add_child(elder_sp)
	elder.add_child(_make_prompt_icon())
	elder.add_child(_make_interact_trigger(1.55))

	# 3. Signpost
	var sign := Node3D.new()
	sign.name = "TrailSignpost"
	sign.position = Vector3(2.2, 0.02, 3.6)
	sign.set_script(load("res://scripts/overworld/Interactable.gd"))
	sign.set("kind", OverworldInteractable.Kind.DIALOGUE)
	sign.set("interact_id", "sign_ruins")
	sign.set("dialogue", load("res://data/dialogues/signpost_ruins.tres"))
	inter_root.add_child(sign)

	var sign_sp := _make_sprite3d("res://assets/sprites/props/signpost.png", 1, 1, PIXEL_SIZE, 26.0, true)
	sign_sp.name = "Sprite3D"
	sign.add_child(sign_sp)
	sign.add_child(_make_prompt_icon())
	sign.add_child(_make_interact_trigger(1.4))

	# 4. Ruins Treasure Chest
	var chest := Node3D.new()
	chest.name = "RuinsChest"
	chest.position = Vector3(0.0, 1.44, -9.2)
	chest.set_script(load("res://scripts/overworld/Interactable.gd"))
	chest.set("kind", OverworldInteractable.Kind.CHEST)
	chest.set("interact_id", "ruins_chest_01")
	chest.set("chest_item_1", load("res://data/items/herb_potion.tres"))
	chest.set("chest_count_1", 2)
	chest.set("chest_item_2", load("res://data/items/azure_dew.tres"))
	chest.set("chest_count_2", 1)
	inter_root.add_child(chest)

	var chest_sp := _make_sprite3d("res://assets/sprites/props/chest_sheet.png", 2, 1, PIXEL_SIZE, FOOT_OFFSET_Y, true)
	chest_sp.name = "Sprite3D"
	chest.add_child(chest_sp)
	chest.add_child(_make_prompt_icon())
	chest.add_child(_make_interact_trigger(1.55))

	# Player (spawn slightly south-right of campfire so both Hero and Campfire read cleanly)
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0.8, 0.1, 8.1)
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
	isph.radius = 0.9
	ics.shape = isph
	ics.position = Vector3(0.0, 0.6, 0.0)
	iarea.add_child(ics)
	player.add_child(iarea)

	# Overworld Camera
	var cam := Camera3D.new()
	cam.name = "OverworldCamera"
	cam.fov = 35.0
	cam.current = true
	cam.attributes = _make_dof_attributes(21.0, 0.08)
	cam.set_script(load("res://scripts/overworld/FollowCamera.gd"))
	cam.set("target_path", NodePath("../Player"))
	root.add_child(cam)

	# Patrolling Visible Enemies
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	root.add_child(enemies)

	# Enemy 1: Luminous Slime on forest stone path
	var slime := _make_overworld_enemy(
		"SlimeEnemy",
		"enemy_slime_01",
		"res://data/encounters/encounter_slime.tres",
		"res://assets/sprites/monsters/slime_sheet.png",
		4, 1,
		Vector3(0.4, 0.1, 0.6),
		[Vector3(-2.6, 0.0, 0.2), Vector3(2.6, 0.0, -0.3)]
	)
	var slime_glow := OmniLight3D.new()
	slime_glow.name = "BiolumLight"
	slime_glow.position = Vector3(0.0, 0.65, 0.1)
	slime_glow.light_color = Color(0.28, 0.88, 0.95)
	slime_glow.light_energy = 1.4
	slime_glow.omni_range = 4.2
	slime.add_child(slime_glow)
	enemies.add_child(slime)

	# Enemy 2: Ruins Skeleton patrolling upper terrace
	var skel := _make_overworld_enemy(
		"SkeletonEnemy",
		"enemy_skeleton_01",
		"res://data/encounters/encounter_skeleton.tres",
		"res://assets/sprites/characters/skeleton_walk.png",
		8, 4,
		Vector3(0.0, 1.3, -6.4),
		[Vector3(-3.4, 0.0, 0.2), Vector3(3.4, 0.0, -0.4)]
	)
	enemies.add_child(skel)

	_save_scene(root, "res://scenes/overworld/RuinsCampOverworld.tscn")


func _make_overworld_enemy(node_name: String, eid: String, enc_path: String, tex_path: String, hf: int, vf: int, pos: Vector3, patrol: Array[Vector3]) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.name = node_name
	enemy.position = pos
	enemy.set_script(load("res://scripts/overworld/OverworldEnemy.gd"))
	enemy.set("enemy_id", eid)
	enemy.set("encounter", load(enc_path))
	enemy.set("patrol_offsets", patrol)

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
# Main GameRoot Scene
# ---------------------------------------------------------------------------

func _build_game_root() -> void:
	var root := Node.new()
	root.name = "GameRoot"
	root.set_script(load("res://scripts/core/GameRoot.gd"))
	root.set("hero_data", load("res://data/combatants/hero.tres"))
	root.set("starting_potion", load("res://data/items/herb_potion.tres"))
	root.set("starting_dew", load("res://data/items/azure_dew.tres"))
	root.set("battle_arena_scene", load("res://scenes/battle/BattleArena.tscn"))

	var ow := (load("res://scenes/overworld/RuinsCampOverworld.tscn") as PackedScene).instantiate()
	root.add_child(ow)

	var bholder := Node.new()
	bholder.name = "BattleHolder"
	root.add_child(bholder)

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UiLayer"
	ui_layer.layer = 5
	root.add_child(ui_layer)

	ui_layer.add_child((load("res://scenes/ui/OverworldHud.tscn") as PackedScene).instantiate())
	ui_layer.add_child((load("res://scenes/ui/DialogueBox.tscn") as PackedScene).instantiate())

	# Game Over Panel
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
	gsub.text = "你在遗迹的夜色中力竭倒下，远方营地的篝火仍在等待。"
	gsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(gsub)

	var rbtn := Button.new()
	rbtn.name = "RespawnBtn"
	rbtn.text = "在篝火处苏醒（恢复满状态）"
	gv.add_child(rbtn)

	root.add_child((load("res://scenes/main/TransitionOverlay.tscn") as PackedScene).instantiate())

	_save_scene(root, "res://scenes/main/GameRoot.tscn")

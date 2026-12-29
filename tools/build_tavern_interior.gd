extends SceneTree
## Standalone builder for the Octopath Traveler II Dual-Floor Hero Tavern Interior (Scheme C)!
## Builds res://scenes/overworld/BeautyCornerTavernInterior.tscn with:
##   - Seamless zero-cutscene continuous East staircase (Floor 1 Y=0.0 <-> Floor 2 Y=3.20m)
##   - Dynamic 4x4 Bayer floor visibility (FloorVisibilityController) + GPU-safe single-floor shadow lighting
##   - Exterior-aligned North-East Hearth Fireplace & 2F Chimney Stack continuation
##   - Two complete 2F Guest Rooms + Stairwell Overlook Banister + Walkable Exterior East Wooden Balcony
##   - Synced outdoor weather with live swaying pine, spinning windmill & balcony rain outside!
##
## Run headless:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/build_tavern_interior.gd

const PIXEL_SIZE := 0.025
const FOOT_OFFSET_Y := 26.0
const F2_Y := 3.20


func _initialize() -> void:
	print("=== Building Dual-Floor Octopath II Hero Tavern Interior (Scheme C) ===")
	_build_interior()
	print("=== Saved res://scenes/overworld/BeautyCornerTavernInterior.tscn ===")
	quit(0)


func _set_owners(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path.is_empty():
			_set_owners(child, root)


func _add_glb(parent: Node3D, node_name: String, path: String, pos: Vector3, rot_y_deg: float = 0.0, scale_f: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(holder)
	var packed := load(path) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		inst.name = "MeshGLB"
		inst.scale = Vector3(scale_f, scale_f, scale_f)
		holder.add_child(inst)
	else:
		push_warning("Missing GLB: " + path)
	return holder


func _add_box_col(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)


func _add_convex_ramp_col(parent: Node3D, node_name: String, x0: float, x1: float, z_bot: float, y_bot: float, z_top: float, y_top: float, thickness: float = 0.45) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([
		Vector3(x0, y_bot, z_bot),
		Vector3(x1, y_bot, z_bot),
		Vector3(x0, y_top, z_top),
		Vector3(x1, y_top, z_top),
		Vector3(x0, y_bot - thickness, z_bot),
		Vector3(x1, y_bot - thickness, z_bot),
		Vector3(x0, y_top - thickness, z_top),
		Vector3(x1, y_top - thickness, z_top),
	])
	cs.shape = hull
	sb.add_child(cs)
	parent.add_child(sb)


func _make_sprite3d(tex_path: String, hframes: int, vframes: int, shaded: bool = true, px_size: float = PIXEL_SIZE) -> Sprite3D:
	var sp := Sprite3D.new()
	if ResourceLoader.exists(tex_path):
		sp.texture = load(tex_path)
	sp.hframes = hframes
	sp.vframes = vframes
	sp.pixel_size = px_size
	sp.offset = Vector2(0.0, FOOT_OFFSET_Y)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = shaded
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return sp


func _make_contact_shadow(rx: float = 0.44, rz: float = 0.28) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2(rx * 2.0, rz * 2.0)
	qm.orientation = PlaneMesh.FACE_Y
	var smat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float a = smoothstep(1.0, 0.14, length(d)) * 0.54;
	ALBEDO = vec3(0.05, 0.04, 0.07);
	ALPHA = a;
}
"""
	smat.shader = sh
	qm.material = smat
	mi.mesh = qm
	mi.position = Vector3(0.0, 0.036, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_embers(pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "HearthEmbers"
	gp.position = pos
	gp.amount = 20
	gp.lifetime = 2.0
	gp.preprocess = 1.5
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.50, 0.12, 0.22)
	pm.direction = Vector3(0.0, 1.0, 0.08)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.42
	pm.initial_velocity_max = 0.88
	pm.gravity = Vector3(0.0, 0.16, 0.0)
	pm.scale_min = 0.65
	pm.scale_max = 1.30
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.075, 0.075)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("base_color", Color(1.0, 0.62, 0.18, 0.92))
	smat.set_shader_parameter("core_brightness", 2.6)
	smat.set_shader_parameter("softness", 2.0)
	qm.material = smat
	gp.draw_pass_1 = qm
	return gp


func _make_dust(pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "WarmDustMotes"
	gp.position = pos
	gp.amount = 30
	gp.lifetime = 5.5
	gp.preprocess = 3.2
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(5.6, 2.4, 3.8)
	pm.direction = Vector3(0.28, 0.15, 0.12)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.06
	pm.initial_velocity_max = 0.16
	pm.gravity = Vector3(0.0, 0.015, 0.0)
	pm.scale_min = 0.65
	pm.scale_max = 1.25
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.066, 0.066)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("base_color", Color(1.0, 0.88, 0.62, 0.52))
	smat.set_shader_parameter("core_brightness", 1.70)
	smat.set_shader_parameter("softness", 2.2)
	qm.material = smat
	gp.draw_pass_1 = qm
	return gp


func _make_balcony_rain(pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "BalconyRain"
	gp.position = pos
	gp.amount = 110
	gp.lifetime = 0.68
	gp.preprocess = 0.6
	gp.emitting = false
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.4, 0.8, 4.4)
	pm.direction = Vector3(0.24, -1.0, 0.08).normalized()
	pm.spread = 2.0
	pm.initial_velocity_min = 12.5
	pm.initial_velocity_max = 15.5
	pm.gravity = Vector3(0.0, -3.5, 0.0)
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.024, 0.62)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.76, 0.88, 1.0, 0.44)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = rmat
	gp.draw_pass_1 = qm
	return gp


func _add_npc(parent: Node3D, node_name: String, tex: String, hf: int, vf: int, frame: int, pos: Vector3, is_f2: bool = false) -> Node3D:
	var npc := Node3D.new()
	npc.name = node_name
	npc.position = pos
	if is_f2:
		npc.add_to_group("floor2_npc")
	parent.add_child(npc)
	var sp := _make_sprite3d(tex, hf, vf, true)
	sp.frame = frame
	npc.add_child(sp)
	npc.add_child(_make_contact_shadow(0.44, 0.28))
	return npc


func _build_interior() -> void:
	var root := Node3D.new()
	root.name = "BeautyCornerTavernInterior"
	root.set_script(load("res://scripts/overworld/TavernInteriorPolish.gd"))

	# =========================================================================
	# 1. OCTOPATH II COZY STAGE-BOX ENVIRONMENT
	# =========================================================================
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.032, 0.028, 0.044)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.31, 0.46)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.10
	env.tonemap_white = 4.5
	env.ssao_enabled = true
	env.ssao_radius = 0.68
	env.ssao_intensity = 1.95
	env.ssao_power = 1.55
	env.glow_enabled = true
	env.glow_intensity = 0.64
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	we.environment = env
	root.add_child(we)

	var win_dir := DirectionalLight3D.new()
	win_dir.name = "OctopathGoldenSun"
	win_dir.rotation_degrees = Vector3(-42.0, -64.0, 0.0)
	win_dir.light_color = Color(1.0, 0.84, 0.56)
	win_dir.light_energy = 0.40
	win_dir.shadow_enabled = true
	win_dir.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	win_dir.directional_shadow_max_distance = 34.0
	win_dir.shadow_blur = 1.4
	root.add_child(win_dir)

	# =========================================================================
	# 2. DUAL-FLOOR ARCHITECTURE HIERARCHY (Floor1 / Floor2 / Staircase)
	# =========================================================================
	var arch := Node3D.new()
	arch.name = "Architecture"
	root.add_child(arch)

	# --- Floor 1: Ground Floor Hall (NE Fireplace + NW Bar + 1F Cast) ---
	var f1 := Node3D.new()
	f1.name = "Floor1"
	arch.add_child(f1)
	_add_glb(f1, "TavernFloor1Mesh", "res://assets/models/beauty_corner/SM_BC_TavernFloor1.glb", Vector3.ZERO)

	# Animated flickering hearth flame at North-East Fireplace (Blender X=+2.85, Y=+4.45 -> Godot Z=-4.45!)
	var flame := _make_sprite3d("res://assets/sprites/props/campfire_sheet.png", 4, 1, false, 0.025)
	flame.name = "HearthFlameSprite"
	flame.position = Vector3(2.85, 0.14, -4.32)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f1.add_child(flame)
	f1.add_child(_make_embers(Vector3(2.85, 0.62, -4.32)))

	# Floor 1 NPCs (aligned with NW Bar & NE Fireplace!)
	_add_npc(f1, "TavernBarkeep",   "res://assets/sprites/characters/npc_villager.png", 8, 1, 0, Vector3(-4.05, 0.02, -3.22), false)
	_add_npc(f1, "UncleBarkHearth", "res://assets/sprites/characters/npc_bark.png",     8, 1, 0, Vector3( 2.85, 0.02, -2.35), false)
	_add_npc(f1, "NoaByHearth",     "res://assets/sprites/characters/eira_walk.png",    8, 4, 0, Vector3( 1.25, 0.02, -1.65), false)
	_add_npc(f1, "DelverPatron",    "res://assets/sprites/characters/npc_guild.png",    8, 1, 0, Vector3(-5.15, 0.02, -0.35), false)

	# --- Always-Visible Continuous Staircase (1F <-> 2F) ---
	var stair := Node3D.new()
	stair.name = "Staircase"
	arch.add_child(stair)
	_add_glb(stair, "TavernStaircaseMesh", "res://assets/models/beauty_corner/SM_BC_TavernStaircase.glb", Vector3.ZERO)

	# --- Floor 2: Complete Guest Rooms, Corridor, Stairwell Overlook & East Exterior Balcony ---
	var f2 := Node3D.new()
	f2.name = "Floor2"
	arch.add_child(f2)
	_add_glb(f2, "TavernFloor2Mesh", "res://assets/models/beauty_corner/SM_BC_TavernFloor2.glb", Vector3.ZERO)
	_add_glb(f2, "EastBalcony",      "res://assets/models/beauty_corner/SM_BC_TavernBalcony.glb", Vector3.ZERO)
	# Upstairs guest NPC relaxing in West Adventurer Suite!
	_add_npc(f2, "InnGuestApothecary", "res://assets/sprites/characters/npc_apothecary.png", 8, 1, 0, Vector3(-3.65, F2_Y + 0.02, -3.15), true)

	root.add_child(_make_dust(Vector3(-0.4, 2.2, 0.0)))

	# =========================================================================
	# 3. EXTERIOR EAST BALCONY VISTA (Swaying Pine, Spinning Windmill & Rain!)
	# =========================================================================
	var vista := Node3D.new()
	vista.name = "ExteriorVista"
	root.add_child(vista)
	_add_glb(vista, "OutsidePine1", "res://assets/models/kits/shared/SM_Shared_PineTree.glb", Vector3(12.2, -0.4, 0.4), 18.0, 1.18)
	_add_glb(vista, "OutsidePine2", "res://assets/models/kits/shared/SM_Shared_PineTree.glb", Vector3(11.6, 0.0, -3.8), -32.0, 1.05)
	var wm := _add_glb(vista, "OutsideWindmill", "res://assets/models/kits/orth/SM_Orth_Windmill.glb", Vector3(14.0, -0.8, -4.6), -26.0, 0.78)
	wm.set_script(load("res://scripts/overworld/WindmillRotorSpin.gd"))
	vista.add_child(_make_balcony_rain(Vector3(10.8, F2_Y + 4.8, 1.8)))

	# =========================================================================
	# 4. GPU-SAFE LAYERED PRACTICAL LIGHTING (Only Active Floor Casts Omni Shadow!)
	# =========================================================================
	var lights := Node3D.new()
	lights.name = "PracticalLights"
	root.add_child(lights)

	var f1_lights := Node3D.new()
	f1_lights.name = "Floor1Lights"
	lights.add_child(f1_lights)

	# (1F-a) Roaring NE Fireplace firelight (primary F1 shadow light!)
	var hearth_l := OmniLight3D.new()
	hearth_l.name = "HearthFireLight"
	hearth_l.position = Vector3(2.85, 1.15, -3.55)
	hearth_l.light_color = Color(1.0, 0.56, 0.18)
	hearth_l.light_energy = 4.6
	hearth_l.omni_range = 10.0
	hearth_l.omni_attenuation = 1.35
	hearth_l.shadow_enabled = true
	hearth_l.shadow_blur = 1.8
	hearth_l.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	hearth_l.set("flicker_amplitude", 0.50)
	f1_lights.add_child(hearth_l)

	# (1F-b) Overhead Chandelier + NW Bar + Table Candles + Hearth Front Fill (no extra shadow cost!)
	for ldef in [
		["ChandelierLight", Vector3(-0.35, 2.55, 0.55), Color(1.0, 0.76, 0.42), 3.2, 12.0, true,  0.16],
		["BarCounterLight", Vector3(-4.05, 2.25, -2.85), Color(1.0, 0.74, 0.38), 2.9,  8.5, true,  0.14],
		["TableCandleW",    Vector3(-4.30, 1.28,  1.95), Color(1.0, 0.68, 0.30), 1.4,  5.2, false, 0.0],
		["TableCandleE",    Vector3( 2.30, 1.28,  2.05), Color(1.0, 0.68, 0.30), 1.45, 5.2, false, 0.0],
		["HearthFrontFill", Vector3( 2.15, 1.55, -0.85), Color(1.0, 0.78, 0.46), 1.2,  6.2, false, 0.0],
		["StairFootGlow",   Vector3( 6.10, 1.85,  1.65), Color(1.0, 0.72, 0.36), 1.4,  5.5, false, 0.0],
	]:
		var tl := OmniLight3D.new()
		tl.name = ldef[0]
		tl.position = ldef[1]
		tl.light_color = ldef[2]
		tl.light_energy = float(ldef[3])
		tl.omni_range = float(ldef[4])
		if bool(ldef[5]):
			tl.set_script(load("res://scripts/overworld/FlickerLight.gd"))
			tl.set("flicker_amplitude", float(ldef[6]))
		f1_lights.add_child(tl)

	var f2_lights := Node3D.new()
	f2_lights.name = "Floor2Lights"
	lights.add_child(f2_lights)

	# (2F-a) Warm Corridor Lantern (primary F2 shadow light — only casts shadows when upstairs!)
	var f2_main := OmniLight3D.new()
	f2_main.name = "CorridorLanternLight"
	f2_main.position = Vector3(-0.85, F2_Y + 2.45, 1.25)
	f2_main.light_color = Color(1.0, 0.78, 0.44)
	f2_main.light_energy = 3.6
	f2_main.omni_range = 13.5
	f2_main.omni_attenuation = 1.2
	f2_main.shadow_enabled = true
	f2_main.shadow_blur = 1.6
	f2_main.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	f2_main.set("flicker_amplitude", 0.16)
	f2_lights.add_child(f2_main)

	# (2F-b) Guest Room bedside candles + Landing + Exterior East Balcony Lantern!
	for ldef2 in [
		["WestSuiteLamp",       Vector3(-4.25, F2_Y + 1.65, -3.25), Color(1.0, 0.74, 0.38), 2.55, 7.6, true,  0.14],
		["EastRoomLamp",        Vector3( 1.25, F2_Y + 1.65, -3.25), Color(1.0, 0.72, 0.36), 2.50, 7.6, true,  0.14],
		["StairLandingLamp",    Vector3( 5.85, F2_Y + 2.05, -2.55), Color(1.0, 0.76, 0.42), 1.85, 6.2, false, 0.0],
		["BalconyLanternLight", Vector3( 8.35, F2_Y + 2.05,  2.85), Color(1.0, 0.68, 0.28), 3.15, 7.8, true,  0.22],
		["BalconyVistaRim",     Vector3(11.60, F2_Y + 2.40, -1.00), Color(0.54, 0.70, 1.00), 2.85, 11.5, false, 0.0],
	]:
		var l2 := OmniLight3D.new()
		l2.name = ldef2[0]
		l2.position = ldef2[1]
		l2.light_color = ldef2[2]
		l2.light_energy = float(ldef2[3])
		l2.omni_range = float(ldef2[4])
		if bool(ldef2[5]):
			l2.set_script(load("res://scripts/overworld/FlickerLight.gd"))
			l2.set("flicker_amplitude", float(ldef2[6]))
		f2_lights.add_child(l2)

	# Weather-Synced Diagonal Window Light Shafts (F1 + F2 West Windows!)
	var shafts := Node3D.new()
	shafts.name = "WindowShaftLights"
	root.add_child(shafts)
	for sdef in [
		["ShaftF1_WestN", Vector3(-7.0, 2.05, -1.65), Vector3(-2.4, 0.0, -0.35), 38.0],
		["ShaftF1_WestS", Vector3(-7.0, 2.05,  1.75), Vector3(-2.1, 0.0,  2.55), 38.0],
		["ShaftF2_WestR", Vector3(-7.0, F2_Y + 2.15, -3.15), Vector3(-2.6, F2_Y, -2.15), 38.0],
		["ShaftF2_WestC", Vector3(-7.0, F2_Y + 2.15,  1.85), Vector3(-2.2, F2_Y,  2.45), 38.0],
	]:
		var sp := SpotLight3D.new()
		sp.name = sdef[0]
		sp.position = sdef[1]
		sp.basis = Basis.looking_at((sdef[2] as Vector3) - (sdef[1] as Vector3))
		sp.spot_angle = float(sdef[3])
		sp.spot_range = 10.5
		sp.spot_attenuation = 1.25
		sp.light_color = Color(1.0, 0.80, 0.42)
		sp.light_energy = 13.0
		shafts.add_child(sp)

	# Weather & Dynamic Floor Visibility Controllers!
	var weather := Node3D.new()
	weather.name = "WeatherController"
	weather.set_script(load("res://scripts/overworld/Hd2dWeatherController.gd"))
	weather.set("is_indoor", true)
	root.add_child(weather)

	var floor_vis := Node.new()
	floor_vis.name = "FloorVisibilityController"
	floor_vis.set_script(load("res://scripts/overworld/FloorVisibilityController.gd"))
	root.add_child(floor_vis)

	# =========================================================================
	# 5. AIRTIGHT DUAL-FLOOR JOLT COLLISIONS (Zero gaps, zero floor bleeding, smooth stairs!)
	# =========================================================================
	var cols := Node3D.new()
	cols.name = "InteriorCollisions"
	root.add_child(cols)

	# --- Floor 1 Solid Slab & Walls (strictly capped below Y=2.80 so ZERO intrusion into Floor 2!) ---
	_add_box_col(cols, "F1_FloorSolid", Vector3(16.0, 0.6, 12.0), Vector3(0.0, -0.30, 0.0))
	_add_box_col(cols, "F1_BoundN",     Vector3(16.0, 2.8, 0.7),  Vector3(0.0, 1.40, -5.25))
	_add_box_col(cols, "F1_BoundW",     Vector3(0.7,  2.8, 12.0), Vector3(-7.45, 1.40, 0.0))
	_add_box_col(cols, "F1_BoundE",     Vector3(0.7,  2.8, 12.0), Vector3( 7.45, 1.40, 0.0))
	_add_box_col(cols, "F1_BoundS",     Vector3(16.0, 2.8, 0.7),  Vector3(0.0, 1.40,  5.35))
	# Floor 1 Furniture Colliders (NE Fireplace, NW Bar, Tables, Under-Stair Storage!)
	_add_box_col(cols, "F1_ColFireplace",    Vector3(3.55, 2.7, 1.80), Vector3( 2.85, 1.35, -4.35))
	_add_box_col(cols, "F1_ColBarMain",      Vector3(5.25, 2.0, 1.48), Vector3(-4.05, 1.00, -2.35))
	_add_box_col(cols, "F1_ColBarWing",      Vector3(1.10, 2.0, 2.35), Vector3(-1.87, 1.00, -3.55))
	_add_box_col(cols, "F1_ColBackBar",      Vector3(6.60, 2.7, 1.00), Vector3(-4.05, 1.35, -4.65))
	_add_box_col(cols, "F1_ColTableW",       Vector3(2.50, 1.5, 2.10), Vector3(-4.35, 0.75,  1.95),  6.0)
	_add_box_col(cols, "F1_ColTableE",       Vector3(2.50, 1.5, 2.10), Vector3( 2.25, 0.75,  2.05), -7.0)
	_add_box_col(cols, "F1_ColCornerSW",     Vector3(2.10, 1.5, 1.40), Vector3(-6.25, 0.75,  4.30))
	_add_box_col(cols, "F1_ColUnderLanding", Vector3(2.05, 2.7, 3.25), Vector3( 6.45, 1.35, -3.55))

	# --- Continuous Smooth Convex Stair Ramp (1F Y=0.0, Z=+3.50 -> 2F Y=3.20, Z=-1.90, 31.6 deg!) ---
	_add_convex_ramp_col(cols, "StairRampCol", 5.56, 7.28, 3.45, 0.0, -1.88, F2_Y, 0.45)
	# Unified West Stairwell Rail Wall: guards 1F side, Stair West edge AND 2F Stairwell West Banister!
	_add_box_col(cols, "StairwellWestRail", Vector3(0.24, 4.40, 5.45), Vector3(5.46, 2.20, 0.78))
	# Floor 2 South Stairwell Guard Banister (OPEN underneath on 1F for entering stairs; SOLID waist rail on 2F!)
	_add_box_col(cols, "F2_WellRailS",      Vector3(2.05, 1.55, 0.24), Vector3(6.45, F2_Y + 0.70, 3.44))

	# --- Floor 2 Walkable Floor Deck Slabs (Top at EXACT Y = 3.20, leaving Stairwell Hole OPEN!) ---
	_add_box_col(cols, "F2_DeckMain",        Vector3(12.90, 0.24, 10.20), Vector3(-0.95, F2_Y - 0.12,  0.00))
	_add_box_col(cols, "F2_DeckNorthLand",   Vector3( 1.98, 0.24,  3.35), Vector3( 6.46, F2_Y - 0.12, -3.50))
	_add_box_col(cols, "F2_DeckSouthBridge", Vector3( 2.10, 0.24,  1.72), Vector3( 6.50, F2_Y - 0.12,  4.26))
	_add_box_col(cols, "F2_BalconyDeck",     Vector3( 2.95, 0.24,  5.70), Vector3( 8.82, F2_Y - 0.12,  2.12))

	# --- Floor 2 Outer Perimeter Walls & Airtight East Balcony Railings (Y = 3.20 .. 6.80) ---
	_add_box_col(cols, "F2_BoundN",      Vector3(16.0, 3.6, 0.7),  Vector3( 0.00, F2_Y + 1.80, -5.25))
	_add_box_col(cols, "F2_BoundW",      Vector3(0.7,  3.6, 12.0), Vector3(-7.45, F2_Y + 1.80,  0.00))
	_add_box_col(cols, "F2_BoundS",      Vector3(16.0, 3.6, 0.7),  Vector3( 0.00, F2_Y + 1.80,  5.25))
	# East wall leaves South-East Balcony Doorway (Z in [+3.40 .. +4.95]) WIDE OPEN!
	_add_box_col(cols, "F2_BoundE_Main", Vector3(0.7,  3.6, 8.55), Vector3( 7.45, F2_Y + 1.80, -0.92))
	# Airtight East Balcony Perimeter Railings (prevents falling off 2F balcony!)
	_add_box_col(cols, "F2_BalcRailE",   Vector3(0.30, 2.2, 5.90), Vector3(10.22, F2_Y + 1.10,  2.12))
	_add_box_col(cols, "F2_BalcRailN",   Vector3(3.05, 2.2, 0.30), Vector3( 8.82, F2_Y + 1.10, -0.72))
	_add_box_col(cols, "F2_BalcRailS",   Vector3(3.05, 2.2, 0.30), Vector3( 8.82, F2_Y + 1.10,  4.98))
	_add_box_col(cols, "F2_BalcBarrel",  Vector3(1.65, 1.2, 0.90), Vector3( 8.70, F2_Y + 0.60, -0.05))

	# --- Floor 2 Guest Room Partitions (with wide 1.75m open doorways!) & Furniture Colliders ---
	_add_box_col(cols, "F2_PartCenter",  Vector3(0.32, 2.2, 3.85), Vector3(-1.55, F2_Y + 1.10, -3.15))
	_add_box_col(cols, "F2_PartEast",    Vector3(0.32, 2.2, 3.85), Vector3( 4.05, F2_Y + 1.10, -3.15))
	_add_box_col(cols, "F2_PartS_1",     Vector3(2.45, 2.2, 0.32), Vector3(-6.16, F2_Y + 1.10, -1.25))
	_add_box_col(cols, "F2_PartS_2",     Vector3(3.65, 2.2, 0.32), Vector3(-1.38, F2_Y + 1.10, -1.25))
	_add_box_col(cols, "F2_PartS_3",     Vector3(1.98, 2.2, 0.32), Vector3( 3.19, F2_Y + 1.10, -1.25))
	# Furniture colliders on Floor 2
	_add_box_col(cols, "F2_ColWestBed",  Vector3(1.75, 1.4, 2.30), Vector3(-5.95, F2_Y + 0.70, -3.72))
	_add_box_col(cols, "F2_ColWestDesk", Vector3(1.55, 1.4, 1.25), Vector3(-2.68, F2_Y + 0.70, -4.25))
	_add_box_col(cols, "F2_ColChest",    Vector3(0.85, 1.2, 1.15), Vector3(-6.55, F2_Y + 0.60, -2.02))
	_add_box_col(cols, "F2_ColEastBed",  Vector3(1.75, 1.4, 2.30), Vector3(-0.35, F2_Y + 0.70, -3.72))
	_add_box_col(cols, "F2_ColChimney",  Vector3(2.25, 3.4, 1.18), Vector3( 2.85, F2_Y + 1.70, -4.52))
	_add_box_col(cols, "F2_ColShelf",    Vector3(0.65, 2.1, 1.75), Vector3( 3.58, F2_Y + 1.05, -2.65))
	_add_box_col(cols, "F2_ColBench",    Vector3(1.95, 1.2, 0.72), Vector3(-1.35, F2_Y + 0.60, -0.68))
	_add_box_col(cols, "F2_ColLuggage",  Vector3(1.05, 1.0, 0.68), Vector3( 3.15, F2_Y + 0.50, -0.68))
	_add_box_col(cols, "F2_ColSideTbl",  Vector3(0.82, 1.2, 0.82), Vector3( 4.55, F2_Y + 0.60,  2.55))

	# =========================================================================
	# 6. PLAYABLE LINO + SOUTH EXIT DOOR PORTAL BACK TO STREETSCAPE
	# =========================================================================
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0.0, 0.02, 3.65)
	player.floor_max_angle = deg_to_rad(50.0)
	player.set_script(load("res://scripts/overworld/PlayerController.gd"))
	player.set("facing_row", 2)
	root.add_child(player)

	var pcs := CollisionShape3D.new()
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.32
	pcap.height = 1.2
	pcs.shape = pcap
	pcs.position = Vector3(0.0, 0.6, 0.0)
	player.add_child(pcs)

	var psp := _make_sprite3d("res://assets/sprites/characters/hero_walk.png", 8, 4, true)
	psp.name = "Sprite3D"
	psp.frame = 16
	player.add_child(psp)
	player.add_child(_make_contact_shadow(0.44, 0.28))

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

	var hero_fill := OmniLight3D.new()
	hero_fill.name = "HeroReadabilityFill"
	hero_fill.position = Vector3(0.0, 1.0, 0.65)
	hero_fill.light_color = Color(1.0, 0.90, 0.74)
	hero_fill.light_energy = 0.38
	hero_fill.omni_range = 2.6
	player.add_child(hero_fill)

	var exit_door := Area3D.new()
	exit_door.name = "TavernExitDoorPortal"
	exit_door.position = Vector3(0.0, 0.0, 4.45)
	exit_door.set_script(load("res://scripts/overworld/BeautyCornerDoorLink.gd"))
	exit_door.set("target_scene_path", "res://scenes/overworld/BeautyCornerDemo.tscn")
	exit_door.set("target_spawn_pos", Vector3(-2.15, 0.02, 1.38))
	exit_door.set("target_facing_row", 0)
	exit_door.set("prompt_text", "[E] 走出酒馆（回到街角）")
	var dcs := CollisionShape3D.new()
	var dbs := BoxShape3D.new()
	dbs.size = Vector3(3.1, 2.2, 1.6)
	dcs.shape = dbs
	dcs.position = Vector3(0.0, 1.0, 0.0)
	exit_door.add_child(dcs)
	root.add_child(exit_door)

	# =========================================================================
	# 7. OCTOPATH II SMOOTH ELEVATION-FOLLOWING CAMERA + DYNAMIC DOF
	# =========================================================================
	var cam := Camera3D.new()
	cam.name = "OverworldCamera"
	cam.fov = 29.0
	cam.current = true
	cam.set_script(load("res://scripts/overworld/FollowCamera.gd"))
	cam.set("target_path", NodePath("../Player"))
	cam.set("offset", Vector3(1.1, 8.8, 15.2))
	cam.set("default_look_offset", Vector3(0.0, 1.0, -0.6))
	cam.set("base_fov", 29.0)
	cam.set("clamp_look_target", true)
	# Expanded East bound (+5.2) so walking out onto the 2F East Wooden Balcony frames balcony + windmill vista!
	cam.set("min_bounds", Vector2(-2.0, -1.4))
	cam.set("max_bounds", Vector2( 5.2,  1.6))
	root.add_child(cam)

	var dof_quad := MeshInstance3D.new()
	dof_quad.name = "DepthDofQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	var dmat := ShaderMaterial.new()
	dmat.shader = load("res://assets/shaders/hd2d_depth_dof.gdshader")
	dmat.render_priority = -10
	dmat.set_shader_parameter("focus_near_margin", 3.6)
	dmat.set_shader_parameter("focus_far_margin", 6.8)
	dmat.set_shader_parameter("near_transition", 4.5)
	dmat.set_shader_parameter("far_transition", 10.0)
	dmat.set_shader_parameter("max_blur_px", 5.0)
	dmat.set_shader_parameter("max_lod", 1.8)
	dmat.set_shader_parameter("highlight_threshold", 0.62)
	dmat.set_shader_parameter("bokeh_highlight_boost", 2.1)
	dmat.set_shader_parameter("bokeh_bloom_strength", 0.34)
	dmat.set_shader_parameter("bokeh_bloom_tint", Color(1.0, 0.80, 0.50, 1.0))
	dmat.set_shader_parameter("far_haze_color", Color(0.14, 0.11, 0.16, 1.0))
	dmat.set_shader_parameter("far_haze_strength", 0.08)
	dmat.set_shader_parameter("saturation", 0.96)
	dmat.set_shader_parameter("contrast_boost", 1.06)
	dmat.set_shader_parameter("vignette_color", Color(0.03, 0.025, 0.045))
	dmat.set_shader_parameter("vignette_strength", 0.28)
	qm.material = dmat
	dof_quad.mesh = qm
	dof_quad.extra_cull_margin = 16384.0
	dof_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(dof_quad)

	_set_owners(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("Failed to pack BeautyCornerTavernInterior: %d" % err)
		return
	err = ResourceSaver.save(ps, "res://scenes/overworld/BeautyCornerTavernInterior.tscn")
	if err != OK:
		push_error("Failed to save BeautyCornerTavernInterior.tscn: %d" % err)
	root.free()

extends SceneTree
## Standalone builder for the 15m x 15m Octopath Traveler II Visual Benchmark ("Beauty Corner").
## Builds res://scenes/overworld/BeautyCornerDemo.tscn without modifying existing Chapter 1 maps.
##
## Run headless:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/build_beauty_corner.gd

const PIXEL_SIZE := 0.025
const FOOT_OFFSET_Y := 26.0


func _initialize() -> void:
	print("=== Building Octopath Traveler II 15m x 15m Beauty Corner ===")
	_build_beauty_corner()
	print("=== Saved res://scenes/overworld/BeautyCornerDemo.tscn ===")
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


func _make_sprite3d(tex_path: String, hframes: int, vframes: int, shaded: bool = true) -> Sprite3D:
	var sp := Sprite3D.new()
	if ResourceLoader.exists(tex_path):
		sp.texture = load(tex_path)
	sp.hframes = hframes
	sp.vframes = vframes
	sp.pixel_size = PIXEL_SIZE
	sp.offset = Vector2(0.0, FOOT_OFFSET_Y)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = shaded
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return sp


func _make_ground_contact_shadow(radius_x: float = 0.42, radius_z: float = 0.28) -> MeshInstance3D:
	"""Soft dark radial contact shadow disc right under pixel character feet (eliminates floating cutout feel!)."""
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2(radius_x * 2.0, radius_z * 2.0)
	qm.orientation = PlaneMesh.FACE_Y
	var smat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	float a = smoothstep(1.0, 0.12, r) * 0.56;
	ALBEDO = vec3(0.06, 0.05, 0.09);
	ALPHA = a;
}
"""
	smat.shader = sh
	qm.material = smat
	mi.mesh = qm
	mi.position = Vector3(0.0, 0.025, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_dust_motes(pos: Vector3, extents: Vector3, count: int, tint: Color) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "WarmDustMotes"
	gp.position = pos
	gp.amount = count
	gp.lifetime = 5.5
	gp.preprocess = 3.5
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.35, 0.22, -0.15)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.12
	pm.initial_velocity_max = 0.34
	pm.gravity = Vector3(0.0, 0.02, 0.0)
	pm.scale_min = 0.65
	pm.scale_max = 1.45
	pm.color = tint
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.085, 0.085)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("base_color", tint)
	smat.set_shader_parameter("core_brightness", 1.85)
	smat.set_shader_parameter("softness", 2.2)
	qm.material = smat
	gp.draw_pass_1 = qm
	return gp


func _make_chimney_smoke(pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "ChimneySmoke"
	gp.position = pos
	gp.amount = 18
	gp.lifetime = 4.6
	gp.preprocess = 3.0
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22
	pm.direction = Vector3(0.42, 1.0, -0.18)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 0.82
	pm.gravity = Vector3(0.08, 0.10, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 2.40
	pm.color = Color(0.96, 0.88, 0.78, 0.32)
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.65, 0.65)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/soft_particle.gdshader")
	smat.set_shader_parameter("base_color", Color(0.95, 0.86, 0.76, 0.34))
	smat.set_shader_parameter("core_brightness", 0.92)
	smat.set_shader_parameter("softness", 1.8)
	qm.material = smat
	gp.draw_pass_1 = qm
	return gp


func _build_beauty_corner() -> void:
	var root := Node3D.new()
	root.name = "BeautyCornerDemo"
	root.set_script(load("res://scripts/overworld/BeautyCornerPolish.gd"))

	# =========================================================================
	# 1. OCTOPATH TRAVELER II RICH WARM DIORAMA LIGHTING & ATMOSPHERE
	# =========================================================================
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	# Deep cool twilight slate-indigo zenith -> luminous warm sunset horizon!
	smat.sky_top_color = Color(0.09, 0.15, 0.32)
	smat.sky_horizon_color = Color(0.88, 0.58, 0.38)
	smat.ground_bottom_color = Color(0.11, 0.13, 0.22)
	smat.ground_horizon_color = Color(0.62, 0.46, 0.42)
	smat.sun_angle_max = 22.0
	smat.sun_curve = 0.20
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	# Crisp COOL twilight blue-indigo shadow fill -> unmistakable Octopath II warm-vs-cool depth!
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.34, 0.62)
	env.ambient_light_energy = 0.56
	env.ambient_light_sky_contribution = 0.20

	# Filmic ACES tonemapping + tactile miniature SSAO + warm lantern bloom
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 4.8
	env.ssao_enabled = true
	env.ssao_radius = 0.70
	env.ssao_intensity = 1.85
	env.ssao_power = 1.50
	env.glow_enabled = true
	env.glow_intensity = 0.66
	env.glow_bloom = 0.20
	env.glow_hdr_threshold = 0.90
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Dreamy dusty lavender-gold twilight aerial haze (separates distant upper skyline cleanly!)
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.66, 0.58)
	env.fog_light_energy = 0.80
	env.fog_sun_scatter = 0.28
	env.fog_density = 0.0062
	env.fog_aerial_perspective = 0.65
	we.environment = env
	root.add_child(we)

	# Clean low-angle golden sunlight (warm honey-gold, letting cool blue ambient paint the shadows!)
	var sun := DirectionalLight3D.new()
	sun.name = "OctopathGoldenSun"
	sun.rotation_degrees = Vector3(-26.0, -48.0, 0.0)
	sun.light_color = Color(1.0, 0.86, 0.64)
	sun.light_energy = 1.62
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_fade_start = 0.84
	sun.shadow_blur = 1.35
	sun.shadow_bias = 0.035
	root.add_child(sun)

	# =========================================================================
	# 2. HANDCRAFTED BLENDER HERO DIORAMA & MODULAR OCTOPATH DRESSING
	# =========================================================================
	var geo := Node3D.new()
	geo.name = "DioramaWorld"
	root.add_child(geo)

	# Base 16m x 16m sculpted terraced cobblestone corner + stairs + cliff + streetlamp + bench
	_add_glb(geo, "DioramaTerrace", "res://assets/models/beauty_corner/SM_BC_DioramaTerrace.glb",
		Vector3.ZERO, 0.0, 1.0)

	# Hero Octopath Jettying Tavern placed cleanly on the raised sidewalk (slight 7 deg turn for dynamic 3/4 depth!)
	# Note: Blender +Y = Godot -Z, so Blender Y=+2.55 sidewalk center -> Godot Z=-2.55!
	_add_glb(geo, "OctopathHeroTavern", "res://assets/models/beauty_corner/SM_BC_OctopathTavern.glb",
		Vector3(-2.6, 0.14, -2.85), 7.0, 0.96)

	# Background stepped rooftops, windmill & distant atmospheric silhouette framing the upper skyline!
	_add_glb(geo, "UpperBgHouse", "res://assets/models/kits/orth/SM_Orth_ShopHouse.glb",
		Vector3(-6.2, 2.64, -8.2), 14.0, 0.84)
	_add_glb(geo, "UpperBgWindmill", "res://assets/models/kits/orth/SM_Orth_Windmill.glb",
		Vector3(1.8, 2.64, -9.0), -22.0, 0.88)
	_add_glb(geo, "UpperBgCargo", "res://assets/models/kits/shared/SM_Shared_CargoCluster.glb",
		Vector3(-1.4, 2.64, -6.4), 18.0, 0.95)
	_add_glb(geo, "UpperBgLamp", "res://assets/models/kits/shared/SM_Shared_LampPost.glb",
		Vector3(2.4, 2.64, -5.2), -20.0, 0.95)
	var upper_lamp_l := OmniLight3D.new()
	upper_lamp_l.position = Vector3(2.4, 5.4, -5.2)
	upper_lamp_l.light_color = Color(1.0, 0.66, 0.28)
	upper_lamp_l.light_energy = 2.0
	upper_lamp_l.omni_range = 7.0
	geo.add_child(upper_lamp_l)

	# Warm sunset cloud sea drifting gently below the East & South-East Abyss cliff drop-off!
	var cloud_mi := MeshInstance3D.new()
	cloud_mi.name = "AbyssSunsetCloudSea"
	var cpm := PlaneMesh.new()
	cpm.size = Vector2(90.0, 90.0)
	var csmat := ShaderMaterial.new()
	csmat.shader = load("res://assets/shaders/abyss_cloud_sea.gdshader")
	csmat.set_shader_parameter("crest_color", Color(0.98, 0.72, 0.44))
	csmat.set_shader_parameter("valley_color", Color(0.32, 0.30, 0.44))
	csmat.set_shader_parameter("cloud_opacity", 0.86)
	csmat.set_shader_parameter("cloud_scale", 3.6)
	csmat.set_shader_parameter("drift_speed", 0.018)
	csmat.set_shader_parameter("phase_offset", 0.2)
	csmat.set_shader_parameter("edge_fade_start", 0.42)
	cpm.material = csmat
	cloud_mi.mesh = cpm
	cloud_mi.position = Vector3(24.0, -5.2, -4.0)
	cloud_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(cloud_mi)

	# =========================================================================
	# 3. PIXEL-ART FOLIAGE LAYERING (Foreground Bokeh Frame + Wall-Base Grounding + Back Woods)
	# =========================================================================
	var fol := Node3D.new()
	fol.name = "PixelFoliage"
	geo.add_child(fol)

	# Foreground Framing Trees (closer to camera -> creates lush creamy dark-green bokeh edges!)
	_add_glb(fol, "FgTree_SW", "res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb",
		Vector3(-7.4, 0.0, 5.4), 25.0, 1.15)
	_add_glb(fol, "FgTree_SE", "res://assets/models/kits/shared/SM_Shared_PineTree.glb",
		Vector3(5.6, 0.0, 5.2), -18.0, 1.05)

	# Midground & Upper Background Trees framing the Tavern & Cliff Stairs
	_add_glb(fol, "MidTree_W", "res://assets/models/kits/shared/SM_Shared_PineTree.glb",
		Vector3(-7.6, 0.14, -2.6), 42.0, 1.08)
	_add_glb(fol, "UpperTree_NW", "res://assets/models/kits/shared/SM_Shared_BroadleafTree.glb",
		Vector3(-9.0, 2.64, -6.2), 12.0, 1.18)
	_add_glb(fol, "UpperTree_NE", "res://assets/models/kits/shared/SM_Shared_PineTree.glb",
		Vector3(5.4, 2.64, -6.8), -32.0, 1.14)
	_add_glb(fol, "UpperCypress_C", "res://assets/models/kits/shared/SM_Shared_Cypress.glb",
		Vector3(-2.6, 2.64, -7.8), 10.0, 1.08)

	# Wall-Base Grass, Ferns, Flowering Bushes & Hanging Ivy (eliminates 100% of hard 90-deg seams!)
	for bdef in [
		["Bush_FgSW", "res://assets/models/kits/shared/SM_Shared_FlowerBush.glb", Vector3(-4.2, 0.0, 5.0), 15.0, 1.02],
		["Bush_FgSE", "res://assets/models/kits/shared/SM_Shared_FlowerBush.glb", Vector3(3.4, 0.0, 5.1), -24.0, 0.96],
		["Bush_StairBase", "res://assets/models/kits/shared/SM_Shared_FlowerBush.glb", Vector3(1.6, 0.0, -0.6), 40.0, 0.86],
		["Bush_TavernW", "res://assets/models/kits/shared/SM_Shared_FlowerBush.glb", Vector3(-7.0, 0.14, -0.4), -12.0, 0.90],
		["Fern_CliffE", "res://assets/models/kits/shared/SM_Shared_FernRock.glb", Vector3(5.3, 0.0, 2.2), 35.0, 1.00],
		["Fern_StairE", "res://assets/models/kits/shared/SM_Shared_FernRock.glb", Vector3(5.2, 0.0, -2.0), -20.0, 0.92],
		["WallGrass_1", "res://assets/models/kits/shared/SM_Shared_WallGrass.glb", Vector3(-6.2, 0.14, -0.35), 0.0, 1.05],
		["WallGrass_2", "res://assets/models/kits/shared/SM_Shared_WallGrass.glb", Vector3(1.5, 0.0, -4.35), 0.0, 1.10],
		["WallGrass_3", "res://assets/models/kits/shared/SM_Shared_WallGrass.glb", Vector3(-4.8, 0.0, 5.35), 0.0, 1.05],
		["Ivy_RetainW", "res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(-6.8, 2.65, -4.45), 0.0, 1.15],
		["Ivy_RetainC", "res://assets/models/kits/shared/SM_Shared_BalconyIvy.glb", Vector3(1.1, 2.65, -4.45), 0.0, 1.12],
		["Ivy_StairWall", "res://assets/models/kits/shared/SM_Shared_HangingIvy.glb", Vector3(5.15, 2.50, -4.45), 0.0, 1.05],
	]:
		_add_glb(fol, bdef[0], bdef[1], bdef[2], float(bdef[3]), float(bdef[4]))

	# =========================================================================
	# 4. PRACTICAL WARM LIGHT POOLS (The Soul of Octopath Traveler II!)
	# =========================================================================
	var lights := Node3D.new()
	lights.name = "PracticalLights"
	root.add_child(lights)

	# (a) Hero Streetlamp warm amber pool right on the cobblestone square (casts crisp radial shadows!)
	#     Streetlamp lantern head in Blender (1.07, -1.65, 2.86) -> Godot (1.07, 2.86, +1.65)
	var lamp_light := OmniLight3D.new()
	lamp_light.name = "StreetlampPool"
	lamp_light.position = Vector3(1.07, 2.78, 1.65)
	lamp_light.light_color = Color(1.0, 0.62, 0.22)
	lamp_light.light_energy = 3.8
	lamp_light.omni_range = 8.8
	lamp_light.omni_attenuation = 1.45
	lamp_light.shadow_enabled = true
	lamp_light.shadow_blur = 1.6
	lamp_light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	lights.add_child(lamp_light)

	# (b) Tavern Doorway & Porch warm welcome firelight spill!
	var porch_light := OmniLight3D.new()
	porch_light.name = "TavernPorchGlow"
	porch_light.position = Vector3(-2.2, 2.25, 0.45)
	porch_light.light_color = Color(1.0, 0.56, 0.18)
	porch_light.light_energy = 2.9
	porch_light.omni_range = 6.8
	porch_light.omni_attenuation = 1.5
	porch_light.set_script(load("res://scripts/overworld/FlickerLight.gd"))
	lights.add_child(porch_light)

	# (c) Warm leaded-window spill grazing the overhanging eaves, flower boxes & cobblestones
	var win_light := OmniLight3D.new()
	win_light.name = "TavernWindowSpill"
	win_light.position = Vector3(-3.8, 3.8, 0.25)
	win_light.light_color = Color(1.0, 0.66, 0.26)
	win_light.light_energy = 1.65
	win_light.omni_range = 6.5
	lights.add_child(win_light)

	# (d) Subtle golden sunset bounce rising from the East Abyss valley to rim-light the stairs & parapet
	var abyss_rim := OmniLight3D.new()
	abyss_rim.name = "AbyssSunsetBounce"
	abyss_rim.position = Vector3(8.5, 2.2, -1.5)
	abyss_rim.light_color = Color(1.0, 0.70, 0.36)
	abyss_rim.light_energy = 1.45
	abyss_rim.omni_range = 14.5
	lights.add_child(abyss_rim)

	# Atmospheric floating warm dust motes + cozy tavern chimney smoke + Global Wind/Rain Weather Controller!
	root.add_child(_make_dust_motes(Vector3(-0.8, 2.2, 0.8), Vector3(6.8, 2.2, 5.2), 38, Color(1.0, 0.86, 0.56, 0.62)))
	root.add_child(_make_chimney_smoke(Vector3(0.05, 10.1, -3.9)))

	var weather := Node3D.new()
	weather.name = "WeatherController"
	weather.set_script(load("res://scripts/overworld/Hd2dWeatherController.gd"))
	root.add_child(weather)

	# =========================================================================
	# 5. AIRTIGHT WALKABLE COLLIDERS (Playable with WASD!)
	# =========================================================================
	var cols := Node3D.new()
	cols.name = "PlayableCollisions"
	root.add_child(cols)
	# Main cobblestone ground (top at Y=0)
	_add_box_col(cols, "FloorCobble", Vector3(15.4, 0.44, 11.4), Vector3(-1.4, -0.22, 0.8))
	# Tavern sidewalk pad (top at Y=0.14)
	_add_box_col(cols, "FloorSidewalk", Vector3(9.8, 0.14, 4.4), Vector3(-2.6, 0.07, -2.55))
	# Upper terrace floor (top at Y=2.66)
	_add_box_col(cols, "FloorUpper", Vector3(16.2, 0.40, 6.4), Vector3(-1.8, 2.46, -7.9))
	# Smooth walkable ramp over East stone stairs (Godot Z from +0.15 to -4.65, Y 0.0 -> 2.60)
	var stair_sb := StaticBody3D.new()
	stair_sb.name = "StairRampCol"
	stair_sb.position = Vector3(3.65, 1.25, -2.25)
	stair_sb.rotation_degrees = Vector3(28.4, 0.0, 0.0)
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(2.50, 0.30, 5.45)
	scs.shape = sbs
	stair_sb.add_child(scs)
	cols.add_child(stair_sb)
	# Tavern footprint + perimeter safety walls
	_add_box_col(cols, "TavernFootprint", Vector3(7.4, 5.0, 5.0), Vector3(-2.6, 2.6, -2.85), 7.0)
	_add_box_col(cols, "WallEastCliff", Vector3(0.5, 4.0, 12.0), Vector3(6.1, 2.0, 0.8))
	_add_box_col(cols, "WallWest", Vector3(0.5, 4.0, 12.0), Vector3(-8.8, 2.0, 0.8))
	_add_box_col(cols, "WallSouth", Vector3(16.0, 4.0, 0.5), Vector3(-1.4, 2.0, 5.6))

	# =========================================================================
	# 6. PIXEL HERO LINO (PLAYABLE!) + COMPANION NOA + UNCLE BARK FOR TRUE SCALE
	# =========================================================================
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(-0.35, 0.02, 1.35)
	player.floor_max_angle = deg_to_rad(52.0)
	player.set_script(load("res://scripts/overworld/PlayerController.gd"))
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
	player.add_child(psp)
	player.add_child(_make_ground_contact_shadow(0.46, 0.30))

	# Clean InteractArea matching PlayerController @onready expectation (zero runtime errors!)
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

	# Subtle warm rim-fill light attached near player (restrained so hair & light pixels never blow out into white glow!)
	var hero_fill := OmniLight3D.new()
	hero_fill.name = "HeroReadabilityFill"
	hero_fill.position = Vector3(0.15, 1.05, 0.75)
	hero_fill.light_color = Color(1.0, 0.88, 0.72)
	hero_fill.light_energy = 0.24
	hero_fill.omni_range = 2.4
	hero_fill.shadow_enabled = false
	player.add_child(hero_fill)

	# Companion Noa standing warmly beside Lino in the lit cobblestone pocket
	var noa := Node3D.new()
	noa.name = "NoaShowcase"
	noa.position = Vector3(-1.35, 0.02, 1.55)
	root.add_child(noa)
	var nsp := _make_sprite3d("res://assets/sprites/characters/eira_walk.png", 8, 4, true)
	nsp.frame = 0
	noa.add_child(nsp)
	noa.add_child(_make_ground_contact_shadow(0.44, 0.28))
	var noa_fill := OmniLight3D.new()
	noa_fill.position = Vector3(0.0, 0.95, 0.65)
	noa_fill.light_color = Color(1.0, 0.86, 0.68)
	noa_fill.light_energy = 0.30
	noa_fill.omni_range = 2.2
	noa.add_child(noa_fill)

	# Black Whistle Uncle Bark welcoming visitors cleanly beside the Tavern bench! (npc_bark.png = 512x64 -> 8x1 sheet!)
	var bark := Node3D.new()
	bark.name = "UncleBarkShowcase"
	bark.position = Vector3(-4.45, 0.02, 1.05)
	root.add_child(bark)
	var bsp := _make_sprite3d("res://assets/sprites/characters/npc_bark.png", 8, 1, true)
	bsp.frame = 0
	bark.add_child(bsp)
	bark.add_child(_make_ground_contact_shadow(0.48, 0.30))
	var bark_fill := OmniLight3D.new()
	bark_fill.position = Vector3(0.0, 0.95, 0.65)
	bark_fill.light_color = Color(1.0, 0.86, 0.66)
	bark_fill.light_energy = 0.42
	bark_fill.omni_range = 2.2
	bark.add_child(bark_fill)

	# =========================================================================
	# 7. TELEPHOTO OBLIQUE OCTOPATH II CAMERA + CALIBRATED OPTICAL DOF
	# =========================================================================
	var cam := Camera3D.new()
	cam.name = "OverworldCamera"
	cam.fov = 28.0
	cam.current = true
	cam.set_script(load("res://scripts/overworld/FollowCamera.gd"))
	cam.set("target_path", NodePath("../Player"))
	# Golden-ratio telephoto framing: captures FULL swayed terracotta roof + dormer + chimney + square + bokeh frame!
	cam.set("offset", Vector3(3.6, 8.8, 22.4))
	cam.set("default_look_offset", Vector3(-0.7, 2.55, -1.4))
	cam.set("base_fov", 28.0)
	cam.set("min_bounds", Vector2(-4.0, -4.0))
	cam.set("max_bounds", Vector2(4.0, 4.0))
	root.add_child(cam)

	var dof_quad := MeshInstance3D.new()
	dof_quad.name = "DepthDofQuad"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	var dmat := ShaderMaterial.new()
	dmat.shader = load("res://assets/shaders/hd2d_depth_dof.gdshader")
	dmat.render_priority = -10
	# Calibrated Octopath II miniature tilt-shift grading (generous sharp hero stage, creamy foreground/background bokeh!)
	dmat.set_shader_parameter("focus_near_margin", 2.6)
	dmat.set_shader_parameter("focus_far_margin", 6.2)
	dmat.set_shader_parameter("near_transition", 4.2)
	dmat.set_shader_parameter("far_transition", 10.0)
	dmat.set_shader_parameter("max_blur_px", 6.8)
	dmat.set_shader_parameter("max_lod", 2.1)
	dmat.set_shader_parameter("highlight_threshold", 0.56)
	dmat.set_shader_parameter("bokeh_highlight_boost", 2.6)
	dmat.set_shader_parameter("bokeh_bloom_strength", 0.46)
	dmat.set_shader_parameter("bokeh_bloom_tint", Color(1.0, 0.82, 0.54, 1.0))
	dmat.set_shader_parameter("far_haze_color", Color(0.80, 0.68, 0.64, 1.0))
	dmat.set_shader_parameter("far_haze_strength", 0.18)
	dmat.set_shader_parameter("haze_start_offset", 7.0)
	dmat.set_shader_parameter("haze_range", 26.0)
	dmat.set_shader_parameter("saturation", 0.95)
	dmat.set_shader_parameter("contrast_boost", 1.06)
	dmat.set_shader_parameter("vignette_color", Color(0.05, 0.06, 0.12))
	dmat.set_shader_parameter("vignette_strength", 0.28)
	qm.material = dmat
	dof_quad.mesh = qm
	dof_quad.extra_cull_margin = 16384.0
	dof_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(dof_quad)

	# Save scene cleanly
	_set_owners(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("Failed to pack BeautyCornerDemo: %d" % err)
		return
	err = ResourceSaver.save(ps, "res://scenes/overworld/BeautyCornerDemo.tscn")
	if err != OK:
		push_error("Failed to save BeautyCornerDemo.tscn: %d" % err)
	root.free()

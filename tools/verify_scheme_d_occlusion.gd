extends Node
## Scheme D Unified Occlusion Verification Suite.
## Captures real in-engine screenshots for all required test locations:
##   1. occ_d_1_bc_behind_tavern.png      — BeautyCorner: behind Hero Tavern roof/dormer (exact user bug repro!)
##   2. occ_d_2_town_behind_tavern.png    — AbyssEdgeTown: behind Delver's Tavern on West Tavern Terrace
##   3. occ_d_3_town_behind_clocktower.png— AbyssEdgeTown: behind Gothic Clocktower on Upper Crown Terrace
##   4. occ_d_4_town_under_arch.png       — AbyssEdgeTown: walking UNDER Stone Arch Bridge (road protected!)
##   5. occ_d_5_town_multi_overlap.png    — AbyssEdgeTown: overlapping Blacksmith Forge + ShopHouse + Stalls
##   6. occ_d_6_town_on_arch_bridge.png   — AbyssEdgeTown: walking ON TOP of Stone Arch Bridge (bridge deck protected!)

const OUT_DIR := "res://docs/screenshots"
var _stage := 0
var _frames := 0
var _scene: Node3D = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_load_scene("res://scenes/overworld/BeautyCornerDemo.tscn")


func _load_scene(path: String) -> void:
	if _scene != null:
		_scene.queue_free()
		_scene = null
	var packed := load(path) as PackedScene
	_scene = packed.instantiate() as Node3D
	add_child(_scene)


func _place(pos: Vector3, cam_off: Vector3 = Vector3.ZERO, look_off: Vector3 = Vector3(0.0, 0.8, 0.0)) -> void:
	var player := _scene.get_node_or_null("Player") as CharacterBody3D
	var cam := _scene.get_node_or_null("OverworldCamera") as FollowCamera
	if player != null:
		player.global_position = pos
		player.velocity = Vector3.ZERO
	if cam != null:
		if cam_off != Vector3.ZERO:
			cam.offset = cam_off
		cam.default_look_offset = look_off
		cam.min_bounds = Vector2(-40.0, -40.0)
		cam.max_bounds = Vector2(40.0, 40.0)


func _process(_delta: float) -> void:
	_frames += 1
	if _scene == null:
		return

	if _stage == 0:
		if _frames == 2:
			# Exact repro of user's screenshot: walking on Upper Terrace behind Hero Tavern roof & dormer!
			_place(Vector3(-2.6, 2.66, -6.2), Vector3(1.6, 5.4, 15.2), Vector3(0.0, 0.9, 0.0))
		elif _frames >= 32:
			_save_shot("occ_d_1_bc_behind_tavern.png")
			_load_scene("res://scenes/overworld/AbyssEdgeTown.tscn")
			_stage = 1
			_frames = 0
	elif _stage == 1:
		if _frames == 2:
			# AbyssEdgeTown: behind Delver's Tavern (-20.4, 3.6, -4.6)
			_place(Vector3(-20.2, 3.62, -7.8), Vector3(1.8, 8.2, 16.5), Vector3(0.0, 0.9, 0.0))
		elif _frames >= 34:
			_save_shot("occ_d_2_town_behind_tavern.png")
			# Behind Gothic Clocktower (-1.6, 7.2, -18.8)
			_place(Vector3(-1.4, 7.22, -21.6), Vector3(1.6, 8.8, 17.5), Vector3(0.0, 1.0, 0.0))
			_stage = 2
			_frames = 0
	elif _stage == 2:
		if _frames >= 34:
			_save_shot("occ_d_3_town_behind_clocktower.png")
			# Walking directly UNDER Stone Arch Bridge (-12.2, 3.6, -3.8) along LowerArchAlley (Y=0.0)
			_place(Vector3(-12.2, 0.02, -4.2), Vector3(1.2, 6.8, 15.0), Vector3(0.0, 0.9, 0.0))
			_stage = 3
			_frames = 0
	elif _stage == 3:
		if _frames >= 34:
			_save_shot("occ_d_4_town_under_arch.png")
			# Multi-building overlap zone: behind SouthMarketHouse (-6.6, 0, 16.8) + MarketStalls + Forge overlap!
			_place(Vector3(-19.0, 0.02, 10.2), Vector3(1.6, 7.8, 16.5), Vector3(0.0, 0.9, 0.0))
			_stage = 4
			_frames = 0
	elif _stage == 4:
		if _frames >= 34:
			_save_shot("occ_d_5_town_multi_overlap.png")
			# Walking ON TOP of Stone Arch Bridge (Y=3.62) -> verify bridge roadway beneath feet stays 100% solid!
			_place(Vector3(-12.2, 3.62, -3.8), Vector3(1.4, 7.5, 16.0), Vector3(0.0, 0.8, 0.0))
			_stage = 5
			_frames = 0
	elif _stage == 5:
		if _frames >= 34:
			_save_shot("occ_d_6_town_on_arch_bridge.png")
			get_tree().quit(0)


func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var full := ProjectSettings.globalize_path(OUT_DIR.path_join(fname))
	img.save_png(full)
	print("CAPTURED:", full)

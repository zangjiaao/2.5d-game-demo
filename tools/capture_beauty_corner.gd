extends Node
## Automated lookdev & Bayer Occlusion screenshot capture for BeautyCornerDemo.tscn.
## Captures:
##   1. bc_shot_main.png            — Main unobstructed gameplay shot (verifies zero false dithering!)
##   2. bc_shot_occlusion_wall.png  — Lino standing directly behind foreground stone pillar/wall (4x4 Bayer cutout!)
##   3. bc_shot_occlusion_tree.png  — Lino standing directly behind foreground pine tree canopy (wider Bayer cutout!)

const OUT_DIR := "res://docs/screenshots"
var _frames := 0
var _stage := 0
var _demo: Node3D = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed := load("res://scenes/overworld/BeautyCornerDemo.tscn") as PackedScene
	_demo = packed.instantiate() as Node3D
	add_child(_demo)


func _process(_delta: float) -> void:
	_frames += 1
	var cam := _demo.get_node_or_null("OverworldCamera") as FollowCamera
	var player := _demo.get_node_or_null("Player") as CharacterBody3D
	if cam == null or player == null:
		return

	if _stage == 0 and _frames >= 24:
		_save_shot("bc_shot_main.png")
		# Move Lino directly behind the foreground SW stone pillar & wall
		player.global_position = Vector3(-3.45, 0.02, 4.35)
		cam.offset = Vector3(1.8, 5.2, 13.5)
		cam.default_look_offset = Vector3(0.0, 0.9, 0.0)
		cam.base_fov = 27.0
		_stage = 1
		_frames = 0
	elif _stage == 1 and _frames >= 28:
		_save_shot("bc_shot_occlusion_wall.png")
		# Move Lino directly behind the foreground SE pine tree canopy
		player.global_position = Vector3(4.65, 0.02, 2.55)
		cam.offset = Vector3(2.2, 5.8, 14.5)
		cam.default_look_offset = Vector3(0.0, 1.0, 0.0)
		_stage = 2
		_frames = 0
	elif _stage == 2 and _frames >= 28:
		_save_shot("bc_shot_occlusion_tree.png")
		get_tree().quit(0)


func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var full := ProjectSettings.globalize_path(OUT_DIR.path_join(fname))
	img.save_png(full)
	print("CAPTURED:", full)

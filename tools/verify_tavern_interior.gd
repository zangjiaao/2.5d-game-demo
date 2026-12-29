extends Node
## Captures 5 real M4 Metal Forward+ lookdev screenshots for Dual-Floor BeautyCornerTavernInterior (Scheme C):
##   1. bc_interior_1f_sunny.png         (1F Tavern Hall: NW Bar + NE Fireplace aligned with chimney, F2 hidden!)
##   2. bc_interior_stairs_mid.png       (Mid-staircase: continuous Bayer transition revealing 2F while 1F glows below!)
##   3. bc_interior_2f_rooms.png         (2F Guest Rooms, Chimney Stack, Corridor & Stairwell Overlook into 1F!)
##   4. bc_interior_2f_balcony_rain.png  (2F Walkable Exterior East Balcony in Rainy Dusk + Windmill & Pine vista!)
##   5. bc_interior_1f_rain.png          (1F Tavern Hall in Rainy Dusk: cool rain window shafts vs warm NE hearth!)

const OUT_DIR := "res://docs/screenshots"
var _stage := 0
var _frames := 0
var _scene: Node3D = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_scene = (load("res://scenes/overworld/BeautyCornerTavernInterior.tscn") as PackedScene).instantiate() as Node3D
	add_child(_scene)


func _set_shot(pos: Vector3, preset: Hd2dWeatherController.Preset, facing_row: int = 0, cam_off := Vector3(1.1, 8.8, 15.2), cam_look := Vector3(0.0, 1.0, -0.6)) -> void:
	var p := _scene.get_node_or_null("Player") as PlayerController
	var w := _scene.get_node_or_null("WeatherController") as Hd2dWeatherController
	var fvc := _scene.get_node_or_null("FloorVisibilityController") as FloorVisibilityController
	var cam := _scene.get_node_or_null("OverworldCamera") as FollowCamera
	if p != null:
		p.global_position = pos
		p.velocity = Vector3.ZERO
		p.facing_row = facing_row
		var sp := p.get_node_or_null("Sprite3D") as Sprite3D
		if sp != null:
			sp.frame = facing_row * sp.hframes
	if w != null:
		w.set_weather_preset(preset, true)
	if fvc != null:
		fvc.force_sync_now()
	if cam != null:
		cam.offset = cam_off
		cam.default_look_offset = cam_look
		cam.global_position = pos + cam_off


func _process(_delta: float) -> void:
	_frames += 1
	if _scene == null:
		return

	if _stage == 0:
		if _frames == 2:
			_set_shot(Vector3(-0.35, 0.02, 0.55), Hd2dWeatherController.Preset.SUNNY_BREEZE, 0)
		elif _frames >= 32:
			_save_shot("bc_interior_1f_sunny.png")
			_stage = 1
			_frames = 0
	elif _stage == 1:
		if _frames == 2:
			# Halfway up the East wooden staircase: Floor 2 Bayer-dithers in while Floor 1 stays visible below!
			_set_shot(Vector3(6.38, 1.68, -0.15), Hd2dWeatherController.Preset.SUNNY_BREEZE, 2, Vector3(0.8, 8.2, 14.5), Vector3(-1.4, 0.8, -0.4))
		elif _frames >= 32:
			_save_shot("bc_interior_stairs_mid.png")
			_stage = 2
			_frames = 0
	elif _stage == 2:
		if _frames == 2:
			# Upstairs on Floor 2 Corridor overlooking both complete Guest Rooms, Chimney Stack & Stairwell Hole!
			_set_shot(Vector3(0.35, 3.22, 0.65), Hd2dWeatherController.Preset.SUNNY_BREEZE, 0, Vector3(1.1, 8.8, 15.2), Vector3(0.0, 0.9, -0.7))
		elif _frames >= 32:
			_save_shot("bc_interior_2f_rooms.png")
			_stage = 3
			_frames = 0
	elif _stage == 3:
		if _frames == 2:
			# Standing outside on the walkable 2F East Exterior Wooden Balcony during Rainy Dusk!
			_set_shot(Vector3(8.75, 3.22, 2.25), Hd2dWeatherController.Preset.RAINY_DUSK, 3, Vector3(0.8, 6.2, 12.6), Vector3(1.2, 1.0, -0.6))
		elif _frames >= 36:
			_save_shot("bc_interior_2f_balcony_rain.png")
			_stage = 4
			_frames = 0
	elif _stage == 4:
		if _frames == 2:
			# Back downstairs on Floor 1 during Rainy Dusk (cool rain window shafts vs warm NE hearth!)
			_set_shot(Vector3(-0.35, 0.02, 0.55), Hd2dWeatherController.Preset.RAINY_DUSK, 0)
		elif _frames >= 32:
			_save_shot("bc_interior_1f_rain.png")
			get_tree().quit(0)


func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var full := ProjectSettings.globalize_path(OUT_DIR.path_join(fname))
	img.save_png(full)
	print("CAPTURED:", full)

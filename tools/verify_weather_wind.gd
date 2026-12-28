extends Node
## Captures all 3 live Weather Presets in BeautyCornerDemo.tscn:
##   1. bc_weather_1_breeze.png — [1] Sunny Breeze
##   2. bc_weather_2_gust.png   — [2] Windy Gust (visible curved tree sway + flying leaves)
##   3. bc_weather_3_rain.png   — [3] Rainy Dusk (slanted rain, splashes, wet sheen & glowing warm pub lights!)

const OUT_DIR := "res://docs/screenshots"
var _stage := 0
var _frames := 0
var _demo: Node3D = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed := load("res://scenes/overworld/BeautyCornerDemo.tscn") as PackedScene
	_demo = packed.instantiate() as Node3D
	add_child(_demo)


func _process(_delta: float) -> void:
	_frames += 1
	var weather := _demo.get_node_or_null("WeatherController") as Hd2dWeatherController
	if weather == null:
		return

	if _stage == 0 and _frames >= 28:
		var rotor := _demo.find_child("Windmill_Rotor", true, false) as Node3D
		if rotor != null:
			print("ROTOR_ANGLE_STAGE0:", snappedf(rad_to_deg(rotor.rotation.z), 0.1))
		_save_shot("bc_weather_1_breeze.png")
		weather.set_weather_preset(Hd2dWeatherController.Preset.WINDY_GUST, true)
		_stage = 1
		_frames = 0
	elif _stage == 1 and _frames >= 36:
		var rotor := _demo.find_child("Windmill_Rotor", true, false) as Node3D
		if rotor != null:
			print("ROTOR_ANGLE_STAGE1:", snappedf(rad_to_deg(rotor.rotation.z), 0.1))
		_save_shot("bc_weather_2_gust.png")
		weather.set_weather_preset(Hd2dWeatherController.Preset.RAINY_DUSK, true)
		_stage = 2
		_frames = 0
	elif _stage == 2 and _frames >= 42:
		var rotor := _demo.find_child("Windmill_Rotor", true, false) as Node3D
		if rotor != null:
			print("ROTOR_ANGLE_STAGE2:", snappedf(rad_to_deg(rotor.rotation.z), 0.1))
		_save_shot("bc_weather_3_rain.png")
		get_tree().quit(0)


func _save_shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var full := ProjectSettings.globalize_path(OUT_DIR.path_join(fname))
	img.save_png(full)
	print("CAPTURED:", full)

extends Node3D
## Rotates a Windmill_Rotor smoothly around its local Z axle in sync with the Global Wind Field!
## Reads CPU-side Hd2dWeatherController static mirrors (zero RenderingServer GPU readback stalls!).

@export var base_rpm: float = 2.0
@export var max_wind_rpm: float = 42.0
@export var inertia: float = 2.2
@export var clockwise: bool = true

var _cur_rad_per_sec: float = 0.0
var _phase: float = 0.0
var _time: float = 0.0
var _rotor_target: Node3D = null


func _ready() -> void:
	# Guard: if mistakenly attached to a whole Windmill container instead of Windmill_Rotor,
	# spin ONLY the child Windmill_Rotor around its hub pivot — never cartwheel the whole tower!
	if name == "Windmill_Rotor":
		_rotor_target = self
	else:
		_rotor_target = find_child("Windmill_Rotor", true, false) as Node3D
		if _rotor_target == null:
			_rotor_target = self
	# Deterministic phase offset from world position so neighboring windmills don't spin identically
	_phase = fmod(absf(_rotor_target.global_position.x * 0.73 + _rotor_target.global_position.z * 0.41), TAU)
	_rotor_target.rotation.z += _phase


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _rotor_target == null:
		return
	_time += delta
	var wind_str: float = clampf(Hd2dWeatherController.live_wind_strength, 0.0, 1.5)
	var wind_spd: float = maxf(0.4, Hd2dWeatherController.live_wind_speed)
	var gust_amp: float = clampf(Hd2dWeatherController.live_gust_strength, 0.0, 1.5)

	# Traveling gust surge synced with global foliage wind speed
	var gust_wave := sin(_time * wind_spd * 0.58 + _phase) * 0.5 + 0.5
	var effective_wind := wind_str + gust_wave * gust_wave * gust_amp * 0.65
	var target_rpm := lerpf(base_rpm, max_wind_rpm, clampf(effective_wind, 0.0, 1.35))
	var target_rad := (target_rpm / 60.0) * TAU * (-1.0 if clockwise else 1.0)

	# Heavy wooden windmill wheel inertia (accelerates & coasts naturally!)
	_cur_rad_per_sec = lerpf(_cur_rad_per_sec, target_rad, 1.0 - exp(-inertia * delta))
	_rotor_target.rotation.z += _cur_rad_per_sec * delta

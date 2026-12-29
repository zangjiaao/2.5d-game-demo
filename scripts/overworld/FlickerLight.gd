class_name FlickerLight
extends OmniLight3D

## Negative uses the authored OmniLight3D energy. Explicit overrides still take priority.
@export var base_energy: float = -1.0
@export var flicker_amplitude: float = 0.55
@export var flicker_speed: float = 7.5

var _t: float = 0.0
var _phase: float = 0.0
var _energy_scale: float = 1.0


func _ready() -> void:
	if base_energy < 0.0:
		base_energy = light_energy
	_phase = randf() * TAU


func set_energy_scale(scale: float) -> void:
	_energy_scale = maxf(0.0, scale)


func _process(delta: float) -> void:
	_t += delta * flicker_speed
	var wave := sin(_t + _phase) * 0.6 + sin(_t * 2.3 + _phase * 1.7) * 0.4
	light_energy = maxf(0.0, (base_energy + wave * flicker_amplitude) * _energy_scale)

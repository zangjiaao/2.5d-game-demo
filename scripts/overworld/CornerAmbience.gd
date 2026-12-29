extends Node
## Scene-owned loops. The door sound uses AudioManager so it survives scene changes.

var wind: AudioStreamPlayer
var rain: AudioStreamPlayer
var sheltered: AudioStreamPlayer
var fire: AudioStreamPlayer
var player: PlayerController
var hearth: Node3D
var shelter := 0.0
var fade := 0.0
var leaving := false


func setup(root: Node, indoor: bool) -> void:
	player = root.get_node("Player")
	player.step_sound = "wood" if indoor else "stone"
	if indoor:
		hearth = root.get_node("PracticalLights/Floor1Lights/HearthFireLight")
		shelter = 1.0
		fire = _loop(preload("res://assets/audio/corner/fire.wav"))
		sheltered = _loop(preload("res://assets/audio/corner/sheltered.wav"))
	wind = _loop(preload("res://assets/audio/corner/wind.wav"))
	rain = _loop(preload("res://assets/audio/corner/rain.wav"))


func _loop(wav: AudioStreamWAV) -> AudioStreamPlayer:
	var channel := AudioStreamPlayer.new()
	channel.stream = wav
	channel.volume_db = -80
	add_child(channel)
	if DisplayServer.get_name() != "headless":
		channel.play()
	return channel


func _process(delta: float) -> void:
	fade = move_toward(fade, 0.0 if leaving else 1.0, delta / 0.28)
	var gain := 0.0 if AudioManager.muted else fade
	var rainfall := Hd2dWeatherController.live_rain_intensity * gain
	if hearth:
		var pos := player.global_position
		var balcony := pos.y >= 2.65 and pos.x > 7.30
		shelter = move_toward(shelter, 0.0 if balcony else 1.0, delta * 2.5)
		var distance := pos.distance_to(hearth.global_position)
		fire.volume_linear = gain * shelter * 0.64 / (1.0 + 0.08 * distance * distance)
		sheltered.volume_linear = rainfall * shelter * 0.13
	rain.volume_linear = rainfall * (1.0 - shelter) * 0.34
	wind.volume_linear = gain * Hd2dWeatherController.live_wind_strength * lerpf(0.34, 0.05, shelter)

extends Node

const SFX_PATHS := {
	"step": "res://assets/audio/step.wav",
	"ui_move": "res://assets/audio/ui_move.wav",
	"ui_confirm": "res://assets/audio/ui_confirm.wav",
	"ui_cancel": "res://assets/audio/ui_cancel.wav",
	"alert": "res://assets/audio/alert.wav",
	"slash": "res://assets/audio/slash.wav",
	"skill": "res://assets/audio/skill.wav",
	"hit": "res://assets/audio/hit.wav",
	"defend": "res://assets/audio/defend.wav",
	"heal": "res://assets/audio/heal.wav",
	"victory": "res://assets/audio/victory.wav",
	"defeat": "res://assets/audio/defeat.wav",
}

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var muted: bool = false


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)


func play_sfx(sfx_name: String, volume_db: float = -6.0, pitch_scale: float = 1.0) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if not _streams.has(sfx_name) or _players.is_empty():
		return
	var p := _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()

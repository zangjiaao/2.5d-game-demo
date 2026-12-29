extends Node

const SFX_PATHS := {
	"wood": "res://assets/audio/corner/wood.wav",
	"stone": "res://assets/audio/corner/stone.wav",
	"door": "res://assets/audio/corner/door.wav",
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

const BGM_PATHS := {
	"town": "res://assets/audio/bgm/bgm_town.mp3",
	"forest": "res://assets/audio/bgm/bgm_forest.mp3",
	"sunlit_abyss": "res://assets/audio/bgm/bgm_sunlit_abyss.mp3",
	"inverted_forest": "res://assets/audio/bgm/bgm_inverted_forest.mp3",
	"battle_normal": "res://assets/audio/bgm/bgm_battle_normal.mp3",
	"battle_boss": "res://assets/audio/bgm/bgm_battle_boss.mp3",
}

var _streams: Dictionary = {}
var _bgm_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer = null
var _current_bgm_id: String = ""
var _bgm_tween: Tween = null
var _cursor: int = 0
var muted: bool = false


func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -10.0
	add_child(_bgm_player)
	for key in SFX_PATHS.keys():
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	for bkey in BGM_PATHS.keys():
		var bpath: String = BGM_PATHS[bkey]
		if ResourceLoader.exists(bpath):
			var st: AudioStream = load(bpath)
			if st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = true
			_bgm_streams[bkey] = st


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


func play_bgm(track_id: String, target_db: float = -10.5) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if _bgm_player == null or not _bgm_streams.has(track_id):
		return
	if _current_bgm_id == track_id and _bgm_player.playing:
		return
	_current_bgm_id = track_id
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_player.stream = _bgm_streams[track_id]
	_bgm_player.volume_db = -28.0
	_bgm_player.play()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", target_db, 1.1)


func stop_bgm() -> void:
	_current_bgm_id = ""
	if _bgm_player != null:
		_bgm_player.stop()

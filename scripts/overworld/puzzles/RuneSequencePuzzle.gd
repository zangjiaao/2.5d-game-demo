class_name RuneSequencePuzzle
extends Node

signal puzzle_solved(flag_id: String, message: String)
signal puzzle_feedback(message: String)

@export var flag_id: String = "forest_shrine_solved"
@export var expected_order: PackedStringArray = PackedStringArray(["left", "right", "center"])

var current_sequence: PackedStringArray = PackedStringArray()
var solved: bool = false
var _braziers: Dictionary = {} # brazier_id -> RuneBrazier


func register_brazier(b: RuneBrazier) -> void:
	_braziers[b.brazier_id] = b
	if not b.brazier_toggled.is_connected(_on_brazier_activated):
		b.brazier_toggled.connect(_on_brazier_activated)


func sync_solved(is_solved: bool) -> void:
	solved = is_solved
	current_sequence.clear()
	for id in _braziers.keys():
		(_braziers[id] as RuneBrazier).set_lit(solved)


func submit_id(brazier_id: String) -> Dictionary:
	if solved:
		return {"state": "already_solved"}
	var next_idx := current_sequence.size()
	if next_idx < expected_order.size() and expected_order[next_idx] == brazier_id:
		current_sequence.append(brazier_id)
		if _braziers.has(brazier_id):
			(_braziers[brazier_id] as RuneBrazier).set_lit(true)
		if current_sequence.size() == expected_order.size():
			solved = true
			return {"state": "solved"}
		return {"state": "progress", "step": current_sequence.size()}
	else:
		# Wrong order -> reset all braziers
		current_sequence.clear()
		for id in _braziers.keys():
			(_braziers[id] as RuneBrazier).set_lit(false)
		return {"state": "reset"}


func _play_sfx(sfx_name: String, vol: float = -6.0, pitch: float = 1.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.play_sfx(sfx_name, vol, pitch)


func _on_brazier_activated(brazier_id: String) -> void:
	var res := submit_id(brazier_id)
	match String(res.get("state", "")):
		"progress":
			_play_sfx("ui_confirm", -6.0, 1.0 + float(res["step"]) * 0.12)
			puzzle_feedback.emit("符文火盆燃起了幽蓝星火！（进度 %d / %d）" % [int(res["step"]), expected_order.size()])
		"solved":
			_play_sfx("victory", -5.0)
			puzzle_solved.emit(flag_id, "三座星象火盆共鸣齐亮！北侧通往深渊的封印石门缓缓降下了！")
		"reset":
			_play_sfx("ui_cancel", -5.0)
			puzzle_feedback.emit("星火骤然熄灭……顺序似乎不对，请再核对一下石碑上的星象线索（左 → 右 → 中）。")

class_name QuestManager
extends RefCounted

signal quests_changed

const QUEST_DATA_PATH := "res://data/quests/quests.json"

static var _cached_defs: Dictionary = {}
static var _cached_notes: Dictionary = {}
static var _cache_loaded: bool = false

var quest_states: Dictionary = {} # quest_id -> {"status": "active"|"completed", "step": int, "branch": String}
var unlocked_notes: Dictionary = {} # note_id -> true


func _init() -> void:
	_ensure_catalog_loaded()


static func _ensure_catalog_loaded() -> void:
	if _cache_loaded:
		return
	_cache_loaded = true
	_cached_defs.clear()
	_cached_notes.clear()
	if not FileAccess.file_exists(QUEST_DATA_PATH):
		return
	var f := FileAccess.open(QUEST_DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	for q in parsed.get("quests", []):
		if q is Dictionary and q.has("id"):
			_cached_defs[String(q["id"])] = q
	for n in parsed.get("journal_notes", []):
		if n is Dictionary and n.has("id"):
			_cached_notes[String(n["id"])] = n


func reset_for_new_game() -> void:
	quest_states.clear()
	unlocked_notes.clear()
	start_quest("main_prologue_crisis")
	unlock_journal_note("note_abyss_layers")
	unlock_journal_note("note_curse_rules")
	quests_changed.emit()


func get_quest_def(quest_id: String) -> Dictionary:
	_ensure_catalog_loaded()
	return _cached_defs.get(quest_id, {})


func get_quest_status(quest_id: String) -> String:
	if not quest_states.has(quest_id):
		return "locked"
	return String(quest_states[quest_id].get("status", "locked"))


func is_quest_active(quest_id: String) -> bool:
	return get_quest_status(quest_id) == "active"


func is_quest_completed(quest_id: String) -> bool:
	return get_quest_status(quest_id) == "completed"


func start_quest(quest_id: String) -> bool:
	if quest_id.is_empty() or get_quest_def(quest_id).is_empty():
		return false
	if quest_states.has(quest_id):
		return false
	quest_states[quest_id] = {"status": "active", "step": 0, "branch": ""}
	quests_changed.emit()
	return true


func advance_quest(quest_id: String, step_index: int) -> bool:
	if not quest_states.has(quest_id):
		start_quest(quest_id)
	if not quest_states.has(quest_id):
		return false
	var st: Dictionary = quest_states[quest_id]
	if String(st.get("status", "")) == "completed":
		return false
	var def := get_quest_def(quest_id)
	var steps: Array = def.get("steps", [])
	var clamped := clampi(step_index, 0, maxi(0, steps.size() - 1))
	if int(st.get("step", 0)) != clamped:
		st["step"] = clamped
		quests_changed.emit()
		return true
	return false


func complete_quest(quest_id: String, branch_note: String = "") -> bool:
	if quest_id.is_empty() or get_quest_def(quest_id).is_empty():
		return false
	if is_quest_completed(quest_id):
		return false
	var def := get_quest_def(quest_id)
	var steps: Array = def.get("steps", [])
	quest_states[quest_id] = {
		"status": "completed",
		"step": maxi(0, steps.size() - 1),
		"branch": branch_note,
	}
	quests_changed.emit()
	return true


func unlock_journal_note(note_id: String) -> bool:
	_ensure_catalog_loaded()
	if note_id.is_empty() or not _cached_notes.has(note_id):
		return false
	if unlocked_notes.has(note_id):
		return false
	unlocked_notes[note_id] = true
	quests_changed.emit()
	return true


func sync_from_legacy_stage(stage: int) -> void:
	if stage < 5:
		if not quest_states.has("main_prologue_crisis"):
			start_quest("main_prologue_crisis")
		advance_quest("main_prologue_crisis", stage)
	elif stage == 5:
		complete_quest("main_prologue_crisis", "成功启程下潜深渊")
		if not quest_states.has("main_layer1_dawn"):
			start_quest("main_layer1_dawn")
		unlock_journal_note("note_white_whistle")
		unlock_journal_note("note_sealed_letter")
	elif stage == 6:
		complete_quest("main_prologue_crisis", "成功启程下潜深渊")
		complete_quest("main_layer1_dawn", "击败浅渊守望者，踏入逆风迷林")
		if not quest_states.has("main_layer2_inverted"):
			start_quest("main_layer2_inverted")
		unlock_journal_note("note_nalu_trace")
	else:
		complete_quest("main_prologue_crisis", "成功启程下潜深渊")
		complete_quest("main_layer1_dawn", "击败浅渊守望者，踏入逆风迷林")
		complete_quest("main_layer2_inverted", "击败逆森泣尸巨枭，抵达大断层崖口")
		unlock_journal_note("note_nalu_trace")


func _build_entry(quest_id: String) -> Dictionary:
	var def := get_quest_def(quest_id)
	var st: Dictionary = quest_states.get(quest_id, {})
	var steps: Array = def.get("steps", [])
	var step_idx := clampi(int(st.get("step", 0)), 0, maxi(0, steps.size() - 1))
	var obj := String(steps[step_idx]) if not steps.is_empty() else ""
	return {
		"id": quest_id,
		"category": String(def.get("category", "side")),
		"title": String(def.get("title", quest_id)),
		"giver": String(def.get("giver", "")),
		"summary": String(def.get("summary", "")),
		"status": String(st.get("status", "locked")),
		"step": step_idx,
		"objective": obj,
		"branch": String(st.get("branch", "")),
	}


func get_active_quests(category_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid in quest_states.keys():
		if is_quest_active(qid):
			var e := _build_entry(qid)
			if category_filter.is_empty() or e["category"] == category_filter:
				out.append(e)
	return out


func get_completed_quests(category_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid in quest_states.keys():
		if is_quest_completed(qid):
			var e := _build_entry(qid)
			if category_filter.is_empty() or e["category"] == category_filter:
				out.append(e)
	return out


func get_active_side_quest_count() -> int:
	return get_active_quests("side").size()


func get_unlocked_notes() -> Array[Dictionary]:
	_ensure_catalog_loaded()
	var out: Array[Dictionary] = []
	for nid in unlocked_notes.keys():
		if _cached_notes.has(nid):
			out.append(_cached_notes[nid])
	return out


func to_save_dict() -> Dictionary:
	return {
		"quest_states": quest_states.duplicate(true),
		"unlocked_notes": unlocked_notes.keys(),
	}


func from_save_dict(d: Dictionary) -> void:
	quest_states.clear()
	unlocked_notes.clear()
	if d.is_empty():
		return
	var qs = d.get("quest_states", {})
	if qs is Dictionary:
		for k in qs.keys():
			if qs[k] is Dictionary:
				quest_states[String(k)] = (qs[k] as Dictionary).duplicate(true)
	for nid in d.get("unlocked_notes", []):
		unlocked_notes[String(nid)] = true
	quests_changed.emit()

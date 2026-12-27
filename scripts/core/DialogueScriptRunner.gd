class_name DialogueScriptRunner
extends RefCounted

const SCRIPTS_DIR := "res://data/scripts/"

static var _script_cache: Dictionary = {}

var script_id: String = ""
var _data: Dictionary = {}
var _current_node_id: String = ""
var _party: PartyState = null
var _item_catalog: Dictionary = {}


static func clear_cache() -> void:
	_script_cache.clear()


static func load_script_data(id: String) -> Dictionary:
	if _script_cache.has(id):
		return _script_cache[id]
	var path := SCRIPTS_DIR + id + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	_script_cache[id] = parsed
	return parsed


static func has_script(id: String) -> bool:
	return not load_script_data(id).is_empty()


func begin(id: String, party: PartyState, item_catalog: Dictionary = {}, forced_entry_node: String = "") -> bool:
	script_id = id
	_data = load_script_data(id)
	_party = party
	_item_catalog = item_catalog
	_current_node_id = ""
	if _data.is_empty():
		return false

	var nodes: Dictionary = _data.get("nodes", {})
	if not forced_entry_node.is_empty() and nodes.has(forced_entry_node):
		_current_node_id = forced_entry_node
		return true

	for route in _data.get("routes", []):
		if route is Dictionary:
			var cond: Dictionary = route.get("when", {})
			if evaluate_condition(cond, _party):
				var target := String(route.get("node", ""))
				if nodes.has(target):
					_current_node_id = target
					return true

	var default_node := String(_data.get("default_node", "start"))
	if nodes.has(default_node):
		_current_node_id = default_node
		return true
	return false


func is_active() -> bool:
	return not _current_node_id.is_empty()


func get_current_node() -> Dictionary:
	if _current_node_id.is_empty():
		return {}
	var nodes: Dictionary = _data.get("nodes", {})
	return nodes.get(_current_node_id, {})


func get_visible_choices() -> Array[Dictionary]:
	var node := get_current_node()
	var out: Array[Dictionary] = []
	for ch in node.get("choices", []):
		if ch is Dictionary:
			var cond: Dictionary = ch.get("when", {})
			if evaluate_condition(cond, _party):
				out.append(ch)
	return out


func execute_current_node_actions() -> Array[Dictionary]:
	var node := get_current_node()
	return apply_actions(node.get("actions", []), _party, _item_catalog)


func advance_after_lines() -> Dictionary:
	"""Advance when current node has NO choices. Returns {finished: bool, deferred_actions: Array}."""
	var node := get_current_node()
	var next_id := String(node.get("next", ""))
	var nodes: Dictionary = _data.get("nodes", {})
	if next_id.is_empty() or not nodes.has(next_id):
		_current_node_id = ""
		return {"finished": true, "deferred_actions": []}
	_current_node_id = next_id
	return {"finished": false, "deferred_actions": []}


func select_choice(choice_index: int) -> Dictionary:
	"""Select one of the currently visible choices. Applies its actions & transitions to its next node."""
	var choices := get_visible_choices()
	if choice_index < 0 or choice_index >= choices.size():
		_current_node_id = ""
		return {"finished": true, "deferred_actions": []}
	var picked: Dictionary = choices[choice_index]
	var deferred := apply_actions(picked.get("actions", []), _party, _item_catalog)
	var next_id := String(picked.get("next", ""))
	var nodes: Dictionary = _data.get("nodes", {})
	if next_id.is_empty() or not nodes.has(next_id):
		_current_node_id = ""
		return {"finished": true, "deferred_actions": deferred}
	_current_node_id = next_id
	return {"finished": false, "deferred_actions": deferred}


static func evaluate_condition(cond: Dictionary, party: PartyState) -> bool:
	if cond.is_empty():
		return true
	if party == null:
		return false
	if cond.has("flag") and not party.get_flag(String(cond["flag"])):
		return false
	if cond.has("not_flag") and party.get_flag(String(cond["not_flag"])):
		return false
	if cond.has("quest_stage_gte") and party.quest_stage < int(cond["quest_stage_gte"]):
		return false
	if cond.has("quest_stage_lte") and party.quest_stage > int(cond["quest_stage_lte"]):
		return false
	if cond.has("quest_stage_eq") and party.quest_stage != int(cond["quest_stage_eq"]):
		return false
	if cond.has("has_companion") and not party.has_companion(String(cond["has_companion"])):
		return false
	if cond.has("not_companion") and party.has_companion(String(cond["not_companion"])):
		return false
	if party.quests != null:
		if cond.has("quest_active") and not party.quests.is_quest_active(String(cond["quest_active"])):
			return false
		if cond.has("quest_completed") and not party.quests.is_quest_completed(String(cond["quest_completed"])):
			return false
		if cond.has("quest_locked") and party.quests.get_quest_status(String(cond["quest_locked"])) != "locked":
			return false
	return true


static func apply_actions(actions: Array, party: PartyState, item_catalog: Dictionary = {}) -> Array[Dictionary]:
	"""Apply immediate state mutations (flags, quests, gold, items, notes) and return engine/UI actions for GameRoot."""
	var deferred: Array[Dictionary] = []
	for act in actions:
		if not (act is Dictionary):
			continue
		var kind := String(act.get("type", ""))
		match kind:
			"set_flag":
				if party != null:
					party.set_flag(String(act.get("flag", "")), bool(act.get("value", true)))
			"set_quest_stage":
				if party != null:
					party.set_quest_stage(int(act.get("stage", 0)))
			"start_quest":
				if party != null and party.quests != null:
					party.quests.start_quest(String(act.get("quest_id", "")))
			"advance_quest":
				if party != null and party.quests != null:
					party.quests.advance_quest(String(act.get("quest_id", "")), int(act.get("step", 0)))
			"complete_quest":
				if party != null and party.quests != null:
					party.quests.complete_quest(String(act.get("quest_id", "")), String(act.get("branch", "")))
			"unlock_note":
				if party != null and party.quests != null:
					party.quests.unlock_journal_note(String(act.get("note_id", "")))
			"grant_gold":
				if party != null:
					party.add_gold(int(act.get("amount", 0)))
			"grant_item":
				if party != null:
					var iid := String(act.get("item_id", ""))
					var cnt := int(act.get("count", 1))
					if item_catalog.has(iid):
						party.add_item(item_catalog[iid], cnt)
			"full_restore":
				if party != null:
					party.full_restore()
			_:
				# Engine/presentation actions handled by GameRoot (play_sfx, emote, save_game, sync_world, open_shop, etc.)
				deferred.append(act)
	return deferred

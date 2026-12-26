class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://save_slot_1.json"


static func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


static func save_game(party: PartyState, path: String = DEFAULT_PATH) -> bool:
	if party == null:
		return false
	var payload := JSON.stringify(party.to_save_dict(), "\t")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.close()
	return true


static func load_game(party: PartyState, combatant_catalog: Dictionary, item_catalog: Dictionary, path: String = DEFAULT_PATH) -> bool:
	if party == null or not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return false
	return party.from_save_dict(parsed, combatant_catalog, item_catalog)

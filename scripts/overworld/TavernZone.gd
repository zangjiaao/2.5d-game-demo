extends OverworldZone

const Polish := preload("res://scripts/overworld/TavernInteriorPolish.gd")
const Target := preload("res://scripts/overworld/TavernTarget.gd")


func _setup_visuals() -> void:
	# Preserve the floor controller's Scheme C materials and cutaway walls.
	var polish := Polish.new()
	polish.zone_root = self
	add_child(polish)
	_target("tavern_barkeep", "酒馆老板", $Architecture/Floor1/TavernBarkeep.position + Vector3(0, 0, 1.1))
	_target("npc_bark", "巴克大叔", $Architecture/Floor1/UncleBarkHearth.position)
	_target("inn_apothecary", "药师", $Architecture/Floor2/InnGuestApothecary.position)
	_target("inn_bed", "休息", Vector3(-0.56, 3.2, -2.7))
	_target("inn_bed_west", "休息", Vector3(-5.45, 3.2, -3.35))
	var chest := _target("tavern_supply", "补给箱", Vector3(-6.55, 3.2, -2.02))
	chest.kind = OverworldInteractable.Kind.CHEST
	chest.chest_item_1 = preload("res://data/items/herb_potion.tres")
	var luggage := _target("inn_luggage", "走廊药箱", Vector3(2.95, 3.2, -0.55), 0.25)
	luggage.kind = OverworldInteractable.Kind.CHEST
	luggage.chest_count_1 = 1
	luggage.chest_item_1 = preload("res://data/items/azure_dew.tres")
	_target("inn_exit", "返回主城", $TavernExitDoorPortal.position, 0.25)


func _target(id: String, label: String, pos: Vector3, radius := 0.6) -> OverworldInteractable:
	var target := Target.new()
	target.name = id
	target.interact_id = id
	target.position = pos
	target.setup(label, radius)
	interactables_root.add_child(target)
	return target


func _on_player_interact(target: Node) -> void:
	if target == $Interactables/inn_exit:
		portal_entered.emit("town", "from_tavern")
	else:
		super._on_player_interact(target)


func place_party_at_spawn(spawn_id: String, party: PartyState) -> void:
	super.place_party_at_spawn(spawn_id, party)
	$FloorVisibilityController.force_sync_now()


func sync_world_from_party(party: PartyState, animate_gates: bool = false) -> void:
	super.sync_world_from_party(party, animate_gates)
	$Architecture/Floor1/NoaByHearth.visible = party != null and party.has_companion("eira")

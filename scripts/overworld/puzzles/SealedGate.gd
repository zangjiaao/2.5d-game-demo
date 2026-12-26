class_name SealedGate
extends StaticBody3D

@export var required_flags: PackedStringArray = PackedStringArray()

var is_open: bool = false
var _closed_y: float = 0.0

@onready var collider: CollisionShape3D = get_node_or_null("Collision") as CollisionShape3D


func _ready() -> void:
	_closed_y = position.y


func check_flags(party: PartyState) -> bool:
	if required_flags.is_empty():
		return false
	for f in required_flags:
		if not party.get_flag(f):
			return false
	return true


func sync_from_party(party: PartyState, animate: bool = false) -> bool:
	var should_open := check_flags(party)
	var newly_opened := should_open and not is_open
	is_open = should_open
	if collider != null:
		collider.set_deferred("disabled", is_open)
		collider.disabled = is_open
	collision_layer = 0 if is_open else 1
	if is_open:
		if animate:
			var tw := create_tween()
			tw.tween_property(self, "position:y", _closed_y - 2.6, 0.75)
			tw.finished.connect(func() -> void: visible = false)
		else:
			position.y = _closed_y - 2.6
			visible = false
	else:
		visible = true
		position.y = _closed_y
	return newly_opened

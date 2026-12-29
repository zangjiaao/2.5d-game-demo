extends OverworldInteractable

var prompt := Label3D.new()


func setup(title: String, radius: float) -> void:
	var area := Area3D.new()
	area.position.y = 0.6
	area.collision_layer = 2
	area.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = radius
	area.add_child(shape)
	add_child(area)
	prompt.text = "[E] " + title
	prompt.position.y = 1.85
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.pixel_size = 0.009
	prompt.font_size = 34
	prompt.outline_size = 9
	prompt.modulate = Color("ffedbd")
	prompt.visible = false
	add_child(prompt)


func set_prompt_visible(active: bool) -> void:
	prompt.visible = active and can_interact()

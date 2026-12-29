extends SceneTree
## Exercise scene changes separately from the continuous walking test in qa_walkability_flow.gd.
const STREET := "res://scenes/overworld/ModularStreet.tscn"


func _init() -> void:
	call_deferred("_run")


func _interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	root.push_input(event)
	await create_timer(0.7).timeout


func _run() -> void:
	if change_scene_to_file(STREET) != OK:
		quit(1)
		return
	await scene_changed
	var buildings: Array = current_scene.get("layout").buildings
	for b in buildings:
		current_scene.get_node("Player").position = Vector3(b.x, 0.02, 1)
		for i in 4:
			await physics_frame
		await _interact()
		if not current_scene or not current_scene.scene_file_path.ends_with("/" + b.id + "_inside.tscn"):
			push_error("Failed to enter " + b.id)
			quit(1)
			return
		Input.action_press("move_down")
		await create_timer(0.22).timeout
		Input.action_release("move_down")
		await _interact()
		if not current_scene or current_scene.scene_file_path != STREET or current_scene.get_node("Player").position.distance_to(Vector3(b.x, 0, 1.55)) > 0.1:
			push_error("Failed to return from " + b.id)
			quit(1)
			return
		print("Round trip passed: ", b.id)
	quit()

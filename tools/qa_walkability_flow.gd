extends SceneTree
## Automated Circulation / Walkability & Flow QA Validator (Godot 4.8 + Jolt Physics).
## Verifies REAL zero-teleport continuous walking paths from Player spawn to every room,
## doorway, staircase, landing, and balcony — plus generates a 2D physics-sampled
## reachability map to expose blocked doors, dead-end traps, and narrow pinch-points!
##
## Run headless:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tools/qa_walkability_flow.gd

const STEP_M := 0.40
const CAPSULE_R := 0.32
const CAPSULE_H := 1.20


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok_all := true
	print("=== HD-2D Circulation & Walkability Flow QA ===")
	ok_all = (await _audit_tavern_interior()) and ok_all
	ok_all = (await _audit_beauty_corner_outdoor()) and ok_all
	ok_all = (await _audit_town_terrain()) and ok_all
	ok_all = (await _audit_town_plan()) and ok_all
	ok_all = (await _audit_forest_gate()) and ok_all
	print("=== Flow QA Final Status: %s ===" % ("PASS" if ok_all else "FAIL"))
	quit(0 if ok_all else 1)


func _walk_to(p: CharacterBody3D, target: Vector3, max_steps: int = 360, arrival: float = 0.32) -> Dictionary:
	var min_y := p.global_position.y
	var max_fall_v := 0.0
	var last_collider := ""
	for step in range(max_steps):
		var dx := target.x - p.global_position.x
		var dz := target.z - p.global_position.z
		var dist_xz := Vector2(dx, dz).length()
		if dist_xz < arrival:
			return {"ok": true, "pos": p.global_position, "steps": step, "min_y": min_y, "blocker": ""}
		var dir := Vector2(dx, dz).normalized()
		p.velocity.x = dir.x * 5.2
		p.velocity.z = dir.y * 5.2
		if not p.is_on_floor():
			p.velocity.y -= 24.0 * (1.0 / 60.0)
		else:
			p.velocity.y = -0.5
		p.move_and_slide()
		if p.get_slide_collision_count() > 0:
			for ci in range(p.get_slide_collision_count()):
				var col := p.get_slide_collision(ci)
				var n := col.get_normal()
				if absf(n.y) < 0.5:
					var obj := col.get_collider()
					if obj is Node:
						last_collider = (obj as Node).name
		min_y = minf(min_y, p.global_position.y)
		max_fall_v = minf(max_fall_v, p.velocity.y)
		await physics_frame
	return {"ok": false, "pos": p.global_position, "steps": max_steps, "min_y": min_y, "blocker": last_collider}


func _sample_floor_map(space: PhysicsDirectSpaceState3D, floor_y: float, x_min: float, x_max: float, z_min: float, z_max: float, start_xz: Vector2, targets: Dictionary, player_rid: RID, staff_rects: Array = []) -> Dictionary:
	var nx := int(floor((x_max - x_min) / STEP_M)) + 1
	var nz := int(floor((z_max - z_min) / STEP_M)) + 1
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_R
	cap.height = CAPSULE_H

	var walkable: Array = []
	for iz in range(nz):
		var row: Array = []
		for ix in range(nx):
			var wx := x_min + ix * STEP_M
			var wz := z_min + iz * STEP_M
			# 1. Check floor support directly beneath (wx, wz) near floor_y
			var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, floor_y + 0.6, wz), Vector3(wx, floor_y - 0.35, wz))
			ray.exclude = [player_rid]
			var rhit := space.intersect_ray(ray)
			var has_floor := (not rhit.is_empty()) and absf((rhit["position"] as Vector3).y - floor_y) <= 0.18
			var free_space := false
			if has_floor:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.transform = Transform3D(Basis.IDENTITY, Vector3(wx, floor_y + CAPSULE_H * 0.5 + 0.04, wz))
				q.exclude = [player_rid]
				q.collide_with_areas = false
				var hits := space.intersect_shape(q, 4)
				free_space = hits.is_empty()
			row.append(free_space)
		walkable.append(row)

	# BFS flood fill from start_xz (4-connected + diagonal only if both cardinal neighbors clear!)
	var sx := clampi(int(round((start_xz.x - x_min) / STEP_M)), 0, nx - 1)
	var sz := clampi(int(round((start_xz.y - z_min) / STEP_M)), 0, nz - 1)
	var visited: Array = []
	for iz in range(nz):
		var vrow: Array = []
		for ix in range(nx):
			vrow.append(false)
		visited.append(vrow)

	var queue: Array[Vector2i] = []
	if walkable[sz][sx]:
		visited[sz][sx] = true
		queue.append(Vector2i(sx, sz))
	else:
		# Search small 1-cell neighborhood if exact start snapped onto wall edge
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var tx := clampi(sx + dx, 0, nx - 1)
				var tz := clampi(sz + dz, 0, nz - 1)
				if walkable[tz][tx] and queue.is_empty():
					visited[tz][tx] = true
					queue.append(Vector2i(tx, tz))

	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx_i: int = c.x + d.x
			var nz_i: int = c.y + d.y
			if nx_i >= 0 and nx_i < nx and nz_i >= 0 and nz_i < nz:
				if walkable[nz_i][nx_i] and not visited[nz_i][nx_i]:
					visited[nz_i][nx_i] = true
					queue.append(Vector2i(nx_i, nz_i))

	# Check reachability of every named target POI!
	var poi_results := {}
	var all_reached := true
	for tname in targets.keys():
		var tv: Vector2 = targets[tname]
		var tx := clampi(int(round((tv.x - x_min) / STEP_M)), 0, nx - 1)
		var tz := clampi(int(round((tv.y - z_min) / STEP_M)), 0, nz - 1)
		var reached := false
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var rx := clampi(tx + dx, 0, nx - 1)
				var rz := clampi(tz + dz, 0, nz - 1)
				if visited[rz][rx]:
					reached = true
		poi_results[tname] = reached
		if not reached:
			all_reached = false

	# Count any unreachable walkable islands ('X') outside explicitly marked staff-only zones (e.g. behind bar)!
	var unreachable_cells := 0
	var lines: Array[String] = []
	for iz in range(nz):
		var line := ""
		var wz := z_min + iz * STEP_M
		for ix in range(nx):
			var wx := x_min + ix * STEP_M
			if visited[iz][ix]:
				line += "."
			elif walkable[iz][ix]:
				var in_staff := false
				for r: Rect2 in staff_rects:
					if r.has_point(Vector2(wx, wz)):
						in_staff = true
						break
				if in_staff:
					line += "s"
				else:
					line += "X"
					unreachable_cells += 1
					print("ISOLATED ", Vector3(wx,floor_y,wz))
			else:
				line += "#"
		lines.append(line)

	return {"ok": all_reached and unreachable_cells == 0, "pois": poi_results, "ascii": lines, "reachable_cells": queue.size(), "unreachable_cells": unreachable_cells}


func _audit_tavern_interior() -> bool:
	print("\n-- [1] BeautyCornerTavernInterior Dual-Floor Flow Audit --")
	var room := (load("res://scenes/overworld/BeautyCornerTavernInterior.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(room)
	var p := room.get_node("Player") as CharacterBody3D
	p.set("control_enabled", false)
	await physics_frame
	await process_frame
	await physics_frame

	var space := room.get_world_3d().direct_space_state
	var prid := p.get_rid()

	# A. Floor 1 & Floor 2 2D Capsule Flood-Fill Reachability Maps
	var f1_map := _sample_floor_map(space, 0.0, -7.2, 7.2, -4.8, 4.8, Vector2(0.0, 3.65), {
		"1F_SouthExit": Vector2(0.0, 4.30),
		"1F_NW_BarFront": Vector2(-3.8, -1.2),
		"1F_NE_HearthRug": Vector2(2.6, -1.8),
		"1F_StairFoot": Vector2(6.35, 3.05),
	}, prid, [Rect2(-7.2, -4.6, 5.4, 2.2)]) # Behind NW bar counter = barkeep staff-only area
	print("  Floor 1 Flood-Fill: reachable=%d unreachable=%d pois=%s" % [f1_map["reachable_cells"], f1_map["unreachable_cells"], str(f1_map["pois"])])

	var f2_map := _sample_floor_map(space, 3.20, -7.2, 10.0, -4.8, 4.8, Vector2(6.35, -3.40), {
		"2F_StairLanding": Vector2(6.35, -3.40),
		"2F_EastGallery": Vector2(4.65, -2.00),
		"2F_CorridorCenter": Vector2(0.0, 1.20),
		"2F_WestGuestSuite": Vector2(-4.1, -2.80),
		"2F_EastChimneyRoom": Vector2(1.3, -2.80),
		"2F_BalconyFoyer": Vector2(6.40, 3.65),
		"2F_BalconyDoorway": Vector2(7.60, 3.65),
		"2F_EastBalcony": Vector2(8.80, 2.20),
	}, prid)
	print("  Floor 2 Flood-Fill: reachable=%d unreachable=%d pois=%s" % [f2_map["reachable_cells"], f2_map["unreachable_cells"], str(f2_map["pois"])])
	print("  Floor 2 Walkability Map (N=top, E=right; '.'=reachable, 'X'=UNREACHABLE, '#'=blocked):")
	for ln in f2_map["ascii"]:
		print("    " + ln)

	# B. Continuous Zero-Teleport End-to-End Walk from REAL 1F Spawn -> Stairs -> 2F -> Both Rooms -> Wide Balcony Foyer -> East Balcony -> Back to 1F!
	var chain := [
		["1F Center",            Vector3( 0.00, 0.0,  1.00)],
		["1F NE Hearth",         Vector3( 2.60, 0.0, -1.20)],
		["1F SE Before Stairs",  Vector3( 4.80, 0.0,  3.15)],
		["1F Stair Foot",        Vector3( 6.35, 0.0,  3.15)],
		["2F Stair Top Landing", Vector3( 6.35, 3.2, -3.40)],
		["2F East Gallery N",    Vector3( 4.65, 3.2, -3.20)],
		["2F East Gallery Mid",  Vector3( 4.65, 3.2,  0.50)],
		["2F Corridor Center",   Vector3( 0.00, 3.2,  1.00)],
		["2F West Suite Door",   Vector3(-4.05, 3.2, -0.50)],
		["2F West Suite Inside", Vector3(-4.05, 3.2, -2.80)],
		["2F Back to Corridor",  Vector3(-4.05, 3.2,  1.00)],
		["2F East Room Door",    Vector3( 1.32, 3.2, -0.50)],
		["2F East Room Inside",  Vector3( 1.32, 3.2, -2.80)],
		["2F Balcony Foyer W",   Vector3( 4.40, 3.2,  3.65)],
		["2F Balcony Foyer E",   Vector3( 6.40, 3.2,  3.65)],
		["2F Balcony Doorway",   Vector3( 7.60, 3.2,  3.65)],
		["2F East Balcony",      Vector3( 8.80, 3.2,  2.20)],
		["Back through Doorway", Vector3( 7.60, 3.2,  3.65)],
		["Back to Foyer W",      Vector3( 4.40, 3.2,  3.65)],
		["Back to Gallery N",    Vector3( 4.65, 3.2, -3.20)],
		["Back to Stair Top",    Vector3( 6.35, 3.2, -3.20)],
		["Descend to 1F Foot",   Vector3( 6.35, 0.0,  3.15)],
		["1F SE Around Table",   Vector3( 4.60, 0.0,  3.85)],
		["Back to 1F South Exit",Vector3( 0.00, 0.0,  3.65)],
	]
	var chain_ok := true
	for wp in chain:
		var res := await _walk_to(p, wp[1])
		print("  [%s] %-22s pos=(%.2f, %.2f, %.2f) steps=%d blocker=%s" % [
			"PASS" if res["ok"] else "FAIL", wp[0],
			(res["pos"] as Vector3).x, (res["pos"] as Vector3).y, (res["pos"] as Vector3).z,
			res["steps"], res["blocker"]
		])
		if not res["ok"]:
			chain_ok = false
			break

	room.queue_free()
	await process_frame
	return bool(f1_map["ok"]) and bool(f2_map["ok"]) and chain_ok


func _audit_beauty_corner_outdoor() -> bool:
	print("\n-- [2] BeautyCornerDemo Outdoor Flow Audit --")
	var demo := (load("res://scenes/overworld/BeautyCornerDemo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(demo)
	var p := demo.get_node("Player") as CharacterBody3D
	p.set("control_enabled", false)
	await physics_frame
	await process_frame
	await physics_frame

	var chain := [
		["Tavern Front Porch",  Vector3(-2.15, 0.0,  1.25)],
		["Lower Plaza East",    Vector3( 3.65, 0.0,  1.80)],
		["Upper Terrace Top",   Vector3( 3.65, 2.66, -6.40)],
		["Behind Tavern NW",    Vector3(-2.60, 2.66, -6.40)],
		["Back to Upper East",  Vector3( 3.65, 2.66, -6.40)],
		["Descend to Lower",    Vector3( 3.65, 0.0,  2.20)],
		["Lower Plaza SW",      Vector3(-8.05, 0.0,  2.30)],
		["West Alley Mid",      Vector3(-8.05, 0.0, -0.80)],
	]
	var ok := true
	for wp in chain:
		var res := await _walk_to(p, wp[1])
		print("  [%s] %-22s pos=(%.2f, %.2f, %.2f) steps=%d blocker=%s" % [
			"PASS" if res["ok"] else "FAIL", wp[0],
			(res["pos"] as Vector3).x, (res["pos"] as Vector3).y, (res["pos"] as Vector3).z,
			res["steps"], res["blocker"]
		])
		if not res["ok"]:
			ok = false
			break

	demo.queue_free()
	await process_frame
	return ok


func _audit_town_terrain() -> bool:
	var town := (load("res://scenes/overworld/AbyssEdgeTownV2.tscn") as PackedScene).instantiate()
	town.buildings_enabled = false  # Bare terrain loop deliberately traverses the parcels.
	root.add_child(town)
	var p := town.get_node("Player") as CharacterBody3D
	p.set_physics_process(false)
	await physics_frame
	await physics_frame
	var ok := true
	var space := p.get_world_3d().direct_space_state
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_F
	toggle.pressed = true
	town._unhandled_key_input(toggle)
	var preview := town.get_node("ForestPreview") as StaticBody3D
	ok = not preview.visible and preview.collision_layer == 0
	town._unhandled_key_input(toggle)
	ok = ok and preview.visible and preview.collision_layer == 1
	toggle.keycode = KEY_TAB
	toggle.pressed = true
	town._unhandled_key_input(toggle)
	ok = ok and town.get_node("Overview").current
	town._unhandled_key_input(toggle)
	ok = ok and town.get_node("Camera").current
	toggle.keycode = KEY_B
	town._unhandled_key_input(toggle)
	ok = ok and town.get_node("Sketch").current
	town._unhandled_key_input(toggle)
	ok = ok and town.get_node("Camera").current
	toggle.keycode = KEY_C
	town._unhandled_key_input(toggle)
	var blueprint := town.get_node("Blueprint") as Camera3D
	ok = ok and blueprint.current
	for lot in town.get_node("Plan").lots.values():
		ok = ok and blueprint.is_position_in_frustum(lot.door)
	town._unhandled_key_input(toggle)
	ok = ok and town.get_node("Camera").current
	var landings := {
		"Lower": Vector3(-10, 0, 6), "West": Vector3(-18, 4.6, -2),
		"Central": Vector3(-4, 5.2, -2), "Spur": Vector3(9, 6.6, -16),
		"Upper": Vector3(-3, 10.2, -25),
		"Woodland": Vector3(-13,-4,39)
	}
	for id in landings:
		var plate := town.find_child("Plateau_" + id, true, false) as MeshInstance3D
		if not plate:
			town.queue_free()
			return false
		var bounds := plate.get_aabb()
		var center: Vector3 = landings[id]
		var start := Vector2(center.x, center.z)
		var targets := {"landing": start}
		match id:
			"Central": targets["guild_balcony"] = Vector2(10, -5.75)
			"West": targets["western_lawn"] = Vector2(-24, -17)
			"Upper": targets["north_garden"] = Vector2(-3, -33)
			"Lower": targets["fountain_lip"] = Vector2(4, 28)
		var audit := _sample_floor_map(space, center.y, bounds.position.x, bounds.end.x,
			bounds.position.z, bounds.end.z, start, targets, p.get_rid())
		print("Terrain ", center.y, " m: ", audit.reachable_cells, " reachable, ", audit.unreachable_cells, " isolated")
		ok = ok and audit.ok
	# Reject stale Blender exports after the layout or crossing dimensions change.
	ok = _check_infrastructure(town) and ok
	var bridge := town.find_child("ArchBridge_pier_w", true, false) as MeshInstance3D
	ok = ok and bridge != null and bridge.is_in_group("hd2d_occluder")
	ok = ok and town.surface_sound(Vector3(11, 0, 23)) == "wood"
	ok = ok and town.surface_sound(Vector3(20, 5.2, -2)) == "wood"
	ok = ok and town.surface_sound(Vector3(-10.5, 4.9, -9)) == "stone"
	ok = ok and town.surface_sound(Vector3(-12, 0, -9)) == "step"
	# Planks are a surface finish. The entire approach must hit the market itself.
	var lower := town.find_child("Plateau_Lower", true, false)
	for i in 41:
		for side in [-.9, 0, .9]:
			var pos := Vector3(6+i*.2,0,23+side)
			var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP, pos-Vector3.UP)
			ray.exclude = [p.get_rid()]
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider.get_parent() != lower or absf(hit.position.y) > .01:
				print("Missing solid plaza at ", pos)
				ok = false
	var route := [
		Vector3(-18,0,10), Vector3(-18,2.3,3.75), Vector3(-18,4.6,-2), Vector3(-24,4.6,-10),
		Vector3(-17,4.6,-9), Vector3(-4,5.2,-9), Vector3(-17,4.6,-9),
		Vector3(-18,4.6,-2), Vector3(-18,0,10), Vector3(-4,0,10),
		Vector3(-4,5.2,-2), Vector3(9,5.2,-5), Vector3(12,5.2,-5),
		Vector3(27,5.2,.625), Vector3(12,5.2,-5), Vector3(9,5.2,-5),
		Vector3(9,6.6,-16), Vector3(9,5.2,-5), Vector3(-3,5.2,-13),
		Vector3(-3,10.2,-25), Vector3(-10,10.2,-34),
		Vector3(-3,10.2,-25), Vector3(-3,5.2,-13), Vector3(-4,5.2,-2),
		Vector3(-4,0,10), Vector3(-10,0,6), Vector3(-10,0,-12),
		Vector3(-10,0,6), Vector3(-4,0,10), Vector3(8,0,10), Vector3(-4,0,10), Vector3(-10,0,6)]
	for point: Vector3 in route:
		var step := await _walk_to(p, point)
		if is_equal_approx(point.y, 2.3) and step.ok:
			var sideways := await _walk_to(p, Vector3(-15, 2.3, 3.75), 45)
			if sideways.ok or p.position.x > -17 or p.position.y < 1.9:
				print("West ramp guard failed: ", sideways)
				ok = false
			continue
		if not step.ok or absf(p.position.y-point.y) > 0.1:
			print("Terrain failed at ", point, " ", step)
			ok = false
			break
	# Walk into the south retaining wall from the spawn side without teleporting.
	if ok:
		var edge := await _walk_to(p, Vector3(-10, 0, 33), 380)
		ok = not edge.ok and p.position.z > 26 and edge.min_y >= -0.05 and p.is_on_floor()
		if not ok:
			print("South guard failed: ", edge)
	print("Terrain continuous loop and edge guard: ", ok)
	town.queue_free()
	await process_frame
	return ok


func _audit_town_plan() -> bool:
	var town := (load("res://scenes/overworld/AbyssEdgeTownV2.tscn") as PackedScene).instantiate()
	root.add_child(town)
	var p := town.get_node("Player") as CharacterBody3D
	p.set_physics_process(false)
	await physics_frame
	await physics_frame
	var plan := town.get_node("Plan")
	var space := p.get_world_3d().direct_space_state
	var ok := true
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_P
	toggle.pressed = true
	plan._unhandled_key_input(toggle)
	ok = plan.visible and plan.get_node("Legend").visible
	plan._unhandled_key_input(toggle)
	ok = ok and not plan.visible and not plan.get_node("Legend").visible
	# Check a full metre of clearance along the south wall, behind the house.
	var lane := PhysicsShapeQueryParameters3D.new()
	lane.shape = CapsuleShape3D.new()
	lane.shape.radius = .5
	lane.shape.height = 1.4
	lane.exclude = [p.get_rid()]
	var wall_path := ["west_lane", "west_lane/wall_west", "wall_west", "wall_home", "wall_turn", "wall_turn/fork", "fork"]
	for i in range(1, wall_path.size()):
		var start_point: Vector3 = plan.points[wall_path[i-1]]
		var end_point: Vector3 = plan.points[wall_path[i]]
		for j in 25:
			var at := start_point.lerp(end_point, j/24.0)
			lane.transform = Transform3D(Basis.IDENTITY, at+Vector3.UP*.74)
			if not space.intersect_shape(lane, 1).is_empty():
				print("Wall lane blocked at ", at)
				ok = false
				break
	var occupied: Array[Dictionary] = plan.reservations.duplicate()
	for id in plan.lots:
		var plot: Dictionary = plan.lots[id]
		var clearance := Geometry2D.offset_polygon(plot.polygon, .3, Geometry2D.JOIN_MITER)[0]
		var inner := Geometry2D.offset_polygon(plot.polygon, -.002)[0]
		for c in town.crossings:
			var a := Vector2(c[0].x, c[0].z)
			var b := Vector2(c[1].x, c[1].z)
			var side: Vector2 = (b-a).normalized().orthogonal() * town.half_width
			if not Geometry2D.intersect_polygons(clearance, PackedVector2Array([a-side,b-side,b+side,a+side])).is_empty():
				print("Ramp conflict: ", id)
				ok = false
		for other in occupied:
			if not Geometry2D.intersect_polygons(inner, other.polygon).is_empty():
				print("Plan conflict: ", id, " / ", other.id)
				ok = false
		var envelope := Rect2(clearance[0], Vector2.ZERO)
		for corner in clearance:
			envelope = envelope.expand(corner)
		occupied.append({"id":id, "rect":envelope, "height":plot.height, "polygon":clearance})
	# Check full strips and parcels against actual ground, including concave cliff lips.
	for item in occupied:
		var area: Rect2 = item.rect.grow(-0.01)
		var steps := (area.size / 0.35).ceil()
		var supported := true
		for i in int(steps.x)+1:
			for j in int(steps.y)+1:
				var at := area.position + area.size * Vector2(i,j) / steps
				if not Geometry2D.is_point_in_polygon(at, item.polygon):
					continue
				var pos := Vector3(at.x, item.height, at.y)
				var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*0.3, pos-Vector3.UP*0.1)
				ray.exclude = [p.get_rid()]
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or absf(hit.position.y-pos.y) > 0.04:
					print("Unsupported plan area ", item.id, " at ", pos, " ", hit)
					ok = false
					supported = false
					break
			if not supported:
				break
	for district in town.PLAN.data.districts:
		var targets := {}
		var start := Vector2.ZERO
		for plot in town.PLAN.data.plots:
			if town.PLAN.data.junctions[plot.access][0] == district:
				var point: Vector3 = plan.points["door_"+plot.id]
				targets[plot.id] = Vector2(point.x, point.z)
				var road: Vector3 = plan.points[plot.access]
				start = Vector2(road.x, road.z)
		if targets.is_empty():
			continue
		var plate := town.find_child("Plateau_"+district, true, false) as MeshInstance3D
		var bounds := plate.get_aabb()
		var audit := _sample_floor_map(space, town.PLAN.data.districts[district].height,
			bounds.position.x, bounds.end.x, bounds.position.z, bounds.end.z, start, targets, p.get_rid())
		print("Built ", district, " isolated ", audit.unreachable_cells, " ok ", audit.ok)
		ok = ok and audit.ok
	var buildings := town.get_node("Buildings")
	ok = ok and buildings.visible and buildings.get_child_count() == plan.lots.size()
	for id in plan.lots:
		var body := buildings.get_node(id) as StaticBody3D
		var lot: Dictionary = plan.lots[id]
		var exterior := body.get_node("Exterior")
		var socket := exterior.get_node("Door" if exterior.has_node("Door") else "Operate") as Marker3D
		var target: Vector3 = plan.points["door_"+id]
		var delta: Vector3 = target-socket.global_position
		var normal: Vector3 = lot.normal
		if not body.basis.z.is_equal_approx(normal) or not delta.normalized().is_equal_approx(normal):
			print("Entrance misaligned ", id)
			ok = false
		for mesh in exterior.find_children("*", "MeshInstance3D", true, false):
			var bounds: AABB = body.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			var area := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
			area.position += lot.rect.get_center()
			if not lot.rect.encloses(area) or not mesh.is_in_group("hd2d_occluder"):
				print("Exterior outside lot or missing occlusion ", id)
				ok = false
		var ray := PhysicsRayQueryParameters3D.create(target+Vector3.UP*.5, body.position+Vector3.UP*.5)
		ray.exclude = [p.get_rid()]
		if space.intersect_ray(ray).get("collider") != body:
			print("Missing frontage collision ", id)
			ok = false
	var visited := {}
	var path: Array[String] = []
	_plan_route(plan.links, "spawn", visited, path)
	ok = ok and visited.size() == plan.points.size() and not plan.lots.is_empty()
	for id in path:
		var goal: Vector3 = plan.points[id]
		var step := await _walk_to(p, goal, 360, 0.12)
		if not step.ok or absf(p.position.y-goal.y) > 0.32:
			print("Plan walk failed: ", id, " ", step)
			ok = false
			break
		if id.begins_with("door_"):
			town._process(1.0)
			var camera := town.get_node("Camera") as Camera3D
			camera._process(1.0)
			var readable := false
			for label in town.frontage_labels:
				if label.visible and buildings.get_node(id.trim_prefix("door_")).is_ancestor_of(label):
					readable = camera.is_position_in_frustum(label.global_position) and label.no_depth_test
			if not readable:
				print("Hidden entrance ", id)
				ok = false
	print("Town plan: ", plan.lots.size(), " lots, ", visited.size(), " connected points, round trip ", ok)
	town.queue_free()
	await process_frame
	return ok


func _plan_route(links: Dictionary, id: String, visited: Dictionary, path: Array[String]) -> void:
	visited[id] = true
	path.append(id)
	for next in links[id]:
		if not visited.has(next):
			_plan_route(links, next, visited, path)
			path.append(id)


func _audit_forest_gate() -> bool:
	var town := "res://scenes/overworld/AbyssEdgeTownV2.tscn"
	var forest := "res://scenes/overworld/RuinsCampOverworld.tscn"
	if change_scene_to_file(town) != OK:
		return false
	await scene_changed
	# Walk down the eastern lookout stairs, turn west on the forest floor, then
	# return from the common forest gate via the south wall stairs.
	var ok := await _reach_axis("move_down", 2, 11)
	if ok:
		ok = await _reach_axis("move_right", 0, -6.5)
	if ok:
		ok = await _reach_axis("move_down", 2, 23)
	if ok:
		ok = await _reach_axis("move_right", 0, 14)
	if ok:
		ok = await _reach_axis("move_down", 2, 35)
	if ok:
		ok = await _reach_axis("move_left", 0, 7)
	if ok:
		ok = await _reach_axis("move_down", 2, 39)
	if ok:
		ok = await _reach_axis("move_left", 0, -13)
	if ok:
		ok = await _walk_through_gate("move_down", forest, "south_exit", "SouthTownPortal")
	if ok:
		ok = await _walk_through_gate("move_down", town, "from_forest", "SouthGatePortal")
	if ok:
		ok = await _reach_axis("move_up", 2, 26)
	print("Eastern descent to southern forest and back up the wall: ", ok)
	unload_current_scene()
	await process_frame
	return ok


func _walk_through_gate(action: String, destination: String, spawn: String, gate: String) -> bool:
	Input.action_press(action)
	for i in 360:
		await physics_frame
		if current_scene == null or current_scene.scene_file_path == destination:
			break
	Input.action_release(action)
	for i in 12:
		await physics_frame
	if current_scene == null or current_scene.scene_file_path != destination:
		return false
	var player := current_scene.get_node("Player") as CharacterBody3D
	var marker := current_scene.get_node("Spawns/" + spawn) as Marker3D
	var portal := current_scene.get_node("Portals/" + gate) as Area3D
	return player.is_on_floor() and not portal.overlaps_body(player) and player.position.distance_to(marker.position) < 0.25

func _reach_axis(action: String, axis: int, target: float) -> bool:
	var p := current_scene.get_node("Player") as CharacterBody3D
	Input.action_press(action)
	var previous := p.position
	var ok := false
	for i in 600:
		await physics_frame
		if p.position.distance_to(previous) > 0.3:
			break
		previous = p.position
		if absf(p.position[axis]-target) < 0.08:
			ok = true
			break
	Input.action_release(action)
	if not ok:
		print("Descent failed ", action, " at ", p.position)
	return ok

func _check_infrastructure(town: Node3D) -> bool:
	var root_mesh := town.get_node("Infrastructure")
	var roads := town.get_node("Roads") as MeshInstance3D
	if not roads.mesh or roads.mesh.get_surface_count() != 1:
		return false
	var data: Dictionary = town.PLAN.data
	for rail in data.cliff_rails:
		if not root_mesh.find_child("Rail_" + rail.id, true, false):
			return false
	for i in data.crossings.size():
		var spec: Dictionary = data.crossings[i]
		var prefix: String = "ArchBridge" if spec.kind == "arch" else spec.kind
		var span := root_mesh.find_child(prefix + "_" + spec.access[0], true, false) as MeshInstance3D
		if not span:
			return false
		var bounds := span.global_transform * span.get_aabb()
		var high: Vector3 = town.crossings[i][0]
		var low: Vector3 = town.crossings[i][1]
		var axis := Vector2(high.x-low.x, high.z-low.z).abs()
		var expected: Vector2 = axis + axis.normalized().orthogonal().abs() * data.crossing_width
		# The arch dressing protrudes 8 cm on each side.
		if spec.kind == "arch":
			expected += axis.normalized().orthogonal().abs() * 0.16
		var center := (high+low)/2
		var delta := bounds.get_center()-center
		if Vector2(delta.x,delta.z).length() > 0.03 or absf(bounds.end.y-high.y-1.015) > 0.03 or Vector2(bounds.size.x,bounds.size.z).distance_to(expected) > 0.03:
			print("Rebuild infrastructure for ", span.name, ": ", bounds)
			return false
	return true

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
	ok_all = (await _audit_modular_street()) and ok_all
	ok_all = (await _audit_town_route()) and ok_all
	ok_all = (await _audit_tavern_interior("TavernRPG")) and ok_all
	print("=== Flow QA Final Status: %s ===" % ("PASS" if ok_all else "FAIL"))
	quit(0 if ok_all else 1)


func _walk_to(p: CharacterBody3D, target: Vector3, max_steps: int = 360) -> Dictionary:
	var min_y := p.global_position.y
	var max_fall_v := 0.0
	var last_collider := ""
	for step in range(max_steps):
		var dx := target.x - p.global_position.x
		var dz := target.z - p.global_position.z
		var dist_xz := Vector2(dx, dz).length()
		if dist_xz < 0.32:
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
						last_collider = str((obj as Node).get_path())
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
			else:
				line += "#"
		lines.append(line)

	return {"ok": all_reached and unreachable_cells == 0, "pois": poi_results, "ascii": lines, "reachable_cells": queue.size(), "unreachable_cells": unreachable_cells}


func _audit_tavern_interior(scene := "BeautyCornerTavernInterior") -> bool:
	print("\n-- [1] %s Dual-Floor Flow Audit --" % scene)
	var room := (load("res://scenes/overworld/%s.tscn" % scene) as PackedScene).instantiate() as Node3D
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


func _audit_modular_street() -> bool:
	print("-- [3] Modular street and two-floor return links --")
	var path := "res://scenes/overworld/ModularStreet.tscn"
	var street := (load(path) as PackedScene).instantiate()
	root.add_child(street)
	var player := street.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	var road: Array = street.layout.road
	var start := Vector2(player.position.x, player.position.z)
	var targets := {}
	for b in street.layout.buildings:
		targets[b.id] = Vector2(b.x, 1)
	var space := player.get_world_3d().direct_space_state
	var flood := _sample_floor_map(space, 0, road[0], road[2], 0, road[3], start, targets, player.get_rid())
	var ok := bool(flood.ok) and targets.size() > 0
	print("  Street reachable=%d isolated=%d doors=%s" % [flood.reachable_cells, flood.unreachable_cells, flood.pois])
	for b in street.layout.buildings:
		var door: Area3D = street.doors[b.id]
		var approach := Vector3(b.x, 0, start.y)
		var landing := Vector3(b.x, 0, 1)
		var reached := true
		for point in [approach, landing]:
			var step := await _walk_to(player, point, 1000)
			reached = reached and step.ok and step.min_y >= -0.05
		await physics_frame
		reached = reached and door.overlaps_body(player)
		# A 1m wide approach must remain clear from road to trigger.
		var clearance := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, CAPSULE_H, start.y - 1)
		clearance.shape = box
		clearance.transform.origin = (approach + landing)/2 + Vector3.UP * .65
		clearance.exclude = [player.get_rid()]
		reached = reached and space.intersect_shape(clearance).is_empty()
		var room := (load(door.get("target_scene_path")) as PackedScene).instantiate()
		var exit := room.get_node("TavernExitDoorPortal")
		reached = reached and exit.get("target_scene_path") == path and is_equal_approx(exit.get("target_spawn_pos").x, b.x)
		reached = reached and room.get_node("WeatherController").get("building_label") == b.label
		room.free()
		var back := await _walk_to(player, approach)
		reached = reached and back.ok
		print("  [%s] %s" % ["PASS" if reached else "FAIL", b.id])
		ok = ok and reached
	var home := await _walk_to(player, Vector3(start.x, 0, start.y), 1000)
	street.queue_free()
	await process_frame
	return ok and home.ok


func _audit_town_route() -> bool:
	print("-- [4] Orphanage to tavern via guild bridge and back --")
	var town := (load("res://scenes/overworld/AbyssEdgeTown.tscn") as PackedScene).instantiate()
	root.add_child(town)
	town.place_party_at_spawn("from_orphanage", null)
	var p := town.get_node("Player") as CharacterBody3D
	p.set_physics_process(false)
	await physics_frame
	await physics_frame
	var route := [
		Vector3(-14.8, 7.2, -14.4), Vector3(-13.5, 7.2, -15.45), Vector3(-7.2, 7.2, -15.45),
		Vector3(-7.2, 3.6, -3.8), Vector3(-16.2, 3.6, -3.8),
		Vector3(-16.3, 3.6, -1.7), Vector3(-17.25, 3.6, -0.15), Vector3(-20.3, 3.6, -0.15)
	]
	var ok := true
	var door := Vector3(-20.75, 3.6, -1.4)
	var back := route.duplicate()
	back.reverse()
	for destination in route + [door] + back:
		var step := await _walk_to(p, destination)
		if not step.ok or step.min_y < 3.45:
			print("  FAIL: ", destination, " ", step)
			ok = false
			break
		if destination == door:
			await physics_frame
			ok = town.get_node("Portals/TavernDoorPortal").overlaps_body(p)
	town.queue_free()
	await process_frame
	print("  Town round trip: ", ok)
	return ok

extends SceneTree
## Run with godot --headless --script res://tests/smoke.gd.
## An isolated campaign exercises real targeting, transactions and progression.
## For physical travel between the same stations, see the exploration test.

const Temple = preload("res://scripts/temple.gd")
const Scene = preload("res://temple.tscn")
var game: Temple
var slot := "user://smoke-%d.json" % Time.get_ticks_usec()
var errors := 0
var count := 0
var handovers := 0
var positions := {}
var station: Transform3D


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, detail: String) -> bool:
	if not condition:
		push_error(detail)
		errors += 1
	return condition


func aim(point: Vector3) -> void:
	var offset := point - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = clampf(atan2(offset.y, Vector2(offset.x, offset.z).length()), -1.53, 1.5)


func stand(at: Vector2) -> void:
	game.player.position = Vector3(at.x, .01, -at.y)


func approach(index: int) -> bool:
	var start := game._nearest_cell(game.plan())
	var first := game.loose.spot(index, 0)
	var goal := game._nearest_cell(Vector2(first.x, -first.z))
	var route := game.grid.get_point_path(start, goal)
	if not check(not route.is_empty(), "No route to pile %d" % index):
		return false
	stand(route[maxi(0, route.size() - 5)])
	return true


func find_warden() -> bool:
	var w := game.warden_plan()
	var start := game._nearest_cell(game.plan())
	for i in range(16):
		var cell := game._nearest_cell(w + Vector2.RIGHT.rotated(i*TAU/16) * 1.4)
		stand(Vector2(cell) * game.STEP)
		aim(Vector3(w.x, 1.3, -w.y))
		if game._in_range() and not game.grid.get_point_path(start, cell).is_empty():
			return true
	return check(false, "No accessible handover point near Warden at %s" % w)


func reject_remote() -> void:
	var w := game.warden_plan()
	stand(Vector2(0, -31) if w.y > -10 else Vector2(0, 8))
	var gold := game.book.gold
	var value := game.book.price()
	check(value > 0 and not game._in_range(), "Remote handover test setup")
	game.sell()
	check(game.book.gold == gold and game.book.price() == value, "Remote sale was accepted")


func handover() -> bool:
	check(game.warden.global_transform == station and not game.warden.moving, "Unexpected change of Warden station")
	if not find_warden():
		return false
	var gold := game.book.gold
	var value := game.book.price()
	game.sell()
	handovers += 1
	return check(value > 0 and game.book.price() == 0 and game.book.gold == gold + value,
			"Warden receipt %d differs from the quoted price" % handovers)


func shop() -> void:
	var book := game.book
	# Save for both bags before the first broom, then unlock sorting and range.
	var order := [1, 2, 0, 3]
	if book.levels[1] < 2:
		order = [1]
	elif book.levels[0] < 1:
		order = [0]
	elif book.levels[2] < 1:
		order = [2]
	elif book.levels[0] < 2:
		order = [0]
	elif book.levels[3] < 1:
		order = [3]
	for tool: int in order:
		var cost := book.cost(tool)
		if cost <= 0 or cost > book.gold or book.locked(tool):
			continue
		var old := book.levels[tool]
		var balance := book.gold
		game.open("tools")
		game.buy(tool)
		game.back()
		check(book.levels[tool] == old + 1 and book.gold == balance-cost, "Shop receipt for tool %d" % tool)
		if tool == 1 and old < 2:
			check(book.capacity() == (5 if old == 0 else 10), "Early bag capacity")
			check(book.locked(0) == (old == 0), "Broom prerequisite")
		if tool == 0 and old == 0:
			check(cost == 20 and not book.locked(2) and book.locked(3), "First broom unlocks sorting")
		if tool == 0 and old == 1:
			check(book.power() > 1 and not book.locked(3), "Second broom unlocks Warden range")


func take(index: int, piece: int) -> bool:
	var book := game.book
	var prop := game.loose.piece(index, piece)
	var id := Vector2i(index, piece)
	var bin := book.stored(id)
	if bin >= 0:
		if not check(not prop.visible and not positions.has(id), "Duplicate stored piece %s" % id):
			return false
		stand(game.storage.approach(bin))
		aim(game.storage.point(bin))
		game._focus_interaction()
		if not check(game.focus_kind == "storage" and game.focus_index == bin, "Reach container %d" % bin):
			return false
		game.interact()
		var before := book.total_left()
		game.take_stored(id)
		game.back()
		positions[id] = true
		count += 1
		return check(book.total_left() == before - 1 and book.cargo.has(id) and book.stored(id) == -1
				and book.masks[index] & (1 << piece) != 0, "Take stored piece %s" % id)
	if not check(prop.is_visible_in_tree(), "Missing loose piece %d/%d" % [index,piece]):
		return false
	var point: Vector3 = game.loose.spot(index, piece)
	var key := Vector3i((point * 1000).round())
	if not check(point.is_finite() and not positions.has(key), "Duplicate or invalid piece centre %d/%d" % [index,piece]):
		return false
	positions[key] = true
	var prior := book.masks[index]
	var remaining := book.left[index]
	var held := book.trash + book.scrap
	for angle in range(-1, 16):
		if angle >= 0:
			var around := Vector2(point.x,-point.z) + Vector2.RIGHT.rotated(angle*TAU/16)*1.18
			stand(Vector2(game._nearest_cell(around)) * game.STEP)
		aim(point)
		# A more distant target can fall behind an intervening object. Try a
		# closer, clear angle before taking the piece under the reticle.
		var candidates := game._candidates(false, false)
		if candidates.is_empty() or candidates[0] != Vector2i(index,piece):
			continue
		if game.collect(index) == 0:
			continue
		count += 1
		return check(not prop.visible and book.masks[index] == (prior | (1 << piece)) and book.left[index] == remaining-1
				and book.trash + book.scrap == held+1, "Wrong piece lifted at %d/%d" % [index,piece])
	return check(false, "Could not lift piece %d/%d at %s" % [index,piece,point])


func recover_find(index: int) -> bool:
	# Use world targeting and the same recovery path as E. Check all 25
	# authored placements against the actual walls, pews and door colliders.
	var point := game.find_points[index]
	for angle in range(16):
		var around := Vector2(point.x, -point.z) + Vector2.RIGHT.rotated(angle*TAU/16)*1.18
		stand(Vector2(game._nearest_cell(around)) * game.STEP)
		aim(point)
		game._focus_interaction()
		if game.focus_kind == "find" and game.focus_index == index:
			var cargo := game.book.price()
			game.interact()
			return check(game.book.price() == cargo and game.book.discovered(index), "Recover find %d" % index)
	return check(false, "No interaction angle for find %d at %s" % [index, point])


func clear_pile(i: int) -> bool:
	var book := game.book
	var room := floori(i / 6.0)
	check(game.area_at(game.points[i]) == room, "Incorrect area name at pile %d" % i)
	if not approach(i):
		return false
	var find_no := book.find_at(i)
	if find_no >= 0:
		check(game.find_models[find_no] != null and game.find_models[find_no].visible, "Missing find %d" % find_no)
	# Collect in reverse slot order. Taking the first available bit by default
	# would fail on the very first pickup.
	for piece in range(book.left[i]-1, -1, -1):
		if book.trash + book.scrap == book.capacity():
			if not handover():
				return false
			shop()
			if not approach(i):
				return false
		if not take(i, piece):
			return false
		if count == 1:
			aim(game.loose.spot(i, piece-1))
			check(game.collect(i) == 0 and book.left[i] == piece, "A second piece fit in the starting hand")
			reject_remote()
		if count == 6:
			check(book.capacity() == 5 and book.levels[1] == 1, "First five coins did not buy the bag")
		if find_no >= 0 and piece > 0:
			check(not book.discovered(find_no), "Premature discovery at pile %d" % i)
	check(book.left[i] == 0, "Debris still present in pile %d" % i)
	if find_no >= 0:
		check(book.exposed(find_no) and not book.discovered(find_no) and game.find_models[find_no].visible,
				"Find %d should wait for interaction" % find_no)
		if not recover_find(find_no):
			return false
		check(game.pickup == find_no and book.discovered(find_no), "Missing discovery %d" % find_no)
		check(game.find_models[find_no] != null and not game.find_models[find_no].visible, "Visible find %d" % find_no)
	return errors == 0


func run() -> void:
	game = Scene.instantiate() as Temple
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	station = game.warden.global_transform
	for frame in range(12):
		await physics_frame
	var book := game.book
	check(book.total_left() == 1632 and book.capacity() == 1, "Starting inventory")
	check(book.locked(0) and not book.locked(1) and book.locked(2) and book.locked(3), "Shop prerequisites")
	check(game.points.size() == 96 and game.find_models.size() == 25, "Missing placements")
	check(game.eyes.far > 160 and game.eyes.environment != null, "Missing sky or distant hills")
	check(game.player.is_on_floor(), "No floor at the entrance")
	aim(game.loose.spot(0, 0))
	check(game.collect(0) == 0, "Out-of-reach cleanup from the entrance")
	# Doors and storage exercise the key route separately. Open all eight
	# here so the cleanup run can cross between areas in arbitrary order.
	for bin: int in Temple.Plan.KEYS:
		check(book.claim_key(bin), "Claim key from %s" % bin)
		check(book.set_door(Temple.Plan.key_in(bin), true), "Open matching door")
	game.doors.reset()
	await physics_frame
	# Clear one cluster in every room before finishing any area. Start in
	# the Sanctuary and end in the eastern cemetery with the nave in between.
	var route := [15, 13, 3, 8, 0, 6, 11, 9, 5, 10, 1, 2, 4, 12, 7, 14]
	for cluster: int in [0, 5, 2, 1, 3, 4]:
		for room: int in route:
			if not clear_pile(room * 6 + cluster):
				break
			await physics_frame
			check(game.warden.global_transform == station and not game.warden.moving, "Warden moved without dispatch")
			if cluster == 0:
				check(book.remaining(room) == int(book.rooms[room]["units"]) * 5, "First cluster in %d" % room)
			if cluster == 4:
				check(book.remaining(room) == 0, "Incomplete area %d" % room)
				print("Cleared %s | %d pieces" % [book.rooms[room]["name"], count])
		if errors:
			break
		if cluster == 0:
			var midway := Temple.Ledger.new(slot)
			check(midway.load_game() and midway.masks == book.masks and midway.left == book.left,
					"Mixed partial progress in all 16 areas failed to reload")
	check(count == 1632 and positions.size() == count and book.total_left() == 0, "Incomplete walkthrough")
	if errors == 0:
		check(book.levels[0] >= 2 and book.levels[1] >= 2 and book.levels[2] >= 1 and book.levels[3] >= 1,
				"All four upgrades should have been purchased")
		check(book.found_count() == 25 and book.finds_value() == 2500, "Incorrect finds tally")
		check(not book.completed and book.price() > 0, "The last sale should end the vigil")
		reject_remote()
		check(not book.completed and game.mode == "walk", "Remote handover ended the vigil")
		handover()
		check(book.completed and game.mode == "end", "Ending missing")
		check(book.sale_total() == 0 and book.finds_value() == 2500, "Ordinary sale included finds")
		game.open("finds")
		game.trade(true)
		game.back()
		check(game.mode == "end" and book.sale_total() == 2500, "Unable to sell from the ending")
		var restored := Temple.Ledger.new(slot)
		check(restored.load_game() and restored.completed and restored.gold == book.gold
				and restored.masks == book.masks, "Final save failed")
		game.restart()
		check(book.total_left() == 1632 and book.found_count() == 0 and book.gold == 0 and book.capacity() == 1,
				"Restart failed")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if errors == 0:
		print("PASS | 16 areas in mixed order | 96 piles | 1,632 targeted pieces | %d Warden sales | 25 finds | upgrades, ending, save and restart" % handovers)
	quit(0 if errors == 0 else 1)

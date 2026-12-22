extends SceneTree
## Run with godot --headless --script res://tests/smoke.gd.
## An isolated campaign exercises real targeting, transactions and progression.
## For physical travel between the same stations, see the exploration test.

const Temple = preload("res://scripts/temple.gd")
const Scene = preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
const Restoration := preload("res://tests/finish_restoration.gd")
var game: Temple
var slot := "user://smoke-%d.json" % Time.get_ticks_usec()
var errors := 0
var count := 0
var handovers := 0
var partial_sales := 0
var voyages := 0
var positions := {}
var sold_ids := {}
var prices := {}
var receipts := 0
var extra := 0
var elevated := 0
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
	game.level = Levels.layer(at)
	game.player.position = Levels.point(at, .01)


# As with each pickup angle, stage the player at the destination once the
# route is verified. The continuous walk test operates the lift in person.
func route_start(destination: Vector2) -> Vector2i:
	var start := game._nearest_cell(game.plan())
	var floor_id := Levels.layer(destination)
	var below := Levels.below(destination)
	if game.cellar.inside() and not Levels.cellar(destination):
		var ladder := game._nearest_cell(game.cellar.EXIT_PLAN)
		check(not game.grid.get_point_path(start, ladder).is_empty(), "Reach the ladder from %s" % game.plan())
		stand(game.cellar.HATCH_PLAN)
		start = game._nearest_cell(game.plan())
	if game.level != floor_id:
		var stop := game._nearest_cell(Levels.STOPS[game.level])
		check(not game.grid.get_point_path(start, stop).is_empty(), "Cannot reach lift from %s" % game.plan())
		stand(Levels.STOPS[floor_id])
		start = game._nearest_cell(game.plan())
	if below != game.catacombs.inside():
		var gate := 0 if (destination.x if below else game.plan().x) <= 0 else 1
		var north := -35.45 if below else -37.42 - Levels.VAULT_OFFSET
		var stop := game._nearest_cell(Vector2(game.catacombs.GATES[gate], north))
		check(game.catacombs.unlocked(), "Recover the Grave Robber’s Key before descending")
		check(not game.grid.get_point_path(start, stop).is_empty(), "Cannot reach burial gate from %s" % game.plan())
		game.catacombs._gate = gate
		game.catacombs._cross()
		game.catacombs._gate = -1
		start = game._nearest_cell(game.plan())
	if Levels.cellar(destination) and not game.cellar.inside():
		var hatch := game._nearest_cell(game.cellar.HATCH_PLAN)
		check(not game.grid.get_point_path(start, hatch).is_empty(), "Reach the Nave hatch")
		stand(game.cellar.EXIT_PLAN)
		start = game._nearest_cell(game.plan())
	return start


func target_stack() -> bool:
	# Before removing either object, sight the frames and the book beneath
	# them separately from one reachable standing position.
	var frames := Vector2i(-1, -1)
	var volume := Vector2i(-1, -1)
	for id: Vector2i in Temple.Ledger.Catalog.decor:
		match game.book.kind(id):
			"Spectacles": frames = id
			"PocketBook": volume = id
	if not check(frames.x >= 0 and volume.x >= 0, "Missing glasses or pocket book"):
		return false
	var top := game.loose.spot(frames.x, frames.y)
	var base := game.loose.spot(volume.x, volume.y)
	if not check(top.y > base.y and top.distance_to(base) < .12, "Glasses should rest on the pocket book"):
		return false
	var start := game._nearest_cell(game.plan())
	for i in range(24):
		var around := Vector2(top.x, -top.z) + Vector2.RIGHT.rotated(i*TAU/24)*1.3
		var cell := game._nearest_cell(around)
		stand(Vector2(cell) * game.STEP)
		aim(top)
		var upper := game._candidates(false, false)
		aim(base)
		var lower := game._candidates(false, false)
		if upper == [frames] and lower == [volume] and not game.grid.get_point_path(start, cell).is_empty():
			return true
	return check(false, "No angle resolves the glasses at %s and pocket book at %s" % [top, base])


func approach(index: int) -> bool:
	var first := game.loose.spot(index, 0)
	var start := route_start(Levels.plan(first))
	var goal := game._nearest_cell(Levels.plan(first))
	var route := game.grid.get_point_path(start, goal)
	if not check(not route.is_empty(), "No route to pile %d" % index):
		return false
	stand(route[maxi(0, route.size() - 5)])
	return true


func find_warden() -> bool:
	var w := game.warden_plan()
	var start := route_start(w)
	for i in range(16):
		var cell := game._nearest_cell(w + Vector2.RIGHT.rotated(i*TAU/16) * 1.4)
		stand(Vector2(cell) * game.STEP)
		aim(game.warden.global_position)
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


func finish_voyage() -> void:
	var trip := game.book.voyage
	check(trip.load_count == trip.capacity() and trip.seconds == 60.0, "Full hold starts a one-minute trip")
	if voyages == 0:
		check(trip.rank > 0, "First hold upgrade purchased before the first departure")
	voyages += 1
	var cargo := game.book.cargo.duplicate()
	var balance := game.book.gold
	game.warden.tick(.5)
	check(game.warden.moving and not game._in_range(), "Departed Warden cannot accept another load")
	game.tick_voyage(60.0)
	game.warden.tick(.5)
	await physics_frame
	check(not trip.away() and trip.load_count == 0 and game.book.cargo == cargo and game.book.gold == balance,
			"Empty Warden returns without changing cargo or balance")


func handover() -> bool:
	var book := game.book
	var trip := book.voyage
	if not check(not book.cargo.is_empty() and not trip.away(), "Ready for a delivery") or not find_warden():
		return false
	await physics_frame
	while not book.cargo.is_empty():
		if not check(game.warden.global_transform == station and not game.warden.moving and game._in_range(),
				"Unexpected change of Warden station"):
			return false
		var gold := book.gold
		var load_before := trip.load_count
		var accepted := mini(book.cargo.size(), trip.space())
		var remainder := book.cargo.slice(accepted)
		var value := 0
		for id: Vector2i in book.cargo.slice(0, accepted):
			if not check(not sold_ids.has(id), "Duplicate sale for %s" % id):
				return false
			sold_ids[id] = true
			value += book.value(id)
		if not check(value > 0 and value == book.price(trip.space()), "Quote covers exactly the accepted items"):
			return false
		game.sell()
		receipts += value
		handovers += 1
		if not check(book.cargo == remainder and book.gold == gold + value and trip.load_count == load_before + accepted,
				"Wrong remaining cargo, payment or hold load at delivery %d" % handovers):
			return false
		if not remainder.is_empty():
			partial_sales += 1
			if not check(trip.away() and not book.completed and game.mode == "walk", "Partial delivery starts a trip"):
				return false
		if trip.away():
			await finish_voyage()
	return check(book.price() == 0, "Last delivery emptied the bag")


func upgrade_hold() -> void:
	var book := game.book
	var trip := book.voyage
	while trip.cost() > 0 and book.gold >= trip.cost():
		var cost := trip.cost()
		var new_limit := trip.next_capacity()
		var balance := book.gold
		var used := trip.load_count
		game.open("tools")
		game.buy_hold()
		game.open("walk")
		if not check(trip.capacity() == new_limit and trip.load_count == used and book.gold == balance - cost,
				"Hold upgrade preserves current load and charges %d gold" % cost):
			break


func sell_journal() -> void:
	var book := game.book
	var trip := book.voyage
	game.open("finds")
	while book.finds_value() > 0:
		var used := trip.load_count
		var gold := book.gold
		var accepted := mini(trip.space(), book.found_count() - book.sold.count(true))
		var before := book.sale_total()
		game.trade(true)
		var value := book.sale_total() - before
		if not check(value > 0 and book.gold == gold + value and trip.load_count == used + accepted,
				"Journal receipts occupy hold space"):
			break
		if trip.away():
			await finish_voyage()
	game.back()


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
			check(not book.locked(2) and book.locked(3), "First broom unlocks sorting")
		if tool == 0 and old == 1:
			check(book.power() > 1 and not book.locked(3), "Second broom unlocks Warden range")
	if book.levels[3] >= 1:
		upgrade_hold()


func take(index: int, piece: int) -> bool:
	var book := game.book
	var prop := game.loose.piece(index, piece)
	var id := Vector2i(index, piece)
	var kind := book.kind(id)
	var title := book.title(id)
	var quote := book.value(id)
	var prior_price := book.price()
	var base := quote - book.bonus()
	var appended := game.loose.is_decor(id)
	if not check(not kind.is_empty() and not title.is_empty() and game.loose.label(index, piece) == title
			and base > 0 and Temple.Ledger.Catalog.PRICES.get(kind) == base and prices.get(kind, base) == base,
			"Invalid name or inconsistent base price for %s at %s" % [kind, id]):
		return false
	prices[kind] = base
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
				and book.price() == prior_price + quote
				and book.masks[index] & (1 << piece) != 0, "Take stored piece %s" % id)
	if not check(prop.is_visible_in_tree(), "Missing loose piece %d/%d" % [index,piece]):
		return false
	if book.equipped != book.HAND:
		game.equip(book.HAND)
	var point: Vector3 = game.loose.spot(index, piece)
	var key := Vector3i((point * 1000).round())
	if not check(point.is_finite() and not positions.has(key), "Duplicate or invalid piece centre %d/%d" % [index,piece]):
		return false
	positions[key] = true
	var prior := book.masks[index]
	var remaining := book.left[index]
	var held := book.trash + book.scrap
	var source := game._nearest_cell(game.plan())
	for angle in range(-1, 32):
		if angle >= 0:
			var radius := 1.18 if angle < 16 else 1.95
			var around := Levels.plan(point) + Vector2.RIGHT.rotated(angle*TAU/16)*radius
			var cell := game._nearest_cell(around)
			if appended and game.grid.get_point_path(source, cell).is_empty():
				continue
			stand(Vector2(cell) * game.STEP)
		aim(point)
		# A more distant target can fall behind an intervening object. Try a
		# closer, clear angle before taking the piece under the reticle.
		var candidates := game._candidates(false, false)
		if candidates.is_empty() or candidates[0] != Vector2i(index,piece):
			continue
		if game.collect(index) == 0:
			continue
		if book.levels[1] > 0:
			if not check(book.hand == id, "Hand holds the selected piece %s" % id):
				return false
			game.pressed_button = MOUSE_BUTTON_RIGHT
			game._use_tool()
			if not check(book.hand.x < 0, "Right click stows %s" % id):
				return false
		if appended:
			extra += 1
			if point.y - Levels.surface(Levels.plan(point)) > .5:
				elevated += 1
		count += 1
		return check(not prop.visible and book.masks[index] == (prior | (1 << piece)) and book.left[index] == remaining-1
				and book.trash + book.scrap == held+1 and book.cargo.has(id) and book.price() == prior_price + quote,
				"Wrong piece or value for %s at %s" % [title, id])
	return check(false, "Could not lift %s (%d/%d) at %s" % [title,index,piece,point])


func recover_find(index: int) -> bool:
	# Check every placement against the actual walls, pews and door colliders.
	var point := game.find_points[index]
	for angle in range(16):
		var around := Vector2(point.x, -point.z) + Vector2.RIGHT.rotated(angle*TAU/16)*1.18
		stand(Vector2(game._nearest_cell(around)) * game.STEP)
		aim(point)
		game._focus_interaction()
		if game.focus_kind == "find" and game.focus_index == index:
			var cargo := game.book.price()
			var work := game.book.work_done()
			var key := InputEventKey.new()
			key.keycode = KEY_E
			for down in [true, false]:
				key.pressed = down
				game._input(key)
			await physics_frame
			await physics_frame
			return check(game.book.price() == cargo and game.book.work_done() == work
					and game.book.discovered(index) and game.pickup == index and not game.find_models[index].visible,
					"E recovers find %d independently of cleanup" % index)
	return check(false, "No interaction angle for find %d at %s" % [index, point])


func visit_altar() -> void:
	# The walkthrough teleports between objects. Finish the automatic scene
	# before doing so, just as a player would on the first visit.
	stand(Vector2(0,25.3))
	game.player.velocity = Vector3.ZERO
	aim(game.coyote.ALTAR+Vector3.UP)
	for i in 8:
		await physics_frame
	if not check(game.mode == "coyote","The first altar visit begins the bargain"):
		return
	var next := InputEventKey.new()
	next.keycode = KEY_E
	for row in game.coyote.lines:
		for down in [true,false]:
			next.pressed = down
			game._input(next)
	for i in 240:
		await physics_frame
		if game.mode == "walk":
			break
	check(game.mode == "walk" and game.book.nile.covenant and game.papers._pages.nile_cotton.visible,
			"Leave the altar free to work, with the page still available")


func open_doors() -> void:
	# Doors and storage exercise the key route separately.
	for bin: int in Temple.Plan.KEYS:
		check(game.book.claim_key(bin), "Claim key from %s" % bin)
		check(game.book.set_door(Temple.Plan.key_in(bin), true), "Open matching door")
	game.book.entrances.fill(true)
	game.doors.reset()
	await physics_frame
	await visit_altar()


func recover_before_cleanup() -> void:
	await open_doors()
	for index in game.book.finds.size():
		check(not game.book.exposed(index) and game.find_models[index].visible,
				"Find %d is present before touching its pile" % index)
		if not await recover_find(index):
			break
	var saved := Temple.Ledger.new(slot)
	check(saved.load_game() and saved.found_count() == 25 and saved.finds_value() == 2500
			and saved.total_left() == saved.total_pieces() and saved.work_done() == 0 and saved.cargo.is_empty(),
			"All 25 finds persist with every piece of debris still present")
	# Exercise the opposite order in the full cleanup run.
	game.restart()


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
	for piece in range(book.units(i)-1, -1, -1):
		if book.trash + book.scrap == book.capacity():
			if not await handover():
				return false
			var ready_for_bag := book.levels[1] == 0 and book.gold >= book.cost(1)
			shop()
			if ready_for_bag:
				check(book.capacity() == 5 and book.levels[1] == 1, "First affordable bag holds five pieces")
			if not approach(i):
				return false
		if not take(i, piece):
			return false
		if count == 1:
			aim(game.loose.spot(i, piece-1))
			check(game.collect(i) == 0 and book.left[i] == piece, "A second piece fit in the starting hand")
			reject_remote()
		if find_no >= 0 and piece > 0:
			check(not book.discovered(find_no), "Cleanup alone claimed the find at pile %d" % i)
	check(book.left[i] == 0, "Debris still present in pile %d" % i)
	if find_no >= 0:
		check(book.exposed(find_no) and not book.discovered(find_no) and game.find_models[find_no].visible,
				"Find %d should wait for interaction" % find_no)
		if not await recover_find(find_no):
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
	book.sleep()
	var total := 0
	var original := 0
	for index in range(book.left.size()):
		total += book.units(index)
		original += int(book.rooms[floori(index / float(book.PILES))]["units"])
	check(total > original and total == book.total_pieces() and book.total_left() == total
			and book.capacity() == 1, "Starting inventory includes the added clutter")
	check(book.locked(0) and not book.locked(1) and book.locked(2) and book.locked(3), "Shop prerequisites")
	check(game.points.size() == 144 and game.find_models.size() == 25, "Missing placements")
	check(game.eyes.far > 160 and game.eyes.environment != null, "Missing sky or distant hills")
	check(game.player.is_on_floor() and game.player.position.distance_to(Temple.START) < .12,
			"Begin on the trailer office floor")
	check(game.area == 11 and book.station == 11 and game.area_at(game.warden_plan()) == 11,
			"Player and Warden both start in the courtyard")
	aim(game.loose.spot(0, 0))
	check(game.collect(0) == 0, "Nave cleanup stays out of reach from the office")
	await recover_before_cleanup()
	await open_doors()
	target_stack()
	# Clear one cluster in every room before finishing any area. Start in
	# the Sanctuary and end in the eastern cemetery with the nave in between.
	var route := [15, 13, 3, 8, 0, 6, 11, 9, 5, 10, 1, 2, 4, 12, 7, 16, 17, 18, 19, 20, 21, 22, 23, 14]
	for cluster: int in [0, 5, 2, 1, 3, 4]:
		for room: int in route:
			var pile := room * book.PILES + cluster
			var room_before := book.remaining(room)
			if not await clear_pile(pile):
				break
			await physics_frame
			check(game.warden.global_transform == station and not game.warden.moving, "Warden moved without dispatch")
			check(book.remaining(room) == room_before - book.units(pile), "Cluster %d progress in %d" % [cluster,room])
			if cluster == 4:
				check(book.remaining(room) == 0, "Incomplete area %d" % room)
				print("Cleared %s | %d pieces" % [book.rooms[room]["name"], count])
		if errors:
			break
		if cluster == 0:
			var midway := Temple.Ledger.new(slot)
			check(midway.load_game() and midway.masks == book.masks and midway.left == book.left,
					"Mixed partial progress in all 24 areas failed to reload")
	check(count == total and positions.size() == count and book.total_left() == 0, "Incomplete walkthrough")
	check(extra == total - original and elevated > 0, "All added items and elevated clutter were targeted in place")
	check(prices.size() == Temple.Ledger.Catalog.PRICES.size(), "Every catalogued item type was priced")
	if errors == 0:
		check(book.levels[0] >= 2 and book.levels[1] >= 2 and book.levels[2] >= 1 and book.levels[3] >= 1,
				"All four upgrades should have been purchased")
		check(book.found_count() == 25 and book.finds_value() == 2500, "Incorrect finds tally")
		check(not book.finished_work() and book.work_done() == total, "Restoration remains after the final pickup")
		check(Restoration.finish(book) and book.finished_work() and book.progress_text() == "100.00%",
				"Wash and repair the temple with Warden orders")
		check(not book.completed and book.price() > 0, "One delivery remains")
		reject_remote()
		check(not book.completed and game.mode == "walk", "Remote handover cannot settle the final load")
		await handover()
		check(book.completed and game.mode == "walk", "Free exploration continues after the final sale")
		check(not book.knots_untied() and game.papers._pages.nile_cotton.visible,
				"Physical restoration leaves the binding and the unclaimed page intact")
		check(book.voyage.capacity() == 360 and voyages > 0 and partial_sales > 0, "Full hold progression and split deliveries")
		check(sold_ids.size() == total and book.total_earned() == receipts, "Every item paid out once")
		check(book.sale_total() == 0 and book.finds_value() == 2500, "Ordinary sale included finds")
		await sell_journal()
		check(game.mode == "walk" and book.sale_total() == 2500 and book.total_earned() == receipts + 2500,
				"Journal sales remain available after completion")
		var restored := Temple.Ledger.new(slot)
		check(restored.load_game() and restored.completed and restored.gold == book.gold
				and restored.masks == book.masks and restored.voyage.snapshot() == book.voyage.snapshot(), "Final save failed")
		game.restart()
		check(book.total_left() == total and book.found_count() == 0 and book.gold == 0 and book.capacity() == 1,
				"Restart failed")
		check(book.voyage.space() == 60 and not book.voyage.away(), "Restart resets Warden hold and timer")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if errors == 0:
		print("PASS | 24 areas, 144 piles | %d pieces, %d new, %d elevated | %d kinds | %d Warden sales for %d gold | %d partial, %d trips | 25 finds | upgrades, restoration, save and restart" %
				[total, extra, elevated, prices.size(), handovers, receipts, partial_sales, voyages])
	quit(0 if errors == 0 else 1)

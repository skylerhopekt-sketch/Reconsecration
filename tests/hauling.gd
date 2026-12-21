extends SceneTree
## Exercise the roll against the real nave layout, through the same targeting
## and tool actions used in play. Reload on the floor, in storage, in transit
## and after the Warden has paid.

const Scene := preload("res://temple.tscn")
const Bags := preload("res://scripts/bag_models.gd")
const Ledger := preload("res://scripts/ledger.gd")
const DRAWER := 1
const RADIUS := 1.2
var slot := "user://hauling-%d.json" % Time.get_ticks_usec()
var game
var failures := 0
var head: Vector2i
var items: Array[Vector2i] = []
var value := 0
var left := 0
var balance := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, detail: String) -> bool:
	if not ok:
		failures += 1
		push_error(detail)
	return ok


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func resume_game() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(8)


func stand(at: Vector2, point: Vector3) -> void:
	game.player.position = Vector3(at.x, .02, -at.y)
	game.player.velocity = Vector3.ZERO
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func visit_warden() -> void:
	stand(game.warden_plan() - Vector2(1.15, .45), game.warden.global_position)
	await ticks(4)
	check(game.near_warden() and game.targeting_warden(), "Reachable handover point with the Warden in sight")


func provision() -> void:
	var book: Ledger = game.book
	var cost := book.cost(1) + Ledger.ROLL_PRICE
	for i in book.units(1):
		if book.gold >= cost:
			break
		if book.stored(Vector2i(1,i)) < 0 and book.clean(1,i):
			book.sell()
	game.loose.reset()
	await visit_warden()
	var earned := book.gold
	check(earned >= cost, "Sale receipts cover the starter bag and one roll")
	game.open("tools")
	game.buy_roll()
	check(book.bags_left == 0 and book.gold == earned, "Starter bag required before buying liners")
	game.buy(1)
	game.buy_roll()
	check(book.capacity() == 5 and book.gold == earned-cost, "Purchase charged exactly once")
	check(book.equipped == Ledger.ROLL and book.bags_left == Ledger.ROLL_SIZE, "Full roll equipped")
	game.open("walk")
	check(game.roll.is_visible_in_tree() and game.roll.mesh == Bags.roll(), "Equipped roll appears in hand")
	left = book.total_left()
	balance = book.gold


func target(id: Vector2i) -> bool:
	var point: Vector3 = game.loose.spot(id.x, id.y)
	for i in 12:
		var at := Vector2(point.x, -point.z) + Vector2.RIGHT.rotated(TAU*i/12.0)*1.08
		stand(game.grid.get_point_position(game._nearest_cell(at)), point)
		game.target = game._pick()
		if Vector2i(game.target, game.target_slot) == id:
			return true
	return false


func click(button: MouseButton) -> void:
	# Aiming at a sack after shopping must update both the floor target
	# and the Warden reticle before the button goes down.
	await ticks(2)
	var event := InputEventMouseButton.new()
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await ticks(2)


func find_group() -> bool:
	# Pick an unambiguous cluster so we can predict every member and its
	# original price before anything is tied. The spatial hash returns cells,
	# so filter to a circle around the actual floor piece.
	for pile in Ledger.PILES:
		for s in game.book.units(pile):
			var id := Vector2i(pile, s)
			var piece: MeshInstance3D = game.loose.piece(pile, s)
			if not piece.is_visible_in_tree() or game.loose.is_decor(id):
				continue
			var center := Vector2(piece.position.x, -piece.position.z)
			var group: Array[Vector2i] = []
			for other in game.loose.motion.nearby(center, RADIUS):
				if other.p.distance_to(center) <= RADIUS:
					group.append(other.id)
			if group.size() < 2 or group.size() > Ledger.SACK_CAPACITY or not target(id):
				continue
			var clear := true
			for member in group:
				if game.loose.is_decor(member) or not game._visible_from_here(game.loose.spot(member.x,member.y)):
					clear = false
					break
			if clear:
				head = id
				items = group
				value = 0
				for member in items:
					value += game.book.value(member)
				return true
	return check(false, "No reachable cluster of two to six loose pieces")


func check_sack(on_floor: bool) -> bool:
	var book: Ledger = game.book
	if not check(book.sack_heads.size() == 1 and book.sack_heads.has(head), "One tied sack at the selected piece"):
		return false
	var bin := book.sack_heads[head]
	var sack: MeshInstance3D = game.loose.piece(head.x, head.y)
	check(sack.mesh == Bags.sack() and sack.is_visible_in_tree() == on_floor, "Filled sack visibility and model")
	check(book.bins[bin].size()+1 == items.size() and book.value(head) == value, "Original quantity and value")
	for id in items:
		if id != head:
			check(book.stored(id) == bin and not game.loose.piece(id.x,id.y).is_visible_in_tree(),
					"Exactly one copy of packed piece %s" % id)
	return true


func tie() -> bool:
	if not find_group():
		return false
	var before: int = game.book.bags_left
	await click(MOUSE_BUTTON_LEFT)
	check(game.book.bags_left == before-1, "LMB consumes one liner")
	check(game.book.cargo.is_empty() and game.book.total_left() == left, "Tying leaves the sack on the floor")
	return check_sack(true)


func untie() -> void:
	await ticks(45)
	var before: int = game.book.bags_left
	check(target(head), "Aim at the tied sack")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.book.sack_heads.is_empty() and game.book.bags_left == before, "RMB releases contents without refund")
	for id in items:
		var piece: MeshInstance3D = game.loose.piece(id.x,id.y)
		check(piece.is_visible_in_tree() and piece.mesh != Bags.sack() and game.book.stored(id) == -1,
				"Recovered original piece %s" % id)
	check(game.book.total_left() == left and game.book.price() == 0, "Untying leaves cleanup unchanged")
	await ticks(45)


func open_drawer() -> void:
	stand(game.storage.approach(DRAWER), game.storage.point(DRAWER))
	await ticks(4)
	game.interact()
	check(game.mode == "storage" and game.active_bin == DRAWER, "Reach nave drawer")


func check_load() -> void:
	check(game.book.cargo == [head] and game.book.trash + game.book.scrap == 1, "One carry slot")
	check(game.book.price() == value and game.book.total_left() == left-items.size(), "All contents counted once")
	check_sack(false)


func haul() -> void:
	await resume_game()
	check(game.book.bags_left == Ledger.ROLL_SIZE-2 and game.book.equipped == Ledger.ROLL, "Used roll persisted")
	if not check_sack(true):
		return
	game.equip(Ledger.HAND)
	check(not game.roll.is_visible_in_tree(), "Hand tool puts away the roll")
	check(target(head), "Sack still targetable on resume")
	await click(MOUSE_BUTTON_LEFT)
	check_load()
	await open_drawer()
	game.deposit(head)
	check(game.book.stored(head) == DRAWER and game.book.total_left() == left, "Drawer holds the entire sack")
	check(game.book.cargo.is_empty() and game.book.price() == 0, "Stored contents left the bag")
	await resume_game()
	if not check_sack(false):
		return
	await open_drawer()
	game.take_stored(head)
	check_load()
	game.back()
	await resume_game()
	check_load()
	await visit_warden()
	await click(MOUSE_BUTTON_LEFT)
	check(game.book.gold == balance+value and game.book.price() == 0, "Warden pays the original total")
	await resume_game()
	check(game.book.gold == balance+value and game.book.total_left() == left-items.size(), "Sale survived reload")
	check(game.book.sack_heads.is_empty() and game.book.cargo.is_empty(), "Sold sack consumed")
	for id in items:
		check(game.book.stored(id) == -1 and not game.loose.piece(id.x,id.y).is_visible_in_tree(),
				"Sold piece %s remains gone" % id)


func run() -> void:
	await resume_game()
	await provision()
	if await tie():
		await untie()
		if await tie():
			await haul()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | roll, LMB tie, RMB untie, one-slot pickup, drawer and reload, %d pieces sold for %d" % [items.size(), value])
	quit(1 if failures else 0)

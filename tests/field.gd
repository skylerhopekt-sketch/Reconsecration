extends SceneTree
## Context actions, kit, purchases, compass and fixed station checks.
const Scene = preload("res://temple.tscn")
const CEMETERY := Vector3(1.4, .02, 25.75)
const WARDEN := preload("res://scripts/courtyard.gd").WARDEN
const POST := Vector3(WARDEN.x - 1.15,.02,.45 - WARDEN.y)
var game
var slot := "user://field-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func press(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)
	await ticks(2)


func click(button: MouseButton, hold: int = 0) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	root.push_input(e, true)
	await ticks(hold)
	e.pressed = false
	root.push_input(e, true)
	await ticks(2)


func face_warden() -> void:
	var offset: Vector3 = game.warden.global_position - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func cemetery() -> void:
	game.player.position = CEMETERY
	game.player.rotation.y = 0.0
	game.eyes.rotation.x = -.82
	await ticks(3)


func order() -> void:
	await press(KEY_TAB)
	check(game.mode == "kit", "Tab opens the kit")
	game.order_station()
	check(game.mode == "walk", "Ordering a post resumes walking")
	await ticks(2)


func dispatch(room: int) -> void:
	check(game.area == room, "Player in dispatch area")
	await order()
	check(game.book.station == room and game.warden.moving, "Kit assigns the new post")
	check(not game._in_range(), "No handover during dispatch")
	for t in range(48):
		if not game.warden.moving:
			break
		game.warden.tick(.5)
	check(not game.warden.moving and game.area_at(game.warden_plan()) == room, "Arrived at assigned post")


func first_pickup() -> void:
	var book = game.book
	var nave: int = book.remaining(0)
	var cemetery_count: int = book.remaining(12)
	await cemetery()
	check(game.area == 12 and game.target == 72, "Fresh campaign targets distant cemetery salvage")
	check(not game.guide_warden and game.guide_distance == 0, "New game starts without a salvage guide")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	await click(MOUSE_BUTTON_MIDDLE)
	check(book.equipped == 0 and not book.lantern and not game.lamp.visible, "Only hands available at spawn")
	for code in [KEY_SPACE, KEY_E, KEY_U]:
		await press(code)
		check(game.mode == "walk" and book.price() == 0, "Ordinary litter ignores %s" % OS.get_keycode_string(code))
	await press(KEY_N)
	check(game.mode == "notes", "N opens field notes")
	await press(KEY_ESCAPE)
	await press(KEY_H)
	check(game.mode == "walk" and game.hud.visible, "H leaves the HUD visible")
	await press(KEY_M)
	check(game.mode == "map" and not game.muted, "M opens the map")
	await press(KEY_M)
	check(game.mode == "walk" and not game.muted, "M returns to play")
	await order()
	check(book.station == 11 and not game.warden.moving, "Dispatch requires Warden II")
	await press(KEY_X)
	check(game.guide_warden and game.guide_distance > 16 and not game.path.is_empty()
			and game.path[-1].is_equal_approx(WARDEN), "Find the central station through the graveyard gate")
	var distance: float = game.guide_distance
	await press(KEY_X)
	check(not game.guide_warden and game.guide_distance == 0, "X switches off the Warden guide")
	await click(MOUSE_BUTTON_LEFT)
	var price: int = book.value(book.hand)
	check(book.trash == 1 and price > 0 and book.price() == price and is_instance_valid(game.carried), "First hand pickup")
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.hand == book.hand and snapshot.hand.x == 72, "Held prop survived reload")
	check(snapshot.remaining(0) == nave and snapshot.remaining(12) == cemetery_count - 1
			and snapshot.price() == price, "Independent progress and quote survived reload")
	check(game.guide_warden and not game.near_warden(), "Guidance after hand pickup")
	await press(KEY_X)
	check(game.guide_warden and is_equal_approx(game.guide_distance,distance), "A full hand always points home")
	game.sell()
	check(book.gold == 0 and book.trash == 1, "Remote sale rejected")
	game.player.position = POST
	face_warden()
	await ticks(3)
	await press(KEY_Q)
	check(book.gold == 0 and book.trash == 1, "Q has no settlement action")
	await press(KEY_E)
	check(game.mode == "tools" and book.gold == 0 and book.price() == price, "E opens upgrades with cargo intact")
	await press(KEY_ESCAPE)
	await click(MOUSE_BUTTON_LEFT)
	check(book.gold == price and book.trash == 0 and not is_instance_valid(game.carried), "Left click delivers at Warden")
	await press(KEY_E)
	check(game.mode == "tools", "E opens upgrades at the Warden when empty")
	await press(KEY_ESCAPE)


func lantern() -> void:
	var book = game.book
	# Finance all six Warden ranks with real receipts, leaving the nave,
	# Central Walk and every storage compartment untouched.
	var budget: int = book.LANTERN_PRICE
	for tool in [0, 1]:
		for level in range(2):
			budget += int(book.tools[tool]["cost"][level])
	for cost in book.tools[3]["cost"]:
		budget += int(cost)
	for pile in range(book.PILES, book.left.size()):
		if floori(pile / float(book.PILES)) == 12:
			continue
		for piece in range(book.units(pile)):
			if book.stored(Vector2i(pile, piece)) < 0 and book.clean(pile, piece):
				game.sell()
				if book.voyage.away():
					game.tick_voyage(60.0)
					game.warden.tick(.5)
					if book.gold >= budget:
						break
		game.size_pile(pile)
		if book.gold >= budget and book.voyage.load_count == 0:
			break
	check(book.gold >= budget and book.voyage.space() == 60, "Funded Warden ranks with completed trips")
	game.loose.reset()
	var gold: int = book.gold
	await cemetery()
	game.open("tools")
	game.buy_lantern()
	check(not book.lantern and book.gold == gold, "Lantern purchase requires a visit to the Warden")
	game.open("walk")
	game.player.position = POST
	face_warden()
	await ticks(3)
	await press(KEY_E)
	game.buy_lantern()
	check(book.lantern and book.lantern_lit and game.lamp.visible and book.gold == gold - book.LANTERN_PRICE,
			"Lantern arrives lit for the listed price")
	game.buy_lantern()
	check(book.gold == gold - book.LANTERN_PRICE, "Lantern charged once")
	game.open("walk")
	var lit: bool = book.lantern_lit
	await click(MOUSE_BUTTON_MIDDLE)
	check(book.lantern_lit != lit and game.lamp.visible == book.lantern_lit, "Middle button toggles the light")
	check(not game.gear._lantern.visible and not game.gear._flame.visible and not game.lantern_glow.visible
			and game.gear.arms._left.get_blend_shape_value(0) < .7, "Stow lamp and release the handle")
	await press(KEY_F)
	check(book.lantern_lit != lit and game.lamp.visible == book.lantern_lit, "F leaves the light alone")
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.lantern and snapshot.lantern_lit == book.lantern_lit, "Saved lantern state")
	await click(MOUSE_BUTTON_MIDDLE)
	check(game.lamp.visible == lit and book.lantern_lit == lit, "Second middle click restores the light")
	check(game.gear._lantern.visible and game.gear._flame.visible and game.lantern_glow.visible
			and game.gear.arms._left.get_blend_shape_value(0) > .99, "Draw lantern into the left hand")


# Return to the assigned post for purchases. The inventory shortcut lets
# the player shop with cargo, leaving the exact test load in the bag.
func visit_shop(tools: Array[int]) -> void:
	if game.book.station == 11:
		game.player.position = POST
	else:
		var anchor: Vector2 = game.points[game.book.station * game.book.PILES]
		game.player.position = Vector3(anchor.x, .02, -anchor.y)
	face_warden()
	await ticks(3)
	check(game.focus_kind == "warden", "Aim at the Warden at his assigned post")
	await press(KEY_TAB)
	game.hud._action("tools")
	check(game.mode == "tools", "Inventory opens upgrades while targeting the Warden")
	for tool in tools:
		game.buy(tool)
	game.open("walk")
	await cemetery()


func equipment() -> void:
	var book = game.book
	var nave: int = book.remaining(0)
	var cemetery_count: int = book.remaining(12)
	await visit_shop([1])
	await click(MOUSE_BUTTON_LEFT, 50)
	check(book.trash == 1 and book.capacity() == 5 and book.hand.x >= 0, "Holding left click by hand takes exactly one")
	await click(MOUSE_BUTTON_RIGHT)
	check(book.hand.x < 0 and book.trash == 1, "Right click packs the item before the next shop visit")
	await visit_shop([1, 0])
	check(book.equipped == 1, "First broom auto-equips")
	await press(KEY_B)
	check(book.equipped == 1 and book.trash == 1, "B leaves the broom alone")
	await click(MOUSE_BUTTON_RIGHT)
	check(book.trash == 2, "Straw broom gathers one")
	await visit_shop([0])
	await ticks(42)
	await click(MOUSE_BUTTON_RIGHT, 43)
	check(book.trash == 6, "Two held birch strokes gather two each")
	check(nave > 0 and book.remaining(0) == nave and book.remaining(12) == cemetery_count - 6,
			"Brooms work outside before cleaning the nave")
	var masks: Array = book.masks.duplicate()
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	check(book.equipped == 0 and book.masks == masks, "Wheel skips unowned bell and preserves the floor")
	await press(KEY_TAB)
	game.equip(1)
	check(game.mode == "walk" and book.equipped == 1, "Kit equips the broom and resumes walking")
	await click(MOUSE_BUTTON_WHEEL_UP)
	check(book.equipped == 0 and book.masks == masks, "Wheel up returns to hands")


func check_departure() -> void:
	# Ten pieces already in the hold. Start with seven so a later full
	# bag has to be split when the Warden takes the sixtieth piece.
	var book = game.book
	var trip = book.voyage
	check(trip.load_count == 10 and trip.capacity() == 60, "Pre-departure hold load")
	var batch := 7
	for pile in range(95, 87, -1):
		for piece in range(book.units(pile)):
			if book.stored(Vector2i(pile, piece)) >= 0 or not book.clean(pile, piece):
				continue
			if book.cargo.size() < batch:
				continue
			var remaining: Array = book.cargo.slice(mini(batch, trip.space()))
			var expected: int = book.gold + book.price(trip.space())
			await click(MOUSE_BUTTON_LEFT)
			check(book.gold == expected and book.cargo == remaining, "Partial sale keeps the unsold items")
			if trip.away():
				break
			batch = book.capacity()
		if trip.away():
			break
	game.loose.reset()
	if not trip.away():
		check(false, "Warden did not depart at capacity")
		return
	var gold: int = book.gold
	var cargo: Array = book.cargo.duplicate()
	var quote: int = book.price()
	check(cargo.size() == 7 and trip.seconds > 59.9 and trip.seconds <= 60.0, "Three pieces accepted, seven still in the bag")
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.voyage.away() and snapshot.cargo == cargo and snapshot.gold == gold,
			"Saved departure preserves exact remainder and payment")
	await ticks(3)
	check(not game._in_range() and not game.near_warden() and game.focus_kind != "warden",
			"Warden loses trade focus immediately on departure")
	check(game.warden.armor_in_sight() and game.target == -1, "The departing armor still blocks floor pickup")
	await press(KEY_E)
	await click(MOUSE_BUTTON_LEFT)
	game.buy_hold()
	check(game.mode == "walk" and book.cargo == cargo and book.gold == gold and trip.rank == 0,
			"No sale, shop or hold upgrade while away")
	await cemetery()
	await order()
	check(book.station == 11 and trip.away() and not game.guide_warden, "Dispatch and Warden guidance wait for return")
	game.tick_voyage(1.5)
	game.warden.tick(.1)
	check(game.warden.global_position.is_finite() and game.warden.position.y > game.warden.HEIGHT
			and game.warden.visible, "Launch from the central post into the open courtyard")
	game.tick_voyage(60.0)
	game.warden.tick(.5)
	game.player.position = POST
	face_warden()
	await ticks(3)
	check(trip.space() == 60 and game.focus_kind == "warden", "Warden returns empty to the original post")
	await click(MOUSE_BUTTON_LEFT)
	check(book.cargo.is_empty() and book.gold == gold + quote and trip.load_count == cargo.size(),
			"Returned Warden pays once for the exact remainder")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	# The shop and cemetery sequence needs uninterrupted outdoor work.
	game.book.hours.time = 7.0
	game._sunlight()
	game.open("walk")
	var station: Transform3D = game.warden.global_transform
	check(game.area_at(game.warden_plan()) == 11, "Warden stationed in the courtyard")
	await ticks(5)
	var book = game.book
	await first_pickup()
	# Exercise dispatch on the unlocked map. Key acquisition has its own test.
	book.keys_held.fill(true)
	book.opened.fill(true)
	game.doors.reset()
	await lantern()
	await equipment()
	await visit_shop([3, 3])
	await press(KEY_R)
	check(book.station == 11 and not game.warden.moving, "R leaves the unlocked Warden at his post")
	await press(KEY_X)
	check(game.guide_warden and not game.near_warden() and book.trash == 6, "Rank II directs the player home")
	check(game.warden.global_transform == station, "X must leave the station fixed")
	await press(KEY_X)
	check(not game.guide_warden and game.guide_distance == 0, "Partial bag allows switching off the guide")
	game.player.position = Vector3(0, .02, -23)
	await ticks(2)
	await dispatch(15)
	var post: Transform3D = game.warden.global_transform
	var reassigned = game.Ledger.new(slot)
	check(reassigned.load_game() and reassigned.station == 15 and reassigned.trash == 6, "Post and cargo survived reload")
	await cemetery()
	await ticks(12)
	check(game.warden.global_transform == post and not game.warden.moving, "Warden stays put when the player leaves")
	await visit_shop([3, 3])
	for piece in range(book.units(73)):
		if book.trash + book.scrap == book.capacity():
			break
		if book.stored(Vector2i(73, piece)) < 0:
			book.clean(73, piece)
	game.loose.reset()
	await ticks(30)
	check(book.trash + book.scrap == book.capacity() and game.guide_warden, "Full bag directs player home at IV")
	check(game.warden.global_transform == post and not game.near_warden(), "Rank IV keeps Warden at the assigned post")
	await visit_shop([3, 3])
	check(book.levels[3] == 6, "All six Warden ranks paid for")
	var gold_before: int = book.gold
	var price := 0
	for id: Vector2i in book.cargo:
		price += book.value(id)
	await physics_frame
	check(book.price() == price and price > 0 and book.gold == gold_before, "Rank VI requires a return trip")
	game.player.position = POST
	await ticks(2)
	await dispatch(11)
	var returned: Transform3D = game.warden.global_transform
	check(returned.origin.is_equal_approx(station.origin), "Warden returned to the original courtyard post")
	face_warden()
	await ticks(5)
	check(game.near_warden() and book.price() == price and book.gold == gold_before, "Rank VI waits for manual delivery")
	await click(MOUSE_BUTTON_LEFT)
	check(book.price() == 0 and book.gold == gold_before + price, "Manual settlement at rank VI")
	check(game.warden.global_transform == returned, "Warden remained fixed during settlement")
	await check_departure()
	for i in range(1, 17):
		var room := i % 16
		var anchor: Vector2 = game.points[room * 6]
		game.player.position = POST if room == 11 else Vector3(anchor.x, .02, -anchor.y)
		await physics_frame
		await dispatch(room)
		check(game._in_range(), "Can deliver at post %d" % room)
		var resting: Transform3D = game.warden.global_transform
		game.warden.tick(.5)
		check(game.warden.global_transform == resting, "Fixed post %d" % room)
	for room in range(16, book.rooms.size()):
		check(not game.warden.dispatch(room) and book.station == 0 and not game.warden.moving,
				"Warden stays in the nave when asked to travel upstairs to %d" % room)
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.opened.count(true) == 8 and snapshot.keys_held.count(true) == 8
			and snapshot.gold == book.gold and snapshot.levels == book.levels, "All posts and purchases reload")
	game.restart()
	check(book.opened.count(true) == 0 and book.keys_held.count(true) == 0, "Restart locks the side rooms")
	check(game.loose.piece(73, 0).visible and book.equipped == 0 and book.capacity() == 1, "Fresh inventory")
	check(not book.lantern and not game.lamp.visible, "Lantern reset")
	check(game.warden.global_transform.is_equal_approx(station) and book.station == 11, "Courtyard station after restart")
	check(not game.guide_warden and game.guide_distance == 0, "Guide off after restart")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | hand, kit, lantern, broom, X, 16 fixed posts, E shop, LMB delivery, split sale, absence and return")
	quit(1 if failures else 0)

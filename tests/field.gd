extends SceneTree
## Input, compass and fixed station checks. The economy test covers affordability.
const Scene = preload("res://temple.tscn")
var game
var slot := "user://field-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func key(code: Key, pressed: bool = true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	game._input(e)


func mouse(button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	game._input(e)


func dispatch(room: int) -> void:
	check(game.area == room, "Player in dispatch area")
	key(KEY_R)
	await physics_frame
	key(KEY_R, false)
	check(game.book.station == room and game.warden.moving, "R assigns the new post")
	check(not game._in_range(), "No handover during dispatch")
	for t in range(48):
		if not game.warden.moving:
			break
		game.warden.tick(.5)
	check(not game.warden.moving and game.area_at(game.warden_plan()) == room, "Arrived at assigned post")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	var station: Transform3D = game.warden.global_transform
	check(game.area_at(game.warden_plan()) == 0, "Warden stationed in the nave")
	for t in range(5):
		await physics_frame
	var book = game.book
	# Start the campaign outside, facing the first cluster on Central Walk.
	game.player.position = Vector3(1.4, .02, 25.75)
	game.eyes.rotation.x = -.82
	await physics_frame
	check(game.area == 12 and game.target == 72, "Fresh campaign targets distant cemetery salvage")
	check(not game.guide_warden and game.guide_distance == 0, "Fresh vigil starts without a salvage guide")
	key(KEY_R)
	await physics_frame
	key(KEY_R, false)
	check(book.station == 0 and not game.warden.moving, "Dispatch requires Warden II")
	key(KEY_X)
	await physics_frame
	check(game.guide_warden and game.guide_distance > 25, "Find the station with an empty hand")
	key(KEY_X, false)
	key(KEY_X)
	await physics_frame
	key(KEY_X, false)
	check(not game.guide_warden and game.guide_distance == 0, "X switches off the Warden guide")
	key(KEY_E)
	for t in range(4):
		await physics_frame
	key(KEY_E, false)
	check(book.trash == 1 and book.price() == 1 and is_instance_valid(game.carried), "First hand pickup")
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.hand == book.hand and snapshot.hand.x == 72, "Held prop survived reload")
	check(snapshot.remaining(0) == 36 and snapshot.remaining(12) == 131, "Independent progress survived reload")
	check(game.guide_warden and not game.near_warden(), "Guidance after hand pickup")
	key(KEY_X)
	await physics_frame
	key(KEY_X, false)
	check(game.guide_warden and game.guide_distance > 25, "A full hand always points home")
	key(KEY_Q)
	await physics_frame
	check(book.gold == 0 and book.trash == 1, "Remote sale rejected")
	game.player.position = Vector3(.25, .02, -3.75)
	key(KEY_Q)
	await physics_frame
	check(book.gold == 1 and book.trash == 0 and not is_instance_valid(game.carried), "Gold at Warden")
	# Fund the first equipment purchases with a real, reloadable find sale.
	while book.clean(95):
		book.sell()
	book.sell_find(book.find_at(95))
	game.loose.reset()
	game.size_pile(95)
	game.buy(1)
	game.player.position = Vector3(1.4, .02, 25.75)
	key(KEY_E)
	for t in range(35):
		await physics_frame
	key(KEY_E, false)
	check(book.trash == 1 and book.capacity() == 5, "Holding E takes exactly one piece")
	game.buy(1)
	game.buy(0)
	check(game.broom_equipped and game.push_mode, "New broom starts in push mode")
	key(KEY_B)
	key(KEY_B, false)
	check(not game.push_mode, "B selects gather mode")
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await physics_frame
	check(book.trash == 2, "Straw broom takes one")
	game.buy(0)
	game.wait = 0
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await physics_frame
	check(book.trash == 4, "Birch broom takes two")
	check(book.remaining(0) == 36 and book.remaining(12) == 127, "Brooms work outside before cleaning the nave")
	key(KEY_B)
	key(KEY_B, false)
	check(game.push_mode, "B returns to push mode")
	var saved_mask = book.masks.duplicate()
	mouse(MOUSE_BUTTON_RIGHT, true)
	check(not game.broom_equipped and book.masks == saved_mask, "Stowing preserves the floor")
	game.buy(3)
	game.buy(3)
	key(KEY_X)
	for t in range(12):
		await physics_frame
	key(KEY_X, false)
	check(game.guide_warden and not game.near_warden() and book.trash == 4, "Rank II directs the player home")
	check(game.warden.global_transform == station, "X must leave the station fixed")
	key(KEY_X)
	await physics_frame
	key(KEY_X, false)
	check(not game.guide_warden and game.guide_distance == 0, "Partial bag allows switching off the guide")
	game.player.position = Vector3(0, .02, -23)
	await physics_frame
	await dispatch(15)
	var post: Transform3D = game.warden.global_transform
	var reassigned = game.Ledger.new(slot)
	check(reassigned.load_game() and reassigned.station == 15 and reassigned.trash == 4, "Post and cargo survived reload")
	game.player.position = Vector3(1.4, .02, 25.75)
	for t in range(12):
		await physics_frame
	check(game.warden.global_transform == post and not game.warden.moving, "Warden stays put when the player leaves")
	# The economy suite checks affordability of the remaining range ranks.
	book.gold = 2000
	game.buy(3)
	game.buy(3)
	while book.trash + book.scrap < book.capacity():
		if not book.clean(73):
			break
	game.loose.reset()
	for t in range(30):
		await physics_frame
	check(book.trash + book.scrap == book.capacity() and game.guide_warden, "Full bag directs player home at IV")
	check(game.warden.global_transform == post and not game.near_warden(), "Rank IV keeps Warden at the assigned post")
	game.buy(3)
	game.buy(3)
	var gold_before: int = book.gold
	var price: int = book.price()
	await physics_frame
	check(book.price() == price and price > 0 and book.gold == gold_before, "Rank VI requires a return trip")
	game.player.position = Vector3(.25, .02, -3.75)
	await physics_frame
	await dispatch(0)
	var returned: Transform3D = game.warden.global_transform
	check(returned.origin.is_equal_approx(station.origin), "Warden returned to the original nave post")
	for t in range(5):
		await physics_frame
	check(game.near_warden() and book.price() == price and book.gold == gold_before, "Rank VI waits for manual delivery")
	key(KEY_E)
	await physics_frame
	key(KEY_E, false)
	check(book.price() == 0 and book.gold == gold_before + price, "Manual settlement at rank VI")
	check(game.warden.global_transform == returned, "Warden remained fixed during settlement")
	# Visit the first cluster in each area and issue an explicit order there.
	# Each post must be reachable by the drone and usable by the player.
	for i in range(1, 17):
		var room := i % 16
		var anchor: Vector2 = game.points[room * 6]
		game.player.position = Vector3(anchor.x, .02, -anchor.y)
		await physics_frame
		await dispatch(room)
		check(game._in_range(), "Can deliver at post %d" % room)
		var resting: Transform3D = game.warden.global_transform
		game.warden.tick(.5)
		check(game.warden.global_transform == resting, "Fixed post %d" % room)
	game.restart()
	check(game.loose.piece(73, 0).visible and not game.broom_equipped and book.capacity() == 1, "Fresh vigil")
	check(game.warden.global_transform.is_equal_approx(station) and book.station == 0, "Nave station after restart")
	check(not game.guide_warden and game.guide_distance == 0, "Guide off after restart")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | cemetery first | hand, bag, brooms, X compass | R dispatch, 16 fixed posts, manual sales")
	quit(1 if failures else 0)

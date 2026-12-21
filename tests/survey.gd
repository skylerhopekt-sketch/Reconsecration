extends SceneTree
## Exercise the Survey Bell through the game controller and a real save slot.
const Scene = preload("res://temple.tscn")
const NEAR := Vector2i(90, 7)
const OTHER := Vector2i(90, 8)
const WARDEN := Vector3(.25, .02, -3.75)
const GALLERY := Vector3(-11.4, .03, -17.5)
var game
var save_path := "user://survey-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func load_scene() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = save_path
	root.add_child(game)
	game.open("walk")
	await ticks(10)


func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	await ticks(2)


func click(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	await ticks(2)


func spot(id: Vector2i) -> Vector3:
	return game.loose.spot(id.x, id.y)


func aim(id: Vector2i) -> void:
	var offset: Vector3 = spot(id) - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func settle() -> void:
	# A split bag keeps its unsold pieces until the Warden gets back.
	while not game.book.cargo.is_empty():
		var before: int = game.book.cargo.size()
		game.sell()
		if game.book.cargo.size() >= before:
			check(false, "Unable to sell survey setup cargo")
			return
		if game.book.voyage.away():
			game.tick_voyage(180.0)
			game.warden.tick(.5)


func buy_at_halfway() -> void:
	var book = game.book
	check(book.progress_text() == "0.00%" and not book.bell, "Fresh temple progress")
	await press(KEY_G)
	check(game.ping_time == 0 and game.guide_distance == 0, "No salvage guide before buying the bell")
	# This test starts its cleanup route with access to every room.
	book.keys_held.fill(true)
	book.opened.fill(true)
	game.doors.reset()
	game.player.position = WARDEN
	await ticks(5)
	# Stop one pickup short of halfway, with enough receipts to pay for the bell.
	var pile := 0
	var total: int = book.total_pieces()
	var halfway := ceili(total * .5)
	for i in range(halfway - 1):
		while book.left[pile] == 0:
			pile += 1
		book.clean(pile)
		settle()
	game.buy(1)
	game.buy(1)
	game.buy(0)
	game.player.position = WARDEN
	await ticks(5)
	var gold: int = book.gold
	check(game.near_warden() and gold >= book.BELL_PRICE and total - book.total_left() == halfway - 1
			and book.progress() < .5 and not book.bell_unlocked(), "One piece short of the bell threshold")
	game.open("tools")
	game.buy_bell()
	check(not book.bell and book.gold == gold, "Bell stays locked until halfway")
	game.open("walk")
	while book.left[pile] == 0:
		pile += 1
	book.clean(pile)
	settle()
	gold = book.gold
	var shown := "%.2f%%" % (floori(float(halfway) / total * 10000.0) / 100.0)
	check(book.progress_text() == shown and book.bell_unlocked(), "Pickup %d unlocks the bell" % halfway)
	game.player.position = GALLERY
	await ticks(5)
	game.open("tools")
	game.buy_bell()
	check(not book.bell and book.gold == gold, "Remote shop cannot supply the bell")
	game.open("walk")
	game.player.position = WARDEN
	await ticks(5)
	game.open("tools")
	await press(KEY_5)
	check(not book.bell and book.gold == gold, "5 leaves the bell unpurchased")
	game.buy_bell()
	check(book.bell and book.equipped == 2 and book.gold == gold - book.BELL_PRICE, "Buys and equips the bell")
	game.buy_bell()
	check(book.gold == gold - book.BELL_PRICE, "Repeat purchase has no charge")
	game.open("walk")
	# Two non-leading slots from the same distant pile now lie in West Gallery.
	check(book.stored(NEAR) < 0 and book.stored(OTHER) < 0, "Survey targets are floor pieces")
	book.poses[NEAR] = Vector3(-10, 17.5, 0)
	book.poses[OTHER] = Vector3(-12.4, 18.8, 0)
	check(book.save_game(), "Save staged positions")
	await load_scene()
	check(game.book.bell and game.book.equipped == 2 and game.book.gold == gold - game.book.BELL_PRICE
			and game.book.progress_text() == shown, "Equipped Survey Bell and progress survived reload")
	for index in [0, 1, 2]:
		await click(MOUSE_BUTTON_WHEEL_DOWN)
		check(game.book.equipped == index, "Wheel down selects item %d" % index)
	for index in [1, 0, 2]:
		await click(MOUSE_BUTTON_WHEEL_UP)
		check(game.book.equipped == index, "Wheel up selects item %d" % index)


func follow_piece() -> void:
	game.player.position = GALLERY
	aim(NEAR)
	await ticks(5)
	await press(KEY_G)
	check(game.guide_distance == 0 and game.ping_time == 0, "G leaves the equipped bell silent")
	await click(MOUSE_BUTTON_LEFT)
	check(game.ping_id == NEAR and game.ping_point().is_equal_approx(spot(NEAR)),
			"Nearest individual piece wins over original pile locations")
	check(game.ping_time > 11.9 and game.ping_time <= 12 and game.ping_wait > 5.9 and game.ping_wait <= 6,
			"Ring starts a 12 second ping and 6 second cooldown")
	var start := spot(NEAR)
	await click(MOUSE_BUTTON_WHEEL_UP)
	await click(MOUSE_BUTTON_LEFT)
	await ticks(90)
	check(start.distance_to(spot(NEAR)) > .5 and game.ping_point().is_equal_approx(spot(NEAR))
			and game.pulse.visible and game.pulse.position.distance_to(spot(NEAR)) < .3,
			"Bell follows its marked piece during a broom stroke")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	await click(MOUSE_BUTTON_LEFT)
	check(game.ping_id == NEAR and game.ping_time < 11, "Cooldown blocks retargeting")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	aim(OTHER)
	await click(MOUSE_BUTTON_LEFT)
	check(game.book.trash == 1 and game.ping_id == NEAR and game.ping_time > 0,
			"Picking up another slot in the same pile leaves the marker active")
	var finish := spot(NEAR)
	game.player.position = Vector3(finish.x - 1.3, .03, finish.z)
	aim(NEAR)
	await click(MOUSE_BUTTON_LEFT)
	check(game.book.trash == 2 and game.ping_time == 0 and game.guide_distance == 0 and not game.pulse.visible,
			"Collecting the marked item ends its ping immediately")


func full_bag() -> void:
	var book = game.book
	for i in range(book.capacity() - book.trash):
		book.clean(91, i)
	game.loose.reset()
	game.size_pile(91)
	await press(KEY_TAB)
	game.equip(2)
	check(game.mode == "walk" and book.equipped == 2, "Equipping the bell closes the kit")
	await ticks(265)
	check(game.guide_warden and game.ping_wait == 0, "Six seconds after ringing, the bell is ready")
	await click(MOUSE_BUTTON_LEFT)
	check(not game.guide_warden and game.ping_time > 0 and game.guide_distance > 0,
			"A full bag allows temporary salvage guidance")
	await ticks(710)
	check(game.ping_time > 0 and game.ping_time < .2, "Ping remains active until its twelfth second")
	await ticks(12)
	check(game.ping_time == 0 and game.guide_warden and not game.pulse.visible, "Expiry restores the Warden guide")
	await click(MOUSE_BUTTON_LEFT)
	check(game.ping_time > 0, "Bell can ring again after expiry")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.ping_time == 0 and not game.pulse.visible and game.guide_warden, "Right click silences the bell")
	await ticks(360)
	await click(MOUSE_BUTTON_LEFT)
	check(game.ping_time > 0, "Ring after silencing and cooldown")
	await press(KEY_X)
	check(game.ping_time == 0 and game.guide_warden, "X returns to the Warden during a ping")


func final_drawer() -> void:
	# Leave the previously tracked item in a different room from its origin.
	# Settle the remaining cargo and clear the rest of the temple.
	var book = game.book
	var drawer: int = book.Plan.first(1)
	check(book.deposit(drawer, NEAR), "Transferred the marked piece into a West Gallery drawer")
	game.player.position = WARDEN
	await ticks(5)
	settle()
	for pile in range(book.left.size()):
		for piece in range(book.units(pile)):
			if Vector2i(pile, piece) == NEAR or book.masks[pile] & (1 << piece):
				continue
			book.clean(pile, piece)
			if book.cargo.size() == book.capacity():
				settle()
	settle()
	await load_scene()
	check(game.book.total_left() == 1 and game.book.stored(NEAR) == drawer and not game.book.completed,
			"Stored litter survives reload and keeps the vigil open")
	await click(MOUSE_BUTTON_LEFT)
	check(game.ping_id == NEAR and game.ping_point().is_equal_approx(game.storage.point(drawer))
			and game.ping_time > 0 and game.guide_distance > 0, "Bell locates the last piece in its drawer")


func run() -> void:
	await load_scene()
	await buy_at_halfway()
	await follow_piece()
	await full_bag()
	await final_drawer()
	game.restart()
	check(not game.book.bell and game.book.progress_text() == "0.00%" and game.ping_wait == 0
			and game.ping_time == 0 and game.guide_distance == 0, "Fresh vigil clears the bell and timers")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if not failures:
		print("PASS | halfway, Warden purchase, bell reload, wheel, moving target, pickup, cooldown, timeout, silence, X, last drawer")
	quit(1 if failures else 0)

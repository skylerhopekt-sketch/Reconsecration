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


func spot(id: Vector2i) -> Vector3:
	return game.loose.spot(id.x, id.y)


func aim(id: Vector2i) -> void:
	var offset: Vector3 = spot(id) - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func buy_at_halfway() -> void:
	var book = game.book
	check(book.progress_text() == "0.00%" and not book.bell, "Fresh temple progress")
	await press(KEY_G)
	check(game.ping_time == 0 and game.guide_distance == 0, "No salvage guide before buying the bell")
	# Stop one pickup short of halfway, with enough receipts to pay for the bell.
	var pile := 0
	for i in range(815):
		while book.left[pile] == 0:
			pile += 1
		book.clean(pile)
		book.sell()
	game.buy(1)
	game.buy(1)
	game.buy(0)
	game.player.position = WARDEN
	await ticks(5)
	var gold: int = book.gold
	check(game.near_warden() and gold >= 240 and book.progress_text() == "49.93%", "815 of 1632 pieces")
	await press(KEY_5)
	check(not book.bell and book.gold == gold, "Bell stays locked until halfway")
	book.clean(pile)
	book.sell()
	gold = book.gold
	check(book.progress_text() == "50.00%" and book.bell_unlocked(), "816 pickups unlock the bell")
	game.player.position = GALLERY
	await ticks(5)
	await press(KEY_U)
	await press(KEY_5)
	check(not book.bell and book.gold == gold, "Remote shop cannot supply the bell")
	await press(KEY_ESCAPE)
	game.player.position = WARDEN
	await ticks(5)
	await press(KEY_U)
	await press(KEY_5)
	check(book.bell and book.gold == gold - 240, "In-person purchase costs 240 gold")
	await press(KEY_ESCAPE)
	await press(KEY_5)
	check(book.gold == gold - 240, "Repeat purchase has no charge")
	# Two non-leading slots from the same distant pile now lie in West Gallery.
	book.poses[NEAR] = Vector3(-10, 17.5, 0)
	book.poses[OTHER] = Vector3(-12.4, 18.8, 0)
	check(book.save_game(), "Save staged positions")
	await load_scene()
	check(game.book.bell and game.book.gold == gold - 240 and game.book.progress_text() == "50.00%",
			"Survey Bell and progress survived reload")


func follow_piece() -> void:
	game.player.position = GALLERY
	aim(NEAR)
	await ticks(5)
	check(game.guide_distance == 0 and game.ping_time == 0, "Owned bell waits for an explicit ring")
	await press(KEY_G)
	check(game.ping_id == NEAR and game.ping_point().is_equal_approx(spot(NEAR)),
			"Nearest individual piece wins over original pile locations")
	check(game.ping_time > 11.9 and game.ping_time <= 12 and game.ping_wait > 5.9 and game.ping_wait <= 6,
			"Ring starts a 12 second ping and 6 second cooldown")
	var start := spot(NEAR)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	await ticks(90)
	check(start.distance_to(spot(NEAR)) > .5 and game.ping_point().is_equal_approx(spot(NEAR))
			and game.pulse.visible and game.pulse.position.distance_to(spot(NEAR)) < .3,
			"Bell follows its marked piece during a broom stroke")
	await press(KEY_G)
	check(game.ping_id == NEAR and game.ping_time < 11, "Cooldown blocks retargeting")
	aim(OTHER)
	await press(KEY_E)
	check(game.book.trash == 1 and game.ping_id == NEAR and game.ping_time > 0,
			"Picking up another slot in the same pile leaves the marker active")
	var finish := spot(NEAR)
	game.player.position = Vector3(finish.x - 1.3, .03, finish.z)
	aim(NEAR)
	await press(KEY_E)
	check(game.book.trash == 2 and game.ping_time == 0 and game.guide_distance == 0 and not game.pulse.visible,
			"Collecting the marked item ends its ping immediately")


func full_bag() -> void:
	var book = game.book
	for i in range(book.capacity() - book.trash):
		book.clean(91, i)
	game.loose.reset()
	game.size_pile(91)
	await ticks(265)
	check(game.guide_warden and game.ping_wait == 0, "Six seconds after ringing, the bell is ready")
	await press(KEY_G)
	check(not game.guide_warden and game.ping_time > 0 and game.guide_distance > 0,
			"A full bag allows temporary salvage guidance")
	await ticks(710)
	check(game.ping_time > 0 and game.ping_time < .2, "Ping remains active until its twelfth second")
	await ticks(12)
	check(game.ping_time == 0 and game.guide_warden and not game.pulse.visible, "Expiry restores the Warden guide")
	await press(KEY_G)
	await press(KEY_X)
	check(game.ping_time == 0 and game.guide_warden, "X returns to the Warden during a ping")


func run() -> void:
	await load_scene()
	await buy_at_halfway()
	await follow_piece()
	await full_bag()
	game.restart()
	check(not game.book.bell and game.book.progress_text() == "0.00%" and game.ping_wait == 0
			and game.ping_time == 0 and game.guide_distance == 0, "Fresh vigil clears the bell and timers")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if not failures:
		print("PASS | halfway, Warden purchase, bell reload, moving target, pickup, cooldown, timeout, X")
	quit(1 if failures else 0)

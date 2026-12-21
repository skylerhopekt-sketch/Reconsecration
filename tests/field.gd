extends SceneTree
## Input and flight integration checks. The economy test covers affordability.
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


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	for t in range(5):
		await physics_frame
	var book = game.book
	game.player.position = Vector3(-1.24, .02, -3.75)
	game.eyes.rotation.x = -.82
	await physics_frame
	key(KEY_E)
	for t in range(4):
		await physics_frame
	key(KEY_E, false)
	check(book.trash == 1 and book.price() == 1 and is_instance_valid(game.carried), "First hand pickup")
	var snapshot = game.Ledger.new(slot)
	check(snapshot.load_game() and snapshot.hand == book.hand and snapshot.hand.x == 0, "Held prop survived reload")
	check(game.guide_warden and not game.near_warden(), "Guidance after hand pickup")
	key(KEY_Q)
	await physics_frame
	check(book.gold == 0 and book.trash == 1, "Remote sale rejected")
	game.player.position = Vector3(.25, .02, -3.75)
	key(KEY_Q)
	await physics_frame
	check(book.gold == 1 and book.trash == 0 and not is_instance_valid(game.carried), "Gold at Warden")
	book.gold = 2000
	game.buy(1)
	game.player.position = Vector3(-1.24, .02, -3.75)
	key(KEY_E)
	for t in range(35):
		await physics_frame
	key(KEY_E, false)
	check(book.trash == 1 and book.capacity() == 5, "Holding E takes exactly one piece")
	game.buy(1)
	game.buy(0)
	check(game.broom_equipped, "Equip on purchase")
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
	var saved_mask = book.masks.duplicate()
	mouse(MOUSE_BUTTON_RIGHT, true)
	check(not game.broom_equipped and book.masks == saved_mask, "Stowing preserves the floor")
	game.player.position = Vector3(0, .02, -14)
	game.buy(3)
	game.buy(3)
	key(KEY_X)
	for t in range(145):
		await physics_frame
	check(game.near_warden() and book.trash == 4, "Manual recall with cargo")
	game.buy(3)
	game.buy(3)
	game.player.position = Vector3(0, .02, -5)
	while book.trash + book.scrap < book.capacity():
		if not book.clean(1):
			break
	game.loose.reset()
	for t in range(140):
		await physics_frame
	check(game.near_warden() and book.price() > 0, "Automatic return for a full bag")
	game.buy(3)
	game.buy(3)
	var gold_before: int = book.gold
	var price: int = book.price()
	await physics_frame
	check(book.price() == 0 and book.gold == gold_before + price, "Automatic settlement")
	game.restart()
	check(game.loose.piece(1, 0).visible and not game.broom_equipped and book.capacity() == 1, "Fresh vigil")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | E, Q, left and right click | hand, bag, broom I and II | Warden II, IV and VI")
	quit(1 if failures else 0)

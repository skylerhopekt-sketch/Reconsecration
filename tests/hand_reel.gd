extends SceneTree
## Run at --fixed-fps 30. With a display, append -- --frames <directory>
## to save the player view as a numbered PNG sequence.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")

var game
var slot := "user://hand-reel-%d.json" % Time.get_ticks_usec()
var folder := ""
var frame := 0
var failures := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var option := args.find("--frames")
	if option >= 0:
		if DisplayServer.get_name() == "headless" or option + 1 >= args.size():
			push_error("--frames needs a display and an output directory")
			quit(1)
			return
		folder = args[option + 1]
		if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder) != OK:
			push_error("Cannot create frame directory " + folder)
			quit(1)
			return
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error("Frame %d | %s" % [frame, detail])


func hold(count: int) -> void:
	for i in count:
		if folder.is_empty():
			# Mirror 30 fps at the project's 60 Hz physics rate.
			await physics_frame
			await physics_frame
		else:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var path := folder.path_join("%04d.png" % frame)
			if not image or image.is_empty() or image.save_png(path) != OK:
				check(false, "Cannot write " + path)
				folder = ""
		frame += 1


func stand(at: Vector3, subject: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	for i in 7:
		await physics_frame
	check(game.player.is_on_floor() and game.player.position.distance_to(at) < .12,
			"Reachable footing at %s" % at)
	var d: Vector3 = subject - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for i in 4:
		await physics_frame


func click(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_visible_rect().get_center()
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)


func pluck(branch: int, offset: Vector2, duration: int) -> void:
	var lemon: Vector3 = game.orchard.point(branch)
	await stand(Vector3(lemon.x + offset.x, .03, lemon.z + offset.y), lemon)
	await hold(10)
	check(game.focus_kind == "lemon" and game.focus_index == branch, "Aim at branch %d" % branch)
	var before: int = game.book.harvested
	click(MOUSE_BUTTON_LEFT)
	await hold(duration - 10)
	check(game.book.harvested == before + 1 and not game.orchard.fruit(branch).visible,
			"One lemon leaves the branch")


func sweep() -> void:
	game.exterior = 0.0
	for tool in [1, 0, 0, 0]:
		check(game.book.upgrade(tool), "Equip a ten-slot bag and rank III broom")
	game.equip(Ledger.BROOM)
	await stand(Vector3(-.83, .03, -3.4), Vector3(-1.19, .13, -5.17))
	await hold(12)
	check(game.broom_equipped and game.lamp.visible, "Broom and lantern ready")
	var hits: Array = game._candidates(true, true)
	check(not hits.is_empty(), "Debris in the broom path")
	if hits.is_empty():
		return
	var id: Vector2i = hits[0]
	var start: Vector3 = game.loose.spot(id.x, id.y)
	var left: int = game.book.total_left()
	click(MOUSE_BUTTON_LEFT)
	await hold(26)
	check(game.loose.spot(id.x, id.y).distance_to(start) > .05 and game.book.total_left() == left,
			"Push moves debris across the nave floor")
	for duration in [26, 32]:
		check(game.wait <= 0.0, "Previous stroke finished")
		click(MOUSE_BUTTON_RIGHT)
		await hold(duration)
		check(game.book.total_left() < left, "Gather collects loose debris")
		left = game.book.total_left()


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.hud.hide()
	game.book.hours.time = 12.0
	game._sunlight()
	game.exterior = 1.0
	game.book.pyre.trees[1] = 3
	game.book.pyre.inherited[1] = true
	game.orchard.refresh()
	await pluck(1, Vector2(.22, 1.34), 51)
	check(game.book.hand == Vector2i(Ledger.FRUIT, 0) and is_instance_valid(game.carried)
			and game.carried.visible, "First lemon rests in the hand")

	game.book.gold = 300
	check(game.book.upgrade(1) and game.book.buy_lantern(), "Unlock bag and lantern")
	game._sync_gear()
	click(MOUSE_BUTTON_RIGHT)
	await hold(18)
	await pluck(2, Vector2(.58, .88), 43)
	check(game.book.hand == Vector2i(Ledger.FRUIT, 1) and is_instance_valid(game.carried),
			"Second lemon stays in hand with the pack equipped")
	click(MOUSE_BUTTON_RIGHT)
	await hold(18)
	check(game.book.cargo.size() == 2 and not is_instance_valid(game.carried),
			"Second lemon stowed and hand free")
	await sweep()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | Lemon in hand, lemon in bag, lantern, broom push and two gathers | %d frames" % frame)
	quit(1 if failures else 0)

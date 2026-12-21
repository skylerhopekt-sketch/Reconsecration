extends SceneTree
## Exercise real purchases, two interacting machines, unpaid storage and E.
const Scene = preload("res://temple.tscn")
const Ledger = preload("res://scripts/ledger.gd")
var game
var slot := "user://sweeper-test-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(message)


func ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func load_scene() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(8)


func fund() -> void:
	var book := Ledger.new(slot)
	check(not book.robot_unlocked() and not book.buy_robot(), "New game starts without robots")
	# Start on the grounds and continue into the Sanctuary if needed.
	# Keep the nave intact for the robots.
	for site in range(66, 96):
		while book.left[site] > 0 and not book.robot_unlocked():
			if book.clean(site) == 0:
				break
			book.sell()
	check(book.work_done() * 4 == book.total_work() and book.robot_unlocked() and book.gold >= 1100,
			"Sales at the quarter mark fund two purchases")


func aim(point: Vector3) -> void:
	var delta: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x, -delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())


func buy() -> void:
	game.player.position = Vector3(.25, .02, -3.75)
	aim(game.warden.global_position)
	await ticks(5)
	var gold: int = game.book.gold
	game.buy_robot()
	game.buy_robot()
	check(game.book.robots == 2 and game.book.gold == gold - 1100, "Two Warden purchases")
	check(not game.book.buy_robot(), "Limit of two sweepers")


func recall() -> void:
	game.player.position = Vector3(-13, .02, -17.5)
	for i in 2:
		game.call_robot()
		var body: Vector3 = game.robots.point(i)
		var p := Vector2(body.x,-body.z)
		check(game.area_at(p) == 1 and p.distance_to(game.plan()) < 1.0, "Recall alternates robots into west gallery")
	for frame in 150:
		game.robots.tick(.1)
		for i in 2:
			var body: Vector3 = game.robots.point(i)
			var p := Vector2(body.x,-body.z)
			check(game.area_at(p) == 1 and game.loose._clear(p), "Works within gallery while doors remain locked")
	check(game.book.bins[Ledger.ROBOT_BIN].size() == 6, "Recalled robot resumes work")


func work() -> void:
	var book = game.book
	var fleet = game.robots
	fleet.reset()
	var stock: int = book.total_left()
	var gold: int = book.gold
	var last := [0,0]
	var when := [0,0]
	var moved := [0.0,0.0]
	var floor_count: int = game.loose.motion._all.size()
	for frame in range(3900):
		var before := [fleet.point(0), fleet.point(1)]
		fleet.tick(1.0/60)
		for i in 2:
			var position: Vector3 = fleet.point(i)
			var p := Vector2(position.x,-position.z)
			var distance: float = position.distance_to(before[i])
			moved[i] += distance
			check(distance <= .01251, "Speed limited to 0.75 m/s")
			check(game.area_at(p) == 0 and game.loose._clear(p), "Stayed in nave on walkable floor")
			var contents: Array = book.bins[Ledger.ROBOT_BIN+i]
			if contents.size() > last[i]:
				check(frame+1-when[i] >= 480 and contents.size() == last[i]+1, "Eight-second collection interval")
				last[i] = contents.size()
				when[i] = frame+1
				var id: Vector2i = contents.back()
				check(not game.loose.is_decor(id) and not book.sack_heads.has(id), "Protected pieces left alone")
				check(not game.loose.motion._all.has(id) and not game.loose.piece(id.x,id.y).visible, "One physical copy")
		check(fleet.point(0).distance_to(fleet.point(1)) >= .489, "Robots keep separate")
	check(last == [6,6] and moved[0] > 1.0 and moved[1] > 1.0, "Both sweepers travel and fill")
	check(game.loose.motion._all.size() == floor_count-12, "Exactly twelve floor items moved")
	check(book.total_left() == stock and book.gold == gold and book.price() == 0, "No automatic payout or progress")
	print("SWEEP | ", fleet.status(), " | travel (m) ", moved, " | full by frame ", when)


func unload() -> void:
	var contents: Array = game.book.bins[Ledger.ROBOT_BIN]
	check(game.book.robots == 2 and contents.size() == 6, "Reload preserves ownership and loads")
	if contents.size() != 6:
		return
	var stock: int = game.book.total_left()
	var gold: int = game.book.gold
	var ids := contents.duplicate()
	aim(game.robots.point(0))
	await ticks(5)
	check(game.robots.focus() == 0, "Aiming identifies the correct robot")
	check(game.prompt().begins_with("Unload robot"), "Occupied robot offers unloading")
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	await ticks(3)
	check(contents.size() == 5 and game.book.cargo.size() == 1 and ids.has(game.book.hand), "E takes one with a bare hand")
	check(game.book.gold == gold and game.book.total_left() == stock-1, "Transfer advances cleanup once")


func run() -> void:
	fund()
	await load_scene()
	await buy()
	await load_scene()
	aim(game.robots.point(0))
	await ticks(2)
	check(game.focus_kind == "robot" and game.prompt().begins_with("Empty"), "New robot bin reads empty")
	work()
	await load_scene()
	await unload()
	recall()
	game.restart()
	check(game.book.robots == 0 and game.robots.focus() == -1, "Restart removes robots")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | Warden purchases, travel, targeting, bin limits, reload, manual unloading, recall, restart")
	quit(1 if failures else 0)

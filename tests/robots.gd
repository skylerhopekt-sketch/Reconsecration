extends SceneTree
## Two real machines, manual unloading, closed doors and autonomous deliveries.
const Scene = preload("res://temple.tscn")
const Ledger = preload("res://scripts/ledger.gd")
const Levels = preload("res://scripts/levels.gd")
const Plan = preload("res://scripts/storage_plan.gd")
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
	# Unassigned robots still resume by the first pews.
	game.player.position = Vector3(0, .03, -2)
	game.player.rotation.y = 0.0
	await ticks(8)


func fund(clear_nave := false) -> void:
	var book := Ledger.new(slot)
	check(not book.robot_unlocked() and not book.buy_robot(), "New game starts without robots")
	var sites := range(66, book.left.size())
	if clear_nave:
		sites = range(6) + sites
	for site in sites:
		while book.left[site] > 0 and not book.robot_unlocked():
			if book.clean(site) == 0:
				break
			book.sell()
	check(book.work_done() == ceili(book.total_work() / 4.0) and book.robot_unlocked() and book.gold >= 1100,
			"Sales at the quarter mark fund two purchases")


func aim(point: Vector3) -> void:
	var delta: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x, -delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())


func click(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		game._input(event)
	await ticks(3)


func lift_machine() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	for down in [true, false]:
		event.pressed = down
		game._input(event)
	await ticks(3)


func watch() -> void:
	var post: Transform3D = game.warden.global_transform
	for offset: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		game.player.global_position = post.origin + offset * 1.4 - Vector3.UP * 1.4
		for frame in 70:
			game.warden.tick(1.0 / 60)
		var front: Vector3 = game.warden._frame.global_basis.z
		check(front.normalized().dot(offset) > .999 and game.warden.global_transform == post,
				"Helm faces the player without leaving the post")


func buy() -> void:
	game.player.position = game.warden.global_position + Vector3(-1.15, -1.4, .45)
	aim(game.warden.global_position)
	await ticks(5)
	var gold: int = game.book.gold
	game.buy_robot()
	game.buy_robot()
	check(game.book.robots == 2 and game.book.gold == gold - 1100, "Two Warden purchases")
	check(not game.book.buy_robot(), "Limit of two sweepers")


func seek_beyond_nave(phase: String) -> void:
	var fleet = game.robots
	var start: Vector3 = fleet.point(0)
	var load_before: int = game.book.bins[Ledger.ROBOT_BIN].size()
	await ticks(90)
	check(fleet.point(0).distance_to(start) > .4, phase + " starts moving after purchase or reload")
	for frame in 1000:
		game.doors.tick(.1)
		fleet.tick(.1)
		var pos: Vector3 = fleet.point(0)
		var at := Vector2(pos.x,-pos.z)
		var room: int = game.area_at(at)
		check(game.loose._clear(at) and Plan.door_for_room(room) < 0, "Route respects closed side rooms")
		if game.book.bins[Ledger.ROBOT_BIN].size() > load_before:
			check(room != 0 and game.book.work_done() == ceili(game.book.total_work() / 4.0), phase + " retrieves debris outside the nave")
			return
	check(false, phase + " failed to reach an adjacent area")


func check_council_door() -> void:
	# Empty the first two finds by hand, then leave only targets beyond the lock.
	var book: Ledger = game.book
	for id: Vector2i in book.bins[Ledger.ROBOT_BIN].duplicate():
		check(book.clean(id.x, id.y) == 1 and book.sell() > 0, "Unload the earlier haul")

	var door: int = Plan.ORDER[0]
	var room := Plan.room_for_door(door)
	var motion = game.loose.motion
	for piece in motion._all.values():
		if game.area_at(piece.p) != room:
			piece.mesh.hide()
			motion.remove(piece.id)
	game.player.position = Vector3(-18.2,.02,-17.5)
	aim(game.doors._doors[door].frame.global_position+Vector3.UP)
	game.robots.deploy(0)
	var contents: Array = game.book.bins[Ledger.ROBOT_BIN]
	var before := contents.size()
	for frame in 150:
		game.robots.tick(.1)
		var pos: Vector3 = game.robots.point(0)
		check(game.area_at(Vector2(pos.x,-pos.z)) != room, "Robot stays outside locked Council Room")
	check(contents.size() == before and game.doors.locked(door), "No pickups through locked door")
	check(game.book.claim_key(Plan.KEYS[0]), "Claim Council Room key")
	game.doors.interact(door)
	check(game.doors.is_open(door), "Open Council Room with its key")
	for frame in 450:
		game.doors.tick(.1)
		game.robots.tick(.1)
		if contents.size() > before:
			break
	var end: Vector3 = game.robots.point(0)
	check(contents.size() == before+1 and game.area_at(Vector2(end.x,-end.z)) == room,
			"Robot resumes across newly opened door without a recall")


	for piece in motion._all.values():
		piece.mesh.hide()
		motion.remove(piece.id)
	# This item is now the last piece on the floor. The closed door
	# must delay the partial delivery indefinitely.
	game.doors.interact(door)
	check(not game.doors.is_open(door), "Close the door behind the sweeper")
	var gold := book.gold
	for frame in 660:
		game.doors.tick(.1)
		game.robots.tick(.1)
	check(contents.size() == 1 and book.gold == gold and game.robots.activity(0) == "Waiting",
			"No remote handoff across a closed door")
	game.doors.interact(door)
	for frame in 1000:
		game.doors.tick(.1)
		game.robots.tick(.1)
		if contents.is_empty():
			break
	check(contents.is_empty() and book.gold > gold and game.robots._at_post(game.robots._units[0]),
			"Last piece sells at the actual post after reopening")
	for frame in 1000:
		game.doors.tick(.1)
		game.robots.tick(.1)
		if game.robots._units[0].job == game.robots.Job.SWEEP:
			break
	check(game.robots.point(0).distance_to(end) < .65, "Return to work inside Council Room")


func freight(level: int) -> void:
	var fleet = game.robots
	var book: Ledger = game.book
	var found := false
	for site in book.left.size():
		for slot_id in book.units(site):
			var id := Vector2i(site, slot_id)
			if not game.loose.is_decor(id) and book.vacuum(0, id):
				found = true
				break
		if found:
			break
	check(found, "Stage freight")
	var start := Vector2(70, 5.5) if level == 1 else Vector2(150, 5.5)
	fleet._station(0, start, game.area_at(start))
	var gold := book.gold
	var aboard_down := false
	var aboard_up := false
	var called := false
	for frame in 1750:
		game.doors.tick(.1)
		fleet.tick(.1)
		var body: Vector3 = fleet._units[0].body.global_position
		if fleet._passenger and body.y > .3 and body.y < Levels.HEIGHTS[level] - .3:
			check(absf(body.y - game.lift._car.global_position.y) < .04, "Sweeper rests on cage floor")
			if book.gold == gold:
				aboard_down = true
			else:
				aboard_up = true
			if level == 2 and not called:
				# A player calling during an active trip takes the next ride.
				called = true
				game.player.position = Levels.point(Levels.STOPS[0], .03)
				game.lift.start(1)
				for t in 180:
					if game.lift.step(.1):
						break
				check(game.level == 1 and not fleet._passenger, "Queued passenger after freight")
		if book.gold > gold and fleet._units[0].job == fleet.Job.SWEEP:
			break
	check(aboard_down and aboard_up and book.gold > gold and fleet._units[0].p.distance_to(start) < .65,
			"Round trip between Warden and floor %d" % level)


func cleared_nave() -> void:
	# Finish the previous player's exit save before seeding the next run.
	game.queue_free()
	await process_frame
	fund(true)
	await load_scene()
	check(game.book.remaining(0) == 0, "Nave cleared before first robot purchase")
	game.player.position = game.warden.global_position + Vector3(-1.15, -1.4, .45)
	aim(game.warden.global_position)
	await ticks(5)
	game.open("tools")
	game.buy_robot()
	check(game.mode == "tools" and game.book.robots == 1, "Purchase in the courtyard after clearing the nave")
	game.back()
	await seek_beyond_nave("Purchase")
	await load_scene()
	check(game.book.bins[Ledger.ROBOT_BIN].size() == 1, "First pickup survives reload")
	await seek_beyond_nave("Reload")
	check_council_door()
	freight(1)
	freight(2)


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
			check(game.loose._clear(p) and (i == 1 or game.area_at(p) == 1), "Works within gallery while doors remain locked")
		if game.book.bins[Ledger.ROBOT_BIN].size() == game.book.robot_capacity():
			break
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
		if last == [6, 6]:
			break
	check(last == [6,6] and moved[0] > 1.0 and moved[1] > 1.0, "Both sweepers travel and fill")
	check(game.loose.motion._all.size() == floor_count-12, "Exactly twelve floor items moved")
	check(book.total_left() == stock and book.gold == gold and book.price() == 0, "Unpaid until physically delivered")
	print("SWEEP | ", fleet.status(), " | travel (m) ", moved, " | full by frame ", when)


func relocate() -> void:
	var fleet = game.robots
	var bin: Array = game.book.bins[Ledger.ROBOT_BIN].duplicate()
	var gold: int = game.book.gold
	aim(fleet.point(0))
	await ticks(3)
	await lift_machine()
	check(fleet.held == 0 and fleet.carried.visible and not fleet._units[0].body.visible, "E carries a loaded robot")
	if fleet.held != 0:
		return
	check(not fleet.deploy(0) and fleet.focus() < 0, "Cannot recall or target a carried machine")
	game.eyes.rotation.x = .25
	await click(MOUSE_BUTTON_LEFT)
	check(fleet.held == 0 and not fleet.can_place(), "Aiming above the floor keeps the robot in hand")
	aim(Levels.point(fleet._units[1].p))
	check(not fleet.can_place(), "Other sweeper reserves its footprint")
	var target := Vector2(-1.1, 2.5)
	aim(Levels.point(target))
	check(fleet.can_place(), "A clear patch of nave floor is available")
	await click(MOUSE_BUTTON_LEFT)
	check(fleet.held == -1 and fleet._units[0].p.distance_to(target) < .04 and not fleet.carried.visible,
			"LMB places the machine under the reticle")
	check(game.book.bins[Ledger.ROBOT_BIN] == bin and game.book.gold == gold, "Lifting preserves the unpaid load")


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
	await click(MOUSE_BUTTON_RIGHT)
	check(contents.size() == 5 and game.book.cargo.size() == 1 and ids.has(game.book.hand), "RMB takes one with a bare hand")
	check(game.book.gold == gold and game.book.total_left() == stock-1, "Transfer advances cleanup once")
	await lift_machine()
	check(game.robots.held == -1 and ids.has(game.book.hand), "An occupied hand cannot also carry a robot")


func deliver() -> void:
	var book: Ledger = game.book
	var fleet = game.robots
	var expected := book.gold
	var hand := book.hand
	var stock := book.total_left()
	for i in 2:
		for id: Vector2i in book.bins[Ledger.ROBOT_BIN+i]:
			expected += book.value(id)
	book.voyage.accept(book.voyage.space() - 1)
	for frame in 1000:
		game.doors.tick(.1)
		fleet.tick(.1)
		if book.voyage.away():
			break
	check(book.voyage.seconds == 60.0 and book.total_left() == stock - 1 and
			fleet._load_count(0) + fleet._load_count(1) == 11, "One space left, one piece handed over")
	var gold := book.gold
	for frame in 599:
		game.tick_voyage(.1)
		game.warden.tick(.1)
		game.doors.tick(.1)
		fleet.tick(.1)
	check(book.voyage.away() and book.gold == gold and book.total_left() == stock - 1,
			"Full hold sends Warden away and blocks all sales")
	game.tick_voyage(.11)
	game.warden.tick(.11)
	check(not book.voyage.away() and not game.warden.moving, "One-minute return")
	for frame in 400:
		game.doors.tick(.1)
		fleet.tick(.1)
		if book.gold == expected:
			break
	check(book.gold == expected and book.total_left() == stock - 12 and book.voyage.load_count == 11
			and book.hand == hand and book.cargo.size() == 1, "Two unattended payouts leave player cargo untouched")
	var saved := Ledger.new(slot)
	check(saved.load_game() and saved.gold == expected and saved.hand == hand
			and saved.bins[Ledger.ROBOT_BIN].is_empty() and saved.bins[Ledger.ROBOT_BIN+1].is_empty(),
			"Saved receipts contain no duplicate robot cargo")
	for frame in 1000:
		game.doors.tick(.1)
		fleet.tick(.1)
		if fleet._load_count(0) > 0 and fleet._load_count(1) > 0:
			break
	for i in 2:
		check(fleet._load_count(i) > 0 and fleet._units[i].area == 1, "Robot resumes gallery patrol after haul")


func refits() -> void:
	var fleet = game.robots
	var book: Ledger = game.book
	for rank in [1,2]:
		for choice in 3:
			check(book.upgrade_robot(choice), "Fleet refit %d / %d" % [rank, choice])
		fleet.reset()
		var unit = fleet._units[0]
		var start: Vector2 = unit.p
		unit.route = PackedVector2Array([start+Vector2.UP*.5])
		fleet._move(unit, unit.route[0], .05, .2)
		check(is_equal_approx(start.distance_to(unit.p), .2 * Ledger.ROBOT_SPEEDS[rank]), "Drive refit affects travel")
		check(unit.cooldown == Ledger.ROBOT_INTERVALS[rank], "Suction refit affects pickup interval")
	fleet.reset()
	var elapsed := 0.0
	var old: int = fleet._load_count(0)
	for frame in 900:
		game.doors.tick(.1)
		fleet.tick(.1)
		elapsed += .1
		var count: int = fleet._load_count(0)
		if count > old:
			check(elapsed >= 4.49 and count == old+1, "Upgraded collection rate holds during patrol")
			old = count
			elapsed = 0.
		if count == 10:
			break
	check(old == 10 and fleet.activity(0) == "Full", "Upgraded bin fills to ten before delivery")


func run() -> void:
	fund()
	await load_scene()
	watch()
	await buy()
	await load_scene()
	aim(game.robots.point(0))
	await ticks(2)
	check(game.focus_kind == "robot" and game.prompt().begins_with("Empty"), "New robot bin reads empty")
	work()
	await load_scene()
	await relocate()
	await load_scene()
	check(game.robots._units[0].p.distance_to(Vector2(-1.1,2.5)) < .04, "Resume at the last placement")
	await unload()
	recall()
	deliver()
	refits()
	game.restart()
	check(game.book.robots == 0 and game.robots.focus() == -1, "Restart removes robots")
	await cleared_nave()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | tracking, sales, partial loads, 60-second trip, reload, carry, unload, refits, recall, patrol, doors, both freight decks")
	quit(1 if failures else 0)

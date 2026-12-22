extends SceneTree
## Keep one load in the bag for the entire lift circuit. The physical
## walking route between the floor's sites is covered by explore.gd.
const Scene := preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
const Ledger := preload("res://scripts/ledger.gd")
const BELOW := Vector2i(1, 1)
var game
var slot := "user://upper-%d.json" % Time.get_ticks_usec()
var failures := 0
var sites := 0
var pickups: Array[Vector2i] = []


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error(detail)
		failures += 1
	return ok


func ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func click(button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = button
	mouse.shift_pressed = shift
	for down in [true, false]:
		mouse.pressed = down
		root.push_input(mouse, true)
	await ticks(3)


func interact() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	for down in [true, false]:
		key.pressed = down
		root.push_input(key, true)
	await ticks(3)


func aim(point: Vector3) -> void:
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = clampf(atan2(d.y, Vector2(d.x,d.z).length()), -1.53, 1.5)
	await ticks(3)


func place(p: Vector2) -> void:
	check(Levels.layer(p) == game.level, "Test placement must stay on the current floor")
	game.player.position = Levels.point(p, .03)
	game.player.velocity = Vector3.ZERO
	await ticks(8)
	check(game.player.is_on_floor() and absf(game.player.position.y - Levels.HEIGHTS[game.level]) < .14,
			"Walkable floor at %s" % p)
	check(game.plan().distance_to(p) < .2, "Player stayed at the selected anchor")


func ride(destination: int) -> bool:
	var departure: int = game.level
	await place(Levels.STOPS[departure])
	game.player.rotation.y = PI * .5
	game.eyes.rotation.x = 0
	await ticks(3)
	if not check(game.focus_kind == "lift", "Aim at lift on floor %d" % departure):
		return false
	await interact()
	if not check(game.mode == "lift", "E opens the lift controls"):
		return false
	game.take_lift(departure)
	check(game.mode == "lift", "Selecting the current landing leaves the cage parked")
	game.take_lift(destination)
	if not check(game.mode == "ride", "Lift starts its journey"):
		return false
	var intermediate := false
	var low := minf(Levels.HEIGHTS[departure], Levels.HEIGHTS[destination])
	var high := maxf(Levels.HEIGHTS[departure], Levels.HEIGHTS[destination])
	for frame in 320:
		await physics_frame
		if game.mode != "ride":
			break
		if game.player.position.y > low + .25 and game.player.position.y < high - .25:
			intermediate = true
	check(intermediate, "Ride crosses intermediate heights")
	if not check(game.mode == "walk" and game.level == destination, "Arrived on floor %d" % destination):
		return false
	await ticks(10)
	check(game.player.is_on_floor() and absf(game.player.position.y - Levels.HEIGHTS[destination]) < .14,
			"Lift arrival has physical floor contact")
	check(game.plan().distance_to(Levels.STOPS[destination]) < .22, "Exit at the correct lift stop")
	check(game.book.cargo == pickups, "Lift keeps the exact bag contents")
	return true


func check_below() -> void:
	# A piece of courtyard scrap is within picking distance in plan view.
	var scrap: Vector3 = game.loose.spot(BELOW.x, BELOW.y)
	var d: Vector3 = scrap - game.eyes.global_position
	var horizontal := Vector2(d.x, d.z).length()
	check(horizontal < game.REACH and Levels.layer(Levels.plan(scrap)) == 0,
			"Courtyard scrap lies within horizontal reach of the upper walkway")
	await aim(scrap)
	check(Vector2i(game.target, game.target_slot) != BELOW, "Ground scrap cannot take upper floor focus")
	await click()
	check(game.book.cargo == pickups, "Click cannot collect through the landing")


func take_piece(pile: int, at: Vector2) -> bool:
	await place(at)
	for piece in range(game.book.units(pile)):
		var id := Vector2i(pile, piece)
		if game.book.stored(id) >= 0:
			continue
		var point: Vector3 = game.loose.spot(pile, piece)
		await aim(point)
		if game.target != pile or game.target_slot != piece:
			continue
		check(Levels.layer(Levels.plan(point)) == game.level, "Target occupies current floor")
		await click()
		if not check(game.book.hand == id, "Left click holds the selected item on this floor"):
			return false
		await click(MOUSE_BUTTON_RIGHT)
		pickups.append(id)
		return check(game.book.hand.x < 0 and game.book.cargo == pickups, "Right click stowed the upper-floor item")
	return false


func check_sites() -> void:
	var start: Vector2i = game._nearest_cell(game.plan())
	var collected := false
	for pile in range(96, game.points.size()):
		var p: Vector2 = game.points[pile]
		if Levels.layer(p) != game.level:
			continue
		sites += 1
		var cell: Vector2i = game._nearest_cell(p)
		var destination: Vector2 = game.grid.get_point_position(cell)
		var path: PackedVector2Array = game.grid.get_point_path(start, cell)
		if not check(not path.is_empty() and p.distance_to(destination) < game.REACH, "Reach site %d from lift stop" % pile):
			continue
		for step in path:
			if not check(Levels.layer(step) == game.level, "Route to %d stays on its floor" % pile):
				break
		for body in game.loose.motion.nearby(p, game.REACH):
			if not check(Levels.layer(Levels.plan(body.mesh.global_position)) == game.level, "Floor-separated interaction at %d" % pile):
				break
		if not collected:
			collected = await take_piece(pile, path[maxi(0, path.size() - 5)])
	check(collected, "One pickup on floor %d" % game.level)


func prepare_tools() -> void:
	# Fund equipment with ground-level scrap so the save passes economy validation.
	var book: Ledger = game.book
	for site in range(48, 96):
		while not book.robot_unlocked() and book.clean(site) > 0:
			if book.cargo.size() == book.capacity():
				book.sell()
	book.sell()
	check(book.upgrade(1) and book.upgrade(0) and book.buy_roll() and book.buy_robot(), "Field equipment")
	game.robots.reset()


func check_robot() -> void:
	var stock: int = game.book.total_left()
	var bin: Array = game.book.bins[Ledger.ROBOT_BIN]
	game.call_robot()
	check(bin.is_empty(), "Robot begins with empty bin")
	for frame in 160:
		game.robots.tick(.1)
		if not check(Levels.layer(Levels.plan(game.robots.point(0))) == game.level, "Robot stays on its deck"):
			return
		if not bin.is_empty():
			break
	if not check(bin.size() == 1, "Robot gathers one upper-floor piece"):
		return
	var id: Vector2i = bin.front()
	check(Levels.layer(game.points[id.x]) == game.level and not game.loose.piece(id.x, id.y).visible
			and stock == game.book.total_left(), "Robot stores unpaid debris from this floor")
	game.call_robot()
	await aim(game.robots.point(0))
	check(game.focus_kind == "robot", "Robot in reach for unloading")
	await click(MOUSE_BUTTON_RIGHT,true)
	pickups.append(id)
	check(bin.is_empty() and game.book.cargo == pickups, "Shift-RMB unloads the exact piece with an occupied pack")


func check_nudge(id: Vector2i) -> void:
	var start: Vector3 = game.loose.piece(id.x, id.y).position
	game.equip(Ledger.HAND)
	await aim(game.loose.spot(id.x, id.y))
	await click(MOUSE_BUTTON_RIGHT,true)
	await ticks(90)
	var moved: Vector3 = game.loose.piece(id.x, id.y).position
	check(start.distance_to(moved) > .05 and Levels.layer(Levels.plan(moved)) == 2, "Hand nudges roof scrap")
	var restored := Ledger.new(slot)
	if not check(game.book.save_game() and restored.load_game() and restored.poses.has(id), "Reload moved roof scrap"):
		return
	var pose := restored.poses[id]
	var p := Vector2(pose.x, pose.y)
	check(Levels.layer(p) == 2 and p.distance_to(Levels.plan(moved)) < .01
			and restored.cargo == pickups, "Roof item retains its height, position and separate cargo on reload")


func check_tools() -> void:
	# Align the same two-piece clump on each landing. Both decks share world
	# X and Z so a missing floor offset can corrupt the other deck's inventory.
	var pile := 100 if game.level == 1 else 112
	var head := Vector2i(pile, 0)
	var other := Vector2i(pile + 1, 0)
	var x: float = Levels.STOPS[game.level].x
	game.book.poses[head] = Vector3(x+1.25, 2.0, 0)
	game.book.poses[other] = Vector3(x+1.25, 1.34, 0)
	game.loose.reset()
	await place(Vector2(x-.32, 1.8))
	var stock: int = game.book.total_left()
	var bags: int = game.book.bags_left
	game.equip(Ledger.ROLL)
	await aim(game.loose.spot(head.x, head.y))
	await click()
	if not check(game.book.sack_heads.has(head) and game.book.bags_left == bags-1
			and game.book.stored(other) == game.book.sack_heads[head], "Tie both pieces on the current floor"):
		return
	await aim(game.loose.spot(head.x, head.y))
	await click(MOUSE_BUTTON_RIGHT)
	check(not game.book.sack_heads.has(head) and game.book.stored(other) == -1 and game.book.total_left() == stock
			and Levels.layer(Levels.plan(game.loose.spot(other.x, other.y))) == game.level, "Untie on the same floor")

	game.equip(Ledger.BROOM)
	await aim(game.loose.spot(other.x, other.y))
	await click(MOUSE_BUTTON_RIGHT)
	pickups.append(other)
	check(game.book.cargo == pickups, "Broom gathers the released item")
	await ticks(45)
	var start: Vector3 = game.loose.spot(head.x, head.y)
	await aim(start)
	await click()
	await ticks(75)
	var finish: Vector3 = game.loose.spot(head.x, head.y)
	check(start.distance_to(finish) > .2 and Levels.layer(Levels.plan(finish)) == game.level
			and game.book.total_left() == stock-1, "Broom pushes remaining piece along the deck")
	if game.level == 2:
		await place(Levels.plan(finish) - Vector2(1.25, 0))
		await check_nudge(head)
	game.equip(Ledger.HAND)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	# Inspect every roof deposit during daylight.
	game.book.hours.time = 7.0
	game._sunlight()
	check(game.mode == "front", "Loaded title screen")
	check(not game.lift.find_children("*", "MeshInstance3D", true, false).is_empty(), "Lift has visible geometry")
	game.open("walk")
	await ticks(12)
	game.open("lift")
	check(game.mode == "walk", "Lift controls stay closed when away from a landing")
	# Fund the first bag with one piece of scrap from the initial nave.
	check(game.book.clean(1, 0) == 1 and game.book.sell() > 0 and game.book.upgrade(1), "Bag fixture")
	prepare_tools()
	game.book.poses[BELOW] = Vector3(-11.4, 1.8, 0)
	game.loose.reset()
	game._sync_gear()
	var before: int = game.book.total_left()
	for destination in [1, 2, 0]:
		if not await ride(destination):
			break
		if destination != 0:
			await check_below()
			await check_sites()
			await check_robot()
			await check_tools()
	check(sites == 18, "All 18 new sites reachable")
	check(game.level == 0 and pickups.size() == 6 and game.book.cargo == pickups and game.book.total_left() == before - 6,
			"Six hand, broom and robot pickups returned to the nave")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Lift circuit, 18 sites, floor separation, robot, sacks, broom, roof nudge and reload")
	quit(1 if failures else 0)

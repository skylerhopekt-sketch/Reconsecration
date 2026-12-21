extends SceneTree
## Exercise the first-person controller, held broom input and individual item
## identity across doorways. Only the starting positions are staged.
const Scene = preload("res://temple.tscn")
const WEST := 6
const EAST := 37
const THRESHOLD := 40
var game
var save_path := "user://motion-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	# Run faster while preserving the controller's normal 1/60 second step.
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


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	game._input(event)


func aim(point: Vector3) -> void:
	var offset: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func movement() -> void:
	# Keep the same duration for each key, including time to come to rest.
	game.player.position = Vector3(0, .03, -17.5)
	await ticks(10)
	var origin: Vector2 = game.plan()
	var stride := 0.0
	for code in [KEY_A, KEY_D, KEY_S, KEY_W]:
		if code == KEY_W:
			key(KEY_SHIFT, true)
		key(code, true)
		await ticks(24)
		key(code, false)
		key(KEY_SHIFT, false)
		await ticks(15)
		var offset: Vector2 = game.plan() - origin
		match code:
			KEY_A: check(offset.x < -1, "A strafes left")
			KEY_D: check(offset.length() < .05, "D returns to the centre of the aisle")
			KEY_S:
				stride = -offset.y
				check(stride > 1, "S walks backwards")
			KEY_W: check(offset.y > stride * .5, "Shift and W run faster than a walk")


func furniture_contact() -> void:
	# Walk squarely into the nave dresser. Verify which collider stopped us.
	var approach: Vector2 = game.storage.approach(1)
	var contents: Array = game.book.bins[1].duplicate()
	game.player.position = Vector3(approach.x, .03, -approach.y)
	aim(game.storage.point(1))
	await ticks(8)
	key(KEY_W, true)
	var hit := false
	for frame in range(36):
		await physics_frame
		for i in range(game.player.get_slide_collision_count()):
			var collider = game.player.get_slide_collision(i).get_collider()
			if collider and game.storage.is_ancestor_of(collider):
				hit = true
	key(KEY_W, false)
	await ticks(16)
	check(hit and game.plan().distance_to(approach) < 1.0,
			"Dresser collision %s, approach %s, stopped at %s" % [hit, approach, game.plan()])
	check(not contents.is_empty() and game.book.bins[1] == contents, "Contact preserved the drawer contents")


func walk_through_litter() -> void:
	# Approach the nearest edge of the first nave cluster head-on.
	var slot := 0
	for i in range(game.book.left[0]):
		if game.loose.spot(0, i).z > game.loose.spot(0, slot).z:
			slot = i
	var start: Vector3 = game.loose.spot(0, slot)
	game.player.position = Vector3(start.x, .03, start.z + 1.2)
	aim(start)
	await ticks(10)
	check(start.is_equal_approx(game.loose.spot(0, slot)), "Stationary player moved distant litter")
	key(KEY_W, true)
	await ticks(33)
	key(KEY_W, false)
	await ticks(90)
	var shift := start.distance_to(game.loose.spot(0, slot))
	check(game.player.position.z < start.z and shift > .12, "Walking contact displaced litter %.3f m" % shift)
	check(game.book.poses.has(Vector2i(0, slot)), "Foot contact recorded for the correct item")
	check(game.book.total_left() == 1632 and game.book.price() == 0 and game.book.gold == 0,
			"Walking changed the campaign ledger")
	game.restart()
	check(game.book.poses.is_empty() and start.is_equal_approx(game.loose.spot(0, slot)),
			"New vigil restores kicked litter")


func prepare_galleries() -> void:
	# Clear space around the test pieces. Ordinary sales pay for the broom.
	var book = game.book
	for room in [1, 6]:
		for pile in range(room * book.PILES, (room + 1) * book.PILES):
			var first := 1 if pile in [WEST, EAST, 38, 39, THRESHOLD] else 0
			for slot in range(first, book.left[pile]):
				if book.stored(Vector2i(pile, slot)) < 0 and book.clean(pile, slot):
					book.sell()
	game.buy(1)
	game.buy(1)
	game.buy(0)
	for slot in range(book.left[90]):
		if book.trash == book.capacity():
			break
		if book.stored(Vector2i(90, slot)) < 0:
			book.clean(90, slot)
	# Line up two items in the clear stretch beyond the East Passage doors.
	book.poses[Vector2i(38, 0)] = Vector3(15.6, 17.5, 0)
	book.poses[Vector2i(39, 0)] = Vector3(16.3, 17.5, 0)
	book.poses[Vector2i(THRESHOLD, 0)] = Vector3(14, 17.5, 0)
	check(book.save_game(), "Saved the collision setup")
	await load_scene()
	check(game.book.equipped == 1 and game.book.trash == game.book.capacity(),
			"Start push test with a full bag and equipped broom")


func push_into_item() -> void:
	var first: Vector3 = game.loose.piece(38, 0).position
	var second: Vector3 = game.loose.piece(39, 0).position
	game.player.position = Vector3(first.x - 1.5, .03, first.z)
	aim(first)
	await ticks(10)
	check(game.book.power() == 1 and game.target == 38, "First broom targets one item")
	key(KEY_B, true)
	key(KEY_B, false)
	await ticks(2)
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(2)
	check(game.loose.piece(38, 0).position.x > first.x and game.loose.piece(39, 0).position == second,
			"Only the first item moves before contact")
	await ticks(120)
	check(game.loose.piece(39, 0).position.x > second.x + .08
			and game.loose.piece(38, 0).position.x < game.loose.piece(39, 0).position.x,
			"One stroke transfers momentum to a second item without crossing it")


func push_against(pile: int, limit: float, obstacle: String) -> void:
	var start: Vector3 = game.loose.spot(pile, 0)
	game.player.position = Vector3(start.x, .03, start.z + 1.5)
	aim(start)
	await ticks(10)
	mouse(MOUSE_BUTTON_LEFT, true)
	var furthest := -start.z
	for frame in range(160):
		await physics_frame
		furthest = maxf(furthest, -game.loose.spot(pile, 0).z)
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(90)
	check(furthest > limit - .5 and furthest <= limit, "Scrap stopped at %s, y = %.3f" % [obstacle, furthest])


func push_down_gallery() -> void:
	var start: Vector3 = game.loose.spot(WEST, 0)
	game.player.position = Vector3(start.x - 1.6, .03, start.z)
	aim(start)
	await ticks(10)
	check(game.area == 1 and game.target == WEST, "Aiming east along West Gallery")
	var walking := false
	var closest := INF
	var strokes := 0
	mouse(MOUSE_BUTTON_LEFT, true)
	for frame in range(720):
		var spot: Vector3 = game.loose.spot(WEST, 0)
		if spot.x - start.x >= 7.0:
			break
		aim(spot)
		var gap: float = spot.x - game.player.position.x
		closest = minf(closest, gap)
		if walking != (gap > 1.8):
			walking = not walking
			key(KEY_W, walking)
		var prior_wait: float = game.wait
		await physics_frame
		if game.wait > prior_wait:
			strokes += 1
	mouse(MOUSE_BUTTON_LEFT, false)
	key(KEY_W, false)
	await ticks(120)
	var finish: Vector3 = game.loose.spot(WEST, 0)
	var plan := Vector2(finish.x, -finish.z)
	check(strokes >= 2, "Holding the left mouse button should repeat strokes")
	check(closest > .9, "Feet stayed clear during broom test")
	check(finish.x - start.x >= 7.0 and game.area_at(plan) == 0,
			"Held strokes through gallery doorway from %s to %s" % [start, finish])
	check(game.points[WEST].distance_to(plan) > 6.5, "Moved piece has left its original cluster")
	check(game.loose.piece(WEST, 0).is_visible_in_tree(), "Broom left the item on the floor")


func run() -> void:
	await load_scene()
	await movement()
	await furniture_contact()
	await walk_through_litter()
	var origin: Vector3 = game.loose.spot(WEST, 0)
	await prepare_galleries()
	var masks: Array = game.book.masks.duplicate()
	var gold: int = game.book.gold
	var price: int = game.book.price()
	# The East Passage north door at x = 14 and the adjacent wall.
	check(game.doors.locked(4) and not game.doors.is_open(4), "East Passage door starts locked")
	await push_against(THRESHOLD, 19.35, "locked door")
	await push_into_item()
	await push_against(EAST, 19.25, "passage wall")
	await push_down_gallery()
	check(game.book.gold == gold and game.book.price() == price and game.book.masks == masks,
			"Physical strokes preserve cargo, gold and every pickup bit")
	var finish: Vector3 = game.loose.spot(WEST, 0)
	game.open("pause")
	await load_scene()
	check(finish.distance_to(game.loose.spot(WEST, 0)) < .01 and game.book.poses.has(Vector2i(WEST, 0)),
			"Displaced item survived reload")
	game.player.position = Vector3(.25, .02, -3.75)
	aim(game.warden.global_position)
	await ticks(3)
	key(KEY_E, true)
	await ticks(2)
	key(KEY_E, false)
	check(game.book.price() == 0 and game.book.gold == gold + price, "Warden accepted original cargo")
	mouse(MOUSE_BUTTON_WHEEL_UP, true)
	mouse(MOUSE_BUTTON_WHEEL_UP, false)
	game.player.position = Vector3(finish.x - 1.2, .03, finish.z)
	aim(finish)
	await ticks(10)
	check(game.book.equipped == 0 and game.target == WEST and game.target_slot == 0 and game.guide_distance == 0,
			"Aim locates the moved piece without a salvage guide")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await ticks(75)
	var nudged: Vector3 = game.loose.spot(WEST, 0)
	await ticks(45)
	mouse(MOUSE_BUTTON_RIGHT, false)
	check(nudged.distance_to(finish) > .05 and nudged.is_equal_approx(game.loose.spot(WEST, 0))
			and game.book.masks == masks and game.book.price() == 0, "Holding right click by hand nudges once")
	game.player.position = Vector3(nudged.x - 1.2, .03, nudged.z)
	aim(nudged)
	await ticks(3)
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await ticks(2)
	check(game.book.masks[WEST] == (masks[WEST] | 1) and game.book.trash == 1
			and not game.book.poses.has(Vector2i(WEST, 0)),
			"Left click collects the moved item and clears its saved position")
	game.restart()
	check(game.book.poses.is_empty() and game.loose.piece(WEST, 0).is_visible_in_tree()
			and origin.is_equal_approx(game.loose.spot(WEST, 0)), "New vigil resets positions and visibility")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	if not failures:
		print("PASS | WASD, sprint, dresser, boots, item, locked door and wall contact, full bag, %.2f m gallery push, save, hand nudge, pickup and reset" %
				(finish.x - origin.x))
	quit(1 if failures else 0)

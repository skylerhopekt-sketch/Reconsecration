extends SceneTree
## Follow the key chain with the starting hand. Each stop needs a path past
## the doors already opened, a clear ray to the handle and a real E press.

const Scene = preload("res://temple.tscn")
const Plan = preload("res://scripts/storage_plan.gd")
var game
var slot := "user://storage-%d.json" % Time.get_ticks_usec()
var failures := 0
var carried := Vector2i(-1, -1)
var spilled: Array[Vector2i] = []


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		push_error(message)
	return ok


func ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func resume_game() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(8)


func press_e() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await ticks(4)


func search(bin: int, empty := false) -> bool:
	var at: Vector2 = game.storage.approach(bin)
	var path: PackedVector2Array = game.grid.get_point_path(
			game._nearest_cell(game.plan()), game._nearest_cell(at))
	if not check(not path.is_empty(), "No route to compartment %d" % bin):
		return false
	for point in path:
		if not check(not game.doors.blocks(point), "Route to %d crosses a shut door at %s" % [bin, point]):
			return false
	game.player.position = Vector3(at.x, .03, -at.y)
	game.player.velocity = Vector3.ZERO
	await ticks(6)
	var delta: Vector3 = game.storage.point(bin) - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x, -delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())
	await ticks(3)
	var expected := "Empty" if empty else "Search"
	check(game.focus_kind == "storage" and game.focus_index == bin
			and game.prompt() == expected + "   ·   " + game.storage.label(bin),
			"Expect %s before opening compartment %d, got %s" % [expected,bin,game.prompt()])
	await press_e()
	return check(game.mode == "storage" and game.active_bin == bin, "E opens compartment %d" % bin)


func check_locked_dispatch(door: int) -> void:
	# Isolate the lock from the station permit. Restore the actual upgrade
	# level before any transaction can write the campaign.
	game.book.levels[3] = 2
	check(not game.warden.dispatch(Plan.room_for_door(door)), "Warden accepted locked destination %d" % door)
	check(not game.warden.moving and game.book.station == 11, "Warden retained courtyard station")
	game.book.levels[3] = 0


func fill_hand(bin: int) -> void:
	var contents: Array = game.book.bins[bin]
	if not check(contents.size() >= 2, "Starting drawer can fill and overflow the hand"):
		return
	carried = contents[0]
	check(not game.loose.piece(carried.x, carried.y).is_visible_in_tree(), "Stored piece hidden")
	game.take_stored(carried)
	check(game.book.hand == carried and game.book.stored(carried) == -1, "Drawer to hand")
	check(game.book.price() > 0 and is_instance_valid(game.carried) and game.carried.is_visible_in_tree(), "Held item is visible and sellable")
	var other: Vector2i = contents[0]
	game.take_stored(other)
	check(game.book.cargo == [carried] and game.book.stored(other) == bin, "Full hand preserves both pieces")


func transfer(bin: int) -> void:
	# Move the first piece into a different room, then resume from its autosave.
	game.deposit(carried)
	check(game.book.stored(carried) == bin and game.book.cargo.is_empty(), "Deposit into a different drawer")
	check(game.book.price() == 0 and game.book.total_left() == game.book.total_pieces(), "Deposit restores cleanup count")
	await press_e()
	check(game.mode == "walk", "E closes the drawer after deposit")
	await resume_game()
	check(game.book.stored(carried) == bin and game.book.keys_held.count(true) == 1, "Deposit and first key persisted")
	check(not game.loose.piece(carried.x, carried.y).is_visible_in_tree(), "Deposit stays off the floor after resume")
	if not await search(bin):
		return
	game.take_stored(carried)
	check(game.book.hand == carried and game.book.stored(carried) == -1, "Retrieve the deposited piece by ID")
	spilled.assign(game.book.bins[bin])
	check(not spilled.is_empty(), "There are still pieces to tip out")
	game.spill_bin()
	check(game.book.bins[bin].is_empty() and game.book.hand == carried, "Spill emptied only the drawer")
	check_spill()
	# A key left behind keeps the usual search prompt without revealing it.
	await press_e()
	await search(bin)


func check_empty_drawer(bin: int) -> void:
	if not await search(bin, true):
		return
	game.deposit(carried)
	await press_e()
	if not await search(bin):
		return
	game.take_stored(carried)
	await press_e()
	check(game.book.hand == carried and game.prompt().begins_with("Empty"), "Last pickup updates the prompt")
	# The drawer directly above this one still holds trash.
	await search(bin-1)
	await press_e()


func check_spill() -> void:
	var nearby_ids: Array[Vector2i] = []
	for body in game.loose.motion.nearby(game.storage.approach(Plan.KEYS[1]), 2.5):
		nearby_ids.append(body.id)
	for id in spilled:
		if not check(game.book.stored(id) == -1 and game.book.poses.has(id), "Spilled piece %s has a floor position" % id):
			continue
		var prop: MeshInstance3D = game.loose.piece(id.x, id.y)
		var pose: Vector3 = game.book.poses[id]
		check(prop.is_visible_in_tree() and nearby_ids.count(id) == 1, "Spilled piece %s is visible and movable" % id)
		check(Vector2(prop.position.x, -prop.position.z).is_equal_approx(Vector2(pose.x, pose.y)), "Spilled piece %s at its recorded position" % id)
	check(game.book.total_left() == game.book.total_pieces() - 1 and game.book.gold == 0, "Only the held piece counts as collected")


# Empty every compartment in succession, including three tight drawers
# onto the same patch of floor. A single untouched piece must still count.
func tip_everything() -> void:
	game.restart()
	game.open("pause")
	for bin: int in Plan.KEYS:
		game.book.claim_key(bin)
		game.book.set_door(Plan.key_in(bin), true)
	game.doors.open_entrances()
	await ticks(3)
	var bins_with_items := 0
	var emptied := 0
	for bin in Plan.BINS:
		var at: Vector2 = game.storage.approach(bin)
		game.player.position = Vector3(at.x, .01, -at.y)
		var size: int = game.book.bins[bin].size()
		if size:
			bins_with_items += 1
			emptied += game.loose.tip_out(bin)
			check(game.book.bins[bin].is_empty(), "Clear compartment %d" % bin)
	check(bins_with_items == 32 and emptied == 179, "Starting furniture contents")
	check(game.book.total_left() == game.book.total_pieces() and game.loose.motion._all.size() == game.book.total_pieces(), "All pieces loose after tipping")
	await resume_game()
	check(game.loose.motion._all.size() == game.book.total_pieces() and game.book.poses.size() >= 179, "Every tipped piece survived reload")
	await search(Plan.first(11), true) # Courtyard chest
	await press_e()


func run() -> void:
	await resume_game()
	# Start the key route from the office with the public doors open.
	game.book.entrances[0] = true
	game.doors.reset()
	await ticks(3)
	check(Plan.KEYS.size() == 8, "Eight keys in the temple")
	for i in range(Plan.KEYS.size()):
		var bin: int = Plan.KEYS[i]
		var door: int = Plan.ORDER[i]
		check_locked_dispatch(door)
		if not await search(bin):
			break
		if i == 0:
			fill_hand(bin)
		elif i == 1:
			await transfer(bin)
		check(game.bin_key() == door, "Matching key in compartment %d" % bin)
		check(game.book.cargo.size() == game.book.capacity(), "Hand full before key %d" % i)
		check(game.storage._contents.has_node("KeyRest"), "Visible key before collection")
		game.take_key()
		check(not game.storage._contents.has_node("KeyRest"), "Key removed from visible drawer")
		check(game.storage._contents.get_child_count() == game.book.bins[bin].size(), "Visible drawer matches contents")
		check(game.mode == "storage" and not game.sales.is_empty(), "Key receipt in storage")
		check(game.book.keys_held.count(true) == i+1 and not game.doors.locked(door), "Claimed key %d" % i)
		check(game.bin_key() == -1 and game.book.hand == carried, "Key left drawer and kept hand occupied")
		await press_e()
		check(game.mode == "walk" and game.active_bin == -1, "E closes compartment %d" % bin)
		# Door controls and panel movement are covered by tests/doors.gd.
		check(game.book.set_door(door, true), "Matching key opens door %d" % door)
		game.doors.reset()
	await resume_game()
	check(game.book.keys_held.count(true) == 8, "All eight keys survived resume")
	check(game.book.hand == carried and is_instance_valid(game.carried), "Retrieved item still in hand")
	check_spill()
	await check_empty_drawer(Plan.KEYS[1])
	game.book.levels[3] = 2
	check(game.warden.dispatch(Plan.room_for_door(Plan.ORDER.back())), "Warden accepts unlocked destination")
	await tip_everything()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | storage | empty, key-only and refilled prompts, E targeting, 8 reachable keys, full hand, transfer, 179 spills, resume, Warden locks")
	quit(1 if failures else 0)

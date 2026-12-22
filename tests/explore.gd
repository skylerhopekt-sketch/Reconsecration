extends SceneTree
## Continuous first-person walk from spawn through the entire map, with all
## piles still intact. Walk to each pile using real W input and the game's own
## CharacterBody3D controller. The test never writes a player position or velocity.

const Temple = preload("res://scripts/temple.gd")
const Scene = preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
const ACCELERATION := 12
var game: Temple
var walking := false
var distance := 0.0
var frames := 0
var contacts := 0
var waypoints := 0
var stationary := 0
var entered := {}
var visits := 0
var error := ""
var prev := Vector2.ZERO
var last_zone := -1
var transitions: Array[String] = []


func _initialize() -> void:
	# Accelerate the test clock. Preserve the original 1/60 simulation step.
	Engine.physics_ticks_per_second = 60 * ACCELERATION
	Engine.time_scale = float(ACCELERATION)
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func forward(pressed: bool) -> void:
	if walking == pressed:
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	walking = pressed
	if Input.is_physical_key_pressed(KEY_W) != pressed:
		error = "W input did not register"


func steer(direction: Vector2) -> void:
	var yaw := atan2(-direction.x, direction.y)
	var turn := angle_difference(game.player.rotation.y, yaw)
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(-turn / .00225, 0)
	game._input(mouse)
	# Some headless display drivers do not enable mouse capture.
	if absf(angle_difference(game.player.rotation.y, yaw)) > .001:
		game.player.rotate_y(angle_difference(game.player.rotation.y, yaw))


func observe() -> void:
	frames += 1
	var here := game.plan()
	var ds := prev.distance_to(here)
	distance += ds
	if ds > .085 or absf(game.player.position.y - Levels.surface(here)) > .15:
		error = "Discontinuity or fall near %s, displacement %.4f, height %.4f" % [prev,ds,game.player.position.y]
	if not game.player.is_on_floor():
		error = "Lost floor contact near %s" % here
	if game.mode != "walk":
		error = "Player left walking mode"
	stationary = stationary + 1 if ds < .002 and walking else 0
	if stationary > 42:
		error = "Capsule stuck at %s" % here
	if game.player.is_on_wall():
		contacts += 1
	if game.area != last_zone:
		last_zone = game.area
		transitions.append(str(game.book.rooms[last_zone]["name"]))
		entered[last_zone] = true
	prev = here


func follow(goal: Vector2) -> void:
	var source := game._nearest_cell(game.plan())
	var destination := game._nearest_cell(goal)
	var route := game.grid.get_point_path(source, destination)
	if route.is_empty():
		error = "No path from %s to %s" % [source, destination]
		return
	for target in route:
		var steps := 0
		waypoints += 1
		while game.plan().distance_to(target) > .117:
			if steps > 45:
				error = "Failed to follow waypoint %s from %s" % [target, game.plan()]
				return
			# Brake on the first movement of the lids. Keep testing floor
			# continuity while the great bell tolls, then resume the route.
			var omen := game.death_token
			if omen.phase in [omen.Phase.WARNING,omen.Phase.WATCH]:
				forward(false)
				for frame in 320:
					await physics_frame
					observe()
					if not error.is_empty():
						return
					if omen.phase == omen.Phase.QUIET:
						break
				if omen.phase != omen.Phase.QUIET:
					error = "The eye did not close after a motionless watch"
					return
				continue
			steer(target - game.plan())
			forward(true)
			await physics_frame
			observe()
			steps += 1
			if not error.is_empty():
				return
	forward(false)
	for n in range(9):
		await physics_frame
		observe()


func ride(destination: int) -> void:
	await follow(Levels.STOPS[game.level])
	if not error.is_empty():
		return
	# Plan coordinates use +Y for north. Upper landings face south.
	steer(Vector2.LEFT)
	await physics_frame
	observe()
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	game._input(key)
	key.pressed = false
	game._input(key)
	await physics_frame
	if game.mode != "lift":
		error = "Could not call the lift from %s at level %d" % [game.plan(), game.level]
		return
	game.take_lift(destination)
	for tick in range(300):
		await physics_frame
		if game.mode == "walk":
			break
	if game.level != destination or game.mode != "walk" or game.plan().distance_to(Levels.STOPS[destination]) > .5:
		error = "Lift missed stop %d, arrived at %s in %s" % [destination, game.plan(), game.mode]
		return
	# As at spawn, let the capsule settle onto the landing after the ride.
	for tick in range(8):
		await physics_frame
	prev = game.plan()
	observe()


func walk_to(index: int) -> void:
	var destination := Levels.layer(game.points[index])
	if game.level != destination:
		await ride(destination)
		if not error.is_empty():
			return
	# Visit each original site even when our boots have scattered the litter.
	await follow(game.points[index])
	if not error.is_empty():
		return
	if game.plan().distance_to(game.points[index]) > .64 or game.area != floori(index / 6.0):
		error = "Missed pile %d, position %s, area %d" % [index, game.plan(), game.area]
		return
	visits += 1


func run() -> void:
	game = Scene.instantiate() as Temple
	game.save_path = "user://explore-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	# Walk the full route in daylight, including the graveyard and roof.
	game.book.hours.time = 7.0
	game._sunlight()
	# The locked sequence is tested independently. Here the player should
	# be able to cross every threshold while the furniture stays solid.
	# Traverse the Sanctuary after the automatic conversation. The first
	# approach and real input sequence run separately in tests/coyote.gd.
	game.book.accept_covenant()
	game.papers.refresh()
	game.book.keys_held.fill(true)
	game.book.opened.fill(true)
	game.doors.reset()
	game.doors.open_entrances()
	var contents := game.book.bins.duplicate(true)
	var elevated: Dictionary[Vector2i, Transform3D] = {}
	for id: Vector2i in Temple.Ledger.Catalog.decor:
		var prop := game.loose.piece(id.x, id.y)
		if prop.position.y > .36:
			elevated[id] = prop.global_transform
	for index in range(8):
		if game.doors.locked(index) or not game.doors.is_open(index):
			error = "Failed to open doorway %d for the traversal" % index
	if game.mode == "front":
		game.hud._action("walk")
	# The capsule starts three centimetres above the trailer deck.
	for settle_frame in range(14):
		await physics_frame
	prev = game.plan()
	var office := Levels.plan(Temple.START)
	if prev.distance_to(office) > .01:
		error = "Unexpected spawn %s" % prev
	observe()
	print("START | ", prev, " | capsule ", game.player.get_node("Body").shape.radius, " m radius | delta ", game.get_physics_process_delta_time())
	# Traverse the open door and both slope transitions in each direction
	# with normal player physics, before starting the full salvage route.
	var foot := Vector2(-15.5, -9)
	if error.is_empty():
		await follow(foot)
		if error.is_empty() and (game.plan().distance_to(foot) > .35 or absf(game.player.position.y) > .03):
			error = "Failed to descend the office steps"
	if error.is_empty():
		await follow(office)
		if error.is_empty() and (game.plan().distance_to(office) > .35 or absf(game.player.position.y - Levels.Courtyard.FLOOR) > .03):
			error = "Failed to return to the office deck"
	for i in range(Levels.CRYPT_PILE):
		if not error.is_empty():
			break
		await walk_to(i)
		if i == 59 and error.is_empty():
			await follow(Levels.plan(game.bells.APPROACHES[0]))
			if error.is_empty() and game.player.position.distance_to(game.bells.APPROACHES[0]) > .55:
				error = "Did not reach the far end of the extended chamber"
		if not error.is_empty():
			push_error("Pile %d (%s) | %s" % [i, game.book.rooms[floori(i/6.0)]["name"], error])
			break
		if i % 6 == 5:
			print("VISITED | %s | 6 piles | %.2f m from spawn along route" % [game.book.rooms[game.area]["name"], distance])
	forward(false)
	var valid := error.is_empty() and visits == 114 and entered.size() == 19 \
			and game.book.total_left() == game.book.total_pieces()
	var moved := game.book.poses.size()
	valid = valid and moved > 0
	if contacts > 0 or game.book.bins != contents:
		push_error("Route contacted an obstacle or disturbed storage")
		valid = false
	for id: Vector2i in elevated:
		if game.loose.piece(id.x, id.y).global_transform != elevated[id] or game.book.poses.has(id):
			push_error("Passing boots moved an elevated %s" % game.book.title(id))
			valid = false
			break
	for id: Vector2i in game.book.poses:
		var pose: Vector3 = game.book.poses[id]
		if game.book.stored(id) >= 0:
			push_error("Boots displaced an item inside a cabinet at %s" % id)
			valid = false
			break
		if not game.loose._clear(Vector2(pose.x, pose.y)):
			push_error("Moved outside playable floor at %s" % pose)
			valid = false
			break
	game.open("pause")
	var saved := Temple.Ledger.new(game.save_path)
	if not saved.load_game() or saved.poses.size() != moved or saved.bins != contents:
		push_error("Reload lost displaced items or changed a compartment")
		valid = false
	print("FOOT CONTACT | %d displaced pieces | %d elevated pieces at rest" % [moved, elevated.size()])
	print("ITINERARY | ", " > ".join(transitions))
	print("%s | %d rooms | %d piles | %.2f m | %d physics frames | %d wall contacts | %d waypoints | %s" %
		["PASS" if valid else "FAIL",entered.size(), visits, distance, frames, contacts, waypoints, error])
	var save_path := game.save_path
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	quit(0 if valid else 1)

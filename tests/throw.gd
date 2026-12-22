extends SceneTree
## Bare-hand LMB is a fresh action on each press. The same physical piece
## survives flight, contact, re-collection, saving, and a final sale.
const Scene := preload("res://temple.tscn")
const CryptTest := preload("res://tests/catacombs.gd")
const Ledger := preload("res://scripts/ledger.gd")
const Arc := preload("res://scripts/throw_arc.gd")
const Levels := preload("res://scripts/levels.gd")
var game
var slot := "user://throw-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func wait_frames(n := 3) -> void:
	for i in n:
		await physics_frame


func stand(v: Vector3) -> void:
	game.player.position = v
	game.player.velocity = Vector3.ZERO
	await wait_frames(5)


func aim(v: Vector3) -> void:
	var offset: Vector3 = v - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	await wait_frames()


func click(hold := 1, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event,true)
	await wait_frames(hold)
	event.pressed = false
	root.push_input(event,true)
	await wait_frames(1)


func settle(id: Vector2i) -> bool:
	var motion = game.loose.motion
	for i in 210:
		if motion._all.has(id) and not motion._awake.has(id):
			motion.flush()
			var body = motion._all[id]
			var point: Vector3 = body.mesh.global_position
			check(body.mesh.is_visible_in_tree() and game.loose._clear(body.p), "Grounded on a reachable tile")
			check(game.book.poses.has(id) and game.book.load_game(), "Landing survives reload")
			game.loose.reset()
			check(game.loose.piece(id.x,id.y).global_position.distance_to(point) < .01, "Reload at the landing point")
			return true
		await physics_frame
	check(false, "Settle %s" % id)
	return false


func pick(id: Vector2i) -> void:
	var spot: Vector3 = game.loose.spot(id.x,id.y)
	var place := spot + Vector3.BACK * 1.12
	place.y = game.player.position.y + .03
	if not game.loose._clear(Arc.plan(place, -1 if game.catacombs.inside() else game.level)):
		place.z -= 2.24
	await stand(place)
	await aim(spot)
	check(Vector2i(game.target,game.target_slot) == id, "Target the thrown piece %s" % id)
	await click(22)
	check(game.book.hand == id and not game.loose.motion._all.has(id), "Held click takes just one")
	check(not game.book.poses.has(id), "Pickup erases the landing pose")


func descend() -> void:
	check(CryptTest.light_ward(game), "Keep the ward lit for vault throws and recovery")
	await stand(Vector3(-8.5,.03,35.45))
	await aim(Vector3(-8.5,1.6,36.))
	game.catacombs.interact(0)
	await wait_frames(55)
	check(game.catacombs.inside(), "Enter the vault")


func vault_tools() -> void:
	var book: Ledger = game.book
	# The collected key funds the equipment. Keep the same burial hall loaded.
	game._clear_hand()
	check(book.sell() > 0 and book.sell_finds() >= 75, "Settle the held piece and the key")
	check(book.upgrade(1) and book.upgrade(1) and book.upgrade(0) and book.buy_roll(), "Equip a broom and bag roll")
	var head := Vector2i(Levels.CRYPT_PILE + 7,0)
	var spot: Vector3 = game.loose.spot(head.x,head.y)
	var at := Levels.plan(spot)
	var remaining := book.total_left()
	game.equip(Ledger.ROLL)
	await stand(Levels.point(at + Vector2.DOWN * 1.35, .03))
	await aim(spot)
	await click()
	check(book.sack_heads.has(head) and book.load_game(), "Tie an Ossuary sack and save it")
	if not book.sack_heads.has(head):
		return
	var pieces := book.bins[book.sack_heads[head]].duplicate()
	await aim(game.loose.spot(head.x,head.y))
	await click(1,MOUSE_BUTTON_RIGHT)
	check(not book.sack_heads.has(head) and not pieces.is_empty(), "Open the sack with a second click")
	for id: Vector2i in pieces:
		var body = game.loose.motion._all.get(id)
		check(body and Levels.below(body.p) and body.mesh.position.y < -12.8, "Spill onto the same floor")
	check(book.load_game() and book.total_left() == remaining, "Bagging and untying preserve work")
	game.equip(Ledger.BROOM)
	await aim(game.loose.spot(head.x,head.y))
	await click()
	if await settle(head):
		var finish: Vector2 = game.loose.motion._all[head].p
		check(Levels.below(finish) and finish.distance_to(at) > .1, "Broom pushes debris underground")
		await stand(Levels.point(finish + Vector2.DOWN * .42,.03))
		game.player.velocity = Vector3.BACK * 4.
		await wait_frames(7)
		check(game.loose.motion._all[head].p.distance_to(finish) > .02, "Walking moves the same prop")
		await settle(head)
		finish = game.loose.motion._all[head].p
		await stand(Levels.point(finish + Vector2.DOWN * 1.25,.03))
		await aim(game.loose.spot(head.x,head.y))
		await click(1,MOUSE_BUTTON_RIGHT)
		check(book.cargo.has(head) and book.total_left() == remaining - 1, "Broom gathers one marked piece")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	await wait_frames()
	var book: Ledger = game.book
	var id := Vector2i(1,0)
	var original := book.total_left()
	var worth := book.value(id)
	book.poses[id] = Vector3(.1,9.,0.)
	game.loose.reset()
	await pick(id)
	await aim(game.eyes.global_position + Vector3.FORWARD)
	check(game.prompt().contains("Throw"), "Hand throw prompt")
	var start: Vector3 = game.player.position
	await click()
	var prop: MeshInstance3D = game.loose.piece(id.x,id.y)
	check(book.hand.x < 0 and not is_instance_valid(game.carried) and prop.visible, "Release the hand")
	check(book.total_left() == original and book.gold == 0 and book.price() == 0, "Throw restores cleanup work")
	check(not game.loose.motion._all.has(id) and prop.global_position.y > 1., "Piece is in flight")
	var snap := Ledger.new(slot)
	check(snap.load_game() and snap.poses.has(id) and snap.cargo.is_empty(), "Mid-throw recovery")
	if await settle(id):
		check(prop.position.z < start.z - 2.2 and prop.position.y < .09, "Forward arc and slide")
		await pick(id)
	# The fresh press throws the held piece even over another legal target.
	var other := Vector2i(0,1)
	book.poses[other] = Vector3(.7,10,0)
	game.loose.reset()
	await stand(Vector3(.7,.03,-8.5))
	await aim(game.loose.spot(other.x,other.y))
	check(Vector2i(game.target,game.target_slot) == other, "Aim at a second loose object")
	await click(5)
	check(book.hand.x < 0 and game.loose.motion._all.has(other) and book.total_left() == original,
		"Throw preserves the targeted piece")
	if await settle(id):
		await pick(id)
	# Closed door blocks a throw even when the reticle is on the door.
	await stand(Vector3(0,.03,-1.3))
	await aim(Vector3(0,1.6,0))
	await click()
	if await settle(id):
		check(prop.position.z < -.26, "Throw blocked by entry doors")
		await pick(id)
	# Throwing on the roof must not move the item into the nave below.
	game.level = 2
	await stand(Vector3(1.,15.63,-10.))
	await aim(Vector3(1.,17.2,-28.))
	await click()
	if await settle(id):
		check(prop.position.y > 15.5 and Levels.layer(game.loose.motion._all[id].p) == 2, "Roof item stays upstairs")
		await pick(id)
	game.level = 0
	await stand(game.warden.global_position + Vector3(-1.15, -1.4, .45))
	await aim(game.warden.global_position)
	await click()
	check(book.gold == worth and book.hand.x < 0 and not prop.visible, "Aimed Warden collects once")
	check(book.work_done() == 1 and book.load_game(), "Drop and pickup give no bonus credit")

	game.restart()
	book.sleep()
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	game.orchard.refresh()
	await stand(game.orchard.approach(0))
	await aim(game.orchard.point(0))
	await click()
	var lemon := Vector2i(Ledger.FRUIT,0)
	check(book.hand == lemon, "Take a lemon")
	await stand(Vector3(0.,.03,-11.))
	await aim(game.eyes.global_position + Vector3.FORWARD)
	await click()
	if await settle(lemon):
		check(book.harvested == 1 and book.work_done() == 0, "Fruit has no work credit")
		await pick(lemon)
		check(book.sell() == 15 and book.load_game() and book.gold == 15 and book.harvested == 1, "Recover and sell fruit once")
	check(book.upgrade(1) and book.clean(id.x,id.y) == 1, "Stage bagged cargo")
	game.loose.reset()
	await aim(game.eyes.global_position + Vector3.UP + Vector3.FORWARD)
	await click()
	check(book.cargo.has(id) and not book.poses.has(id), "A click cannot empty a bag")
	# A bag upgrade leaves the next pickup in hand until a second input.
	book.poses[other] = Vector3(.1,9.,0.)
	game.loose.reset()
	await pick(other)
	check(is_instance_valid(game.carried) and game.carried.visible and snap.load_game() and snap.hand == other,
			"The second slot stays in hand across reload")
	await aim(game.eyes.global_position+Vector3.FORWARD)
	await click()
	check(book.cargo == [id] and book.hand.x < 0 and not book.poses.has(id),"Throw only the held piece")
	if await settle(other):
		await pick(other)
		await click(4,MOUSE_BUTTON_RIGHT)
		check(book.hand.x < 0 and not is_instance_valid(game.carried) and book.cargo == [id,other],
				"RMB stows without losing either piece")
		check(snap.load_game() and snap.hand.x < 0 and snap.cargo == book.cargo,"Reload stowed pieces")
		await click(8,MOUSE_BUTTON_RIGHT)
		check(book.hand == other and game.carried.visible and book.cargo == [id,other],"RMB retrieves the latest piece once")
		await click()
		check(book.cargo == [id] and book.hand.x < 0 and book.poses.has(other),"Throw the retrieved piece")
		await click(1,MOUSE_BUTTON_RIGHT)
		check(book.hand == id and snap.load_game() and snap.hand == id,"The next retrieval reaches the previous piece")
		# Fill the remaining slots while an earlier object is in the hand.
		for n in 4:
			check(book.clean(1,n+3) == 1,"Fill slot %d" % (n+2))
		await click(1,MOUSE_BUTTON_RIGHT)
		check(book.cargo.size() == book.capacity() and book.cargo.back() == id and book.hand.x < 0,"Stowing changes recency in a full bag")
		await click(1,MOUSE_BUTTON_RIGHT)
		check(book.hand == id and snap.load_game() and snap.hand == id and snap.cargo == book.cargo,
				"Retrieve from a full bag while preserving each slot")

	game.restart()
	book.sleep()
	check(book.claim_find(game.catacombs._key), "Discover key")
	check(book.claim_find(0) and book.sell_find(0) == 45, "Fund the lantern and its oil separately from the key")
	book.poses[id] = Vector3(.1,9.,0.)
	game.loose.reset()
	await pick(id)
	await descend()
	await stand(Vector3(-8.5,-12.97,47.))
	await aim(Vector3(-8.5,-11.4,60.))
	await click()
	if await settle(id):
		check(prop.position.y < -12.8, "Underground item remains below ground")
		var landing := prop.position
		game.queue_free()
		await process_frame
		game = Scene.instantiate()
		game.save_path = slot
		root.add_child(game)
		game.open("walk")
		await wait_frames()
		check(game.catacombs.unlocked() and game.loose.motion._all.has(id)
				and game.loose.piece(id.x,id.y).position.distance_to(landing) < .01,
				"Campaign reload preserves the key and the underground landing")
		await descend()
		await pick(id)
	await vault_tools()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Hand throw, closed entry, roof, lemon, vault sacks, broom, boots, Warden, re-collection and reload")
	quit(1 if failures else 0)

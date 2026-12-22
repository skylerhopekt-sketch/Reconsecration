extends SceneTree
## Exercise aim and pickup through viewport events at the same trading post.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
const DEBRIS := Vector2i(1, 0)
const UNDER := Vector2i(1, 1)
var game
var slot := "user://warden-aim-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func settle() -> void:
	for frame in 3:
		await physics_frame


func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	for down in [true, false]:
		key.pressed = down
		root.push_input(key, true)
	await settle()


func left(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)


func click() -> void:
	left(true)
	left(false)
	await settle()


func aim(point: Vector3) -> void:
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await settle()


func miss(point: Vector3, detail: String) -> void:
	var price: int = game.book.price()
	var gold: int = game.book.gold
	await aim(point)
	check(game.focus_kind != "warden" and not game.prompt().begins_with("Warden"), detail + " prompt")
	await press(KEY_E)
	if price > 0:
		game.sell() # A failed trade check must leave the held item intact.
	check(game.mode == "walk" and game.book.price() == price and game.book.gold == gold, detail + " interaction")
	if game.mode != "walk":
		game.open("walk")


func check_obstruction(center: Vector3) -> void:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 2.0, .1)
	collider.shape = box
	wall.add_child(collider)
	game.add_child(wall)
	wall.global_position = center.lerp(game.eyes.global_position, .5)
	await miss(center, "Warden behind a wall")
	wall.queue_free()
	await settle()


func check_tools(center: Vector3) -> void:
	var book: Ledger = game.book
	# Leave the nearby nave intact. Ordinary receipts fund all five tools.
	for pile in range(6,book.left.size()):
		while not book.bell_unlocked() and book.clean(pile) > 0:
			book.sell()
	check(book.upgrade(1) and book.upgrade(1) and book.upgrade(0)
			and book.buy_roll() and book.buy_bell() and book.take_kit(), "Unlock each tool")
	for tool in [Ledger.HAND, Ledger.BROOM, Ledger.SURVEY_BELL, Ledger.ROLL, Ledger.WASH]:
		var id := Vector2i(3, tool)
		game.equip(tool)
		check(book.equipped == tool and book.clean(id.x, id.y) == 1, "Stage one piece for tool %d" % tool)
		# Either piece could be picked up, swept or tied if the click also
		# reached the tool while the Warden is in the reticle.
		book.poses[UNDER] = Vector3(center.x, -center.z, 0)
		book.poses[Vector2i(4,0)] = Vector3(center.x+.6, -center.z, 0)
		game.loose.reset()
		var start: Vector3 = game.loose.spot(UNDER.x, UNDER.y)
		if tool == Ledger.BROOM:
			await aim(game.eyes.global_position + Vector3.BACK + Vector3.UP)
			await click()
			# Press again during recovery, then aim before the next stroke.
			left(true)
			await settle()
			await aim(center)
			for frame in 48:
				await physics_frame
			left(false)
			await settle()
			check(book.cargo == [id], "Turning a held broom stroke toward the Warden cannot sell")
			check(game.loose.spot(UNDER.x, UNDER.y).is_equal_approx(start), "Holding the broom still leaves scrap below the Warden untouched")
		await aim(center)
		var work := book.work_done()
		var bags := book.bags_left
		var gold := book.gold
		var load_count := book.voyage.load_count
		check(game.focus_kind == "warden" and game.prompt().contains("Deposit 1 for %d gold" % book.price()),
				"Trade quote with tool %d" % tool)
		left(true)
		await settle()
		left(false)
		await settle()
		check(game.mode == "walk" and book.equipped == tool and book.cargo.is_empty()
				and book.gold == gold + book.value(id) and book.voyage.load_count == load_count + 1,
				"One left-click sale with tool %d" % tool)
		check(book.work_done() == work and book.bags_left == bags and game.ping_time == 0
				and game.loose.piece(UNDER.x, UNDER.y).visible and game.loose.spot(UNDER.x, UNDER.y).is_equal_approx(start),
				"Sale leaves nearby pieces and equipped tool untouched %d" % tool)
	game.equip(Ledger.HAND)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	check(game.mode == "front", "Loaded title screen")
	game.open("walk")
	var center: Vector3 = game.warden.global_position
	# Put one real scrap directly beneath the hovering Warden. Looking down
	# keeps the same horizontal bearing and changes only the camera pitch.
	game.player.position = Vector3(center.x, .03, center.z + 1.75)
	game.book.poses[DEBRIS] = Vector3(center.x, -center.z, 0)
	game.loose.reset()
	await settle()
	var floor_item: Vector3 = game.loose.spot(DEBRIS.x, DEBRIS.y)
	check(game.plan().distance_to(game.warden_plan()) < game.book.warden_radius()
			and game._visible_from_here(center), "In range with clear view of Warden")
	check(Vector2(floor_item.x-center.x, floor_item.z-center.z).length() < .1, "Scrap below Warden")

	await miss(center + Vector3.RIGHT * 1.6, "Beside the shoulder")
	await miss(center + Vector3.UP * 1.8, "Above the helm")
	await miss(game.eyes.global_position + Vector3.BACK, "Back turned")
	await miss(floor_item, "Facing scrap with free hand")
	check(Vector2i(game.target, game.target_slot) == DEBRIS and game.prompt().contains(game.book.title(DEBRIS)),
			"Debris keeps its reticle and price prompt")
	for page in [KEY_ESCAPE, KEY_TAB]:
		await press(page)
		var menu := "pause" if page == KEY_ESCAPE else "kit"
		check(game.mode == menu, "Open " + menu + " while looking down")
		game.open("tools")
		check(game.mode == menu, "A menu shortcut cannot bypass aim from " + menu)
		game.open("walk")
		await settle()

	var quote: int = game.book.value(DEBRIS)
	left(true)
	await settle()
	check(game.mode == "walk" and game.book.hand == DEBRIS and game.book.price() == quote,
			"Left click picks up the exact piece while inside trading radius")
	await aim(center)
	left(false)
	await settle()
	check(game.book.hand == DEBRIS and game.book.gold == 0, "A held pickup cannot become a sale")
	await miss(floor_item, "Carrying scrap while looking down")
	await miss(game.eyes.global_position + Vector3.BACK, "Carrying scrap with back turned")
	await check_obstruction(center)
	await aim(center)
	check(game.focus_kind == "warden" and game.book.hand == DEBRIS, "Direct aim offers handover")
	await press(KEY_E)
	check(game.mode == "tools" and game.book.hand == DEBRIS and game.book.gold == 0,
			"Aimed E opens upgrades while carrying without selling")
	await press(KEY_ESCAPE)
	await click()
	check(game.mode == "walk" and game.book.cargo.is_empty() and game.book.gold == quote, "Aimed left click sells once")
	await press(KEY_E)
	check(game.mode == "tools", "Aimed E with empty hand opens upgrades")
	await press(KEY_ESCAPE)
	check(game.mode == "walk", "Escape resumes play")
	await check_tools(center)

	# The range upgrade extends reach while keeping a precise target.
	game.player.position = Vector3(center.x, .03, center.z - 5.2)
	await miss(center, "Outside base range")
	game.book.levels[3] = game.book.tools[3].cost.size()
	await aim(center)
	check(game.focus_kind == "warden", "Direct aim works at extended range")
	await miss(center + Vector3.RIGHT * 1.4, "A narrow miss at extended range")
	game.book.levels[3] = 0
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Warden targeting, scrap pickup, E shop, LMB sales with all tools, held clicks, shortcuts and range")
	quit(1 if failures else 0)

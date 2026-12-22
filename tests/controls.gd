extends SceneTree
## Drive the real menu through viewport input. A graphical run with
## -- --screens DIR can additionally capture the menus and searchable furniture.

const Scene := preload("res://temple.tscn")
const CryptTest := preload("res://tests/catacombs.gd")
var game
var slot := "user://controls-%d.json" % Time.get_ticks_usec()
var errors := 0
var folder := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--screens":
		folder = args[1]
	run.call_deferred()


func check(value: bool, detail: String) -> void:
	if not value:
		push_error(detail)
		errors += 1


func key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	for down in [true, false]:
		input.pressed = down
		root.push_input(input, true)
	await process_frame
	await process_frame


func action_box(action: String, index: int = -1) -> Rect2:
	for entry in game.hud.hits:
		if entry.action == action and (index < 0 or entry.index == index):
			return entry.box
	return Rect2()


func click(action: String, index: int = -1) -> void:
	var box := action_box(action, index)
	if not box.has_area():
		check(false, "Missing " + action)
		return
	var event := InputEventMouseButton.new()
	event.position = box.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func wheel(button: MouseButton, expected: int) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_visible_rect().get_center()
	event.button_index = button
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	check(game.mode == "walk" and game.book.equipped == expected,
			"One wheel tick %d selects item %d" % [button, expected])
	check(game.lamp.visible and game.book.lantern_lit, "Scrolling leaves the left-hand lantern lit")


func check_tool_order() -> void:
	var book = game.book
	var original := [book.HAND, book.BROOM, book.SURVEY_BELL, book.ROLL, book.WASH]
	check(book.tool_order == original and book.equipped == book.BROOM, "Initial main hand order")
	for tool in original:
		check(book.tool_in_wheel(tool) and action_box("tool_toggle", tool).has_area(),
				"Tool %d starts enabled for scrolling" % tool)
	var second_row := action_box("equip", book.BROOM).get_center().y
	var lantern_slot := action_box("lantern")
	check(lantern_slot.has_area() and not action_box("tool_toggle", original.size()).has_area(),
			"The left-hand lantern has no wheel toggle")
	# Reserve a different slot for the bell before buying it.
	await click("tool_toggle", book.SURVEY_BELL)
	await click("tool_down", book.SURVEY_BELL)
	check(book.tool_order == [book.HAND, book.BROOM, book.ROLL, book.SURVEY_BELL, book.WASH]
			and not action_box("equip", book.SURVEY_BELL).has_area(), "Move an unowned item without unlocking it")
	check(not book.tool_in_wheel(book.SURVEY_BELL) and book.tool_in_wheel(book.ROLL),
			"Wheel preferences follow the unowned bell when it moves")
	await click("tool_up", book.SURVEY_BELL)
	await click("tool_toggle", book.SURVEY_BELL)
	check(book.tool_order == original and book.tool_in_wheel(book.SURVEY_BELL), "Restore the unowned bell")
	for row in [3, 2, 1]:
		await click("tool_up", book.WASH)
		check(game.mode == "kit" and book.equipped == book.BROOM and book.tool_order[row] == book.WASH,
				"Moving the wash kit to row %d keeps the inventory open and broom equipped" % row)
	check(action_box("equip", book.WASH).get_center().y == second_row and action_box("lantern") == lantern_slot,
			"The wash kit moves into the second row and the lantern stays put")
	await key(KEY_TAB)
	# Hand, wash kit, broom, locked bell, roll. Cross the gap and wrap both ways.
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, book.ROLL)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, book.HAND)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, book.WASH)
	await wheel(MOUSE_BUTTON_WHEEL_UP, book.HAND)
	await wheel(MOUSE_BUTTON_WHEEL_UP, book.ROLL)
	await wheel(MOUSE_BUTTON_WHEEL_UP, book.BROOM)
	book.bell = true
	await key(KEY_TAB)
	check(action_box("equip", book.SURVEY_BELL).has_area(), "Owned bell appears in the reordered inventory")
	await click("tool_toggle", book.SURVEY_BELL)
	await click("tool_toggle", book.ROLL)
	check(game.mode == "kit" and book.equipped == book.BROOM and not book.tool_in_wheel(book.SURVEY_BELL)
			and not book.tool_in_wheel(book.ROLL), "Exclude two owned tools without equipping them")
	await capture("Reconsecration-Inventory.png")
	await key(KEY_TAB)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN, book.HAND)
	await wheel(MOUSE_BUTTON_WHEEL_UP, book.BROOM)
	await key(KEY_TAB)
	await click("equip", book.SURVEY_BELL)
	check(game.mode == "walk" and book.equipped == book.SURVEY_BELL and not book.tool_in_wheel(book.SURVEY_BELL),
			"Equip an excluded tool by hand without returning it to the wheel")
	await wheel(MOUSE_BUTTON_WHEEL_UP, book.BROOM)
	await key(KEY_TAB)
	await click("tool_down", book.WASH)
	check(book.tool_order[2] == book.WASH and book.equipped == book.BROOM, "Move the wash kit back down")
	await click("tool_reset")
	check(game.mode == "kit" and book.tool_order == original and book.equipped == book.BROOM
			and not action_box("tool_reset").has_area(), "Reset restores the default order and hides the link")
	check(not book.tool_in_wheel(book.SURVEY_BELL) and not book.tool_in_wheel(book.ROLL),
			"Reset order preserves the excluded tools")
	await click("tool_toggle", book.HAND)
	await click("tool_toggle", book.WASH)
	# With only the equipped broom enabled, then with none, scrolling keeps the broom in hand.
	for count in [1, 0]:
		if count == 0:
			await click("tool_toggle", book.BROOM)
		check(original.filter(book.tool_in_wheel).size() == count and book.equipped == book.BROOM
				and game.mode == "kit", "Keep the broom equipped with %d tools enabled" % count)
		await key(KEY_TAB)
		await wheel(MOUSE_BUTTON_WHEEL_DOWN, book.BROOM)
		await wheel(MOUSE_BUTTON_WHEEL_UP, book.BROOM)
		await key(KEY_TAB)
	for tool in original:
		await click("tool_toggle", tool)
	check(original.all(book.tool_in_wheel) and book.tool_order == original and book.equipped == book.BROOM
			and game.lamp.visible and action_box("lantern") == lantern_slot, "Restore the default wheel and lit lantern")


func capture(file: String) -> void:
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width() < 1000:
		check(false, "Viewport capture unavailable")
		return
	check(image.save_png(folder.path_join(file)) == OK, "Capture " + file)


func face_warden() -> void:
	game.player.position = game.warden.global_position + Vector3(-1.15, -1.4, .45)
	var offset: Vector3 = game.warden.global_position - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	await physics_frame
	await physics_frame


func trade_with_cargo() -> void:
	# Face the helm from the office side, keeping the reticle below the visor.
	await look_from(game.warden.global_position + Vector3(-1.9, -1.4, .35), game.warden.global_position + Vector3.DOWN * .12)
	var cargo: Array = game.book.cargo.duplicate()
	var balance: int = game.book.gold
	var quote: int = game.book.price()
	var load_before: int = game.book.voyage.load_count
	check(game.focus_kind == "warden" and game.prompt().contains("Deposit"), "Aimed cargo deposit prompt")
	await capture("Reconsecration-Deposit.png")
	await key(KEY_E)
	await physics_frame
	check(game.mode == "tools" and quote > 0 and game.book.cargo == cargo
			and game.book.gold == balance and game.book.voyage.load_count == load_before,
			"E opens upgrades and leaves the entire load in the bag")
	await key(KEY_ESCAPE)
	var event := InputEventMouseButton.new()
	event.position = root.get_visible_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await physics_frame
	await physics_frame
	check(game.mode == "walk" and game.book.cargo.is_empty() and game.book.gold == balance + quote
			and game.book.voyage.load_count == load_before + cargo.size(),
			"Left click delivers and pays for the exact load")


func check_portraits() -> void:
	var studies = game.hud.portraits
	var names: Array = game.book.Catalog.PRICES.keys()
	for name in ["Sack","lamp","lamp_off","survey","warden","robot","roll","key","bucket","sponge","soap","tile","rail","pane","Lemon"]:
		names.append(name)
	for rank in range(1, 10):
		var levels := [rank, rank, 0, 0]
		for tool in ["broom","bag"]:
			var id: String = tool + str(rank)
			check(studies.resolve(tool, levels) == id, "Rank portrait " + id)
			names.append(id)
	var unique := {}
	for id in names:
		check(studies.cells.has(id), "Asset portrait " + id)
		if studies.cells.has(id):
			var cell: Rect2 = studies.cells[id]
			check(not unique.has(cell) and cell.has_area(), "Unique portrait " + id)
			unique[cell] = true
	check(unique.size() == 72, "39 salvage types, 18 tool ranks and 15 other models")


func look_from(at: Vector3, subject: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	var offset: Vector3 = subject - game.eyes.global_position
	game.player.rotation.y = atan2(-offset.x, -offset.z)
	game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	await physics_frame
	await physics_frame
	await physics_frame


func lift_menu() -> void:
	if not folder.is_empty():
		await look_from(Vector3(0,.03,6.5), Vector3(0,2.42,.32))
		await capture("Reconsecration-Threshold.png")
		await look_from(Vector3(-4.2,.03,-2.03),Vector3(-8.15,2.3,-1.8))
		await capture("Reconsecration-West-Passage.png")
	await look_from(Vector3(-11.7,.03,-1.8), Vector3(-14.5,1.5,-1.8))
	await key(KEY_E)
	await physics_frame
	await process_frame
	check(game.mode == "lift", "West passage lift with E")
	await capture("Reconsecration-Lift.png")
	await click("take_lift", 1)
	check(game.mode == "ride", "Board the lift through a destination button")
	# The upper suite tests the continuous ride. Skip the intervening
	# frames here so software rendering can spend its time on the views.
	for frame in 300:
		if game.mode != "ride":
			break
		game._physics_process(1.0/60.0)
	check(game.level == 1 and game.mode == "walk", "The gallery landing")
	if not folder.is_empty():
		await look_from(Vector3(-10.6,5.63,-.73),Vector3(-10,7.45,-3.7))
		await capture("Reconsecration-Choir-Doors.png")
	await look_from(Vector3(-12.25,5.63,-8.24),Vector3(-26,7.9,-8.24))
	await capture("Reconsecration-Gallery.png")
	await look_from(Vector3(-19,5.63,-14.2),Vector3(-24,7.55,-22))
	await capture("Reconsecration-Scriptorium.png")
	await key(KEY_M)
	check(game.hud.map_floor == 1, "Second floor map opens locally")
	await capture("Reconsecration-Second-Floor.png")
	await click("sheet", 2)
	check(game.hud.map_floor == 2, "Switch to the roof plan")
	await key(KEY_M)
	await look_from(Vector3(-11.7,5.63,-1.8), Vector3(-14.5,7,-1.8))
	await key(KEY_E)
	await physics_frame
	await process_frame
	await click("take_lift", 2)
	for frame in 300:
		if game.mode != "ride":
			break
		game._physics_process(1.0/60.0)
	check(game.level == 2 and game.mode == "walk", "Arrive on the roof")
	await look_from(Vector3(-9.65,15.63,-2.5),Vector3(-1,16.25,-12))
	await capture("Reconsecration-Roof.png")


func shop_progression() -> void:
	# Start a separate progression in the disposable profile after the tour.
	game.restart()
	var book = game.book
	book.sleep()
	book.gold = 680
	await face_warden()
	await key(KEY_E)
	await physics_frame
	await process_frame
	await click("buy", 1)
	check(action_box("buy_roll").has_area() and not action_box("buy", 0).has_area(),
			"Bag I offers rolls and keeps the broom locked")
	await click("buy", 1)
	check(book.levels[1] == 2 and action_box("buy", 0).has_area() and action_box("buy_roll").has_area(),
			"Bag II offers the broom and rolls")
	check(not action_box("buy", 2).has_area() and not action_box("buy", 3).has_area()
			and not action_box("buy_robot").has_area() and not action_box("buy_bell").has_area(),
			"Sorting, range, robots and the bell still require progress")
	await capture("Reconsecration-Shop-Mid.png")
	await click("buy", 0)
	check(action_box("buy", 2).has_area() and not action_box("buy", 3).has_area(),
			"Broom I unlocks sorting")
	await click("buy", 0)
	check(book.levels[0] == 2 and action_box("buy", 3).has_area(), "Broom II unlocks Warden range")
	await key(KEY_ESCAPE)

	# Stage the halfway point for this menu preview. The economy and smoke
	# suites exercise the full route one pickup at a time.
	var remaining := ceili(book.total_work() * .5)
	for pile in range(book.left.size() - 1, -1, -1):
		var count := mini(remaining, book.left[pile])
		book.left[pile] -= count
		remaining -= count
		if remaining == 0:
			break
	book._refresh()
	book.gold = 1640
	check(book.unlock_bench(), "Pay for the workbench before previewing the full shop")
	await key(KEY_E)
	await physics_frame
	await process_frame
	for i in 4:
		check(action_box("buy", i).has_area(), "Available upgrade branch %d" % i)
	for action in ["buy_robot", "buy_bell", "buy_hold", "buy_roll", "buy_kit", "buy_lantern", "orders"]:
		check(action_box(action).has_area(), "Available shop action " + action)
	await capture("Reconsecration-Shop-Full.png")
	await click("buy_lantern")
	check(action_box("buy_oil").has_area(), "Lamp oil appears once the lantern is owned")
	var prior: int = book.gold
	await click("buy_oil")
	check(book.gold == prior - 5 and not action_box("buy_oil").has_area(), "One flask fills the reserve")
	check(not action_box("fleet").has_area(), "Hide fleet fittings until a robot is owned")
	await click("buy_robot")
	await click("fleet")
	check(game.mode == "fleet" and book.robots == 1, "Open fleet fittings at the Warden")
	var price: int = book.robot_upgrade_cost(0)
	prior = book.gold
	await click("buy_refit",0)
	check(book.robot_capacity() == 8 and book.gold == prior - price, "Fit a larger bin for the displayed cost")
	await capture("Reconsecration-Robot-Upgrades.png")
	await key(KEY_ESCAPE)
	check(game.mode == "tools", "Return to upgrades")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	await capture("Reconsecration-Title.png")
	check_portraits()
	game.open("walk")
	game.book.sleep()
	await process_frame
	await process_frame
	await key(KEY_ESCAPE)
	check(game.mode == "pause", "Esc opens controls")
	await capture("Reconsecration-Controls.png")
	await click("map")
	check(game.mode == "map" and not game.muted, "Map tab")
	await capture("Reconsecration-Map.png")
	await key(KEY_M)
	check(game.mode == "pause", "Map returns to pause")
	await click("notes")
	check(game.mode == "notes", "Notes tab")
	await key(KEY_N)
	check(game.mode == "pause", "Notes returns to pause")
	await click("guide")
	check(game.mode == "walk" and game.guide_warden, "Compass tab")
	await key(KEY_X)
	check(not game.guide_warden, "Compass toggle")
	await face_warden()
	await key(KEY_E)
	await physics_frame
	check(game.mode == "tools", "Aim and press E to open upgrades")
	await process_frame
	await process_frame
	game.book.gold = 280
	await process_frame
	await process_frame
	check(action_box("buy", 1).has_area() and not action_box("buy", 0).has_area()
			and not action_box("buy_roll").has_area(), "The first bag is available at the start")
	check(not action_box("orders").has_area(), "Orders stay hidden until the workbench is paid for")
	await capture("Reconsecration-Shop.png")
	await click("buy_kit")
	check(game.book.restore.kit and game.book.gold == 220, "Paid wash kit through shop")
	await key(KEY_ESCAPE)
	await look_from(game.workbench.approach(),game.workbench.point())
	await key(KEY_E)
	await physics_frame
	await process_frame
	check(game.mode == "bench" and not game.book.restore.unlocked,"Workbench starts locked")
	await capture("Reconsecration-Unlock.png")
	await click("unlock_bench")
	check(game.book.restore.unlocked and game.book.gold == 100,"Paid permanent bench access")
	await capture("Reconsecration-Workbench.png")
	await key(KEY_ESCAPE)
	await face_warden()
	await key(KEY_E)
	await physics_frame
	await process_frame
	check(action_box("orders").has_area(), "The unlocked workbench enables material orders")
	await click("orders")
	await click("order_more",0)
	await click("order_more",3)
	await capture("Reconsecration-Orders.png")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(game.mode == "walk" and game.book.gold == 100 and not game.book.voyage.away(), "Cancel an order without dispatch or charge")
	game.equip(game.book.HAND)
	# The bottom drawer of the gallery files starts empty.
	var empty_bin := 5
	var spot: Vector2 = game.storage.approach(empty_bin)
	await look_from(Vector3(spot.x,.03,-spot.y),game.storage.point(empty_bin))
	check(game.focus_kind == "storage" and game.focus_index == empty_bin
			and game.prompt().begins_with("Empty"), "Empty drawer identified before opening")
	await capture("Reconsecration-Empty-Drawer.png")
	# Exercise a real drawer from the viewport, with the default one-piece hand.
	var bin: int = game.Plan.KEYS[0]
	var at: Vector2 = game.storage.approach(bin)
	game.player.position = Vector3(at.x, .03, -at.y)
	await physics_frame
	await physics_frame
	var delta: Vector3 = game.storage.point(bin) - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x, -delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())
	await key(KEY_E)
	await physics_frame
	await process_frame
	if game.mode == "storage" and game.active_bin == bin:
		if not folder.is_empty():
			for frame in 26:
				await process_frame
		await capture("Reconsecration-Storage.png")
		var piece: Vector2i = game.book.bins[bin][0]
		await click("take_stored", 0)
		check(game.book.hand == piece, "Take one item from the drawer")
		await click("take_key")
		check(game.bin_key() == -1 and game.book.hand == piece, "Key and cargo have separate places")
		await click("deposit", 0)
		check(game.book.stored(piece) == bin and game.book.cargo.is_empty(), "Store the held item")
		await key(KEY_ESCAPE)
		check(game.mode == "walk" and game.active_bin == -1, "Esc closes a drawer")
	else:
		check(false, "Aimed E opens the first key drawer")
	# A disposable profile lets the buttons exercise all five main items.
	await face_warden()
	game.book.gold = 400
	game.buy(1)
	game.buy(1)
	game.buy(0)
	check(game.book.buy_roll(), "Roll setup")
	var wanted := ["Candle","Spectacles","PocketBook","Bedroll","Nest","LedgerBook","IronStrap"]
	for id: Vector2i in game.book.Catalog.decor:
		if wanted.has(game.book.kind(id)):
			wanted.erase(game.book.kind(id))
			check(game.book.clean(id.x,id.y) == 1, "Staging inventory item")
	check(wanted.is_empty(), "Representative inventory")
	game.loose.reset()
	var before: int = game.book.total_left()
	check(game.book.buy_lantern(), "Lantern setup")
	game._sync_gear()
	await key(KEY_TAB)
	check(game.mode == "kit", "Tab opens equipment")
	await check_tool_order()
	await click("character")
	await process_frame
	await process_frame
	check(game.mode == "character" and game.effigies._figure != null, "Inspect the exorcist from Inventory")
	await capture("Reconsecration-Exorcist.png")
	await key(KEY_ESCAPE)
	await process_frame
	check(game.mode == "kit", "Return to Inventory from character")
	await click("documents")
	check(game.mode == "documents" and game.hud.reader.records.is_empty(), "Empty journal from inventory")
	await capture("Reconsecration-Journal.png")
	await key(KEY_ESCAPE)
	check(game.mode == "kit", "Return from journal to inventory")
	for index in [2, 3, 4, 0, 1]:
		await click("equip", index)
		check(game.mode == "walk" and game.book.equipped == index, "Select main item %d" % index)
		check(game.lamp.visible and game.book.lantern_lit, "Lantern retained")
		await key(KEY_TAB)
	await click("lantern")
	check(game.mode == "walk" and game.broom_equipped and not game.lamp.visible, "Independent lantern slot")
	check(game.held_button == MOUSE_BUTTON_NONE and game.pressed_button == MOUSE_BUTTON_NONE
			and game.book.total_left() == before and game.wait == 0, "Menu clicks stay in menus")
	if not folder.is_empty():
		game.toggle_lantern()
		await look_from(Vector3(-2.8,.03,-1.68),Vector3(-5.9,.12,-5.1))
		await capture("Reconsecration-Equipment.png")
		game.toggle_lantern()
	await trade_with_cargo()
	await look_from(Vector3(4.2,.03,23.4),Vector3(5.65,1.8,18.9))
	await capture("Reconsecration-Lemon-Tree.png")
	await lift_menu()
	await shop_progression()
	if not folder.is_empty():
		game.open("walk")
		game.level = 1
		await look_from(Vector3(-12.2,5.63,-8.35),game.washing.point(18))
		await capture("Reconsecration-Wall-Before.png")
		game.book.restore.washed[18] = true
		game.washing.refresh()
		await process_frame
		await capture("Reconsecration-Wall-After.png")
		game.restart()
		game.open("walk")
		game.book.hours.time = 7.3
		await look_from(Vector3(2,.03,10),Vector3(0,4.2,0))
		await capture("Reconsecration-Dawn.png")
		game.book.hours.time = 12.0
		await look_from(Vector3(0,.03,22),Vector3(-8.5,1.7,36))
		await capture("Reconsecration-Graves.png")
		game.book.claim_find(game.catacombs._key)
		check(game.book.claim_find(0) and game.book.sell_find(0) == 45 and CryptTest.light_ward(game),
				"Light a consecrated flask for the underground captures")
		await look_from(Vector3(-8.5,.03,35.45),Vector3(-8.5,1.62,36.025))
		game.catacombs.interact(0)
		for step in 53:
			await physics_frame
		check(game.catacombs.inside(), "Enter a mausoleum for the burial gallery")
		if game.catacombs.inside():
			game.catacombs._hall.set_gas(true)
			await look_from(Vector3(-8.5,-12.97,47.2),Vector3(-8.5,-11.7,58.2))
			await capture("Reconsecration-Catacombs.png")
			await look_from(Vector3(-20.24,-12.97,46.38),Vector3(-20.2,-11.96,56))
			await capture("Reconsecration-Ossuary.png")
			await look_from(Vector3(13.1,-12.97,46.44),Vector3(20,-11.6,54))
			await capture("Reconsecration-Cistern.png")
			await key(KEY_M)
			await capture("Reconsecration-Catacomb-Map.png")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not errors:
		print("PASS | Esc tabs, keyboard and click navigation, inventory order, wheel toggles, lantern, 72 model portraits, lift and shop progression")
	quit(1 if errors else 0)

extends SceneTree
## Run the workbench through real input, then approach the original altar
## drawing and every repair with the player's actual camera.
const Scene := preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
var game
var errors := 0
var path := "user://restoration-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		errors += 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func key() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)
	await ticks(3)
	await process_frame
	await process_frame


func mouse(button: MouseButton, pressed: bool, at := Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event,true)


func click(action: String, index := -1) -> void:
	for hit in game.hud.hits:
		if hit.action == action and hit.index == index:
			for down in [true,false]:
				mouse(MOUSE_BUTTON_LEFT, down, hit.box.get_center())
			await process_frame
			await process_frame
			return
	check(false, "Missing button %s %d" % [action,index])


func stand(at: Vector3, point: Vector3) -> void:
	game.level = Levels.layer(Levels.plan(at))
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await ticks(6)
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x,d.z).length())
	await ticks(3)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = path
	root.add_child(game)
	game.open("walk")
	var book = game.book
	var bench = game.workbench
	# Earn a reserve for test purchases and collect one loose material
	# for each column. Individual sale prices are verified in economy.
	for site in 31:
		for slot in book.units(site):
			if book.stored(Vector2i(site,slot)) < 0 and slot != 4:
				book.clean(site,slot)
				book.sell()
	check(book.upgrade(1), "Five slot bag")
	for i in 4:
		for site in game.points.size():
			var id := Vector2i(site,4)
			if book.kind(id) == book.restore.MATERIALS[i] and book.stored(id) < 0:
				check(book.clean(site,4) == 1,"Collect " + book.kind(id))
				break
	game.loose.reset()
	await stand(bench.approach(),bench.point())
	game.buy_kit()
	check(not book.restore.kit, "No remote purchase")
	var price_check: int = book.gold
	await stand(Vector3(.25,.03,-3.75),game.warden.global_position)
	game.buy_kit()
	check(book.restore.kit and book.gold == price_check - 60 and not book.restore.unlocked, "60 gold buys only the kit")
	game.equip(book.HAND)
	await stand(bench.approach(),bench.point())
	check(game.focus_kind == "bench","Aim at workbench")
	await key()
	check(game.mode == "bench","Workbench menu")
	var locked_balance: int = book.gold
	game.bench_action("reclaim", 0)
	check(book.cargo.size() == 4 and not book.restore.unlocked, "Locked bench blocks crafting actions")
	await click("unlock_bench")
	check(book.restore.unlocked and book.gold == locked_balance - 120,"120 gold unlocks the table")
	game.bench_action("unlock_bench")
	check(book.gold == locked_balance - 120, "Permanent unlock charged once")
	var before: int = book.gold
	for i in 4:
		await click("reclaim",i)
		check(book.restore.stock[i] == 1,"Stock material %d" % i)
	check(book.gold == before and book.cargo.is_empty(), "Materials kept instead of sold")
	await key()
	await stand(Vector3(.25,.03,-3.75),game.warden.global_position)
	for shipment: Array in [[3,3,3,3],[3,3,3,3],[1,1,1,5]]:
		await key()
		check(game.mode == "tools","Trade at the Warden")
		await click("orders")
		check(game.mode == "orders", "Order materials menu")
		var stock: Array = book.restore.stock.duplicate()
		for i in 4:
			for n in shipment[i]:
				await click("order_more",i)
		await click("place_order")
		await ticks(4)
		check(game.mode == "walk" and book.voyage.away() and book.voyage.ordering and book.restore.pending == shipment and book.restore.stock == stock, "Dispatch Warden before stock arrives")
		var transit = game.Ledger.new(path)
		check(transit.load_game() and transit.restore.pending == shipment and transit.voyage.ordering and transit.gold == book.gold, "Paid order survives reload")
		game.tick_voyage(180.0)
		await ticks(8)
		check(not book.voyage.away() and book.restore.pending.max() == 0,"Warden returns")
		game.tick_voyage(180.0)
		for i in 4:
			check(book.restore.stock[i] == stock[i] + shipment[i], "Exactly one delivery")
	await stand(bench.approach(),bench.point())
	await key()
	for i in 3:
		for n in 4:
			await click("craft",i)
		check(book.restore.parts[i] == 4,"All replacement parts crafted")
	await click("take_kit")
	check(game.mode == "walk" and book.equipped == book.WASH and bench._held.visible and not bench._kit.visible, "Collect and equip physical wash kit")
	var wash = game.washing
	for i in 24:
		await stand(wash.approach(i),wash.point(i))
		check(game.focus_kind == "wash" and game.focus_index == i,"Focus on mark %d" % i)
		if game.suds == 0:
			mouse(MOUSE_BUTTON_RIGHT,true)
			mouse(MOUSE_BUTTON_RIGHT,false)
			await ticks(3)
			check(game.suds == 3,"Dip sponge")
		if i == 0:
			mouse(MOUSE_BUTTON_LEFT,true)
			await ticks(22)
			mouse(MOUSE_BUTTON_LEFT,false)
			await ticks(3)
			check(not book.restore.washed[i] and game.scrub_id < 0,"Interrupted scrub leaves mark")
		var work: int = book.work_done()
		mouse(MOUSE_BUTTON_LEFT,true)
		await ticks(151 if i == 0 else 96)
		mouse(MOUSE_BUTTON_LEFT,false)
		await ticks(2)
		check(book.restore.washed[i] and not wash._marks[i].visible and book.work_done() == work+8,"Scrub mark %d" % i)
	var repairs = game.repairs
	for i in 12:
		await stand(repairs.approach(i),repairs.point(i))
		check(game.focus_kind == "repair" and game.focus_index == i,"Aim at repair %d" % i)
		var work: int = book.work_done()
		await key()
		check(book.restore.fixed[i] and repairs._frames[i].get_child(1).visible and book.work_done() == work+16,"Fit repair %d" % i)
	check(book.restore.parts == [0,0,0], "All parts fitted once")
	var loaded = game.Ledger.new(path)
	check(loaded.load_game() and loaded.restore.snapshot() == book.restore.snapshot(), "Restoration survives a reload")
	game.restart()
	check(not book.restore.kit and wash._marks[0].visible and not repairs._frames[0].get_child(1).visible, "Restart restores damage and workbench")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not errors:
		print("PASS | Workbench, 4 materials, kit, interrupted scrub, re-lather, 24 stains, 12 repairs, reload and restart")
	quit(1 if errors else 0)

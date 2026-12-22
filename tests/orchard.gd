extends SceneTree
## Harvest only through the player's hand. Every coin in this run starts
## on a branch, including the price of the first bag and the workbench.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var game
var slot := "user://orchard-%d.json" % Time.get_ticks_usec()
var failures := 0
var remaining := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.
	Engine.max_physics_steps_per_frame = 16
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func resume() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(7)


func aim(point: Vector3) -> void:
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x,d.z).length())
	await ticks(2)


func stand(at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await ticks(7)
	check(game.player.is_on_floor() and game.player.position.distance_to(at) < .12,
			"Reachable footing at %s" % at)


func press(event: InputEvent) -> void:
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)
	await ticks(3)


func click(button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	await press(event)


func pick_for_bag() -> void:
	var fruit := Vector2i(Ledger.FRUIT, game.book.harvested)
	await click()
	check(game.book.hand == fruit, "Freshly picked lemon stays in hand")
	await click(MOUSE_BUTTON_RIGHT)
	check(game.book.hand.x < 0 and game.book.cargo.count(fruit) == 1, "Stow the same lemon once")


func branch(i: int) -> void:
	await stand(game.orchard.approach(i))
	await aim(game.orchard.point(i))
	check(game.orchard.focus() == i and game.focus_kind == "lemon" and game.focus_index == i,
			"Target the individual fruit on branch %d" % i)


func deliver(count: int) -> void:
	await stand(game.warden.global_position + Vector3(-1.15, -1.4, .45))
	await aim(game.warden.global_position)
	var gold: int = game.book.gold
	var space: int = game.book.voyage.space()
	check(game.targeting_warden() and game.book.price() == 15 * count, "One price per lemon")
	await click()
	check(game.book.gold == gold + 15*count and game.book.voyage.space() == space-count
			and game.mode == "walk" and game.book.cargo.is_empty(), "Left click delivers exactly %d lemons" % count)


func ripen(seconds: float) -> void:
	game.book.tick_fruit(seconds)
	game.orchard.refresh()


func check_work() -> void:
	check(game.book.total_left() == remaining and game.book.work_done() == 0
			and game.book.progress() == 0.0, "The harvest leaves all cleanup work intact")
	var nearest: Vector2i = game.loose.nearest(game.plan())
	check(nearest.x >= 0 and nearest.x < game.points.size(), "The Survey Bell still targets cleanup")


func run() -> void:
	await resume()
	game.book.sleep()
	game._sunlight()
	remaining = game.book.total_left()
	check(game.book.fruit_time.size() == 4 and game.book.equipped == Ledger.HAND, "Four branches and an empty hand")
	check(not game.orchard.fruit(0).visible and not game.orchard._green[0].visible, "The bound lemon tree is bare")
	game.book.pyre.trees[1] = 3
	game.book.pyre.inherited[1] = true
	game.orchard.refresh()
	var gate: Vector2i = game._nearest_cell(Vector2(0,-15))
	for i in 4:
		await branch(i)
		var fruit: MeshInstance3D = game.orchard.fruit(i)
		check(fruit != null and fruit.mesh != null and fruit.is_visible_in_tree()
				and game.book.fruit_time[i] == 0., "Ripe lemon %d has a model" % i)
		var end: Vector2i = game._nearest_cell(game.plan())
		check(not game.grid.get_point_path(gate,end).is_empty(), "Courtyard path to branch %d" % i)
	await aim(game.eyes.global_position + Vector3.UP + Vector3.BACK)
	await click()
	check(game.orchard.focus() == -1 and game.book.harvested == 0
			and game.book.cargo.is_empty(), "Looking away leaves fruit in place")

	await branch(0)
	await click()
	var first := Vector2i(Ledger.FRUIT,0)
	check(game.book.hand == first and game.book.harvested == 1 and game.book.gold == 0,
			"A picked lemon fills the hand until sale")
	check(game.book.fruit_time[0] > 119. and game.book.fruit_time[0] <= 120.
			and not game.orchard.fruit(0).visible, "Two-minute growth timer replaces fruit with a bud")
	check(not game.book.deposit(5,first) and game.book.hand == first, "Fruit cannot enter furniture")
	await branch(1)
	check(not game.book.pick_lemon(1) and game.book.harvested == 1 and game.book.fruit_time[1] == 0., "Full hand leaves the next branch ripe")
	check_work()

	await resume()
	check(game.book.hand == first and is_instance_valid(game.carried) and game.carried.visible
			and game.book.price() == 15 and game.book.fruit_time[0] > 0., "Reload a carried lemon and its growth timer")
	await deliver(1)
	game.open("tools")
	game.buy(1)
	game.open("walk")
	check(game.book.capacity() == 5 and game.book.gold == 10, "The first sale funds the five-slot bag")
	await branch(0)
	await click()
	check(game.book.cargo.is_empty() and game.book.harvested == 1, "No repeat harvest before regrowth")
	ripen(game.book.fruit_time[0] - .5)
	check(is_equal_approx(game.book.fruit_time[0],.5), "Growth counts down in seconds")
	ripen(.5)
	check(game.book.fruit_time[0] == 0. and game.orchard.fruit(0).visible, "The fruit ripens at zero")
	for i in 4:
		await branch(i)
		await pick_for_bag()
		check(game.book.cargo.size() == i+1 and game.book.fruit_time[i] > 0., "Bag slot %d" % (i+1))
	ripen(121.)
	await branch(0)
	await pick_for_bag()
	await branch(1)
	await click()
	check(game.book.cargo.size() == 5 and game.book.harvested == 6 and game.book.fruit_time[1] == 0.,
			"Regrown fruit fills the last slot and a full bag blocks harvesting")
	check_work()
	await deliver(5)

	# With ten gold left after unlocking the bench, keep the player short
	# of supplies and verify that the tree remains an income source.
	for i in [1,2,3]:
		await branch(i)
		await pick_for_bag()
	await deliver(3)
	check(game.book.unlock_bench() and game.book.gold == 10, "Nine lemons cover bag and workbench")
	for i in 4:
		var order := [0,0,0,0]
		order[i] = 1
		check(not game.book.order_materials(order) and game.book.restore.stock[i] == 0
				and game.book.restore.pending[i] == 0, "Insufficient funds for material %d" % i)
	var loaded := Ledger.new(slot)
	check(loaded.load_game() and loaded.harvested == 9 and loaded.gold == 10 and loaded.cargo.is_empty()
			and loaded.voyage.load_count == 9 and loaded.restore.unlocked, "Fruit receipts balance on reload")
	check_work()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | Four reachable lemons, hand and bag, regrowth, Warden sales, reload and separate cleanup")
	quit(1 if failures else 0)

extends "res://tests/firepit.gd"
## Cover both halves of the puzzle, from the sealed hatch to first fruit.
const Floors := preload("res://scripts/levels.gd")


func descend() -> void:
	var hatch: Vector3 = game.cellar.HATCH
	await aim(hatch+Vector3(0,-.025,1.38),hatch,"hatch")
	await press(KEY_E)
	await settle()
	check(game.cellar.inside() and game.area == 22 and game.player.is_on_floor(),"Land in the temple basement")
	game.open("map")
	await settle()
	check(game.mode == "map","Survey the passage under the courtyard")
	game.back()
	await settle()


func recover(book: Ledger) -> void:
	check(not book.pick_olive(0) and not book.pick_lemon(0) and not book.take_jar(0),"Barren trees and unread seal")
	check(not game.olive.fruit(0).visible and not game.orchard.fruit(0).visible,"Both trees start bare")
	game.cellar._cross(true)
	await settle()
	for i in 2:
		check(not game.cellar._hall._jars[i].is_visible_in_tree() and not game.cellar._hall._lights[i].is_visible_in_tree(),
			"Neither the jar nor its glow appears before the document")
	game.cellar._cross(false)
	await settle()
	await page("witch_jars",Vector3(0,-.034,1.31))
	await descend()
	check(book.remaining(22) == 60 and book.remaining(23) == 60,"Sixty pieces of debris per chamber")
	for pile in range(132,144):
		for i in book.units(pile):
			var point: Vector3 = game.loose.spot(pile,i)
			var plan := Floors.plan(point)
			check(Floors.cellar_clear(plan) and game.area_at(plan) == floori(pile/6.) and point.y < -7.,
				"Debris on the correct floor")
	await walk(12.5,-3.)
	await walk(12.5,7.)
	check(game.area == 23,"Cross under the stone arch")
	for i in 2:
		var at: Vector3 = game.cellar.Cavern.JARS[i]
		var offset := Vector3.LEFT if i == 0 else Vector3.FORWARD
		await aim(Vector3(at.x,-7.97,at.z)+offset*1.4,at,"jar")
		await press(KEY_E)
		await settle()
		check(book.pyre.trees[i] == 1 and not game.cellar._hall._jars[i].visible,"Lift each jar from its own root")
		check(not book.take_jar(i) and not book.burn_jar(i) and not book.bless_tree(i),"Guard each step")
	var save := Ledger.new(slot)
	check(save.load_game() and save.pyre.trees == [1,1] and save.cargo.is_empty(),"Separate space for both jars")
	await aim(Floors.point(game.cellar.EXIT_PLAN,.03),game.cellar.LADDER,"ladder")
	await press(KEY_E)
	await settle()
	check(not game.cellar.inside() and game.area == 0 and game.moon.visible,"Return to the Nave")


func restore_trees(book: Ledger) -> void:
	for i in 2:
		await at_fire()
		await action("pyre_burn")
		check(book.pyre.trees[i] == 2 and not book.tree_free(i),"Burn only the selected jar")
		var tree = game.olive if i == 0 else game.orchard
		await aim(tree.rite_approach(),tree.rite_point(),"tree")
		check(not tree.fruit(0).visible,"The tree awaits St. Michael")
		await press(KEY_E)
		await settle()
		check(book.tree_free(i) and tree.fruit(0).visible and game.firepit._recitation > 0.,"Bless the trunk")
		if i == 0:
			check(book.pick_olive(0) and not book.pick_lemon(0),"Only the olive bears fruit")
		else:
			check(book.pick_lemon(0),"The restored lemon tree also bears fruit")
	var copy := Ledger.new(slot)
	check(copy.load_game() and copy.pyre.trees == [3,3],"Keep both blessings")
	check(not copy.take_jar(1) and not copy.bless_tree(0),"No repeated rites")


func run() -> void:
	slot = "user://cellar-%d.json" % Time.get_ticks_usec()
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	var book: Ledger = game.book
	book.sleep()
	game.open("walk")
	await settle()
	await recover(book)
	await supplies(book)
	await kindle(book)
	await intercession(book)
	await restore_trees(book)
	game.restart()
	await settle()
	check(book.pyre.trees == [0,0] and not book.pick_olive(0) and not book.pick_lemon(0),"Restart restores both curses")
	book.sleep()
	await page("firepit",Vector3(0,-.805,1.25))
	await aim(game.warden.global_position + Vector3(-1.15,-1.4,.45),game.warden.global_position,"warden")
	await press(KEY_E)
	await settle()
	await action("pouch")
	await action("fire_bundle")
	check(book.pyre.donated_wood and book.pyre.donated_oil and not book.emergency_bundle(),"One reserve for a penniless player")
	game.open("walk")
	await at_fire()
	await at_fire()
	saved_stage(2)
	check(book.pyre.lit and not book.restore.unlocked and book.rites.ward_flasks() == 0,"The reserve can only light the pit")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Cellar ladder, 120 pieces, roots, jars, pyre, individual blessings and emergency supplies")
	quit(1 if failures else 0)

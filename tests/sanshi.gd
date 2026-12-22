extends "res://tests/naddaha.gd"
## Use the same discovery reader, workbench, shrine controls and saved ledger
## as the cistern route, with no dependency on Coyote or the Nile pages.


func approach(i: int, distance: float) -> void:
	game.level = i
	var altar: Node3D = game.sanshi.altars[i]
	await aim(altar.position+altar.basis.z*distance+Vector3.UP*.03,
			altar.to_global(Vector3(0,1.35,.48)),"sanshi")


func hungry() -> void:
	await approach(0,2.65)
	check(not game.sanshi.warning.is_empty() and not game.sanshi.striking(),"Warning outside the bite radius")
	game.player.position = game.sanshi.SITES[0]+Vector3(-1.29,.04,0)
	await ticks(7)
	check(game.sanshi.striking(),"An empty-handed approach summons the worm")
	await ticks(83)
	check(not game.sanshi.striking() and game.area_at(game.plan()) == 11,"Awake in the office")
	game.book.pyre.trees[1] = 3
	game.book.pyre.inherited[1] = true
	game.orchard.refresh()
	check(game.book.pick_lemon(0),"Take fruit before approaching again")
	await approach(0,1.4)
	await press(KEY_E)
	await settle()
	await action("feed")
	check(game.book.cargo.is_empty() and game.sanshi.fed == 0 and not game.sanshi.striking(),"One lemon buys safe passage")
	check(not game.book.sanshi.cleared[0] and game.book.sanshi.lemons == 1,"Temporary offering leaves the binding")
	game.player.position = Vector3(0,.03,-2.9)
	await settle()
	check(game.sanshi.fed == -1,"Leaving ends the truce")
	var book = game.book
	check(book.claim_find(0) and book.sell_find(0) == 45 and book.buy_lantern(),"Buy a lantern")
	check(book.buy_supply("olive_oil") and book.consecrate("supply:olive_oil:1",["lord"]),"Prepare ward fuel")
	game.toggle_ward()
	await approach(0,1.41)
	check(book.ward_lit and not game.sanshi.striking() and not game.sanshi.worms[0].visible,"Warded light repels the spirit")
	check(not book.offer_sanshi(0,false),"The ward cannot replace a fruit offering")
	game.player.position = Vector3(0,.04,-2.9)
	await settle()
	game.toggle_ward()


func prepare_charms() -> void:
	var book = game.book
	check(not book.begin_fu() and not book.gather_fu("paper"),"Recipe gates gathering")
	await page("sanshi")
	for step in 2:
		check(book.claim_key(Plan.KEYS[step]) and book.set_door(Plan.ORDER[step],true),"Reach the Archive")
	game.doors.reset()
	await page("fu_recipe")
	var stock: Dictionary = game.sanshi.STOCK
	await aim(Vector3(-14,.04,-25.95),stock.paper+Vector3.UP*.1,"paper")
	for n in 3:
		await press(KEY_E)
	check(book.sanshi.paper == 3 and not book.gather_fu("paper"),"Three sheets")
	game.level = 1
	await aim(Vector3(-19.62,5.63,-18.58),stock.ink+Vector3.UP*.16,"ink")
	for n in 3:
		await press(KEY_E)
	check(book.sanshi.ink == 3 and not book.begin_fu(),"Three pots still need the prayer")
	await page("fu_prayer")
	check(book.rites.known == ["lord","fu_prayer"],"The prayer is independent of El Naddaha")
	game.level = 0
	await aim(game.workbench.approach(),game.workbench.point(),"bench")
	await press(KEY_E)
	await settle()
	await action("recipes")
	check(game.hud.bench_menu._found(book) == ["fu"],"Only found recipes")
	for n in 3:
		await action("recipe_fu")
		if n == 0:
			check(not game.consecrate("fu_charm",["lord"]),"The seal requires the supplied prayer")
			await press(KEY_ESCAPE)
			await settle()
			var resumed := Ledger.new(slot)
			check(resumed.load_game() and resumed.sanshi.pending,"Save an interrupted draft")
			await action("recipe_fu")
		check(book.sanshi.paper == 2-n and book.sanshi.ink == 2-n,"Use the materials exactly once")
		await action("rite_item",0)
		for point in 4:
			await action("rite_point",point)
		await action("rite_confirm")
		check(game.mode == "recipes" and book.sanshi.charms == n+1,"Seal one charm")
	check(not book.begin_fu() and not book.consecrate("fu_charm",["fu_prayer"]),"No duplicate seals")
	game.open("walk")
	await settle()


func release_vessels() -> void:
	var book = game.book
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	game.olive.refresh()
	for i in [2,0,1]:
		check(book.pick_olive(i),"Take an olive")
		await approach(i,1.41)
		await press(KEY_E)
		await settle()
		await action("exorcise")
		await ticks(84)
		check(book.sanshi.cleared[i] and not game.sanshi.worms[i].visible,"Clear vessel %d" % i)
		check(not book.offer_sanshi(i,true) and book.rites.count("olive") == 0,"A single fruit per seal")
		var saved := Ledger.new(slot)
		check(saved.load_game() and saved.sanshi.cleared == book.sanshi.cleared,"Reload each binding")
	check(book.sanshi.complete() and book.sanshi.charms == 0 and not book.knots_untied(),"Other knots remain")
	game.restart()
	await settle()
	check(book.sanshi.cleared.count(true) == 0 and not book.archive.has("fu_recipe"),"New game restores the bindings")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	game._sunlight()
	await settle()
	await hungry()
	if not failures:
		await prepare_charms()
	if not failures:
		await release_vessels()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Sanshi · three pages, both fruits, draft, workbench, attack and all three bindings")
	quit(1 if failures else 0)

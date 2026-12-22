extends "res://tests/naddaha.gd"
## Use the same discovery reader, workbench, shrine controls and saved ledger
## as the cistern route, with no dependency on Coyote or the Nile pages.


func approach(i: int, distance: float) -> void:
	game.level = i
	var altar: Node3D = game.sanshi.altars[i]
	await aim(altar.position+altar.basis.z*distance+Vector3.UP*.03,
			altar.to_global(Vector3(0,1.35,.48)),"" if game.book.offering().is_empty() else "sanshi")


func hungry() -> void:
	await approach(0,2.65)
	var spirit = game.sanshi
	check(not spirit.striking() and spirit.label("sanshi").is_empty() and spirit.focus().is_empty(),
			"An empty-handed approach gives no warning or offer prompt")
	game.player.rotation.y += PI
	game.player.position = game.sanshi.SITES[0]+Vector3(-1.29,.04,0)
	await ticks(7)
	check(spirit.striking() and not game.eyes.visible,"Backing into reach starts the bite")
	await ticks(10)
	var lens := root.get_camera_3d()
	var mouth: Node3D = spirit.worms[0]
	check(lens == spirit._camera and spirit._impact and game.scare.last == "worm" and mouth.is_visible_in_tree(),
		"The worm takes the frame on impact")
	var toward := lens.global_position.direction_to(mouth.global_position)
	check(-lens.global_basis.z.dot(toward) > .98 and lens.global_position.distance_to(mouth.global_position) < .43,
		"The teeth fill the view even when approached backwards")
	await ticks(17)
	check(spirit.striking() and spirit._elapsed < spirit.CLOSE and root.get_camera_3d() == lens,
		"The bite holds before the fade")
	await ticks(56)
	check(not spirit.striking() and game.scare.last.is_empty() and game.area_at(game.plan()) == 11 and game.eyes.current and game.eyes.visible,
		"Awake in the office with the player camera restored")
	game.book.pyre.trees[1] = 3
	game.book.pyre.inherited[1] = true
	game.orchard.refresh()
	check(game.book.pick_lemon(0),"Take fruit before approaching again")
	await approach(0,1.4)
	check(game.sanshi.label("sanshi") == "E   ·   Offer","A carried fruit permits a direct offering")
	await press(KEY_E)
	await settle()
	check(game.mode == "walk" and game.sanshi.label("sanshi").is_empty(),"Feed in place without a menu")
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


func supplies_visible(kind: String, count: int) -> void:
	var units: Array = game.sanshi._supplies[kind]
	check(units.size()==3,"Three portions of "+kind)
	for i in units.size():
		for mesh: MeshInstance3D in units[i].get_children():
			check(mesh.is_visible_in_tree() == (i<count),"Visible %s portion %d of %d" % [kind,i,count])
	if count == 0:
		check(game.sanshi.focus()!=kind and game.sanshi.label(kind).is_empty(),"Empty "+kind+" spot has no prompt")


func hidden_pickup(kind: String, at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await settle()
	var point: Vector3 = game.sanshi.STOCK[kind] + Vector3.UP*.12
	game.eyes.look_at(point)
	check(game.sanshi._aim(point,2.55,.97),"Hidden "+kind+" location is within reach")
	supplies_visible(kind,0)
	game.sanshi.interact(kind)
	check(game.book.sanshi.get(kind)==0 and not game.book.gather_fu(kind),"Unread recipe blocks "+kind)
	game.eyes.rotation = Vector3.ZERO


func prepare_charms() -> void:
	var book = game.book
	check(not book.begin_fu() and not book.gather_fu("paper"),"Recipe gates gathering")
	supplies_visible("paper",0)
	supplies_visible("ink",0)
	for step in 2:
		check(book.claim_key(Plan.KEYS[step]) and book.set_door(Plan.ORDER[step],true),"Reach the Archive")
	game.doors.reset()
	var stock: Dictionary = game.sanshi.STOCK
	check(book.archive.discover("fu_recipe"),"File the unread recipe")
	await hidden_pickup("paper",Vector3(-14,.04,-25.95))
	game.level = 1
	await hidden_pickup("ink",Vector3(-19.62,5.63,-18.58))
	game.level = 0
	book.archive.reset()
	await page("fu_recipe")
	supplies_visible("ink",3)
	supplies_visible("paper",3)
	await aim(Vector3(-14,.04,-25.95),stock.paper+Vector3.UP*.1,"paper")
	for n in 3:
		await press(KEY_E)
		supplies_visible("paper",2-n)
	check(book.sanshi.paper == 3 and not book.gather_fu("paper"),"Three sheets")
	game.level = 1
	await aim(Vector3(-19.62,5.63,-18.58),stock.ink+Vector3.UP*.16,"ink")
	for n in 3:
		await press(KEY_E)
		supplies_visible("ink",2-n)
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
			check(not book.gather_fu("paper") and not book.gather_fu("ink"),"Drafted supplies stay off the table")
			await press(KEY_ESCAPE)
			await settle()
			var resumed := Ledger.new(slot)
			check(resumed.load_game() and resumed.sanshi.pending,"Save an interrupted draft")
			var legacy := resumed.sanshi.snapshot()
			legacy.paper = 3
			legacy.ink = 3
			check(resumed.sanshi.read(legacy) and resumed.sanshi.remaining("paper") == 0 and
					resumed.sanshi.remaining("ink") == 0 and resumed.sanshi.seal() and resumed.sanshi.begin(),
					"Older overstocked pouches retain their unfinished work and remaining charms")
			await action("recipe_fu")
		check(book.sanshi.paper == 2-n and book.sanshi.ink == 2-n,"Use the materials exactly once")
		check(game.hud.shrine_menu.chosen == ["fu_prayer"],"The Fu Charm carries its own prayer")
		await action("rite_confirm")
		check(game.mode == "recipes" and book.sanshi.charms == n+1,"Seal one charm")
	check(not book.begin_fu() and not book.consecrate("fu_charm",["fu_prayer"]),"No duplicate seals")
	game.open("walk")
	await settle()
	supplies_visible("paper",0)
	supplies_visible("ink",0)
	check(not book.gather_fu("paper") and not book.gather_fu("ink"),"A sealed charm leaves both stocks exhausted")


func release_vessels() -> void:
	var book = game.book
	check(book.pick_lemon(1),"Carry a second lemon")
	await approach(0,1.41)
	await press(KEY_E)
	await settle()
	check(game.mode=="walk" and game.sanshi.fed==0 and book.sanshi.charms==3 and book.sanshi.lemons==2,
			"The charm remains concealed until Fague learns about the Sanshi")
	await page("sanshi")
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	game.olive.refresh()
	for i in [2,0,1]:
		check(book.pick_olive(i),"Take an olive")
		await approach(i,1.41)
		await press(KEY_E)
		await settle()
		check(game.mode=="walk" and book.sanshi.cleared[i],"A single press offers the hidden charm")
		await ticks(84)
		check(book.sanshi.cleared[i] and not game.sanshi.worms[i].visible,"Clear vessel %d" % i)
		check(not book.offer_sanshi(i,true) and book.rites.count("olive") == 0,"A single fruit per seal")
		var saved := Ledger.new(slot)
		check(saved.load_game() and saved.sanshi.cleared == book.sanshi.cleared,"Reload each binding")
		supplies_visible("paper",0)
		supplies_visible("ink",0)
	check(book.sanshi.complete() and book.sanshi.charms == 0 and not book.knots_untied(),"Other knots remain")
	game.restart()
	await settle()
	check(book.sanshi.cleared.count(true) == 0 and not book.archive.has("fu_recipe"),"New game restores the bindings")
	supplies_visible("paper",0)
	supplies_visible("ink",0)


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

extends "res://tests/catacombs.gd"
## The altar scene and key chain have their own tests. Start from the
## covenant, then use the pages, shrine, east workbench and cistern.
const Plan := preload("res://scripts/storage_plan.gd")
var interrupted := "user://winch-%s.json" % Time.get_ticks_usec()


func settle() -> void:
	await ticks(5)
	await process_frame
	await process_frame


func aim(at: Vector3, point: Vector3, expected: String) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await settle()
	var toward: Vector3 = point-game.eyes.global_position
	game.player.rotation.y = atan2(-toward.x,-toward.z)
	game.eyes.rotation.x = atan2(toward.y,Vector2(toward.x,toward.z).length())
	await settle()
	check(game.focus_kind == expected, "Aim at %s, got %s" % [expected,game.focus_kind])


func page(id: String, offset: Vector3 = Vector3.BACK) -> void:
	var paper: MeshInstance3D = game.papers._pages[id]
	check(paper.visible, "Reveal " + id)
	await aim(paper.global_position+offset,paper.global_position,"document")
	check(game.focus_paper == id,"Select the page " + id)
	await press(KEY_E)
	await settle()
	check(game.mode == "documents" and game.document_id == id,"Read " + id)
	check(game.book.archive.has(id) and not game.book.archive.unread(id) and not paper.visible,
			"File and remove " + id)
	if game.mode != "walk":
		await press(KEY_ESCAPE)
		await settle()


func action(command: String, index := -1) -> void:
	# Only use commands exposed by the active menu.
	for hit in game.hud.hits:
		if hit.action == command and hit.index == index:
			game.hud._action(command,index)
			await settle()
			return
	check(false,"Missing control %s / %d in %s" % [command,index,game.mode])


func seal(id: String) -> void:
	var menu = game.hud.shrine_menu
	for i in menu.items.size():
		if menu.items[i].id == id:
			await action("rite_item",i)
			await action("rite_prayer",0)
			for point in 4:
				await action("rite_point",point)
			await action("rite_confirm")
			check(game.book.rites.marks.get(id,[]) == ["lord"],"Consecrate " + id)
			return
	check(false,"Missing offering " + id)


func prepare(book: Ledger) -> void:
	check(book.accept_covenant(),"Complete the altar encounter")
	game.papers.refresh()
	check(book.archive.discover("nile_cotton"),"Take the altar page")
	game.papers.take("nile_cotton")
	game.read_document("nile_cotton")
	game.papers.refresh()
	for step in Plan.ORDER.size():
		check(book.claim_key(Plan.KEYS[step]) and book.set_door(Plan.ORDER[step],true),"Open lock %d" % step)
	game.doors.reset()
	check(book.claim_find(0) and book.sell_find(0) == 45,"Fund the purchases")
	check(book.claim_find(game.catacombs._key),"Enter by either mausoleum")
	await aim(Vector3(-14.15,.03,9.45),game.warden.global_position,"warden")
	await press(KEY_E)
	await settle()
	await action("pouch")
	await action("buy_cotton")
	for i in range(1,4):
		await action("buy_supply",i)
	check(book.nile.cotton and book.gold == 45-15-book.nile.COTTON_PRICE,"Buy cotton, oil, rock salt and sidr")
	game.open("walk")
	await settle()
	await page("nile_oil")
	await page("nile_water")
	await page("nile_funeral",Vector3.RIGHT)
	await aim(Vector3(14,.04,-25.6),game.FONT_RIM,"font")
	await press(KEY_E)
	check(book.nile.water and not book.rites.marks.has("water"),"Draw plain water from the font")


func shrine(book: Ledger) -> void:
	await aim(Vector3(-21.3,.87,9),game.courtyard.SHRINE,"shrine")
	await press(KEY_E)
	await settle()
	check(game.mode == "shrine","Open the shrine")
	for id in ["supply:rock_salt:1","supply:sidr:1","water"]:
		await seal(id)
	check(book.nile.water and book.rites.ward_flasks() == 0,"Only the three ingredients have been blessed")
	await press(KEY_ESCAPE)
	await settle()
	check(game.mode == "walk","Leave the shrine")


func workbench(book: Ledger) -> void:
	await aim(game.workbench.approach(),game.workbench.point(),"bench")
	await press(KEY_E)
	await settle()
	check(game.mode == "bench" and not book.restore.unlocked,"Visit a fresh workbench")
	var before := book.gold
	await action("recipes")
	check(game.mode == "recipes","Open the recipes without buying restoration tools")
	for recipe in ["oil","water"]:
		await action("recipe_" + recipe)
		var target := "bowl" if recipe == "water" else "supply:olive_oil:1"
		check(game.mode == "bless" and game.hud.shrine_menu.items.size() == 1,
				"Offer the recipe result alone for " + recipe)
		if recipe == "water":
			check(book.nile.mixed and not book.rites.marks.has("bowl"),"Mixture needs a final blessing")
		await seal(target)
		await press(KEY_ESCAPE)
		await settle()
		check(game.mode == "recipes","Leave the blessing and return to recipes")
	check(not book.restore.unlocked and book.gold == before,"Both recipes are free of the restoration fee")
	await press(KEY_ESCAPE)
	await settle()
	check(game.mode == "bench","Return to the workbench")
	await press(KEY_ESCAPE)
	await settle()
	check(game.mode == "walk","Leave the workbench")
	await press(KEY_I)
	await settle()
	check(game.mode == "field_kit","Open the field kit")
	await action("anoint")
	await action("ears")
	check(book.nile.ears and book.rites.ward_flasks() == 0,"Use one sealed flask to protect both ears")
	await press(KEY_ESCAPE)
	await settle()


func cistern(book: Ledger) -> void:
	var encounter = game.naddaha
	game.player.position = Vector3(8.5,.03,35.45)
	game.player.rotation.y = PI
	game.eyes.rotation.x = 0.
	await ticks(8)
	await press(KEY_E,55)
	check(game.catacombs.inside(),"Take the eastern stair")
	if not game.catacombs.inside():
		return
	await aim(Vector3(21.45,-12.96,48),encounter.DRAIN,"drain")
	await press(KEY_E)
	check(not book.nile.drained,"The drain resists before purification")
	await aim(Vector3(19.2,-12.96,48),encounter.POUR,"pour")
	await press(KEY_E)
	check(book.nile.purified and not book.rites.marks.has("bowl"),"Pour the sealed bowl")
	await aim(Vector3(21.45,-12.96,48),encounter.DRAIN,"drain")
	await press(KEY_E)
	check(book.nile.drained,"Open the drain")
	await ticks(165)
	await aim(Vector3(20.24,-12.96,48),encounter.HAUL,"haul")
	await press(KEY_E)
	check(book.nile.hauling,"Haul the body up")
	check(DirAccess.copy_absolute(ProjectSettings.globalize_path(slot),ProjectSettings.globalize_path(interrupted)) == OK,"Keep an interrupted save")
	await press(KEY_Q)
	check(book.nile.drained and not book.nile.hauling and game.focus_kind == "haul","Recover a dropped bag")
	await press(KEY_E,105)
	check(book.nile.hauling and encounter._bag.visible,"Recover the bag at the winch")
	if failures:
		return
	# Walk the full route while laden, including the north arcade and
	# the narrow strip between the chapel pews and the east of the bier.
	await walk(10.6,47.5)
	await walk(2.,47.5)
	await walk(2.,56.8)
	await walk(0.,56.8)
	await aim(game.player.position,encounter.FUNERAL,"lay")
	await press(KEY_E)
	check(book.nile.hauled,"Lay the body on the bier")


func funeral(book: Ledger) -> void:
	var encounter = game.naddaha
	await aim(Vector3(0,-12.96,56.8),encounter.FUNERAL,"funeral")
	key(KEY_E,true)
	await ticks(50)
	check(encounter._rite > 0 and not book.nile.released,"Begin Ruqyah")
	key(KEY_E,false)
	await ticks(3)
	check(encounter._rite == 0 and not book.nile.released,"Losing the hold cancels the rites")
	key(KEY_E,true)
	await ticks(165)
	key(KEY_E,false)
	check(book.nile.released and encounter._spirit.visible,"Lift the binding")
	await ticks(250)
	check(not encounter._bag.visible and not encounter._spirit.visible and encounter.focus().is_empty(),
			"The apparition and shroud leave the chapel")
	var saved := Ledger.new(slot)
	check(saved.load_game() and saved.nile.released and saved.nile.ears and saved.archive.collected().size() == 4,
			"Save the release, equipment and four pages")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await settle()
	await prepare(game.book)
	if not failures:
		await shrine(game.book)
	if not failures:
		await workbench(game.book)
	if not failures:
		await cistern(game.book)
	if not failures:
		await funeral(game.book)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if FileAccess.file_exists(interrupted):
		game = Scene.instantiate()
		game.save_path = interrupted
		root.add_child(game)
		game.open("walk")
		await settle()
		check(game.book.nile.drained and not game.book.nile.hauling and not game.book.nile.hauled, "An interrupted load returns to the winch")
		check(game.book.informed("haul") and game.book.nile.ears, "Keep the haul instructions and anointed cotton")
		await aim(Vector3(-21.3,.87,9),game.courtyard.SHRINE,"shrine")
		await press(KEY_E)
		check(game.mode == "shrine","Hands free on return to the office")
		game.queue_free()
		await process_frame
		DirAccess.remove_absolute(ProjectSettings.globalize_path(interrupted))
	if not failures:
		print("PASS | Four pages, shrine, both workbench recipes, cotton, cistern, loaded walk and Ruqyah")
	quit(1 if failures else 0)

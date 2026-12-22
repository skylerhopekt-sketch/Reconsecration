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
			var expected := ["lord"]
			if game.mode == "bless":
				var required: String = game.recipe_prayer()
				expected.append(required)
				check(menu.chosen == [required], "The matching prayer comes with " + id)
				check(not game.consecrate(id,["lord"]),"Reject a recipe without its own prayer")
				await action("rite_prayer",game.book.rites.known.find(required))
				check(menu.chosen == [required], "The recipe keeps its prayer")
			await action("rite_prayer",0)
			for point in 4:
				await action("rite_point",point)
			await action("rite_confirm")
			check(game.book.rites.marks.get(id,[]) == expected,"Consecrate " + id)
			return
	check(false,"Missing offering " + id)


func read_prayers(book: Ledger) -> void:
	var reader = game.hud.reader
	check(book.rites.known == ["lord","oil_blessing","water_blessing","ruqyah"],"Each page teaches its own prayer")
	check(reader.paper_pages() == 4 and reader.section_pages.size() == 4,"One sheet per section")
	for section: Dictionary in reader.section_pages:
		check(section.height <= reader.VERSE_HEIGHT,"All verses fit on " + section.heading)
	check("\n\n".join(reader.lines) == book.archive.find("nile_funeral").body,"Preserve all verses in order")
	await press(KEY_P)
	await settle()
	for id in ["oil_blessing","water_blessing","ruqyah"]:
		await action("rite_read",book.rites.known.find(id))
	await action("ruqyah_text",3)
	check(game.mode == "documents" and reader.paper_page == 3, "Open Al-Mu'awwidhat from the prayer book")
	await press(KEY_LEFT)
	await settle()
	check(reader.paper_page == 2,"Turn back to Surah Al-Baqarah")
	game.open("walk")
	await settle()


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
	check(book.buy_lantern(),"Buy the lantern before the descent")
	game._sync_gear()
	await aim(Vector3(-14.15,.03,9.45),game.warden.global_position,"warden")
	await press(KEY_E)
	await settle()
	await action("pouch")
	await action("buy_cotton")
	for i in range(1,4):
		await action("buy_supply",i)
	await action("buy_supply",1)
	check(book.nile.cotton and book.rites.count("olive_oil") == 2 and book.gold == 5,
			"Forty gold covers cotton, lantern, two flasks, rock salt and sidr")
	game.open("walk")
	await settle()
	await aim(game.workbench.approach(),game.workbench.point(),"bench")
	await press(KEY_E)
	await settle()
	await action("recipes")
	check(game.mode == "recipes" and game.hud.bench_menu._found(book).is_empty(),"Visit the empty Recipes tab")
	for hit in game.hud.hits:
		check(hit.action not in ["recipe_oil","recipe_water"],"Only found recipes can be used")
	game.open("walk")
	await settle()
	await page("nile_oil")
	check(game.hud.reader.paper_pages() == 1 and book.rites.known.has("oil_blessing") and not book.rites.known.has("water_blessing"), "File the oil prayer alone")
	check(game.hud.bench_menu._found(book) == ["oil"],"The tab shows only the recovered oil recipe")
	await page("nile_water")
	check(game.hud.bench_menu._found(book) == ["oil","water"],"Both recipes have now been found")
	check(game.hud.reader.paper_pages() == 1,"Keep water instructions on the prayer sheet")
	await page("nile_funeral",Vector3.RIGHT)
	await read_prayers(book)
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
	var flask := 0
	for recipe in ["oil","oil","water"]:
		await action("recipe_" + recipe)
		if recipe == "oil":
			flask += 1
		var target := "bowl" if recipe == "water" else "supply:olive_oil:%d" % flask
		check(game.mode == "bless" and game.hud.shrine_menu.items.size() == 1,
				"Offer the recipe result alone for " + recipe)
		if recipe == "water":
			check(book.nile.mixed and not book.rites.marks.has("bowl"),"Mixture needs a final blessing")
			await press(KEY_ESCAPE)
			await settle()
			await action("recipe_water")
			check(book.rites.count("rock_salt") == 0 and game.mode == "bless","Resume the same bowl without spending more salt")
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
	check(book.rites.ward_flasks() == 2, "Two consecrated flasks before anointing")
	await action("anoint")
	await action("ears")
	check(book.nile.ears and book.rites.ward_flasks() == 1,"Protect both ears and reserve one flask for the ward")
	await press(KEY_ESCAPE)
	await settle()


func cistern(book: Ledger) -> void:
	var encounter = game.naddaha
	await press(KEY_G)
	check(book.ward_lit and book.rites.burned == 1 and book.rites.ward_fuel > 239.0
			and book.rites.count("olive_oil") == 0,"Light one full four-minute ward at the east gate")
	game.player.position = Vector3(8.5,.03,35.45)
	game.player.rotation.y = PI
	game.eyes.rotation.x = 0.
	await ticks(8)
	await press(KEY_E,55)
	check(game.catacombs.inside(),"Take the eastern stair")
	if not game.catacombs.inside():
		return
	await walk(8.5,47.1)
	await walk(20.2,47.1)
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
	check(book.nile.hauled and book.ward_lit,"Lay the body on the bier with the ward still burning")


func funeral(book: Ledger) -> void:
	var encounter = game.naddaha
	await aim(Vector3(0,-12.96,56.8),encounter.FUNERAL,"funeral")
	key(KEY_E,true)
	await ticks(50)
	check(encounter._rite > 0 and not book.nile.released,"Begin Ruqyah")
	key(KEY_E,false)
	await ticks(3)
	check(encounter._rite == 0 and not book.nile.released and encounter.farewell().is_empty(),"Losing the hold cancels the rites and the farewell")
	key(KEY_E,true)
	await ticks(165)
	key(KEY_E,false)
	check(book.nile.released and encounter._seals[0].visible and book.ward_lit,"Lift the binding within the ward")
	var line: Dictionary = encounter.farewell()
	check(line.get("speaker","") == "Elder Denis Fague" and line.get("text","") == "I release you, El Naddaha. Return home to the Nile, and seek balance.",
			"Fague releases El Naddaha after Ruqyah")
	await ticks(360)
	check(encounter.farewell().is_empty() and not book.funeral_rites(),"The farewell ends with the apparition and cannot repeat")
	check(not encounter._bag.visible and not encounter._spirit.visible and encounter.focus().is_empty(),
			"The apparition and shroud leave the chapel")
	await walk(2.,56.8)
	await walk(2.,47.5)
	await walk(8.5,47.1)
	await walk(8.5,37.42)
	await press(KEY_E,55)
	check(not game.catacombs.inside() and book.ward_lit and book.rites.ward_fuel > 0.0
			and book.rites.burned == 1 and book.nile.ears,"One flask covers the descent, rites and return")
	print("Ruqyah route · %.1f of 240 seconds burned" % (240.0 - book.rites.ward_fuel))
	var saved := Ledger.new(slot)
	check(saved.load_game() and saved.nile.released and saved.nile.ears and saved.archive.collected().size() == 4,
			"Save the release, equipment and four pages")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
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

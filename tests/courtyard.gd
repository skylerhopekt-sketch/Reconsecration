extends SceneTree
## End-to-end checks with the actual camera, grid, controller and save file.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var slot := "user://courtyard-%s.json" % Time.get_ticks_usec()
var game
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(valid: bool, reason: String) -> void:
	if not valid:
		push_error(reason)
		errors += 1


func settle() -> void:
	for i in 5:
		await physics_frame
	await process_frame
	await process_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)
	await settle()


func aim(at: Vector3, point: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await settle()
	var delta: Vector3 = point-game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x,-delta.z)
	game.eyes.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())
	await settle()


func test_letter(book: Ledger) -> void:
	const ID := "dane_letter"
	var letter: Dictionary = book.archive.find(ID)
	var paper: MeshInstance3D = game.papers._pages[ID]
	check(letter.kind == "letter" and not book.archive.has(ID),"Dane’s letter starts in the trailer")
	check(game.eyes.is_position_in_frustum(paper.global_position),"The letter is visible from the starting view")
	await aim(game.player.position,paper.global_position)
	check(game.focus_paper == ID and game.focus_kind == "document","Read the sealed letter from the starting spot")
	await key(KEY_E)
	check(game.mode == "documents" and game.discovery_id == ID,"E opens the letter")
	check(game.hud.reader._body == letter.body and letter.body.begins_with("Elder Denis Fague,")
		and letter.body.ends_with("President Aguilar Dane,\n\nProphet Emperor"),"Show the complete signed letter")
	await key(KEY_ESCAPE)
	check(game.mode == "walk" and not paper.visible and book.cargo.is_empty(),"File the letter outside the bag")
	await key(KEY_J)
	check(game.mode == "documents" and game.discovery_id.is_empty() and game.hud.reader.record_id == ID,"Reread the letter in the journal")
	await key(KEY_ESCAPE)
	var saved := Ledger.new(slot)
	check(saved.load_game() and saved.archive.has(ID) and not saved.archive.unread(ID),"Keep the filed letter after reload")


func test_morning(book: Ledger) -> void:
	check(game.area == 11 and game.player.is_on_floor() and game.plan().distance_to(Vector2(-21.35,-9)) < .1,"Start on trailer deck")
	check(game.warden_plan() == Vector2(0,-9),"Warden halfway between the temple and graveyard gate")
	check(game.moon.light_energy < .02 and game.sky_world.ambient_light_energy < .02,"Night before the first dawn")
	await test_letter(book)
	await aim(Vector3(-21.35,.87,12.48),game.courtyard.BED)
	check(game.focus_kind == "bed","Bed is reachable")
	await key(KEY_E)
	check(book.hours.clock() == "07:00" and game.moon.light_energy > 1 and game.player.is_on_floor(),"Wake on the deck in daylight")
	check(not game.olive.fruit(0).visible and not game.olive._green[0].visible,"The bound olive tree is bare")
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	game.olive.refresh()
	for i in game.olive.TIPS.size():
		await aim(game.olive.approach(i),game.olive.point(i))
		check(game.focus_kind == "olive" and game.focus_index == i,"Reach branch %d" % i)
		await key(KEY_E)
		check(book.rites.count("olive") == i+1 and not game.olive.fruit(i).visible,"Harvest one olive per branch")
		await key(KEY_E)
		check(book.rites.count("olive") == i+1,"No repeat on a bud")
	await aim(Vector3(-21.35,.87,5.85),game.courtyard.PRESS)
	check(game.focus_kind == "press","Reach olive press")
	await key(KEY_E)
	check(book.rites.count("olive") == 3 and book.rites.count("olive_oil") == 1,"Press three olives")
	for i in game.devotionals.SITES.size():
		var site: Array = game.devotionals.SITES[i]
		var p: Vector3 = site[2]
		if p.y < 0:
			continue # The submerged site requires a separate crypt traversal.
		game.level = 1 if p.y > 5 else 0
		await aim(p+Vector3(0,0,.7),p)
		check(game.focus_kind == "devotional","Reach %s at %s, got %s" % [site[1],p,game.focus_kind])
		await key(KEY_E)
		check(not game.devotionals.models[i].visible, "Collected %s" % site[1])
	game.level = 0
	check(book.rites.known.size() == 4 and book.rites.count("rock_salt") and book.rites.count("sidr"),"Journal and pouch")


func test_warden(book: Ledger) -> void:
	check(book.claim_find(0) and book.sell_find(0) == 45,"Fund the visit")
	var center: Vector3 = game.warden.global_position
	for approach: Vector3 in [Vector3(-16,.03,9),Vector3(0,.03,1.8),Vector3(0,.03,18.6)]:
		await aim(approach,center)
		check(game.warden.is_visible_in_tree() and game._visible_from_here(center),"Clear view of the Warden from %s" % approach)
	for x: float in [-1.25,0.,1.25]:
		var start := Transform3D(Basis.IDENTITY,Vector3(x,.03,1.8))
		check(not game.player.test_move(start,Vector3.BACK*16.8),"Clear passage from temple to gate at x = %s" % x)
	await aim(center + Vector3(-1.15,-1.4,.45),center)
	await key(KEY_E)
	check(game.mode == "tools","Warden opens shop in the middle of the courtyard")
	game.hud._action("buy_lantern")
	game.hud._action("pouch")
	await settle()
	check(game.mode == "pouch" and book.lantern,"Reach the supply shelf")
	var before := book.gold
	for i in range(1,4):
		game.hud._action("buy_supply",i)
	check(book.gold == before-15 and book.rites.count("olive_oil") == 2,"Purchase all three goods")
	game.open("walk")
	await settle()


func test_watch(book: Ledger) -> void:
	book.hours.time = 23
	game._sunlight()
	await aim(Vector3(-11,.03,9),Vector3(-3,1.4,9))
	var spirit: MeshInstance3D = game.spirits._watchers[0]
	spirit.position = Vector3(-8,1.4,9)
	game.spirits.tick(.016,0.0)
	check(spirit.visible and not game.spirits.protects(spirit.position),"Ordinary flame offers no ward")
	game._flame(1)
	var ordinary: Vector2 = Vector2(game.lamp.light_energy,game.lantern_glow.light_energy)
	await key(KEY_G)
	check(not book.ward_lit and book.lantern_lit,"Plain oil cannot fuel a ward")
	check(book.consecrate("supply:olive_oil:1",["lord","light"]),"Seal one flask")
	await key(KEY_G)
	game._flame(1)
	check(book.ward_lit and not book.lantern_lit and book.rites.count("olive_oil") == 1,"One flask in use")
	check(Vector2(game.lamp.light_energy,game.lantern_glow.light_energy).is_equal_approx(ordinary*.5),"Exactly half of both energies")
	var lamp: SpotLight3D = game.lamp
	check(game.spirits.protects(lamp.to_global(Vector3.FORWARD*10)),"Far beam protects")
	check(game.spirits.protects(lamp.to_global(Vector3.BACK*3)),"Rear halo protects")
	check(not game.spirits.protects(lamp.to_global(Vector3.BACK*8)),"Beyond glow behind")
	check(not game.spirits.protects(lamp.to_global(Vector3.FORWARD*14)),"Beyond beam ahead")
	check(not spirit.visible,"Ward clears a spirit already near the player")
	var ordinary_left := book.hours.oil
	for i in 200:
		game.spirits.tick(.05,0)
		check(not spirit.visible or not game.spirits.protects(spirit.position),"Spirit cannot cross a burning ward")
	await key(KEY_G)
	check(not game.lamp.visible and not game.gear._lantern.visible and book.hours.oil == ordinary_left,"Ward conserves regular oil")
	var remaining := book.rites.ward_fuel
	await key(KEY_G)
	check(book.ward_lit and game.gear._lantern.visible and book.rites.burned == 1 and book.rites.ward_fuel < remaining,"Resume the same flask")
	var snapshot := Ledger.new(slot)
	check(snapshot.load_game() and snapshot.ward_lit and snapshot.rites.known == book.rites.known,"Reload protection and discoveries")
	book.rites.ward_fuel = .001
	await settle()
	check(not book.ward_lit and not game.lamp.visible and not game.gear._lantern.visible and not game.spirits.protects(game.eyes.global_position),"No protection after burnout")
	game.restart()
	await settle()
	check(book.rites.known == ["lord"] and not game.olive.fruit(0).visible and game.devotionals.models[0].visible,"Clean restart")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await settle()
	await test_morning(game.book)
	await test_warden(game.book)
	await test_watch(game.book)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not errors:
		print("PASS | Office, President Dane’s letter, journal reload, morning, olives, prayer discoveries, Warden purchases, lantern and spirit exclusion")
	quit(1 if errors else 0)

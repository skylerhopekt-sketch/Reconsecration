extends "res://tests/catacombs.gd"
## Approach on foot under a ward, douse it, read every line, then return
## to the altar with both possible saves (before and after pickup).


func approach() -> void:
	game.player.position = Vector3(0,.036,-23.5)
	game.player.rotation.y = 0.
	game.eyes.rotation.x = .16
	await ticks(9)


func recreate() -> void:
	if game:
		game.queue_free()
		await process_frame
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(8)


func run() -> void:
	await recreate()
	var scene = game.coyote
	check(scene.lines.size() == 9 and scene._parts.size() >= 8,"Coyote and the nine lines load")
	check(not game.papers._pages.nile_cotton.visible and not game.papers._pages.nile_water.visible,"No page before the bargain")
	var book: Ledger = game.book
	check(book.claim_find(0) and book.sell_find(0)>0 and book.buy_lantern(),"Equip the lantern")
	check(book.buy_supply("olive_oil") and book.consecrate("supply:olive_oil:1",["lord"]),"Ready the ward")
	await press(KEY_G)
	await approach()
	check(game.mode == "walk" and not scene.visible,"A ward blocks the spirit at the altar")
	await press(KEY_G,10)
	check(game.mode == "coyote" and scene.visible and scene.camera.current and scene.line == 0,"Approach triggers the shot without pressing E")
	var stopped: Vector3 = game.player.position
	await press(KEY_TAB)
	await press(KEY_I)
	await press(KEY_M)
	check(game.mode == "coyote" and game.player.position == stopped,"Menus and movement wait for the scene")
	await press(KEY_SPACE)
	await press(KEY_LEFT)
	check(scene.line == 0,"Review the previous line")
	for i in 9:
		check(scene.line == i and scene.lines[i].speaker == ("Coyote" if i%2 else "Elder Denis Fague"),"Speaker %d" % i)
		check(not book.nile.covenant and not game.papers._pages.nile_cotton.visible,"Agreement and page wait through line %d" % i)
		await press(KEY_E)
	await ticks(196)
	check(book.nile.covenant and game.mode == "walk" and game.eyes.current and not scene.visible,"Spirit departs and camera returns")
	check(game.papers._pages.nile_cotton.visible and not book.informed("cotton"),"Read the page separately from the pact")
	await recreate()
	await approach()
	check(game.mode == "walk" and not game.coyote.visible,"No replay when the page is still on the altar")
	game.player.position = Vector3(0,.03,-25.33)
	game.eyes.rotation.x = -.093
	await ticks(8)
	check(game.focus_paper == "nile_cotton" and game.focus_kind == "document","Page reachable on the ivory slab")
	await press(KEY_E)
	check(game.mode == "documents" and game.document_id == "nile_cotton" and game.book.informed("cotton"),"Read El Naddaha")
	await process_frame
	await process_frame
	var body: String = game.book.archive.find("nile_cotton").body
	check(body.begins_with("Water Jinn.") and body.ends_with("Locate object or victim. Perform Ruqyah."),"Author’s complete dossier")
	var reader = game.hud.reader
	check(reader._body == body and reader.lines.has("Procedure:"),"The discovery screen displays the original procedure")
	print("El Naddaha manuscript | %d sheets | %d lines" % [reader.paper_pages(),reader.lines.size()])
	check(game.papers._pages.nile_water.visible and game.papers._pages.nile_oil.visible and game.papers._pages.nile_funeral.visible,"Discovery reveals the first search")
	await press(KEY_ESCAPE)
	await press(KEY_J)
	await process_frame
	await process_frame
	check(game.discovery_id.is_empty() and game.mode == "documents" and reader._body == body,"Return to the full manuscript in the journal")
	await recreate()
	await approach()
	check(game.mode == "walk" and game.book.informed("cotton") and not game.papers._pages.has("nile_cotton"),"No duplicate after pickup")
	game.restart()
	await approach()
	check(game.mode == "coyote" and not game.book.nile.covenant,"Restart brings Coyote back")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Sanctuary, pact, camera, altar page and two reloads")
	quit(1 if failures else 0)

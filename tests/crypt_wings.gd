extends "res://tests/catacombs.gd"
## Walk all four openings, the transverse bone aisle and both sides of
## the cistern, starting and finishing at the mausoleum grilles.
const Plan := preload("res://scripts/crypt_plan.gd")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	var crypt = game.catacombs
	for i in Plan.SITES.size():
		var point: Vector2 = Plan.SITES[i] + Vector2.UP * Plan.OFFSET
		check(Plan.clear(point) and Plan.zone(point) == floori(i/6.), "Clear deposit %d" % i)
	check(not Plan.clear(Vector2(20.2,-133.75)), "No debris inside the cistern")
	check(not Plan.clear(Vector2(-15.85,-131.)), "No debris inside the reliquaries")
	check(game.book.claim_find(crypt._key) and game.book.sell_find(crypt._key) > 0, "Fund a protected descent")
	check(light_ward(game), "Light the ward before approaching the stairs")
	game.player.position = Vector3(-8.5,.03,35.45)
	game.player.rotation.y = PI
	await ticks(8)
	await press(KEY_E,55)
	check(crypt.inside(),"Enter west stair")
	if crypt.inside():
		await walk(-8.5,47.12)
		await walk(-28.35,47.12)
		check(crypt.room_name() == "Ossuary","Ossuary label")
		await walk(-28.35,54.)
		await walk(-20.2,54.)
		await press(KEY_M)
		check(game.mode == "map","Map in ossuary")
		await process_frame
		await press(KEY_ESCAPE)
		await walk(-20.2,60.64)
		await walk(0.,60.64)
		check(crypt.room_name() == "South arcade","Central connection")
		await walk(28.5,60.64)
		await walk(28.5,47.12)
		check(crypt.room_name() == "Cistern","Cistern label")
		await walk(24.2,47.12)
		await walk(24.2,60.64)
		await walk(16.12,60.64)
		await walk(16.12,47.12)
		await walk(8.5,47.12)
		await walk(8.5,37.42)
		check(crypt.focus() == 1,"Return east stair")
		await press(KEY_E,55)
		check(not crypt.inside(),"Leave the galleries")
		check(game.book.ward_lit and game.book.rites.burned == 1,"A single ward covers both wings")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | four wing entrances, ossuary crossing, cistern circuit and return via east stair")
	quit(1 if failures else 0)

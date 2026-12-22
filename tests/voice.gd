extends "res://tests/catacombs.gd"
## Real world, gear, ward, input and motion. The scripted walk starts on
## the east stair and ends with a safe return to the player’s trailer.


func _prepare(book: Ledger) -> void:
	check(book.claim_find(0) and book.sell_find(0) == 45, "Income for both flasks and the lantern")
	check(book.claim_find(game.catacombs._key), "Keep the key in the journal")
	check(book.buy_lantern(), "Light the ordinary lantern")
	check(book.accept_covenant() and book.archive.discover("nile_cotton") and not book.buy_cotton(),
			"Filing the dossier alone leaves the cotton locked")
	book.read_page("nile_cotton")
	check(book.buy_cotton(), "Learn to buy cotton")
	check(book.archive.discover("nile_oil"), "Collect the oil recipe")
	for i in 2:
		check(book.buy_supply("olive_oil"), "Buy flask %d" % (i+1))
		check(book.consecrate("supply:olive_oil:%d" % (i+1), ["lord"]), "Bless flask %d" % (i+1))
	check(not book.anoint_cotton() and book.rites.ward_flasks() == 2, "The oil recipe must be read")
	book.read_page("nile_oil")
	check(book.anoint_cotton() and book.rites.ward_flasks() == 1, "Prepare both defenses")
	game._sync_gear()


func _listen() -> void:
	var voice = game.naddaha
	await walk(8.5,47.1)
	await walk(20.2,47.1)
	# Face away so the distant figure can stand outside the cone. Her voice
	# crosses the rim even while the chapel spirits are held at bay.
	game.player.rotation.y = 0.
	game.eyes.rotation.x = -.15
	await ticks(24)
	check(game.book.ward_lit and voice._spirit.visible and voice._exposure > 0. and not voice.compelled(),
			"The singer appears beyond the ward")
	check(not voice.striking() and not voice._face.visible and not voice._overlay.visible,
			"The song has no warning banner or premature attack")
	check(voice._song.stream is AudioStreamWAV and voice._song.stream.get_length() >= 5., "Generated song is loaded")
	await walk(20.2,46.05)
	check(voice._exposure == 0. and not voice._song.playing, "Retreat breaks the call")

	await walk(20.2,47.5)
	await ticks(8)
	check(game.book.ward_lit and not voice._spirit.visible, "The ward excludes El Naddaha from the beam")
	var start: float = game.player.position.z
	await ticks(434)
	check(voice.compelled() and game.player.position.z > start+.2, "The voice carries through the light and pulls toward the rail")
	await press(KEY_I)
	check(game.mode == "pouch", "Reach ear protection during the pull")
	game.hud._action("ears")
	await press(KEY_I)
	check(game.book.nile.ears and game.mode == "walk", "Equip the anointed pair during the pull")
	await ticks(15)
	var stopped: Vector3 = game.player.position
	await ticks(460)
	check(not voice.compelled() and not voice._song.playing and voice._plunge == 0., "Cotton breaks the spell")
	check(game.catacombs.inside() and stopped.distance_to(game.player.position) < .05, "Safe at the rail")
	check(game.book.ward_lit and game.book.rites.burned == 1, "The same ward protects the whole visit")

	var gold: int = game.book.gold
	check(game.book.toggle_ears(), "Remove ear protection")
	game.muted = true
	for step in 650:
		await physics_frame
		if voice._plunge > 1.45:
			break
	check(voice._plunge > 1.45 and voice.compelled(), "Muting sound preserves the visible danger")
	game.eyes.position = game._eye_mount
	voice.apply_camera()
	check(game.eyes.global_position.z > 49.4 and game.player.position.z < 49.4, "Camera crosses the rim while feet remain on safe stone")
	check(not voice.striking() and game.scare.last.is_empty(), "The falling player can still use cotton")
	for step in 85:
		await physics_frame
		if voice._hit:
			break
	check(voice.striking() and game.scare.last == "naddaha" and not voice._song.playing,
			"The singer strikes at the end of the fall even with sound muted")
	if voice.striking():
		check(voice._camera.current and not game.eyes.visible and not voice._overlay.visible,
				"The underwater view takes over without a blackout")
		game.eyes.rotation.x = 1.26
		game.player.rotation.y += PI
		await press(KEY_I)
		await ticks(15)
		check(voice.striking() and game.mode == "walk" and voice._face.is_visible_in_tree(),
				"Hold the close-up for at least 300 ms after impact")
		if voice.striking():
			var gaze: Vector3 = voice._camera.to_local(voice._face.to_global(Vector3(0,.012,.08)))
			check(absf(gaze.x) < .02 and absf(gaze.y) < .07 and gaze.z > -.34 and gaze.z < -.18,
					"The singer fills the frame regardless of the original view")
	await ticks(120)
	check(not game.catacombs.inside() and game.player.position.distance_to(game.START) < .1, "Drowning returns to the trailer")
	check(game.eyes.environment == game.sky_world and game.eyes.position.distance_to(game._eye_mount) < .01, "Camera and sky restored")
	check(not voice.compelled() and not voice.visible and not voice._song.playing and not voice.striking()
			and game.eyes.current and game.eyes.visible and game.scare.last.is_empty(), "No voice or apparition follows home")
	check(game.book.gold == gold and game.book.lantern and game.book.nile.anointed and game.catacombs.unlocked(), "The key, gold and gear survive")
	var resumed := Ledger.new(slot)
	check(resumed.load_game() and resumed.nile.anointed and resumed.gold == gold, "The surviving equipment reloads")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	_prepare(game.book)
	await press(KEY_G)
	check(game.book.ward_lit and game.book.rites.ward_flasks() == 0, "The second flask lights the ward")
	game.player.position = Vector3(8.5,.03,35.45)
	game.player.rotation.y = PI
	game.eyes.rotation.x = 0.
	await ticks(8)
	await press(KEY_E,55)
	check(game.catacombs.inside(), "Enter the east gate")
	if game.catacombs.inside():
		await _listen()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Song, retreat, ward boundary, cotton rescue, submersion and return")
	quit(1 if failures else 0)

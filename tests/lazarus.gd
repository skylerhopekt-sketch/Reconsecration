extends "res://tests/firepit.gd"
## Approach both sides of each tomb. Fork the last visit to test the
## missing prayer and the missing candle independently under a lit ward.


func enter_game() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await settle()


func provisions(book: Ledger) -> void:
	await supplies(book)
	await kindle(book)
	await intercession(book)
	check(not book.take_taper(0) and not book.pray_lazarus(), "Read the Council Room letter before the vigil")
	check(book.candle_limit() == Ledger.WHITE_CANDLE_LIMIT, "Original stock before reading the letter")
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	legacy.erase("lazarus")
	var old_drop := Vector2(-29.64,-53.74-Ledger.CryptPlan.OFFSET)
	legacy.poses.append([0,0,old_drop.x,old_drop.y,.1])
	var old := Ledger.new(slot)
	check(old._restore(legacy) and old.lazarus.tapers == [0, 0, 0, 0] and old.pyre.active,
		"An earlier save keeps the blessed fire and starts with an untouched vigil")
	check(not Ledger.CryptPlan.clear(old_drop) and old.poses.has(Vector2i.ZERO)
		and old.poses[Vector2i.ZERO].x > -29., "Move older drops out of the new marble bed")
	await page("lazarus", Vector3(0, -.751, 1.25))
	check(book.knows_lazarus() and book.candle_limit() == Ledger.WHITE_CANDLE_LIMIT + 4,
		"Reading the letter makes room for four more white candles")
	var stock: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	stock.gold -= Ledger.WHITE_CANDLE_LIMIT - stock.white_candles
	stock.white_candles = Ledger.WHITE_CANDLE_LIMIT
	check(old._restore(stock) and old.can_buy_white_candle(), "A full earlier order leaves room for the vigil")
	stock.gold -= 4
	stock.white_candles += 4
	check(old._restore(stock) and not old.can_buy_white_candle(), "Stop at exactly 45 white candles")
	var index: int = game.catacombs._key
	check(book.claim_find(index) and book.sell_find(index) > 0, "Trade the catacombs key")
	await aim(game.warden.global_position + Vector3(-1.15, -1.4, .45), game.warden.global_position, "warden")
	game.buy_kit()
	await press(KEY_E)
	await settle()
	await action("pouch")
	for i in 3:
		await action("buy_white_candle")
	game.open("walk")
	game.equip(Ledger.HAND)
	check(book.restore.kit and book.white_candles == 4, "Bring the wash kit and four white candles")
	check(light_ward(game), "Light a separate flask for the underground journey")


func west_gate(down: bool) -> void:
	game.player.position = Vector3(-8.5, .03, 35.45) if down else Vector3(-8.5, -9.97, 37.42)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = PI if down else 0.
	game.eyes.rotation.x = 0.
	await ticks(8)
	check(game.focus_kind == "catacombs", "Face the west grille")
	await press(KEY_E, 55)
	check(game.catacombs.inside() == down and game.book.ward_lit, "Cross the threshold under the ward")


func use_taper(i: int, inner := true) -> void:
	await aim(game.lazarus.taper_approach(i, inner), game.lazarus.taper_point(i, inner), "vigil" if inner else "")
	await press(KEY_E)


func exchange(book: Ledger) -> void:
	await west_gate(true)
	await walk(-8.5, 47.12)
	await walk(-20.2, 47.12)
	check(game.catacombs.room_name() == "Ossuary", "Enter the Ossuary through the north aisle")
	check(game.lazarus.visible and game.catacombs._hall._sockets.is_visible_in_tree(), "The report reveals the vigil")
	for i in 4:
		await use_taper(i, false)
	check(book.lazarus.tapers == [0, 0, 0, 0] and book.white_candles == 4, "Leave the outer vigil intact")
	for i in 4:
		check(not book.burn_taper(i), "The taper must reach the fire first")
		await use_taper(i)
		check(book.lazarus.tapers[i] == 1 and not book.take_taper(i) and not book.replace_taper(i),
			"Take inner taper %d once and keep its socket empty until burning" % i)
	await press(KEY_M)
	await settle()
	check(game.mode == "map", "Open the crypt map during the vigil")
	await press(KEY_ESCAPE)
	await west_gate(false)
	for i in 4:
		await at_fire()
		await action("pyre_burn")
		check(game.mode == "walk" and book.lazarus.tapers.count(2) == i + 1, "Burn one taper per visit")
	await west_gate(true)
	for i in 3:
		await use_taper(i)
		check(book.lazarus.tapers[i] == 3 and not book.replace_taper(i) and not book.burn_taper(i),
			"Each burned taper has exactly one replacement")
	check(book.white_candles == 1 and book.relit.is_empty(), "Account for the Ossuary wax separately")


func sponge(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)


func pray() -> void:
	game.equip(Ledger.HAND)
	await aim(game.lazarus.APPROACH, game.lazarus.BLOOD, "lazarus")
	await press(KEY_E)
	check(game.book.lazarus.prayed and not game.book.pray_lazarus(), "Say the Lord's Prayer once")


func fatal_wash(book: Ledger) -> void:
	var stages := book.lazarus.tapers.duplicate()
	var prayed := book.lazarus.prayed
	var wax := book.white_candles
	game.equip(Ledger.WASH)
	await aim(game.lazarus.APPROACH, game.lazarus.BLOOD, "lazarus")
	check(book.ward_lit and book.equipped == Ledger.WASH and not book.lazarus.ready() and not book.wash_lazarus(),
		"The burning ward cannot complete an unfinished vigil")
	sponge(true)
	var vigil = game.lazarus
	await ticks(9)
	check(vigil.busy() and vigil._hit and game.scare.last == "lazarus", "The first stroke triggers an immediate attack")
	if vigil.busy():
		check(vigil._camera.current and not game.eyes.visible and vigil.actor._grin.visible,
			"The attack replaces the wash view")
		game.eyes.rotation.x = -1.33
		game.player.rotation.y += PI
		await ticks(18)
		check(vigil.busy() and vigil.actor.is_visible_in_tree(), "The close-up lasts at least 300 ms")
		if vigil.busy():
			var gaze: Vector3 = vigil._camera.to_local(vigil.actor.face_frame()*Vector3(0,0,.112))
			check(absf(gaze.x) < .02 and absf(gaze.y) < .05 and gaze.z > -.26 and gaze.z < -.17,
				"The divided eyes stay in frame while both hands close in")
	await ticks(123)
	sponge(false)
	await settle()
	check(not game.catacombs.inside() and game.player.position.distance_to(game.START) < .5,
		"Premature scrubbing kills Fague and returns him to the trailer")
	check(game.eyes.current and game.eyes.visible and not vigil.busy() and game.scare.last.is_empty(),
		"The player camera returns after the attack")
	check(not book.lazarus.released and book.lazarus.tapers == stages and book.lazarus.prayed == prayed
		and book.white_candles == wax, "Keep the vigil intact on waking")
	var saved := Ledger.new(slot)
	check(saved.load_game() and not saved.lazarus.released and saved.lazarus.tapers == stages
		and saved.lazarus.prayed == prayed and saved.white_candles == wax,
		"Death preserves the prayer, wax and sockets")
	var invalid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	invalid.lazarus.released = true
	check(not saved._restore(invalid) and not saved.lazarus.released, "Reject release with an unfinished vigil")


func last_candle(book: Ledger) -> void:
	var checkpoint := Ledger.new(slot)
	check(checkpoint.load_game() and checkpoint.lazarus.tapers == [3, 3, 3, 2], "Resume with one empty socket")
	await pray()
	await fatal_wash(book)
	# Replay from the same save, this time replacing the candle before praying.
	game.queue_free()
	await process_frame
	var restored := checkpoint.save_game()
	await enter_game()
	check(restored and not game.book.lazarus.prayed and game.book.white_candles == 1, "Resume before prayer")
	await west_gate(true)
	await use_taper(3)
	check(game.book.lazarus.lit() == 4 and game.book.white_candles == 0, "Light all four white candles")
	await fatal_wash(game.book)


func release_spirit(book: Ledger) -> void:
	await west_gate(true)
	await pray()
	check(book.lazarus.ready() and not book.wash_lazarus(), "Bring the wash kit to the completed vigil")
	game.equip(Ledger.WASH)
	await aim(game.lazarus.APPROACH, game.lazarus.BLOOD, "lazarus")
	var suds: int = game.suds
	sponge(true)
	await ticks(17)
	sponge(false)
	await ticks(4)
	check(not book.lazarus.released and game.suds == suds, "An interrupted wash spends no soap")
	sponge(true)
	await ticks(300)
	sponge(false)
	await settle()
	check(game.catacombs.inside() and book.lazarus.released and game.suds == suds - 1,
		"Scrub the blood away and survive the release")
	check(not book.wash_lazarus() and not book.take_taper(0), "The completed vigil cannot be repeated")
	var saved := Ledger.new(slot)
	check(saved.load_game() and saved.lazarus.released and saved.lazarus.ready() and saved.white_candles == 0,
		"The release and four white candles survive reload")
	var duplicate: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	duplicate.white_candles = 1
	check(not saved._restore(duplicate), "A white candle cannot remain in the pouch after use")
	game.restart()
	await settle()
	check(book.lazarus.tapers == [0, 0, 0, 0] and not book.lazarus.prayed and not book.lazarus.released
		and not book.archive.has("lazarus"), "Restart restores the black tapers, the spirit and the letter")


func run() -> void:
	slot = "user://lazarus-%d.json" % Time.get_ticks_usec()
	await enter_game()
	game.book.sleep()
	game._sunlight()
	await settle()
	await provisions(game.book)
	if not failures:
		await exchange(game.book)
	if not failures:
		await last_candle(game.book)
	if not failures:
		await release_spirit(game.book)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Dimidium-Lazarus, letter, tapers, fire, prayer, fatal scrubs, release and restart")
	quit(1 if failures else 0)

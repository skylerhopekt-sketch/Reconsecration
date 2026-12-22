extends "res://tests/catacombs.gd"
## Check contact and escape separately. A clock can start a pursuit, never
## kill a runner who is still ahead of the hunter.
const COURT := Vector3(0,.03,10)


func run() -> void:
	slot = "user://pursuit-%d.json" % Time.get_ticks_usec()
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(5)
	var hunt = game.spirits
	var book: Ledger = game.book
	var initial: float = hunt.grace()
	hunt.tick(30.,0.)
	check(not hunt.striking() and hunt._exposure == 0.,"The trailer shelters Fague")
	game.player.position = COURT
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = PI
	hunt.tick(30.,1.)
	check(not hunt.striking() and hunt._exposure == 0.,"Daylight clears the paving")
	check(book.claim_find(0) and book.sell_find(0) > 0 and book.buy_lantern(),"Buy a plain lantern")
	game._sync_gear()
	hunt.tick(initial,0.)
	check(book.lantern_lit and hunt.striking(),"A plain lamp leaves Fague exposed")
	var before: float = hunt._attack.position.distance_to(COURT+Vector3.UP*1.24)
	check(before > hunt.CONTACT,"A chase starts out of reach")
	game.player.rotation.y = 0.
	key(KEY_SHIFT,true)
	key(KEY_W,true)
	await ticks(48)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	var gap: float = hunt._attack.position.distance_to(game.player.position+Vector3.UP*1.24)
	check(hunt.striking() and gap > before and game.player.position.z < 7.,"Sprinting gains ground")
	game.player.position = Vector3(0,.03,-2.)
	game.player.velocity = Vector3.ZERO
	hunt.tick(.01,0.)
	check(not hunt.striking() and hunt._exposure == 0.,"Across the Nave threshold")
	game.player.position = COURT
	hunt.tick(initial,0.)
	check(hunt.striking(),"Another pursuit")
	game.player.position = game.START
	hunt.tick(.01,0.)
	check(not hunt.striking(),"Escape through the office door")
	game.player.position = COURT
	hunt.tick(initial,0.)
	check(hunt.tick(2.,0.) and game.player.position.distance_to(game.START)<.01,"Contact kills and returns to the trailer")
	game.player.position = COURT
	check(book.buy_supply("olive_oil") and book.consecrate("supply:olive_oil:1",["lord"]),"Prepare the ward")
	hunt.tick(initial,0.)
	game.toggle_ward()
	hunt.tick(65.,0.)
	check(book.ward_lit and not hunt.striking() and hunt._exposure == 0.,"A ward interrupts pursuit")
	book.rites.ward_fuel = .01
	check(book.tick_hours(.02) and not book.ward_lit,"Burn out")
	game._sync_gear()
	hunt.tick(initial,0.)
	check(hunt.striking(),"The hunter can return")
	var crypt = game.catacombs
	crypt._gate = 1
	crypt._cross()
	crypt._gate = -1
	hunt.tick(.01,1.)
	check(not hunt.striking() and hunt._exposure < .02,"Crossing the mausoleum breaks pursuit")
	game.player.position = Vector3(8.5,-12.98,47.1)
	hunt.tick(initial,1.)
	check(hunt.striking(),"Even at noon the crypt is haunted")
	check(hunt.tick(2.,1.) and not crypt.inside() and game.player.position.distance_to(game.START)<.01,
		"Death underground returns the player to safety")
	check(book.clean(132,0) == 1 and hunt.grace() > initial,"Every piece of debris buys a little more time")
	game.player.position = COURT
	hunt.tick(initial,0.)
	check(not hunt.striking(),"Progress delays the next apparition")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Ward, contact, sprint, thresholds, daylight crypt and diminishing apparitions")
	quit(1 if failures else 0)

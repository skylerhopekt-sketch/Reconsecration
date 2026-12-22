extends "res://tests/catacombs.gd"
## Carry a sweeper through a real mausoleum. Its delivery must pass the
## stair, the gate, the courtyard and the Warden, then retrace the journey.
const Levels := preload("res://scripts/levels.gd")
const Plan := preload("res://scripts/crypt_plan.gd")


func aim(at: Vector3) -> void:
	var d: Vector3 = at - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y,Vector2(d.x,d.z).length())
	await ticks(4)


func mouse(button: MouseButton) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	for down in [true,false]:
		click.pressed = down
		game._input(click)
	await ticks(3)


func crossing() -> void:
	var fleet = game.robots
	game.book.claim_find(game.catacombs._key)
	game.player.position = Vector3(-8.5,.03,35.45)
	var at := Vector2(-7.6,-35.5)
	fleet._station(0,at,game.area_at(at))
	for piece in game.loose.motion._all.values():
		if Levels.below(piece.p) and fleet._eligible(fleet._units[0], piece):
			check(false,"A machine assigned above ground skips the vaults")
			break
	await aim(fleet.point(0))
	await press(KEY_E)
	check(fleet.held == 0,"Lift the machine at the west gate")
	game.player.rotation.y = PI
	game.eyes.rotation.x = 0
	await ticks(3)
	await press(KEY_E,56)
	check(game.catacombs.inside() and fleet.held == 0,"Carry through the grille")
	if not game.catacombs.inside():
		return
	await walk(-8.5,47.1)
	await walk(-20.2,47.1)
	await aim(Vector3(-19.15,Levels.CRYPT_FLOOR,47.1))
	check(fleet.can_place(),"Clear floor in the ossuary")
	await mouse(MOUSE_BUTTON_LEFT)
	var post: Vector2 = fleet._units[0].p
	check(fleet.held == -1 and Levels.below(post) and Plan.zone(post) == 1,"Set down in the ossuary")
	check(not fleet.deploy(0),"Inventory recall stays above ground")
	var restored := Ledger.new(slot)
	check(restored.load_game() and restored.robot_posts[0].distance_to(post) < .25,"Underground assignment saved")
	fleet.reset()
	check(fleet._units[0].p.distance_to(post)<.25,"Underground post restored")
	fleet._prepare_routes(fleet._units[0])
	var start: Vector2i = fleet._cell(post)
	for at_site: Vector2 in Plan.SITES:
		var end: Vector2i = fleet._cell(at_site + Vector2.UP*Plan.OFFSET)
		check(not fleet._nav.get_point_path(start,end).is_empty(),"Connected patrol route to %s" % at_site)


func delivery(wing: int) -> void:
	var fleet = game.robots
	var book: Ledger = game.book
	var unit = fleet._units[0]
	if unit.area != Levels.CRYPT_ROOM + wing:
		var p: Vector2 = Plan.SITES[wing*6] + Vector2.UP*Plan.OFFSET
		fleet._station(0,p,game.area_at(p))
	var gold := book.gold
	var stock := book.total_left()
	var away := false
	var inbound := false
	var outbound := false
	var sold := false
	var gate := 0.
	for i in 4000:
		game.doors.tick(.1)
		fleet.tick(.1)
		var below := Levels.below(unit.p)
		if below and not Plan.clear(unit.p):
			check(false,"Walk the vault around walls and furniture")
			break
		if below and unit.p.y > -124 and unit.p.y < -120:
			if sold:
				inbound = true
				check(signf(unit.p.x) == gate,"Same stair on return")
			else:
				outbound = true
				gate = signf(unit.p.x)
			check(absf(unit.body.position.y - Levels.surface(unit.p)) < .04,"Body rests on the stair")
		if not away and fleet._load_count(0) == book.robot_capacity():
			away = true
			for piece: Vector2i in book.bins[Ledger.ROBOT_BIN]:
				check(piece.x/6 == Levels.CRYPT_ROOM+wing,"Local work stays within its wing")
			var stop: Vector2 = unit.p
			book.voyage.accept(book.voyage.space())
			for j in 30:
				fleet.tick(.1)
			check(fleet.activity(0) == "Waiting" and unit.p == stop and book.gold == gold,"Wait for the Warden")
			book.voyage.tick(61.)
		if not sold and book.gold > gold:
			sold = true
			check(not below and fleet._at_post(unit),"Physical handoff at the post")
		if sold and unit.job == fleet.Job.SWEEP:
			break
	check(away and outbound and sold and inbound and book.total_left() == stock-book.robot_capacity(),
			"Both legs and exactly one sale in %s" % Plan.WINGS[wing])
	check(unit.job == fleet.Job.SWEEP and unit.area == Levels.CRYPT_ROOM+wing,"Return to %s" % Plan.WINGS[wing])


func root_delivery() -> void:
	var fleet = game.robots
	var book: Ledger = game.book
	var unit = fleet._units[0]
	var post: Vector2 = game.points[141]
	fleet._station(0,post,23)
	var gold := book.gold
	var stock := book.total_left()
	var climbed := false
	var returned := false
	for i in 4000:
		game.doors.tick(.1)
		fleet.tick(.1)
		if Levels.cellar(unit.p):
			if not Levels.cellar_clear(unit.p):
				check(false,"Stay clear of the cave walls and both tree roots")
				break
			if climbed and book.gold > gold and unit.job == fleet.Job.SWEEP and unit.area == 23:
				returned = true
				break
		else:
			climbed = true
			if Levels.below(unit.p):
				check(false,"No shortcut through the sealed burial vaults")
				break
	check(returned and book.total_left() == stock-book.robot_capacity(),"Deliver through the Nave hatch and return to the roots")


func run() -> void:
	var book := Ledger.new(slot)
	for site in range(Levels.CRYPT_PILE):
		while not book.robot_unlocked() and book.clean(site) == 1:
			book.sell()
	if not book.buy_robot():
		push_error("Earn the robot before entering the crypt")
		quit(1)
		return
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	check(light_ward(game), "Light the ward before carrying the sweeper below")
	await ticks(5)
	root_delivery()
	await crossing()
	if failures == 0:
		for wing in [1,2,0]:
			delivery(wing)
			if failures:
				break
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | carried entry, saved post, three underground patrols, return trips, both stairs and Warden absence")
	quit(1 if failures else 0)

extends SceneTree
## Exercise each camera prop and both hand poses, including a backpack
## bought after the character view has already been opened.
const Scene := preload("res://temple.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func run() -> void:
	var game := Scene.instantiate()
	game.save_path = "user://arms-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	game.open("walk")
	await physics_frame
	var gear = game.gear
	var arms = gear.arms
	check(arms._right.mesh.get_blend_shape_count()==2 and arms._left.mesh==arms._right.mesh,"Glove articulation")
	check(not gear._bag.visible and not gear._lantern.visible,"Bare hands at spawn")
	game.effigies._studio()
	check(not game.effigies._pack.visible,"Unpurchased bag hidden in portrait")
	game.book.levels[1] = 3
	game.book.levels[0] = 4
	game.book.lantern = true
	game.book.lantern_lit = true
	game._sync_gear()
	gear.fill_ratio(.6)
	gear.stride(0.,.55)
	game.effigies._sync_pack()
	check(gear._bag.get_parent()==game.player and gear._bag.position.z>.2,"Pack on the back")
	check(gear._bag.layers & game.eyes.cull_mask == 0,"Pack outside the first-person camera")
	check(game.effigies._pack.mesh==gear._bag.mesh and game.effigies._pack.visible,"Pack attached to the portrait")
	check(game.effigies._pack.get_node("Salvage").visible,"Cargo visible in loaded pack")
	for tool in [game.book.BROOM,game.book.SURVEY_BELL,game.book.ROLL,game.book.WASH,game.book.HAND]:
		game.book.equipped = tool
		game._sync_gear()
		gear.stride(0.,.4)
		var grip: Vector3 = arms._right.position
		match tool:
			game.book.BROOM: gear.swing(.46,true)
			game.book.SURVEY_BELL: gear.ring()
			game.book.ROLL: gear.action("pack")
			game.book.WASH: game.workbench.animate(.17,true)
			game.book.HAND: gear.action("take")
		gear.stride(1.2,.19)
		check(arms._right.position.distance_to(grip)>.045,"Right hand follows tool %d" % tool)
		check(arms._left.position.x<0 and arms._left.position.is_equal_approx(gear._lantern.transform*Vector3(.021,.186,0)),"Left hand stays on lantern")
		check(arms._right_arm.position.is_equal_approx(arms._right.transform*arms.WRIST),"Sleeve follows glove")
		gear.stride(0.,1.5)
	for act in ["take","give","throw","push","open","turn","strike","set"]:
		var rest: Vector3 = arms._right.position
		gear.action(act)
		gear.stride(0.,.09)
		check(arms._right.position.distance_to(rest)>.05,"Gesture for %s" % act)
		gear.stride(0.,.7)
		check(arms._right.position.distance_to(rest)<.025,"Return from %s" % act)
	game.robots.held = 0
	game.robots.carried.show()
	gear.action("lift")
	gear.stride(0.,.19)
	var low: Vector3 = game.robots.carried.position
	gear.stride(0.,.5)
	check(game.robots.carried.position.y > low.y+.08,"Lift the vacuum")
	check(arms._right.position.distance_to(game.robots.carried.position)<.16,"Support the vacuum from below")
	game.robots.held = -1
	game.robots.carried.hide()
	game.queue_free()
	await process_frame
	if not failures:
		print("PASS | lantern grip, loaded backpack, tool poses, gestures and vacuum lift")
	quit(1 if failures else 0)

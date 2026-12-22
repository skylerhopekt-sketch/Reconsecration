extends SceneTree
## Sample both strokes at the slowest and fastest brush speeds. The hand
## follows the shaft even when walking, switching tools and changing FOV.
const Scene := preload("res://temple.tscn")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func check_grip(gear) -> void:
	var arms = gear.arms
	var hand: Transform3D = arms._right.transform
	var tool: Transform3D = gear._tool.transform
	var axis: Vector3 = (tool.basis*gear.SHAFT).normalized()
	check(hand.origin.is_equal_approx(tool*gear.broom_grip()),"Fist stays on the wrap")
	check(hand.basis.y.normalized().dot(axis) > .999,"Fingers wrap around the shaft axis")
	check(hand.basis.x.normalized().y > .55,"Knuckles stay above the shaft")
	check(arms._right.get_blend_shape_value(0) > .99,"Closed power grip")
	check(arms._right_arm.position.is_equal_approx(hand*arms.WRIST),"Cuff stays on the wrist")
	check(arms._left.position.is_equal_approx(gear._lantern.transform*Vector3(.021,.186,0)),
			"Left hand stays on the lantern")


func stroke(gear, push: bool, seconds: float) -> void:
	var rest: Transform3D = gear._tool.transform
	var previous: Vector3 = gear.arms._right.position
	var start := previous
	gear.swing(seconds,push)
	gear.stride(0.,0.)
	check(gear._tool.transform.is_equal_approx(rest),"No snap on stroke change")
	for frame in range(1,51):
		gear.stride(0.,seconds/50.)
		check_grip(gear)
		var hand: Vector3 = gear.arms._right.position
		var bend: Vector2 = gear._material.get_shader_parameter("bend")
		check(hand.distance_to(previous)<.04,"Continuous hand motion")
		previous = hand
		if push and frame==20:
			check(hand.z < start.z-.18 and bend.y > .04,"Push loads the straw toward the wrist")
		if not push and frame==25:
			check(hand.x < start.x-.04 and bend.y < -.025,"Gather loads the straw forward")
		if not push and frame==32:
			check(gear._tool.position.x<0. and hand.z>start.z,"Gather pulls across the reticle")
	check(previous.distance_to(start)<.006,"Return to rest, allowing for breathing")
	check(gear._material.get_shader_parameter("bend").is_zero_approx(),"Straw settles")


func run() -> void:
	var game := Scene.instantiate()
	game.save_path = "user://broom-pose-%d.json" % Time.get_ticks_usec()
	root.add_child(game)
	game.open("walk")
	game.book.lantern = true
	game.book.lantern_lit = true
	game.book.levels[1] = 3
	game.book.equipped = game.book.BROOM
	var gear = game.gear
	for rank: int in [1,4,9]:
		game.book.levels[0] = rank
		game._sync_gear()
		check_grip(gear)
		gear.stride(0.,.5)
		for push in [true,false]:
			stroke(gear,push,.69-.049*rank)
	game.eyes.fov = 87.
	gear.swing(.25,true)
	for frame in 20:
		gear.stride(4.,1./60.)
		check_grip(gear)
	game.queue_free()
	await process_frame
	if not failures:
		print("PASS | overhand grip, push and gather, bristle lag and return")
	quit(1 if failures else 0)

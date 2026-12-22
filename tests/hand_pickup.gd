extends SceneTree
## Sample the first-person grip independently of the display frame rate.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var game
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func pick(branch: int, distance: float) -> void:
	var fruit: Vector3 = game.orchard.point(branch)
	game.player.position = Vector3(fruit.x,.03,fruit.z+distance)
	game.player.rotation.y = 0.0
	var aim: Vector3 = fruit-game.eyes.global_position
	game.eyes.rotation.x = atan2(aim.y,-aim.z)
	game.focus_kind = "lemon"
	game.focus_index = branch
	game.pressed_button = MOUSE_BUTTON_LEFT
	game._use_tool()
	check(game.orchard.plucking==branch and not game.orchard._green[branch].visible,"Bud waits for the stem to part")
	check(game.gear.arms.pickup.active(),"Reach begins")


func stow() -> void:
	game.pressed_button = MOUSE_BUTTON_RIGHT
	game._use_tool()
	game.gear.stride(0.,.64)
	check(game.book.hand.x < 0 and not is_instance_valid(game.carried),"Right click frees the hand")


func run() -> void:
	game = Scene.instantiate()
	var path := "user://grip-%d.json" % Time.get_ticks_usec()
	game.save_path = path
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	game._sunlight()
	game.set_physics_process(false)
	game.set_process(false)
	var gear = game.gear
	var arms = gear.arms
	var hand: MeshInstance3D = arms._right
	var shape := hand.mesh as ArrayMesh
	check(shape.get_blend_shape_name(0)=="Grasp" and shape.get_blend_shape_name(1)=="Cup","Distinct grips")
	gear.stride(0.,1.)
	game.book.pyre.trees[1] = 3
	game.book.pyre.inherited[1] = true
	game.orchard.refresh()
	pick(1,2.40)
	var lemon: MeshInstance3D = game.carried
	var start := lemon.global_position
	gear.stride(0.,.125)
	check(hand.get_blend_shape_value(0)<.05 and hand.get_blend_shape_value(1)<.01,"Fingers open before contact")
	check(lemon.global_position.distance_to(start)<.001,"Fruit stays on the branch during reach")
	gear.stride(0.,.124)
	check(hand.get_blend_shape_value(1)>.99 and hand.get_blend_shape_value(0)<.01,"Pads cup the rind")
	check(hand.basis.x.normalized().y<-.44,"Palm comes from below the lemon")
	check(hand.position.distance_to(lemon.position)<.001,"Hand closes on the fruit centre")
	check(lemon.material_override == hand.material_override,"Fruit and fingertips use the same depth range")
	var grip := hand.transform.affine_inverse()*lemon.transform
	var wrist := hand.basis.orthonormalized()
	gear.stride(0.,.11)
	check(game.orchard._green[1].visible,"Bud revealed on detachment")
	check(wrist.get_rotation_quaternion().angle_to(hand.basis.orthonormalized().get_rotation_quaternion())>.17,"Wrist turns to pluck")
	for dt: float in [.03,.09,.21,.36]:
		gear.stride(2.,dt)
		check((hand.transform.affine_inverse()*lemon.transform).is_equal_approx(grip),"Rind stays between thumb and fingers")
	check(not arms.pickup.active() and lemon.visible,"Carry after plucking")
	game._lift(Ledger.FRUIT,0,false,true)
	check(game.carried.position.distance_to(hand.position)<.001 and hand.get_blend_shape_value(1)>.99,"Carry pose on reload")
	game.book.gold = 300
	check(game.book.upgrade(1) and game.book.buy_lantern(),"Wear the pack and lantern")
	game._sync_gear()
	stow()
	pick(2,1.06)
	gear.stride(0.,.267)
	check(hand.get_blend_shape_value(1)>.99 and arms._left.get_blend_shape_value(0)>.99,"Cup on right, lantern grip on left")
	var packed: MeshInstance3D = arms.pickup._prop
	gear.stride(0.,.64)
	check(game.book.hand == Vector2i(Ledger.FRUIT,1) and game.carried == packed and packed.visible,
			"Upgraded bag leaves the second lemon in the hand until right click")
	stow()
	check(packed.is_queued_for_deletion() and game.book.cargo.size() == 2,"Bag receives one more lemon")
	check(hand.get_blend_shape_value(1)==0. and hand.position.distance_to(arms.free_position())<.001,"Open the empty hand")
	pick(3,1.25)
	gear.stride(0.,.08)
	gear.action("turn")
	check(not arms.pickup.active() and game.orchard._green[3].visible and game.book.cargo.size()==3,"Interrupt without losing or duplicating fruit")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures==0:
		print("PASS | Reach, grip angle, pluck, carry, stow, interruption and lantern")
	quit(1 if failures else 0)

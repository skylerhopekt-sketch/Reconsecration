extends SceneTree
## Photometry check on the same patch of paving at midday and at midnight.
## Sample the world only. The HUD, gloves and transient effects skew the mean.
const Scene := preload("res://temple.tscn")
var game
var slot := "user://court-views-%s.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func luminance() -> float:
	for i in 4:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var area := Rect2i(frame.get_size()/4,frame.get_size()/2)
	var sum := 0.0
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			sum += frame.get_pixel(x,y).get_luminance()
	return sum/area.get_area()


# Measure the real Forward+ shot and the paper overlay at the same resolution.
# Keep the frame in memory. Only the luminance statistics leave this test.
func sample(rect: Rect2) -> float:
	for i in 3:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var area := Rect2i(rect.position*Vector2(frame.get_size()),rect.size*Vector2(frame.get_size()))
	var sum := 0.
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			sum += frame.get_pixel(x,y).get_luminance()
	return sum/area.get_area()


func altar() -> bool:
	game.toggle_ward()
	game.hud.show()
	game.player.position = Vector3(0,.035,-25.33)
	game.player.rotation.y = 0.
	game.eyes.rotation.x = 0.
	for i in 5:
		await physics_frame
	if game.mode != "coyote":
		push_error("Missing sanctuary shot")
		return false
	var scene = game.coyote
	scene.line = 3
	scene._process(2.)
	var face := await sample(Rect2(.419,.207,.162,.248))
	var letterbox := await sample(Rect2(.15,.008,.7,.025))
	scene.line = scene.lines.size()
	scene._age = 0.
	scene._process(1.2)
	scene._process(1.6)
	for i in 4:
		await physics_frame
	if game.focus_paper != "nile_cotton":
		push_error("Missing altar pickup")
		return false
	game.interact()
	var sheet := await sample(Rect2(.36,.39,.28,.40))
	var room := await sample(Rect2(.77,.39,.17,.40))
	print("Sanctuary luminance | Coyote %.4f | top bar %.4f | document %.4f | background %.4f" % [face,letterbox,sheet,room])
	return face > letterbox+.10 and sheet > .62 and sheet > room+.22


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.hud.hide()
	game.gear.hide()
	game.spirits.hide()
	game.player.position = Vector3(-13.4,.03,12.5)
	game.player.rotation.y = -PI*.5
	game.eyes.rotation.x = -.69
	game.book.hours.time = 12
	game._sunlight()
	var noon := await luminance()
	game.book.hours.time = 0
	game._sunlight()
	var dark := await luminance()
	game.book.claim_find(0)
	game.book.sell_find(0)
	game.book.buy_lantern()
	game._sync_gear()
	var ordinary := await luminance()
	game.book.buy_supply("olive_oil")
	game.book.consecrate("supply:olive_oil:1",["lord"])
	game.toggle_ward()
	var protected := await luminance()
	var pass_test := dark < noon*.45 and protected > dark*1.4 and ordinary > protected
	print("Mean paving luminance | noon %.4f | dark %.4f | lamp %.4f | ward %.4f" % [noon,dark,ordinary,protected])
	var readable := await altar()
	if not readable:
		push_error("Sanctuary or page contrast")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not pass_test:
		push_error("Check illumination at night")
	quit(0 if pass_test and readable else 1)

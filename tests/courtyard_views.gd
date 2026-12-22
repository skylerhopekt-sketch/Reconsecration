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
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not pass_test:
		push_error("Check illumination at night")
	quit(0 if pass_test else 1)

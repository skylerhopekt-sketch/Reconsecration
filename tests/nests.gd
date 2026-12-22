extends SceneTree
## Exercise all four authored nest IDs through the reticle and actual LMB input.
const Scene := preload("res://temple.tscn")
const Camp := preload("res://scripts/camp.gd")
const Catalog := preload("res://scripts/salvage.gd")
const Ledger := preload("res://scripts/ledger.gd")
var game
var slot := "user://nest-test-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func settle() -> void:
	for tick in 3:
		await physics_frame


func take(id: Vector2i, side: bool) -> void:
	var piece: MeshInstance3D = game.loose.piece(id.x, id.y)
	var point: Vector3 = game.loose.spot(id.x, id.y)
	var raised := point.y > .5
	var from := point + Vector3.FORWARD * 1.2
	if raised:
		# Enter the narrow row from the aisle or reach across its near arm.
		from = Vector3(1.42,0,-8.23) if side else Vector3(3.57,0,-8.88)
		check(absf(piece.global_position.y - Camp.SEAT) < .003, "Nest rests on the seat")
		var supported := true
		for surface in piece.mesh.get_surface_count():
			var points: PackedVector3Array = piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in points:
				var z: float = (piece.global_transform * v).z
				if z < -8.505 or z > -8.05:
					supported = false
		check(supported, "Loose scatter remains on the pew")
	elif side:
		from = point - Vector3.RIGHT * signf(point.x) * 1.12
	var detail := "%s from %s" % [id, "side" if side else "front"]
	game.player.global_position = Vector3(from.x,.025,from.z)
	game.player.velocity = Vector3.ZERO
	await settle()
	var aim: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-aim.x, -aim.z)
	game.eyes.rotation.x = atan2(aim.y, Vector2(aim.x, aim.z).length())
	await settle()
	check(game._visible_from_here(point), "Unobstructed sightline to " + detail)
	check(Vector2i(game.target,game.target_slot) == id and game.loose._selected == piece, "Aimed at " + detail)
	var before: int = game.book.total_left()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		mouse.pressed = down
		root.push_input(mouse, true)
	await settle()
	check(game.book.hand == id and not piece.visible and not game.loose.motion._all.has(id)
			and game.book.total_left() == before-1, "Pick up exactly one " + detail)
	check(game.book.sell() == Catalog.PRICES["Nest"], "Correct sale value for " + detail)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await settle()
	var nests: Array[Vector2i] = []
	var raised := 0
	for id: Vector2i in Catalog.decor:
		if game.book.kind(id) == "Nest":
			nests.append(id)
			if game.loose.spot(id.x,id.y).y > .5:
				raised += 1
	check(nests.size() == 4 and raised == 1, "Three floor nests and one nest on a pew")
	for side in [false, true]:
		if side:
			game.restart()
		for id in nests:
			await take(id, side)
		var saved := Ledger.new(slot)
		check(saved.load_game() and saved.gold == 4 * Catalog.PRICES["Nest"], "Receipts persist")
		for id in nests:
			check(saved.masks[id.x] & (1 << id.y) != 0, "Saved nest pickup %s" % id)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | Four nests, front and side sightlines, pew support, LMB, sale and reload")
	quit(1 if failures else 0)

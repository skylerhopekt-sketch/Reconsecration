extends SceneTree
## Two disposable records exercise world pickup and reading. Neither is
## installed into the player's catalogue or written to the player's save.

const Scene := preload("res://temple.tscn")
var slot := "user://folio-test-%d.json" % Time.get_ticks_usec()
var failures := 0
var game


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1


func settle() -> void:
	for i in 4:
		await physics_frame
	await process_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true,false]:
		event.pressed = down
		root.push_input(event, true)
	await settle()


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.player.position = Vector3(0,.03,-2)
	await settle()
	var archive = game.book.archive
	var fixtures := [
		{"id":"sheet","kind":"flyer","title":"Flyer test","date":"","byline":"","body":"Temporary text.",
		 "placement":{"position":[0,.035,-3.1],"rotation":[0,0,0]}},
		{"id":"long","kind":"letter","title":"Wrapping test","date":"01","byline":"Layout",
		 "body":"Repeated paragraph with punctuation.\n\n".repeat(96)},
		{"id":"draft","kind":"report","title":"Draft","date":"","byline":"","body":"Draft text."}
	]
	check(archive.collected().is_empty(), "New journal starts empty")
	check(archive.load_records(fixtures), "Install temporary records")
	check(not archive.load_records([fixtures[0],fixtures[0]]), "Reject duplicate document IDs")
	game.papers.reset()
	check(game.papers._pages.size() == 1, "Only placed documents appear in the world")
	var point := Vector3(0,.035,-3.1)
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y,Vector2(d.x,d.z).length())
	await settle()
	check(game.focus_kind == "document" and game.focus_paper == "sheet", "Sightline to flyer")
	var total: int = game.book.total_left()
	await key(KEY_E)
	check(game.mode == "documents" and game.discovery_id == "sheet" and game.document_id == "sheet", "E opens a newly found flyer")
	check(archive.has("sheet") and not archive.unread("sheet"), "First reading is saved immediately")
	check(game.hud.reader.paper_rect.get_center().distance_to(game.hud.size*.5) < 1., "Discovery centers paper in the room")
	check(game.hud.reader.lines[0] == fixtures[0].body,"Discovery preserves the full text")
	check(not game.papers._pages.sheet.visible and not archive.discover("sheet"), "A single copy per ID")
	check(game.book.total_left() == total and game.book.cargo.is_empty() and game.book.price() == 0, "Separate from sale inventory")
	await key(KEY_ESCAPE)
	check(game.mode == "walk" and game.discovery_id.is_empty(), "Close discovery to the room")
	check(archive.discover("long") and archive.unread_count() == 1, "Second record available")
	game.read_document("draft")
	check(game.document_id == "sheet", "Undiscovered entries stay hidden")
	await key(KEY_J)
	check(game.mode == "documents" and game.discovery_id.is_empty() and game.hud.reader.record_id == "sheet", "J returns to the filed paper")
	check(game.hud.reader.paper_rect.get_center().x > game.hud.size.x*.5, "Journal uses the full index")
	await settle()
	game.hud._action("document",1)
	await settle()
	check(game.hud.reader.paper_pages() > 1, "Long letter wraps onto multiple pages")
	await key(KEY_RIGHT)
	check(game.hud.reader.paper_page == 1, "Turn the page")
	check(game.document_id == "long" and archive.unread_count() == 0, "Read status updates independently")
	await key(KEY_ESCAPE)
	check(game.mode == "walk", "Journal closes to previous screen")
	game.queue_free()
	await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	archive = game.book.archive
	fixtures.reverse()
	check(archive.load_records(fixtures), "Reorder the catalogue")
	game.papers.reset()
	check(archive.collected().size() == 2 and not archive.unread("sheet") and not archive.unread("long"), "IDs and read state survive reload")
	check(game.papers._pages.is_empty(), "Collected documents stay removed on reload")
	game.restart()
	check(archive.collected().is_empty() and game.papers._pages.size() == 1, "Restart returns the page")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | documents | placed flyer, long letter, E pickup, journal, ID persistence and restart")
	quit(1 if failures else 0)

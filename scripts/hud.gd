extends Control
## The First Vigil · Heads-up display, journal and temple plan.
## All coordinates are canvas units. The project expands a 1440 × 810 canvas.

const GOLD := Color("e2be81")
const BRIGHT := Color("ffe3a7")
const IVORY := Color("f1e9d8")
const PAPER := Color("c9c3b5")
const MUTED := Color("b9b5aa")
const RULE := Color("e6c88c52")
const INK := Color("090c10")
const ROMAN := ["I","II","III","IV","V","VI","VII","VIII","IX","X","XI","XII","XIII","XIV","XV","XVI"]
const STUDIES := [
	["warden.png", "The Warden’s orders", "The paper bears the faction’s seal. One line survives beneath the oil. “Let him be defiled.” I asked him what it meant. He weighed my copper and counted out three coins."],
	["camp.jpg", "Under the pews", "The blanket is dry under the fold. A pair of wire spectacles rests on a book, the arms tucked neatly together."],
	["nest.jpg", "From the eaves", "Twigs, shell, a scatter of small bones. The nest came down with a strip of plaster."],
	["circle.jpg", "At the altar", "The lines cross five times. Wax has settled into the cuts, and the stone is warm."]
]
const MAP_SIZE := Vector2(2000, 2690)
const MAP_ORIGIN := Vector2(1000, 1215)
const MAP_SCALE := 30.0
const BROOMS := [
	"By hand", "Straw broom", "Birch broom", "Oak-handled broom",
	"Brass-bound broom", "Vestry broom", "Choir broom",
	"Processional broom", "Chapter broom", "Sacristan’s broom"
]

var game
var book
var serif: Font
var plain: Font
var images := {}
var shade: GradientTexture2D
var base_shade: GradientTexture2D
var hits: Array[Dictionary] = []
var page := ""
var note := 0
var review := false
var dragging := false
var zoom := 1.0
var pan := Vector2.ZERO
var focused_area := -1
var pointer := Vector2(-1, -1)
var beacon_visible := false
var beacon_wait := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	plain = ThemeDB.fallback_font
	serif = load("res://assets/display.ttf") if ResourceLoader.exists("res://assets/display.ttf") else plain
	shade = GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("06080bf0"), Color("06080b00")])
	shade.fill_from = Vector2.ZERO
	shade.fill_to = Vector2.DOWN
	shade.width = 2
	shade.height = 128
	shade.gradient.add_point(.51, Color("06080b97"))
	base_shade = shade.duplicate()
	base_shade.fill_from = Vector2.DOWN
	base_shade.fill_to = Vector2.ZERO


func _art(path: String) -> Texture2D:
	if not images.has(path):
		images[path] = load(path) if ResourceLoader.exists(path) else null
	return images[path]


func _image(path: String, rect: Rect2) -> void:
	var tex := _art(path)
	if not tex:
		return
	var factor := minf(rect.size.x / tex.get_width(), rect.size.y / tex.get_height())
	var extent := tex.get_size() * factor
	draw_texture_rect(tex, Rect2(rect.get_center() - extent * .5, extent), false)


func _label(text: String, x: float, y: float, w: float, px: int = 15, color: Color = IVORY,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, face: Font = null) -> void:
	if text.is_empty():
		return
	var font := plain if face == null else face
	while px > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 1
	var pos := Vector2(roundf(x), roundf(y))
	if page == "walk":
		draw_string_outline(font, pos, text, align, w, px, 3, Color("020305b8"))
	draw_string(font, pos, text, align, w, px, color)


func _center(text: String, mid: float, y: float, w: float, px: int = 17, color: Color = IVORY, face: Font = null) -> void:
	_label(text, mid - w / 2, y, w, px, color, HORIZONTAL_ALIGNMENT_CENTER, face)


func _copy(text: String, x: float, y: float, w: float, px: int = 17, centered: bool = true, color: Color = PAPER) -> void:
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_multiline_string(serif, Vector2(x, y), text, alignment, w, px, -1, color)


func _rule(x: float, y: float, w: float, tint: Color = RULE) -> void:
	draw_line(Vector2(x, y), Vector2(x+w, y), tint)


func _diamond(p: Vector2, r: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP*r, p + Vector2.RIGHT*r,
		p + Vector2.DOWN*r, p + Vector2.LEFT*r]), tint)


func _rose(p: Vector2, r: float) -> void:
	draw_circle(p, r, GOLD, false, 1.2, true)
	draw_circle(p, r * .86, RULE, false, 1, true)
	for k in 8:
		var axis := Vector2.UP.rotated(k * TAU / 8)
		draw_circle(p + axis * r * .54, r * .25, GOLD, false, 1, true)
	_diamond(p, r * .23, BRIGHT)


func _meter(x: float, y: float, w: float, fraction: float) -> void:
	draw_rect(Rect2(x, y, w, 2), Color("ebd4ae4c"))
	draw_rect(Rect2(x, y, w * clampf(fraction, 0, 1), 2), GOLD)
	_diamond(Vector2(x,y+1), 2.5, GOLD)
	_diamond(Vector2(x+w,y+1), 2.5, GOLD)


func _shield(at: Vector2, s: float = 1.0) -> void:
	var outline := PackedVector2Array()
	for point in [Vector2(0,-12), Vector2(11,-8), Vector2(9,5), Vector2(0,13),
			Vector2(-9,5), Vector2(-11,-8), Vector2(0,-12)]:
		outline.append(at + point*s)
	draw_colored_polygon(outline, Color("241d16"))
	draw_polyline(outline, GOLD, 1.8*s, true)
	draw_line(at+Vector2(-7,-3)*s,at+Vector2(7,-3)*s,BRIGHT,1.8*s,true)
	_diamond(at+Vector2(0,3)*s,3.5*s,BRIGHT)


func _beacon_position() -> Vector3:
	var spot: Vector2 = game.warden_plan()
	return Vector3(spot.x, 2.25, -spot.y)


func _physics_process(delta: float) -> void:
	# Test the sightline in physics time. The compass still points around walls.
	if game == null or game.mode != "walk" or game.hidden_ui or game.book == null \
			or (game.book.trash + game.book.scrap == 0 and not game.guide_warden) or game.near_warden():
		beacon_visible = false
		beacon_wait = 0
		return
	beacon_wait -= delta
	if beacon_wait > 0:
		return
	beacon_wait = .10
	var camera: Camera3D = game.eyes
	var point := _beacon_position()
	beacon_visible = false
	if camera.is_position_behind(point) or camera.global_position.distance_to(point) > 45.0:
		return
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1)
	if game.player is CollisionObject3D:
		ray.exclude = [game.player.get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	beacon_visible = hit.is_empty() or point.distance_to(hit.position) < .6


func _beacon() -> void:
	var camera: Camera3D = game.eyes
	var point := _beacon_position()
	if camera.is_position_behind(point):
		return
	var at := camera.unproject_position(point)
	# Leave the area note, discovery plate, interaction prompt and reticle clear.
	if not Rect2(76,144,size.x-152,size.y-335).has_point(at):
		return
	if at.y < 264 and ((at.x < 440 and game.note_time > 0) or (at.x > size.x-460 and game.pickup >= 0)):
		return
	if absf(at.x-size.x*.5) < 80 and absf(at.y-size.y*.5) < 44:
		at.y = size.y*.5-48
	_shield(at,.9)
	_center("W A R D E N",at.x,at.y-21,136,13,BRIGHT)


func _station_label() -> String:
	var caption := "Warden   →   %s" if game.warden.moving else "Warden   ·   %s"
	return caption % book.rooms[book.station].name


func _cargo_hint(nearby: bool) -> String:
	if book.trash + book.scrap == 0:
		return "Trash  %d g    ·    Scrap  %d g" % [1+book.bonus(),3+book.bonus()]
	if nearby:
		return "Q    Hand over   ·   %d gold" % book.price()
	return "%s   ·   %d gold" % [_station_label(), book.price()]


func _compass(to_warden: bool) -> void:
	var point := Vector2(size.x*.5, size.y-108)
	var axis := Vector2.UP.rotated(game.guide_angle)
	draw_circle(point,19,Color("090c10c9"))
	draw_circle(point,19,GOLD if to_warden else RULE,false,1.0,true)
	draw_colored_polygon(PackedVector2Array([point+axis*13,point-axis.rotated(.68)*11,
			point-axis*3,point-axis.rotated(-.68)*11]),BRIGHT)
	_label("WARDEN" if to_warden else "SALVAGE",point.x-161,point.y+5,132,14,BRIGHT if to_warden else PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	_label("%.1f m" % game.guide_distance,point.x+28,point.y+5,122,15,PAPER)


func _draw() -> void:
	hits.clear()
	if game == null or game.book == null:
		return
	book = game.book
	if page != game.mode:
		page = game.mode
		dragging = false
		review = false
		if page == "map":
			zoom = _fit()
			pan = Vector2.ZERO
			focused_area = -1
	if page == "walk":
		if not game.hidden_ui:
			_walk()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("05080ac0"))
	match page:
		"front": _front()
		"pause": _pause()
		"map": _map()
		"tools": _tools()
		"finds": _finds()
		"notes": _notes()
		"help": _help()
		"end": _end()
		"restart": _restart()


func _walk() -> void:
	var mid := size.x * .5
	var bottom := size.y
	var right := size.x - 46
	var room: Dictionary = book.rooms[game.area]
	var total := int(room.units) * 6
	var left: int = book.remaining(game.area)
	var load_count: int = book.trash + book.scrap
	var full: bool = load_count >= book.capacity()
	var handover: bool = load_count > 0 and game.near_warden()
	var to_warden: bool = game.guide_warden
	draw_texture_rect(shade, Rect2(0, 0, size.x, 296), false)
	draw_texture_rect(base_shade, Rect2(0, bottom-220, size.x, 220), false)
	_label("A R E A    %s   /   XVI" % ROMAN[game.area], 46, 40, 265, 12, GOLD)
	_label(room.name, 46, 78, 350, 31, IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)
	_meter(46, 94, 247, 1.0 - float(left) / total)
	_label("%d  /  %d  CLEARED" % [total-left, total] if left else "AREA CLEAR", 46, 118, 250, 12)
	if game.note_time > 0.0:
		var alpha := minf(1.0, game.note_time * 2.0)
		_copy(room.note, 47, 149, 327, 17, false, Color(PAPER, alpha))
	_rose(Vector2(mid - 142, 49), 20)
	_label("R E C O N S E C R A T I O N", mid - 105, 45, 277, 17, IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)
	_label("ACT  I    ·    T H E   F I R S T   V I G I L", mid - 104, 67, 255, 11, GOLD)
	_label("%d  gold" % book.gold, right - 280, 55, 280, 28, BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, serif)
	_label("J   FINDS    ·    P   PLAN    ·    ESC   MENU", right - 345, 85, 345, 13, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	if game.pickup >= 0:
		_discovery(right, game.pickup)
	if beacon_visible and (load_count > 0 or to_warden) and not handover:
		_beacon()
	var center := size * .5
	if handover:
		_shield(center, .85)
	elif game.target >= 0 and not full:
		draw_circle(center, 9, Color("040509a0"))
		draw_circle(center, 9, GOLD, false, 1.1, true)
		_diamond(center, 3.5, BRIGHT)
	else:
		draw_circle(center, 3.1, Color("050609a8"))
		draw_circle(center, 1.65, IVORY)
	if not game.toast.is_empty():
		_center(game.toast, mid, bottom - 157, 670, 20, BRIGHT, serif)
	var container := "HAND" if book.levels[1] == 0 and book.capacity() == 1 else "BAG"
	_label(container + (" FULL" if full else ""), 46, bottom - 103, 148, 13, BRIGHT if full else GOLD)
	_label("%d / %d" % [load_count, book.capacity()], 166, bottom - 103, 121, 17, IVORY, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(46, bottom - 91, 241, float(load_count)/book.capacity())
	_label("%d trash   ·   %d scrap" % [book.trash, book.scrap], 46, bottom - 65, 244, 15, PAPER)
	_label(_cargo_hint(handover),46,bottom-30,302,19,BRIGHT if handover else PAPER,HORIZONTAL_ALIGNMENT_LEFT,serif)
	if game.guide_distance > .05 and not handover and (to_warden or game.target < 0):
		_compass(to_warden)
	_center(game.prompt(), mid, bottom-54, 680, 23, BRIGHT if game.target >= 0 or handover or full else IVORY, serif)
	var controls := "W A S D    Move      ·      Shift    Run      ·      F    Lamp"
	if book.levels[0] > 0:
		controls = "E    Pick up one    ·    Left click    Sweep    ·    Right click    Stow" if game.broom_equipped else "E    Pick up one    ·    Right click    Equip broom"
	_center(controls, mid, bottom-25, 625, 14, PAPER)
	var upgrades := 0
	for i in book.tools.size():
		if not book.locked(i) and book.cost(i) >= 0 and book.cost(i) <= book.gold and not book.completed:
			upgrades += 1
	_label("U    Upgrades", right-300, bottom-95, 300, 23, GOLD if upgrades else IVORY, HORIZONTAL_ALIGNMENT_RIGHT, serif)
	var hint := "%d available" % upgrades if upgrades else "%.1f m reach" % book.reach()
	if book.completed:
		hint = "Vigil complete"
	elif book.levels[1] < 2:
		hint = "%d-slot bag   ·   %d gold" % [int(book.tools[1].values[book.levels[1]+1]), book.cost(1)]
	elif book.levels[0] == 0:
		hint = "First broom   ·   %d gold" % book.cost(0)
	_label(hint, right-300, bottom-66, 300, 15, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	var shortcuts := "X   COMPASS    ·    N   NOTES    ·    H   HIDE HUD"
	if book.levels[3] >= 2:
		shortcuts = "X   COMPASS    ·    R   STATION WARDEN"
	_label(shortcuts, right-305, bottom-28, 305, 13, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)


func _discovery(right: float, index: int) -> void:
	var item: Dictionary = book.finds[index]
	var rect := Rect2(right-344, 113, 344, 103)
	draw_rect(rect, Color("0a0c10e6"))
	draw_rect(Rect2(rect.position, Vector2(2,rect.size.y)), GOLD)
	_rule(rect.position.x, rect.position.y, rect.size.x)
	_rule(rect.position.x, rect.end.y, rect.size.x)
	_image("res://assets/finds/%s.png" % item.id, Rect2(right-335, 120, 87, 87))
	_label("NEW FIND   ·   %d GOLD" % item.gold, right-235, 141, 225, 12, GOLD)
	_label(item.name, right-235, 171, 225, 20, IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)
	_label("J    Open Finds", right-235, 197, 225, 14, PAPER)


func _hit(rect: Rect2, action: String, index: int = -1) -> bool:
	hits.append({"box":rect, "action":action, "index":index})
	return rect.has_point(pointer)


func _button(rect: Rect2, text: String, action: String, index: int = -1, enabled: bool = true, accent: bool = false) -> void:
	var hover := enabled and _hit(rect, action, index)
	draw_rect(rect, Color("4a3926") if hover else Color("292722") if accent else Color("15181b"))
	draw_rect(rect, BRIGHT if hover else GOLD if accent and enabled else RULE, false)
	_center(text, rect.get_center().x, rect.get_center().y + 6, rect.size.x-16, 16, BRIGHT if hover or accent and enabled else IVORY if enabled else Color("83817e"))


func _window(title: String, w: float, h: float, close: bool = true) -> Vector2:
	var rect := Rect2((size - Vector2(w,h))*.5, Vector2(w,h))
	var p := rect.position
	draw_rect(rect.grow(9), Color("04040755"))
	draw_rect(rect, Color("111518f9"))
	draw_rect(rect, RULE, false)
	draw_rect(rect.grow(-7), Color("dac49036"), false)
	var mid := rect.get_center().x
	_rule(mid-145, p.y+34, 110)
	_rule(mid+35, p.y+34, 110)
	_rose(Vector2(mid, p.y+34), 16)
	_center(title, mid, p.y+90, w-130, 32, IVORY, serif)
	if close:
		var button := Rect2(rect.end.x-60, p.y+14, 43, 43)
		var ink := BRIGHT if _hit(button, "back") else PAPER
		for dx in [-7, 7]:
			draw_line(button.get_center()+Vector2(dx,-7), button.get_center()+Vector2(-dx,7), ink, 1.5, true)
	return p


func _row(rect: Rect2, title: String, shortcut: String, action: String) -> void:
	var hover := _hit(rect, action)
	if hover:
		draw_rect(rect, Color("d2b78410"))
	_rule(rect.position.x, rect.position.y, rect.size.x)
	var y := rect.get_center().y+6
	_label(title, rect.position.x+7, y, rect.size.x-125, 17, BRIGHT if hover else IVORY)
	_label(shortcut, rect.end.x-122, y, 115, 13, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _front() -> void:
	var cx := size.x * .5
	var cy := size.y * .50
	var rect := Rect2(cx-346, cy-270, 692, 540)
	draw_rect(rect, Color("080f13e6"))
	draw_rect(rect, RULE, false)
	draw_rect(rect.grow(-7), Color("d7b77933"), false)
	_image("res://assets/rose.svg", Rect2(cx-41,cy-227,82,82))
	_center("T H E    F I R S T    V I G I L", cx, cy-101, 570, 14, GOLD)
	_center("Reconsecration", cx, cy-26, 616, 68, IVORY, serif)
	_rule(cx-177,cy+8,354)
	_center("Start anywhere. Bring salvage to the Warden for gold.", cx, cy+53, 598, 20, PAPER, serif)
	_button(Rect2(cx-174,cy+91,348,54), "Continue the vigil" if book.total_left() < 1632 else "Enter the temple", "walk", -1, true, true)
	_button(Rect2(cx-174,cy+155,165,40), "How to play", "help")
	_button(Rect2(cx+9,cy+155,165,40), "Quit", "quit")
	_center("ENTER    Begin           ·           M    Sound",cx,cy+230,560,13,MUTED)


func _pause() -> void:
	var p := _window("Reconsecration", 548, 725)
	_copy(book.rooms[game.area].note, p.x+42, p.y+126, 464, 16)
	var entries := [
		["Return to the temple", "ESC", "walk"],
		["View floor plan", "P", "map"],
		["Finds", "J", "finds"],
		["Field notes", "N", "notes"],
		["How to play", "CONTROLS", "help"],
		["Upgrades", "U", "tools"],
		["Show controls" if game.hidden_ui else "Inspect surroundings", "H", "hide"],
		["Enable sound" if game.muted else "Mute sound", "M", "mute"]
	]
	if book.completed:
		entries.append(["Vigil complete", "RECORD", "end"])
	for i in entries.size():
		var entry: Array = entries[i]
		_row(Rect2(p.x+43, p.y+177+i*45, 462, 45), entry[0], entry[1], entry[2])
	var status := "Progress saves automatically." if book.save_ok else "Save unavailable. Keep this session open."
	_center(status, size.x*.5, p.y+611, 460, 14, MUTED if book.save_ok else BRIGHT)
	_button(Rect2(p.x+43, p.y+639, 220, 47), "Restart vigil", "restart")
	_button(Rect2(p.x+285, p.y+639, 220, 47), "Quit game", "quit")


func _help() -> void:
	var p := _window("How to play", 820, 752)
	_copy("The Warden buys salvage for his faction. He waits in the nave until you buy a station permit and move him. Clear the sixteen areas in any order and deliver your last load.", p.x+50, p.y+126, 720, 17)
	var controls := [
		["W A S D  ·  Shift", "Walk or run. Move the mouse to look around."],
		["E  ·  Left click", "Pick up one piece. At Warden, hand over your load."],
		["Q  at  Warden", "Deliver within %.1f m. Trash starts at 1 gold, scrap at 3." % book.warden_radius()],
		["U   /   1–4", "Buy a 5-slot bag, then a 10-slot bag to unlock the broom."],
		["Broom", "Right click to equip or stow. Hold left click to sweep. E takes one."],
		["Broom IV", "The magnetic edge pulls in metal through a wider arc."],
		["X", "Switch the compass between nearby salvage and Warden."],
		["R  ·  Warden II", "Station the Warden in this area. He stays until ordered away."],
		["J", "Inspect and sell finds separately. They take up no bag space."],
		["P", "Choose any area on the plan. The gold shield marks Warden."],
		["N  ·  F", "Read field notes or toggle your lamp."],
		["H  ·  M", "Hide the controls or mute the sound."],
		["Esc", "Pause or go back."]
	]
	for i in controls.size():
		var y := p.y+219+i*35
		_rule(p.x+47, y-23, 726)
		_label(controls[i][0], p.x+50, y, 143, 15, GOLD)
		_label(controls[i][1], p.x+201, y, 566, 16)
	_button(Rect2(p.x+270, p.y+668, 280, 47), "Return to the temple", "walk")


func _tool_stats(index: int, level: int) -> String:
	var tool: Dictionary = book.tools[index]
	var value: float = tool.values[level]
	match index:
		0:
			if level == 0:
				return "By hand"
			var pieces := "1 item" if value == 1 else "%d items" % int(value)
			return "%s  ·  %.1f m" % [pieces,tool.reach[level]]
		1:
			return "1 slot" if value == 1 else "%d slots" % int(value)
		2:
			return "+%d gold" % int(value)
		_:
			return "%.1f m" % value


func _tool_detail(index: int, level: int) -> String:
	if book.locked(index):
		return book.requirement(index)
	match index:
		0:
			if level == 0:
				return "Hold left click to sweep. Right click to equip or stow."
			if level == 1:
				return "Broom II unlocks Warden range."
			if level < 4:
				return "Broom IV widens the sweep for metal with a magnetic edge."
			return "Magnetic edge active   ·   Wider sweep for metal."
		1:
			if level < 2:
				return "Recommended   ·   A 10-slot bag unlocks the broom."
			return "Carry more between trips to Warden."
		2:
			return "Warden pays this bonus for each piece of trash or scrap."
		_:
			if level < 2:
				return "Rank II grants a station permit. Press R to assign a post."
			return "R   Station the Warden here. Trade in person with E or Q."


func _tool_glyph(index: int, at: Vector2) -> void:
	match index:
		0:
			draw_line(at+Vector2(12,-19),at+Vector2(-4,5),GOLD,2.4,true)
			draw_polyline(PackedVector2Array([at+Vector2(-4,-1),at+Vector2(2,3),
					at+Vector2(-3,18),at+Vector2(-18,8),at+Vector2(-4,-1)]),GOLD,1.6,true)
			for j in 3:
				draw_line(at+Vector2(-3+j*2,4+j),at+Vector2(-13+j*4,11+j*3),GOLD,1.1,true)
		1:
			draw_polyline(PackedVector2Array([at+Vector2(-8,-17),at+Vector2(8,-17),
					at+Vector2(5,-9),at+Vector2(13,4),at+Vector2(10,15),at+Vector2(-10,15),
					at+Vector2(-13,4),at+Vector2(-5,-9),at+Vector2(-8,-17)]),GOLD,1.8,true)
			draw_line(at+Vector2(-8,-9),at+Vector2(8,-9),GOLD,2,true)
			_diamond(at+Vector2.DOWN*5,4,GOLD)
		2:
			for i in 3:
				var x := at.x - 12 + i*12
				draw_line(Vector2(x,at.y+13),Vector2(x,at.y+3-i*8),GOLD,2,true)
				_diamond(Vector2(x,at.y-1-i*8),3.8,GOLD)
		3:
			_shield(at,1.25)


func _tools() -> void:
	var p := _window("Upgrades", 864, 754)
	var mid := size.x*.5
	_center("%d gold" % book.gold, mid, p.y+132, 560, 22, GOLD, serif)
	var clear: bool = book.total_left() == 0
	for i in book.tools.size():
		var tool: Dictionary = book.tools[i]
		var tier: int = book.levels[i]
		var cost: int = book.cost(i)
		var maxed := cost < 0
		var locked: bool = book.locked(i) and not clear
		var enabled: bool = not locked and not clear and not maxed and book.gold >= cost
		var rect := Rect2(p.x+40, p.y+154+i*105, 784, 105)
		var hover := not locked and not clear and not maxed and _hit(rect, "buy", i)
		var recommended: bool = not clear and i == 1 and tier < 2
		if hover or recommended:
			draw_rect(rect, Color("dec58c19") if hover else Color("dec58c0b"))
			draw_rect(Rect2(rect.position,Vector2(2,rect.size.y)),GOLD)
		_rule(rect.position.x, rect.position.y, rect.size.x)
		var y := rect.get_center().y
		var x := p.x+167
		_center(str(i+1), p.x+64, y+6, 39, 18, GOLD)
		_tool_glyph(i,Vector2(p.x+118,y))
		var name_label: String = tool.name
		if i == 0:
			var titles: Array = tool.get("titles",BROOMS)
			var title_index := tier if maxed or clear else tier+1
			if title_index < titles.size():
				name_label = titles[title_index]
		var rank: String = "   " + ROMAN[tier] if not maxed and not clear else ""
		_label(name_label + rank, x, y-17, 336, 21, BRIGHT if hover or recommended else IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)
		var effect := _tool_stats(i,tier)
		if not maxed and not clear:
			effect += "    →    " + _tool_stats(i,tier+1)
		_label(effect,x,y+9,454,16,PAPER)
		var detail := "Vigil complete" if clear else _tool_detail(i,tier)
		_label(detail,x,y+34,540,14,GOLD if recommended or locked else MUTED)
		var price := "Max" if maxed else "Equipped" if clear else "%d gold" % cost
		_label(price,p.x+655,y+6,151,19,BRIGHT if enabled else PAPER,HORIZONTAL_ALIGNMENT_RIGHT,serif)
		if locked:
			_lock(Vector2(p.x+781,y-26),.61)
		elif not maxed and not clear and not enabled:
			_label("%d more" % (cost-book.gold),p.x+690,y+32,116,13,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		var first: float = p.x+624-(tool.cost.size()-1)*15
		_rule(first,y-24,(tool.cost.size()-1)*15)
		for k in tool.cost.size():
			var pos := Vector2(first+k*15,y-24)
			_diamond(pos,4.9,GOLD if k < tier else RULE)
			if k == tier and not locked and not clear:
				_diamond(pos,3.2,INK)
				_diamond(pos,1.7,BRIGHT)
	_rule(p.x+40, p.y+574, 784)
	var milestones := [
		[0,4,"Broom IV   Wider metal sweep"],
		[3,2,"Warden II   Station permit"],
		[3,4,"IV   5 m range"],
		[3,6,"VI   6.5 m range"]
	]
	var columns := [44,283,482,676,839]
	for k in milestones.size():
		var step: Array = milestones[k]
		var active: bool = book.levels[step[0]] >= step[1]
		var start: float = p.x+columns[k]
		_diamond(Vector2(start,p.y+598),4.5,GOLD if active else RULE)
		_label(step[2],start+11,p.y+603,columns[k+1]-29,14,BRIGHT if active else MUTED)
	var hint := "Bag II    →    Broom I    →    Sorting        ·        Broom II    →    Warden range"
	if not game.sales.is_empty():
		hint = game.sales
	_center(hint, mid, p.y+646, 780, 15, GOLD if game.sales else PAPER)
	_button(Rect2(mid-133, p.y+673, 266, 47), "Return to the temple", "walk")


func _end() -> void:
	var p := _window("Vigil complete", 608, 479)
	var total := 0
	var earned: int = book.total_earned()
	for room in book.rooms:
		total += int(room.units)*6
	_copy(book.ending, p.x+67, p.y+143, 474, 20)
	_center("%d items cleared    ·    %d gold earned" % [total, earned], size.x*.5, p.y+230, 510, 17, GOLD)
	_row(Rect2(p.x+53,p.y+265,502,48), "Finds   ·   %d / %d" % [book.found_count(), book.finds.size()], "J", "finds")
	_button(Rect2(p.x+53,p.y+328,502,48), "Revisit the temple", "walk")
	_button(Rect2(p.x+53,p.y+393,502,43), "Start again", "restart")


func _restart() -> void:
	var p := _window("Restart the vigil?", 586, 332)
	_copy("This clears your gold, finds, upgrades and progress in all %d areas." % book.rooms.size(), p.x+56,p.y+141,474,19)
	_button(Rect2(p.x+47,p.y+229,209,52), "Keep playing", "back", -1, true, true)
	_button(Rect2(p.x+275,p.y+229,264,52), "Erase progress and restart", "reset")


func _notes() -> void:
	var entry: Array = STUDIES[note]
	var p := _window(entry[1], 848, 742)
	_image("res://assets/stills/%s" % entry[0], Rect2(p.x+40,p.y+112,768,432))
	_copy(entry[2],p.x+63,p.y+582,722,18)
	_button(Rect2(p.x+40,p.y+652,190,48), "Previous note", "note", -1)
	_center("%d  /  %d" % [note+1,STUDIES.size()], size.x*.5,p.y+683,200,17,GOLD)
	_button(Rect2(p.x+618,p.y+652,190,48), "Next note", "note", 1)


func _finds() -> void:
	var p := _window("Finds", 990, 721)
	var value: int = book.finds_value()
	_rule(p.x+42,p.y+112,906)
	_label("%d / %d found" % [book.found_count(),book.finds.size()], p.x+42,p.y+157,201,21,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d gold    ·    %d from finds" % [book.gold,book.sale_total()], p.x+250,p.y+156,405,15,GOLD)
	_button(Rect2(p.x+716,p.y+127,232,46), "Sell all  ·  %d gold" % value if value > 0 else "Sell all", "review", -1, value > 0)
	_rule(p.x+42,p.y+189,906)
	draw_line(p+Vector2(503,214),p+Vector2(503,663),RULE)
	for i in book.finds.size():
		var cell := Rect2(p+Vector2(42 + i%5*88, 214 + floori(i/5.0)*88), Vector2(83,83))
		var hover := _hit(cell, "select", i)
		var chosen: bool = game.selected == i
		var found: bool = book.discovered(i)
		draw_rect(cell, Color("302920") if chosen else Color("1e1c18") if found or hover else INK)
		draw_rect(cell, BRIGHT if chosen else GOLD if hover else RULE, false, 2 if chosen else 1)
		draw_rect(cell.grow(-5), Color("ac97691a"), false)
		if found:
			_image("res://assets/finds/%s.png" % book.finds[i].id, cell.grow(-4))
			if book.sold[i]:
				var at := cell.end - Vector2(12,12)
				draw_circle(at,9,INK)
				draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(6,-4)]),Color("b1d2c5"),1.7,true)
		else:
			_lock(cell.get_center(), .78)
	_center("Sold finds stay in the journal.",p.x+260,p.y+680,433,14,MUTED)
	_entry(p,game.selected)
	if review:
		_confirm_sale()


func _lock(at: Vector2, factor: float) -> void:
	var color := Color("9b875c")
	draw_arc(at+Vector2.UP*4*factor, 7*factor, PI, TAU, 20, color, 1.7, true)
	draw_rect(Rect2(at+Vector2(-10,-4)*factor,Vector2(20,15)*factor),color,false,1.5)
	_diamond(at+Vector2.DOWN*3*factor,2.2*factor,color)


func _entry(p: Vector2, i: int) -> void:
	var item: Dictionary = book.finds[i]
	var found: bool = book.discovered(i)
	var place: String = book.rooms[floori(item.pile/6.0)].name
	var mat := "scrap" if item.pile % 6 in [1,4] else "trash"
	var mid := p.x+726
	var at := Vector2(mid,p.y+326)
	_label("Nº %02d" % (i+1),p.x+532,p.y+235,68,14,GOLD)
	draw_circle(at,102,RULE,false,1,true)
	draw_circle(at,96,Color("e6c88c26"),false,1,true)
	if found:
		_image("res://assets/finds/%s.png" % item.id,Rect2(mid-122,p.y+204,244,244))
	else:
		_lock(at,2.0)
	_center(place.to_upper(),mid,p.y+463,390,14,GOLD)
	_center(item.name if found else "Undiscovered",mid,p.y+503,401,27,IVORY,serif)
	var detail: String = item.note if found else "Search the %s here. Clear the pile down to the last piece." % mat
	_copy(detail,mid-196,p.y+540,392,16)
	if not found:
		_center("Pile %d of 6  ·  %s" % [item.pile%6+1,mat],mid,p.y+633,384,15,GOLD)
	elif book.sold[i]:
		_center("Sold  ·  %d gold" % item.gold,mid,p.y+633,384,15,GOLD)
	else:
		_button(Rect2(mid-124,p.y+605,248,46),"Sell for %d gold" % item.gold,"single",-1,true,true)
	_center(game.sales,mid,p.y+680,393,15,BRIGHT)


func _confirm_sale() -> void:
	hits.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("030507d9"))
	var p := _window("Sell finds?", 559, 314, false)
	var count: int = book.found_count() - book.sold.count(true)
	var offer := "Sell one find" if count == 1 else "Sell all %d finds" % count
	_center("%s for %d gold?" % [offer,book.finds_value()], size.x*.5, p.y+146, 475, 21, IVORY, serif)
	_center("Sold finds stay in the journal.",size.x*.5,p.y+180,474,16,PAPER)
	_button(Rect2(p.x+38,p.y+223,231,49),"Cancel","cancel")
	_button(Rect2(p.x+290,p.y+223,231,49),"Confirm sale","confirm",-1,true,true)


func _view() -> Rect2:
	return Rect2(380,98,size.x-416,size.y-155)


func _fit() -> float:
	var extent := _view().size
	return minf(extent.x/MAP_SIZE.x,extent.y/MAP_SIZE.y)


func _limit_pan() -> void:
	var limit := ((MAP_SIZE * zoom - _view().size) * .5).max(Vector2.ZERO)
	pan = pan.clamp(-limit, limit)


func _magnify(factor: float, at: Vector2) -> void:
	var point := at - _view().get_center()
	var old := zoom
	zoom = clampf(zoom*factor,_fit(),3)
	pan = point - (point-pan)*(zoom/old)
	_limit_pan()


func _map_point(sheet: Rect2, point: Vector2) -> Vector2:
	return sheet.position + (MAP_ORIGIN + Vector2(point.x,-point.y)*MAP_SCALE)*zoom


func _focus_area(index: int) -> void:
	# Frame all six sites, including the cleared ones, to keep each view stable.
	focused_area = index
	var bounds := Rect2(game.points[index*6], Vector2.ZERO)
	for i in range(index*6+1, index*6+6):
		bounds = bounds.expand(game.points[i])
	var extent := bounds.grow(4.5).size*MAP_SCALE
	var view_size := _view().size
	zoom = clampf(minf(view_size.x/extent.x,view_size.y/extent.y),_fit(),1.0)
	var center := bounds.get_center()
	pan = (MAP_SIZE*.5 - MAP_ORIGIN - Vector2(center.x,-center.y)*MAP_SCALE)*zoom
	_limit_pan()


func _area_list() -> void:
	var view := _view()
	draw_rect(Rect2(36,view.position.y,332,view.size.y),Color("101c22"))
	_label("A R E A",50,view.position.y+24,100,13,GOLD)
	_label("CLEARED",260,view.position.y+24,93,13,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var row_height: float = (view.size.y - 70.0)/book.rooms.size()
	for i in book.rooms.size():
		var room: Dictionary = book.rooms[i]
		var total := int(room.units)*6
		var remaining: int = book.remaining(i)
		var row := Rect2(36,view.position.y+37+row_height*i,332,row_height)
		var hover := _hit(row,"area",i)
		var center := row.get_center().y
		if hover or focused_area == i:
			draw_rect(row,Color("dfb66a22") if hover else Color("dfb66a13"))
		if i == game.area:
			draw_rect(Rect2(row.position,Vector2(2,row_height)),Color("9ddfd6"))
		_center(str(i+1),63,center+4,33,14,GOLD)
		_label(room.name,86,center+4,167,15,BRIGHT if hover or focused_area == i else IVORY)
		if i == book.station:
			_shield(Vector2(265,center-1),.63)
		var progress := "%d / %d" % [total-remaining,total] if remaining else "Clear"
		_label(progress,277,center+4,76,14,PAPER if remaining else GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		_rule(86,row.end.y-2,267)
		if remaining < total:
			_rule(86,row.end.y-2,267.0*(total-remaining)/total,GOLD)
	_center("Select any area to zoom in",202,view.end.y-10,320,14,MUTED)


func _map() -> void:
	var view := _view()
	zoom = maxf(zoom,_fit())
	_limit_pan()
	draw_rect(Rect2(20,15,size.x-40,size.y-30),Color("0a1419fd"))
	draw_rect(Rect2(20,15,size.x-40,size.y-30),RULE,false)
	_label("Floor plan",43,57,272,25,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%s   ·   %s" % [ROMAN[game.area],book.rooms[game.area].name],43,82,386,15,GOLD)
	_area_list()
	var x := size.x - 743
	_button(Rect2(x,36,52,44),"−","smaller")
	_center("%d%%" % roundi(zoom*100),x+97,65,83,16,GOLD)
	_button(Rect2(x+142,36,52,44),"+","larger")
	_button(Rect2(x+213,36,106,44),"Fit   0","fit")
	_button(Rect2(x+332,36,106,44),"Width   W","width")
	_button(Rect2(x+451,36,106,44),"1 : 1","actual")
	_button(Rect2(x+570,36,131,44),"Close   Esc","back")
	var center := view.get_center()+pan
	var sheet := Rect2(center - MAP_SIZE*zoom*.5, MAP_SIZE*zoom)
	draw_rect(view,Color("050e12"))
	var tex := _art("res://assets/plan.png")
	if tex:
		var crop := sheet.intersection(view)
		var source := Rect2((crop.position-sheet.position)/zoom,crop.size/zoom)
		draw_texture_rect_region(tex,crop,source)
	var pos := _map_point(sheet, game.plan())
	var drone := _map_point(sheet, game.warden_plan())
	if view.grow(-14).has_point(drone):
		var marker := drone
		# Preserve the true position with a leader when the two glyphs overlap.
		if pos.distance_to(drone) < 31:
			var offset := Vector2.RIGHT if drone.x < view.get_center().x else Vector2.LEFT
			marker += offset*55
			draw_line(drone,marker,INK,4,true)
			draw_line(drone,marker,GOLD,1,true)
			_diamond(drone,3,GOLD)
		_shield(marker)
	if view.grow(-12).has_point(pos):
		draw_circle(pos,11,INK)
		draw_circle(pos,10,Color("9ddfd6"),false,2,true)
		var axis := Vector2.UP.rotated(-game.player.rotation.y)
		draw_colored_polygon(PackedVector2Array([pos+axis*8,pos-axis.rotated(.68)*7,pos-axis*2,pos-axis.rotated(-.68)*7]),Color("c7fff6"))
	draw_rect(view,RULE,false)
	draw_circle(Vector2(62,size.y-36),7,Color("9ddfd6"),false,2,true)
	_label("You",80,size.y-30,81,15,PAPER)
	_shield(Vector2(167,size.y-36),.8)
	_label(_station_label(),187,size.y-30,296,15,GOLD)
	_center("Drag to pan     ·     Scroll to zoom",size.x*.5,size.y-30,460,14,PAPER)
	_label("Handover within %.1f m" % book.warden_radius(),size.x-357,size.y-30,310,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)


func _action(action: String, index: int = -1) -> void:
	match action:
		"back": game.back()
		"quit": game.quit_game()
		"hide": game.hide_ui()
		"mute": game.mute()
		"reset": game.restart()
		"buy": game.buy(index)
		"note": note = posmod(note+index,STUDIES.size())
		"select":
			game.selected = index
			game.sales = ""
		"single": game.trade(false)
		"review": review = true
		"cancel": review = false
		"confirm":
			review = false
			game.trade(true)
		"area": _focus_area(index)
		"smaller": _magnify(1.0/1.5,_view().get_center())
		"larger": _magnify(1.5,_view().get_center())
		"fit":
			focused_area = -1
			zoom = _fit()
			pan = Vector2.ZERO
		"width":
			focused_area = -1
			zoom = _view().size.x/MAP_SIZE.x
			pan = Vector2(0,(MAP_SIZE.y*zoom-_view().size.y)*.5)
		"actual": _magnify(1.0/zoom,_view().get_center())
		_: game.open(action)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if game == null or game.mode == "walk" or game.mode != page:
		return
	if event is InputEventKey and event.pressed:
		if review:
			if event.keycode == KEY_ESCAPE:
				_action("cancel")
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
				_action("confirm")
			get_viewport().set_input_as_handled()
			return
		if page == "front" and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.echo:
			_action("walk")
			get_viewport().set_input_as_handled()
			return
		if page == "finds" and not event.echo:
			if event.keycode == KEY_A and book.finds_value() > 0:
				_action("review")
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and book.discovered(game.selected) and not book.sold[game.selected]:
				_action("single")
		if page == "map":
			match event.keycode:
				KEY_MINUS, KEY_KP_SUBTRACT: _action("smaller")
				KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: _action("larger")
				KEY_0, KEY_KP_0: _action("fit")
				KEY_1, KEY_KP_1: _action("actual")
				KEY_W: _action("width")
				_: return
			get_viewport().set_input_as_handled()
		elif page == "notes" and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			_action("note",1 if event.keycode == KEY_RIGHT else -1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		pointer = event.position
		if dragging and page == "map":
			focused_area = -1
			pan += event.relative
			_limit_pan()
		queue_redraw()
	elif event is InputEventMouseButton:
		pointer = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			dragging = false
			if not event.pressed:
				return
			for hit in hits:
				if hit.box.has_point(pointer):
					_action(hit.action,hit.index)
					hits.clear()
					return
			dragging = page == "map" and _view().has_point(pointer)
		elif page == "map" and event.pressed and _view().has_point(pointer):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				_magnify(1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .8,pointer)
				get_viewport().set_input_as_handled()
				queue_redraw()


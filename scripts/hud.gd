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
var marked_site := -1
var pointer := Vector2(-1, -1)
var beacon_visible := false
var beacon_wait := 0.0


const SYMBOLS := preload("res://assets/marks.svg")
const MARKS := [
	"hand","bag","broom","sort","warden","gold","trash","scrap",
	"armory","magnet","reach","station","speed","lock","check","plus",
	"compass","map","journal","notes","lamp","find","eye","arrow",
	"walk","mouse","left_mouse","right_mouse","pause","mute","sound","help",
	"gate","quit","restart","save","warning","back","trade","push",
	"nave","hall","council","archive","vestry","laundry","music","bell",
	"font","court","graves","altar","drawing","minus","fit","close",
	"survey","landmark"
]
const AREAS := [
	"nave", "hall", "council", "archive", "vestry", "laundry", "hall", "drawing",
	"music", "bell", "font", "court", "graves", "graves", "graves", "altar"
]
const GLYPHS := {
	"walk":"gate","quit":"quit","reset":"warning","restart":"restart","help":"help",
	"finds":"journal","map":"map","tools":"armory","notes":"notes","back":"back",
	"hide":"eye","mute":"mute","confirm":"check","single":"trade","review":"trade",
	"cancel":"back","smaller":"minus","larger":"plus","fit":"fit","width":"reach",
	"actual":"eye","end":"check","pause":"pause","front":"nave"
}
const VERDIGRIS := Color("9bd2c6")


func _icon(id: String, center: Vector2, diameter: float, tint: Color = GOLD) -> void:
	var index := MARKS.find(id)
	assert(index >= 0, "Missing symbol " + id)
	if index < 0:
		return
	var cell := SYMBOLS.get_size() / Vector2(8,8)
	var source := Rect2(Vector2(index % 8, floori(index / 8.0)) * cell,cell)
	var dest := Rect2((center - Vector2.ONE * diameter * .5).round(),Vector2.ONE * diameter)
	if page == "walk":
		draw_texture_rect_region(SYMBOLS,Rect2(dest.position+Vector2(1,1),dest.size),source,Color("050608d0"))
	draw_texture_rect_region(SYMBOLS,dest,source,tint)


func _key(center: Vector2, text: String, width: float = 26.0, tint: Color = IVORY) -> void:
	var key := Rect2((center-Vector2(width*.5,11)).round(),Vector2(width,22))
	draw_rect(Rect2(key.position+Vector2(0,2),key.size),Color("05080bea"))
	draw_rect(key, Color("11161af8"))
	draw_rect(key,Color(tint,.57),false,1)
	_rule(key.position.x+3,key.end.y-3,key.size.x-6,Color(tint,.15))
	_center(text,center.x,center.y+4,width-4,13,tint)


func _badge(symbol: String, point: Vector2, radius: float, ink: Color = GOLD) -> void:
	draw_circle(point,radius+2,Color("080f14db"))
	draw_circle(point,radius,ink,false,1.4,true)
	draw_circle(point,radius-4,Color(ink,.28),false,1.0,true)
	_icon(symbol,point,radius*1.32,ink)


func _corners(box: Rect2, tint: Color) -> void:
	for sx in [-1,1]:
		for sy in [-1,1]:
			var p := box.get_center() + box.size*.5*Vector2(sx,sy)
			var h := Vector2(-sx,0)
			var v := Vector2(0,-sy)
			draw_polyline(PackedVector2Array([p+h*32+v*7,p+h*18+v*7,p+(h+v)*11,p+h*7+v*18,p+h*7+v*32]),tint,1.15,true)
			_diamond(p+(h+v)*6,2.5,tint)


func _shortcut(at: Vector2, symbol: String, key: String, ink: Color = GOLD) -> void:
	_icon(symbol,at,25,ink)
	_key(at+Vector2(31,0),key,42 if key.length()>1 else 24)


func _reconsecration(at: Vector2) -> void:
	_label("Temple Reconsecration",at.x,at.y,182,16,PAPER)
	_label(book.progress_text(),at.x+188,at.y,78,17,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT)


func _inventory(at: Vector2, count: int, full: bool, handover: bool) -> void:
	var capacity: int = book.capacity()
	var hue := BRIGHT if full else GOLD
	_badge("hand" if capacity == 1 else "bag",at+Vector2(25,19),25,hue)
	_label("Hand" if capacity == 1 else "Bag",at.x+66,at.y+12,80,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d / %d" % [count,capacity],at.x+150,at.y+12,118,18,hue,HORIZONTAL_ALIGNMENT_RIGHT)
	var segments := mini(capacity,10)
	var step := 202.0/segments
	for k in segments:
		var start := at+Vector2(66+k*step,25)
		var filled := clampf(float(count)*segments/capacity-k,0.0,1.0)
		var length := step-3
		draw_rect(Rect2(start, Vector2(length,6)),Color("494641"))
		if filled > 0:
			draw_rect(Rect2(start,Vector2(length*filled,6)),hue)
		draw_rect(Rect2(start,Vector2(length,6)),RULE,false)
	_icon("trash",at+Vector2(15,68),29,PAPER)
	_label(str(book.trash),at.x+36,at.y+74,47,18,IVORY)
	_icon("scrap",at+Vector2(90,68),29,PAPER)
	_label(str(book.scrap),at.x+110,at.y+74,41,18,IVORY)
	_icon("arrow",at+Vector2(160,68),22,MUTED)
	_icon("gold",at+Vector2(198,68),29,BRIGHT)
	_label(str(book.price()),at.x+219,at.y+74,72,18,BRIGHT)
	if count > 0:
		_icon("trade" if handover else "warden",at+Vector2(14,106),25,hue)
		_label(_cargo_hint(handover),at.x+36,at.y+112,301,15,IVORY)
	else:
		_label("Trash  %d g     ·     Scrap  %d g" % [1+book.bonus(),3+book.bonus()],at.x,at.y+111,270,14,PAPER)


func _bell_hint(at: Vector2) -> void:
	if book.total_left() == 0:
		return
	if book.bell:
		var hint := "Survey Bell"
		var ink := GOLD
		if game.ping_time > 0:
			hint = "Tracking   ·   %d s" % ceili(game.ping_time)
			ink = BRIGHT
		elif game.ping_wait > 0:
			hint = "Ready in %d s" % ceili(game.ping_wait)
			ink = MUTED
		_icon("survey",at+Vector2(-15,0),29,ink)
		_key(at+Vector2(-194,0),"G",26,ink)
		_label(hint,at.x-170,at.y+5,126,15,ink,HORIZONTAL_ALIGNMENT_RIGHT)
	elif book.bell_unlocked() and book.total_left() > 0 and game.near_warden():
		_icon("survey",at+Vector2(-15,0),29,GOLD)
		_key(at+Vector2(-194,0),"5")
		_label("Survey Bell   ·   %d g" % book.BELL_PRICE,at.x-172,at.y+5,133,14,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)


func _equipment(at: Vector2) -> void:
	_bell_hint(at+Vector2(0,-35))
	var upgrades := 0
	for i in book.tools.size():
		if not book.locked(i) and book.cost(i) >= 0 and book.cost(i) <= book.gold and not book.completed:
			upgrades += 1
	var ink := BRIGHT if upgrades else GOLD
	_key(at+Vector2(-194,3),"U")
	_label("Upgrades",at.x-174,at.y+10,107,20,ink,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	_badge("armory",at+Vector2(-26,15),25,ink)
	if upgrades:
		draw_circle(at+Vector2(-7,-4),11,GOLD)
		_center(str(upgrades),at.x-7,at.y,20,13,INK)
	if book.completed:
		_label("Vigil complete",at.x-252,at.y+38,188,15,PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	elif book.levels[1] < 2 or book.levels[0] == 0:
		var i := 1 if book.levels[1] < 2 else 0
		_icon("bag" if i == 1 else "broom",at+Vector2(-195,32),23,GOLD)
		var step := "%d slots" % int(book.tools[1].values[book.levels[1]+1]) if i == 1 else "Straw"
		_label(step,at.x-176,at.y+37,64,14,PAPER)
		_icon("gold",at+Vector2(-108,32),20,GOLD)
		_label(str(book.cost(i)),at.x-93,at.y+37,38,15,BRIGHT)
	else:
		var tool := "hand"
		if game.broom_equipped:
			tool = "push" if game.push_mode else "broom"
		_icon(tool,at+Vector2(-193,33),25,GOLD)
		_label("%.1f m" % (book.reach() if game.broom_equipped else 2.5),at.x-173,at.y+38,64,15,PAPER)
		_icon("magnet" if book.levels[0] >= 4 else "reach",at+Vector2(-108,33),21,GOLD)
		_label("×%d" % (book.power() if game.broom_equipped else 1),at.x-92,at.y+38,42,15,PAPER)
	_shortcut(at+Vector2(-199,81),"compass","X")
	_shortcut(at+Vector2(-120,81),"notes","N")
	if book.levels[3] >= 2:
		_shortcut(at+Vector2(-42,81),"station","R")
	else:
		_shortcut(at+Vector2(-42,81),"eye","H")


func _field_keys(at: Vector2) -> void:
	if book.levels[0] == 0:
		_icon("walk",at+Vector2(-150,0),23,PAPER)
		_key(at+Vector2(-100,0),"WASD",57)
		_icon("speed",at+Vector2(-23,0),24,PAPER)
		_key(at+Vector2(23,0),"Shift",51)
		_shortcut(at+Vector2(107,0),"lamp","F")
	elif game.broom_equipped:
		var pushing: bool = game.push_mode
		_shortcut(at+Vector2(-215,0),"hand","E")
		_icon("left_mouse",at+Vector2(-121,0),24,BRIGHT)
		_icon("push" if pushing else "bag",at+Vector2(-91,0),25,BRIGHT)
		_label("Push" if pushing else "Gather",at.x-71,at.y+5,65,15,BRIGHT)
		_key(at+Vector2(19,0),"B")
		_label("Gather" if pushing else "Push",at.x+40,at.y+5,64,14,IVORY)
		_icon("right_mouse",at+Vector2(141,0),24,PAPER)
		_label("Stow",at.x+160,at.y+5,58,14,IVORY)
	else:
		_shortcut(at+Vector2(-143,0),"hand","E")
		_icon("right_mouse",at+Vector2(-25,0),24,PAPER)
		_label("Equip",at.x-5,at.y+5,69,14,IVORY)
		_icon("left_mouse",at+Vector2(90,0),24,PAPER)
		_label("Take",at.x+108,at.y+5,59,14,IVORY)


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


func _bell_marker() -> void:
	var camera: Camera3D = game.eyes
	var point: Vector3 = game.ping_point() + Vector3.UP*.32
	if camera.is_position_behind(point):
		return
	var at := camera.unproject_position(point)
	if not Rect2(Vector2.ZERO,size).has_point(at):
		return
	at = at.clamp(Vector2(27,28),size-Vector2(27,82))
	if absf(at.x-size.x*.5) < 45 and absf(at.y-size.y*.5) < 50:
		at.y = size.y*.5-51
	_badge("survey",at,17,BRIGHT)
	_diamond(at+Vector2(0,24),4,BRIGHT)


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
	draw_circle(point,19,GOLD,false,1.0,true)
	draw_colored_polygon(PackedVector2Array([point+axis*13,point-axis.rotated(.68)*11,
			point-axis*3,point-axis.rotated(-.68)*11]),BRIGHT)
	_icon("warden" if to_warden else "survey",point-Vector2(47,0),29,BRIGHT)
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
			if marked_site >= 0:
				_focus_area(floori(marked_site/6.0))
		else:
			marked_site = -1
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
	var load_count: int = book.trash + book.scrap
	var full: bool = load_count >= book.capacity()
	var handover: bool = load_count > 0 and game.near_warden()
	var to_warden: bool = game.guide_warden
	draw_texture_rect(shade, Rect2(0, 0, size.x, 296), false)
	draw_texture_rect(base_shade, Rect2(0, bottom-220, size.x, 220), false)
	_badge(AREAS[game.area],Vector2(66,59),30,GOLD)
	_label(room.name,112,57,358,29,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_reconsecration(Vector2(112,82))
	if game.note_time > 0.0:
		var alpha := minf(1.0, game.note_time * 2.0)
		_copy(room.note,40,124,353,17,false,Color(PAPER,alpha))
	_icon("gold",Vector2(right-15,44),36,BRIGHT)
	_label(str(book.gold),right-268,54,223,32,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	_shortcut(Vector2(right-222,90),"journal","J")
	_shortcut(Vector2(right-143,90),"map","P")
	_shortcut(Vector2(right-63,90),"pause","Esc")
	if game.pickup >= 0:
		_discovery(right, game.pickup)
	if beacon_visible and (load_count > 0 or to_warden) and not handover:
		_beacon()
	if game.ping_time > 0:
		_bell_marker()
	var center := size * .5
	if game.target >= 0 and game.broom_equipped and game.push_mode:
		draw_circle(center, 14, Color("040509a0"))
		_icon("push",center,21,BRIGHT)
	elif handover:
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
	_inventory(Vector2(42,bottom-141),load_count,full,handover)
	var guiding: bool = not handover if to_warden else game.ping_time > 0
	if guiding and game.guide_distance > .05:
		_compass(to_warden)
	_center(game.prompt(),mid,bottom-60,656,22,BRIGHT if game.target >= 0 or handover or full else IVORY,serif)
	_field_keys(Vector2(mid,bottom-29))
	_equipment(Vector2(right,bottom-118))

func _discovery(right: float, index: int) -> void:
	var item: Dictionary = book.finds[index]
	var rect := Rect2(right-344, 113, 344, 103)
	draw_rect(rect, Color("0a0c10e6"))
	draw_rect(Rect2(rect.position, Vector2(2,rect.size.y)), GOLD)
	_rule(rect.position.x, rect.position.y, rect.size.x)
	_rule(rect.position.x, rect.end.y, rect.size.x)
	_image("res://assets/finds/%s.png" % item.id, Rect2(right-335, 120, 87, 87))
	_icon("find",Vector2(right-227,136),22,GOLD)
	_label("NEW FIND",right-209,141,97,13,GOLD)
	_icon("gold",Vector2(right-90,136),21,BRIGHT)
	_label(str(item.gold),right-74,141,60,14,BRIGHT)
	_label(item.name, right-235, 171, 225, 20, IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)
	_shortcut(Vector2(right-223,195),"journal","J")


func _hit(rect: Rect2, action: String, index: int = -1) -> bool:
	hits.append({"box":rect, "action":action, "index":index})
	return rect.has_point(pointer)


func _button(rect: Rect2, text: String, action: String, index: int = -1, enabled: bool = true, accent: bool = false) -> void:
	var hover := enabled and _hit(rect, action, index)
	draw_rect(rect, Color("4a3926") if hover else Color("292722") if accent else Color("15181b"))
	draw_rect(rect, BRIGHT if hover else GOLD if accent and enabled else RULE, false)
	var ink := BRIGHT if hover or accent and enabled else IVORY if enabled else Color("83817e")
	var symbol: String = GLYPHS.get(action,"")
	if action == "note":
		symbol = "back" if index < 0 else "arrow"
	elif action == "back" and text.begins_with("Close"):
		symbol = "close"
	var pt := rect.get_center()
	var alone := text in ["+","−"]
	if symbol.is_empty():
		_center(text,pt.x,pt.y+6,rect.size.x-16,16,ink)
		return
	var display := "" if alone else text
	var w := minf(rect.size.x-50,plain.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	if display:
		_icon(symbol,pt-Vector2(w*.5+6,0),23,GOLD if enabled else MUTED)
		_center(display,pt.x+15,pt.y+6,rect.size.x-45,16,ink)
	else:
		_icon(symbol,pt,25,GOLD if enabled else MUTED)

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
	_corners(rect,Color("c5aa70ac"))
	_icon(GLYPHS.get(page,"nave"),Vector2(mid,p.y+34),36,GOLD)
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
	var symbol: String = GLYPHS.get(action,"gate")
	if action == "mute" and game.muted:
		symbol = "sound"
	_icon(symbol,Vector2(rect.position.x+20,y-6),27,BRIGHT if hover else GOLD)
	_label(title, rect.position.x+49, y, rect.size.x-148, 17, BRIGHT if hover else IVORY)
	if shortcut.length() <= 3:
		_key(Vector2(rect.end.x-26,y-5),shortcut,42 if shortcut.length()>1 else 26,PAPER)
	else:
		_icon("arrow", Vector2(rect.end.x-26,y-6),23,GOLD)

func _front() -> void:
	var cx := size.x * .5
	var cy := size.y * .50
	var rect := Rect2(cx-346, cy-270, 692, 540)
	draw_rect(rect, Color("080f13e6"))
	draw_rect(rect, RULE, false)
	draw_rect(rect.grow(-7), Color("d7b77933"), false)
	_corners(rect,GOLD)
	_image("res://assets/rose.svg", Rect2(cx-41,cy-227,82,82))
	_center("T H E    F I R S T    V I G I L", cx, cy-101, 570, 14, GOLD)
	_center("Reconsecration", cx, cy-26, 616, 68, IVORY, serif)
	for i in 4:
		var pt := Vector2(cx-154.5+103*i,cy+35)
		if i:
			_rule(pt.x-75,pt.y,47,RULE)
			_icon("arrow",pt-Vector2(51.5,0),21,GOLD)
		_badge(["hand","warden","gold","broom"][i],pt,25)
		_center(["Gather","Deliver","Earn","Upgrade"][i],pt.x,cy+84,101,15,PAPER)
	_button(Rect2(cx-174,cy+107,348,51), "Continue the vigil" if book.progress() > 0 else "Enter the temple", "walk", -1, true, true)
	_button(Rect2(cx-174,cy+170,165,40), "How to play", "help")
	_button(Rect2(cx+9,cy+170,165,40), "Quit", "quit")
	_icon("gate",Vector2(cx-88,cy+236),21,PAPER)
	_key(Vector2(cx-43,cy+236),"Enter",57)
	_shortcut(Vector2(cx+43,cy+236),"sound" if not game.muted else "mute","M")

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
	_icon("save" if book.save_ok else "warning",p+Vector2(155 if book.save_ok else 116,606),20,VERDIGRIS if book.save_ok else BRIGHT)
	_center(status,size.x*.5+12,p.y+611,409,14,MUTED if book.save_ok else BRIGHT)
	_button(Rect2(p.x+43, p.y+639, 220, 47), "Restart vigil", "restart")
	_button(Rect2(p.x+285, p.y+639, 220, 47), "Quit game", "quit")


func _help_cycle(p: Vector2) -> void:
	var steps := [
		["hand", "Pick up", "One piece at a time"],
		["bag", "Carry", "1 by hand   ·   5+ in a bag"],
		["warden", "Deliver", "E or Q within %.1f m" % book.warden_radius()],
		["gold", "Earn gold", "Trash  %d   ·   Scrap  %d" % [1+book.bonus(),3+book.bonus()]],
		["broom", "Upgrade", "Bag II unlocks the broom"]
	]
	# The thin line returns from the broom to the first pickup.
	var edge := PackedVector2Array()
	for point: Vector2 in [Vector2(972,0),Vector2(1026,0),Vector2(1036,10),
			Vector2(1036,78),Vector2(1026,88),Vector2(54,88),Vector2(44,78),
			Vector2(44,10),Vector2(54,0),Vector2(108,0)]:
		edge.append(p + point)
	draw_polyline(edge, RULE, 1.0, true)
	_diamond(p + Vector2(540,88), 3.5, GOLD)
	for i in steps.size():
		var entry: Array = steps[i]
		var c := p + Vector2(144 + 198*i,0)
		if i:
			_rule(c.x-161,c.y,125)
		var tip := c - Vector2(43,0)
		draw_polyline(PackedVector2Array([tip+Vector2(-8,-4),tip,tip+Vector2(-8,4)]), GOLD, 1.5, true)
		draw_circle(c, 34, Color("342b20") if i == 2 else Color("1b1e1e"))
		draw_circle(c, 34, GOLD if i == 2 else RULE, false, 1.3, true)
		draw_circle(c, 30, RULE, false, 1.0, true)
		_icon(entry[0], c, 46 if i == 2 else 41, BRIGHT if i == 2 else GOLD)
		_center(entry[1], c.x, c.y+56, 180, 20, IVORY, serif)
		_center(entry[2], c.x, c.y+76, 178, 14, PAPER)


func _help_keys(p: Vector2, title: String, rows: Array) -> void:
	_center(title, p.x+155, p.y, 300, 20, BRIGHT, serif)
	_rule(p.x,p.y+13,310)
	for i in rows.size():
		var row: Array = rows[i]
		var c := p + Vector2(0,39 + (35 if rows.size() > 6 else 40)*i)
		_icon(row[0], c+Vector2(14,0), 25, GOLD)
		var key_text: String = row[1]
		var key_width := clampf(16 + 8*key_text.length(),28,86)
		_key(c+Vector2(77,0),key_text,key_width)
		_label(row[2],c.x+128,c.y+5,182,15,IVORY)


func _help() -> void:
	var p := _window("How to play", 1080, 745)
	_center("Every piece you pick up helps reconsecrate the temple. Deliver your last load to finish the vigil.", p.x+540, p.y+119, 974, 17, PAPER)
	_help_cycle(p + Vector2(0,172))
	for x in [369,711]:
		draw_line(p+Vector2(x,288),p+Vector2(x,551),RULE)
	_help_keys(p+Vector2(43,299), "Movement & cleanup", [
		["walk", "WASD", "Walk · nudge debris"],
		["speed", "Shift", "Run"],
		["mouse", "Mouse", "Look around"],
		["hand", "E / Space", "Take one piece"],
		["left_mouse", "Left click", "Take or hold to sweep"],
		["push", "B", "Switch Push / Gather"],
		["right_mouse", "Right click", "Equip or stow broom"]
	])
	_help_keys(p+Vector2(385,299), "Trade & equipment", [
		["warden", "E / Q", "Hand over your load"],
		["station", "R", "Assign post · Warden II"],
		["compass", "X", "Track the Warden"],
		["armory", "U / Tab", "Open upgrades"],
		["gold", "1–4", "Buy a rank"],
		["survey", "5", "Buy Survey Bell at 50%"],
		["journal", "J", "Inspect or sell finds"]
	])
	_help_keys(p+Vector2(727,299), "Exploration & display", [
		["map", "P", "Inspect the plan"],
		["survey", "G", "Track nearest piece"],
		["notes", "N", "Read field notes"],
		["lamp", "F", "Toggle the lamp"],
		["eye", "H", "Hide or show controls"],
		["mute", "M", "Mute or restore sound"],
		["pause", "Esc", "Pause or go back"]
	])
	_rule(p.x+43,p.y+571,994)
	_icon("survey",p+Vector2(63,612),36,GOLD)
	_label("At 50%, buy the brass Survey Bell from the Warden.",p.x+97,p.y+607,425,16,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d gold   ·   Tracks one piece for up to 12 s   ·   6 s cooldown" % book.BELL_PRICE,p.x+97,p.y+629,425,14,PAPER)
	_icon("push",p+Vector2(570,612),36,GOLD)
	_label("Push slides debris along the floor, even with a full bag.",p.x+604,p.y+607,433,16,IVORY, HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("Gather fills your bag. Rare finds go straight to your journal.",p.x+604,p.y+629,433,14,PAPER)
	_button(Rect2(p.x+400,p.y+663,280,47), "Return to the temple", "walk", -1, true, true)


func _tool_stats(index: int, level: int) -> String:
	var tool: Dictionary = book.tools[index]
	var value: float = tool.values[level]
	match index:
		0:
			return "%d × %.1f m" % [int(value),tool.reach[level]]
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
				return "Hold left click to push. Press B to gather into your bag."
			if level == 1:
				return "Broom II opens the Warden branch.     ·     B   Switch Push / Gather"
			return "Pieces per sweep   ×   reach in metres     ·     B   Switch Push / Gather"
		1:
			if level < 2:
				return "Bag II holds ten pieces and opens the broom branch."
			return "More salvage per trip to the Warden."
		2:
			return "Extra gold for every piece of trash and scrap."
		_:
			if level < 2:
				return "Warden II grants a permit to assign a post with R."
			return "R   Station the Warden here. Trade in person with E or Q."


func _tree_seal(at: Vector2, symbol: String, tint: Color) -> void:
	draw_circle(at,39,INK)
	draw_circle(at,39,tint,false,1.4,true)
	draw_circle(at,35,RULE,false,1.0,true)
	for direction in [Vector2.LEFT,Vector2.RIGHT]:
		_diamond(at+direction*39,4.3,tint)
	_icon(symbol,at,57,tint)


func _tree_gate(at: Vector2, caption: String, open_gate: bool) -> void:
	var tint := GOLD if open_gate else MUTED
	draw_circle(at,15,INK)
	draw_circle(at,15,tint,false,1.0,true)
	_icon("check" if open_gate else "lock",at,18,tint)
	_center(caption,at.x,at.y+34,77,13,tint)


func _tree_links(p: Vector2) -> void:
	# Each small seal sits on its prerequisite edge.
	_rule(p.x+133,p.y+365,56,GOLD)
	_rule(p.x+429,p.y+365,74,GOLD if not book.locked(0) else RULE)
	_tree_gate(p+Vector2(466,365),"Bag II",not book.locked(0))
	_rule(p.x+743,p.y+365,23,GOLD if not book.locked(2) else RULE)
	for i in [2,3]:
		var tint := GOLD if not book.locked(i) else RULE
		var sign_y := -1 if i == 2 else 1
		var bend := p+Vector2(766,365+sign_y*130)
		draw_polyline(PackedVector2Array([p+Vector2(766,365),
			bend-Vector2(0,sign_y*13),bend+Vector2(13,0),bend+Vector2(109,0)]),tint,1.3,true)
		_tree_gate(bend+Vector2(58,0),"Broom I" if i == 2 else "Broom II",not book.locked(i))
	_diamond(p+Vector2(766,365),4.5,GOLD if not book.locked(2) else MUTED)
	_tree_seal(p+Vector2(94,365),"hand",GOLD)
	_center("By hand",p.x+94,p.y+433,145,20,IVORY,serif)


func _tree_node(i: int, at: Vector2, clear: bool) -> bool:
	var tool: Dictionary = book.tools[i]
	var tier: int = book.levels[i]
	var cost: int = book.cost(i)
	var done := cost < 0 or clear
	var locked: bool = book.locked(i) and not clear
	var affordable: bool = not done and not locked and book.gold >= cost
	var box := Rect2(at-Vector2(120,115),Vector2(240,230))
	var hover := box.has_point(pointer)
	if not done and not locked:
		_hit(box,"buy",i)
	var ink := Color("817e73") if locked else BRIGHT if hover or affordable else GOLD
	var edge := Color("514e46") if locked else GOLD if hover or affordable else Color("8a734e")
	var fill := Color("15191b") if locked else Color("30281c") if hover else Color("1e2020")
	# Cut corners and a raised centre form a small engraved frame.
	var frame := PackedVector2Array()
	for point in [Vector2(-120,-75),Vector2(-101,-94),Vector2(-44,-94),
			Vector2(0,-119),Vector2(44,-94),Vector2(101,-94),Vector2(120,-75),
			Vector2(120,100),Vector2(105,115),Vector2(-105,115),
			Vector2(-120,100),Vector2(-120,-75)]:
		frame.append(at+point)
	draw_colored_polygon(frame,fill)
	draw_polyline(frame,edge,1.4,true)
	for side in [-1,1]:
		var x: float = at.x+side*112
		draw_line(Vector2(x,at.y-72),Vector2(x,at.y+95),RULE)
		_diamond(Vector2(x,at.y-72),3,edge)
		_diamond(Vector2(x,at.y+95),3,edge)
	_tree_seal(at+Vector2(0,-62),["broom","bag","sort","warden"][i],ink)
	var next := tier if done else tier+1
	var title: String = tool.name
	if i == 0:
		title = BROOMS[next]
	if next > 0:
		title += "   " + ROMAN[next-1]
	_center(title,at.x,at.y+3,212,21,MUTED if locked else IVORY,serif)
	if done:
		_center(_tool_stats(i,tier),at.x,at.y+30,200,16,PAPER)
	else:
		_center(_tool_stats(i,tier),at.x-54,at.y+30,94,15,MUTED)
		_icon("arrow",at+Vector2(0,24),18,ink)
		_center(_tool_stats(i,next),at.x+54,at.y+30,94,15,ink)
	var count: int = tool.cost.size()
	var first := at.x - (count-1)*10
	_rule(first,at.y+51,(count-1)*20,RULE)
	for k in count:
		var pip := Vector2(first+k*20,at.y+51)
		_diamond(pip,5.5,GOLD if k < tier else Color("655f52"))
		if k == tier and not locked and not done:
			_diamond(pip,4.3,INK)
			_diamond(pip,2.4,BRIGHT)
	var price := at+Vector2(0,86)
	_rule(at.x-96,at.y+67,192,RULE)
	if done:
		_icon("check",price-Vector2(44,0),20,GOLD)
		_center("Max" if cost < 0 else "Equipped",price.x+10,price.y+6,85,16,IVORY)
	else:
		if locked:
			_icon("lock",price-Vector2(76,0),20,ink)
		else:
			_key(price-Vector2(76,0),str(i+1),28,ink)
		_icon("gold",price-Vector2(14,0),24,ink)
		_label(str(cost),price.x+5,price.y+7,52,21,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)
		if affordable:
			_icon("plus",price+Vector2(79,0),22,BRIGHT)
	return hover


func _tree_award(pos: Vector2, symbol: String, title: String, text: String, active: bool) -> void:
	var tint := BRIGHT if active else MUTED
	draw_circle(pos,29,INK)
	draw_circle(pos,29,GOLD if active else RULE,false,1.2,true)
	_icon(symbol,pos,43,tint)
	_label(title,pos.x+45,pos.y-2,232,19,tint,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label(text,pos.x+45,pos.y+20,232,14,PAPER if active else MUTED)


func _bell_offer(at: Vector2, clear: bool) -> void:
	var box := Rect2(at,Vector2(734,89))
	var available: bool = not clear and not book.bell and book.bell_unlocked() and game.near_warden() and book.gold >= book.BELL_PRICE
	var hover := available and _hit(box,"buy_bell")
	var ink := BRIGHT if available else GOLD
	draw_rect(box,Color("362c1d") if hover else Color("1e2020"))
	draw_rect(box,ink if available else RULE,false)
	_corners(box,ink if available else RULE)
	_badge("survey",at+Vector2(55,45),30,ink)
	_label("Brass Survey Bell",at.x+104,at.y+36,211,22,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_key(at+Vector2(337,29),"G",26,ink)
	_label("Track the nearest piece",at.x+362,at.y+34,181,15,PAPER)
	_label("Until collected or 12 s   ·   6 s cooldown",at.x+320,at.y+62,243,14,MUTED)
	var status := "Buy from the Warden"
	if book.bell:
		status = "Ring with G"
	elif clear:
		status = "Temple reconsecrated"
	elif not book.bell_unlocked():
		status = "Warden   ·   Unlocks at 50%"
	elif not game.near_warden():
		status = "Visit the Warden to buy"
	elif not available:
		status = "%d more gold needed" % (book.BELL_PRICE-book.gold)
	_label(status,at.x+104,at.y+62,205,15,ink)
	draw_line(at+Vector2(572,14),at+Vector2(572,75),RULE)
	if book.bell:
		_icon("check",at+Vector2(612,44),22,VERDIGRIS)
		_label("Owned",at.x+632,at.y+50,74,17,VERDIGRIS)
	else:
		_key(at+Vector2(613,44),"5",28,ink if available else MUTED)
		_icon("gold",at+Vector2(650,44),25,ink)
		_label(str(book.BELL_PRICE),at.x+669,at.y+51,49,21,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)


func _tools() -> void:
	var p := _window("Upgrades",1160,746)
	var clear: bool = book.total_left() == 0
	var ranks := 0
	var limit := 0
	for i in book.tools.size():
		ranks += int(book.levels[i])
		limit += book.tools[i].cost.size()
	_icon("armory",p+Vector2(67,66),46,GOLD)
	_label("%d / %d" % [ranks,limit],p.x+103,p.y+74,155,24,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_icon("gold",p+Vector2(1042,66),38,GOLD)
	_label(str(book.gold),p.x+876,p.y+75,135,28,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	_tree_links(p)
	var sites := [Vector2(623,365),Vector2(309,365),Vector2(995,235),Vector2(995,495)]
	var focus := -1
	for i in sites.size():
		if _tree_node(i,p+sites[i],clear):
			focus = i
	var hint := "Select a seal or press its number to buy a rank." if ranks < limit else "All ranks purchased."
	if clear:
		hint = "Vigil complete" if book.completed else "Deliver your last load to the Warden."
	elif focus >= 0:
		hint = _tool_detail(focus,book.levels[focus])
		if not book.locked(focus) and book.cost(focus) > book.gold:
			hint += "   ·   %d more gold" % (book.cost(focus)-book.gold)
	if not game.sales.is_empty():
		hint = game.sales
	_bell_offer(p+Vector2(43,493),clear)
	_center(hint,p.x+410,p.y+612,734,17,BRIGHT if game.sales else PAPER,serif)
	_rule(p.x+43,p.y+631,1074)
	_tree_award(p+Vector2(85,682),"magnet","Magnetic edge   ·   Broom IV",
			"Wider sweep for metal",book.levels[0] >= 4)
	_tree_award(p+Vector2(832,682),"station","Station permit   ·   Warden II",
			"R   Assign a trading post",book.levels[3] >= 2)
	_button(Rect2(p.x+448,p.y+659,264,48),"Return to the temple","walk")

func _end() -> void:
	var p := _window("Vigil complete", 608, 479)
	_copy(book.ending, p.x+67, p.y+143, 474, 20)
	_reconsecration(p+Vector2(70,226))
	_icon("gold",p+Vector2(402,219),37,GOLD)
	_label(str(book.total_earned()),p.x+430,p.y+224,109,25,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("Gold earned",p.x+430,p.y+243,109,13,PAPER)
	_row(Rect2(p.x+53,p.y+265,502,48), "Finds   ·   %d / %d" % [book.found_count(), book.finds.size()], "J", "finds")
	_button(Rect2(p.x+53,p.y+328,502,48), "Revisit the temple", "walk")
	_button(Rect2(p.x+53,p.y+393,502,43), "Start again", "restart")


func _restart() -> void:
	var p := _window("Restart the vigil?", 586, 332)
	_copy("This clears your gold, finds, equipment and temple progress.", p.x+56,p.y+141,474,19)
	_button(Rect2(p.x+47,p.y+229,209,52), "Keep playing", "back", -1, true, true)
	_button(Rect2(p.x+275,p.y+229,264,52), "Erase progress and restart", "reset")


func _notes() -> void:
	var entry: Array = STUDIES[note]
	var p := _window(entry[1], 848, 742)
	_image("res://assets/stills/%s" % entry[0], Rect2(p.x+40,p.y+112,768,432))
	_copy(entry[2],p.x+63,p.y+582,722,18)
	_button(Rect2(p.x+40,p.y+652,190,48), "Previous note", "note", -1)
	for i in STUDIES.size():
		var mark := p+Vector2(343+54*i,676)
		var hover := _hit(Rect2(mark-Vector2(22,22),Vector2(44,44)),"page_note",i)
		if i == note or hover:
			draw_circle(mark,21,GOLD if i == note else RULE,false,1.4,true)
		_icon(["warden","journal","eye","altar"][i],mark,29,BRIGHT if i == note or hover else MUTED)
	_button(Rect2(p.x+618,p.y+652,190,48), "Next note", "note", 1)


func _finds() -> void:
	var p := _window("Finds", 990, 721)
	var value: int = book.finds_value()
	_rule(p.x+42,p.y+112,906)
	_icon("find",p+Vector2(61,150),33,GOLD)
	_label("%d / %d found" % [book.found_count(),book.finds.size()],p.x+89,p.y+157,173,21,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_icon("gold",p+Vector2(293,150),29,BRIGHT)
	_label(str(book.gold),p.x+316,p.y+157,116,19,IVORY)
	_icon("trade",p+Vector2(443,150),29,GOLD)
	_label("%d from finds" % book.sale_total(),p.x+470,p.y+156,210,15,PAPER)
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
			var location: int = floori(book.finds[i].pile/6.0)
			_icon(AREAS[location],cell.get_center(),35,Color("a69270") if chosen or hover else Color("7a705d"))
			_icon("lock",cell.end-Vector2(15,15),14,MUTED)
	_center("Room symbols mark where to search.",p.x+260,p.y+680,433,14,MUTED)
	_entry(p,game.selected)
	if review:
		_confirm_sale()



func _entry(p: Vector2, i: int) -> void:
	var item: Dictionary = book.finds[i]
	var found: bool = book.discovered(i)
	var place: String = book.rooms[floori(item.pile/6.0)].name
	var mid := p.x+726
	var at := Vector2(mid,p.y+326)
	_label("Nº %02d" % (i+1),p.x+532,p.y+235,68,14,GOLD)
	draw_circle(at,102,RULE,false,1,true)
	draw_circle(at,96,Color("e6c88c26"),false,1,true)
	if found:
		_image("res://assets/finds/%s.png" % item.id,Rect2(mid-122,p.y+204,244,244))
	else:
		_icon(AREAS[floori(item.pile/6.0)],at,121,GOLD)
		_badge("lock",at+Vector2(64,67),24)
	_center(place.to_upper(),mid,p.y+463,390,14,GOLD)
	_center(item.name if found else "Undiscovered",mid,p.y+503,401,27,IVORY,serif)
	var detail: String = item.note if found else "The journal marks the original location of this find."
	_copy(detail,mid-196,p.y+540,392,16)
	if not found:
		var box := Rect2(mid-125,p.y+598,250,54)
		if _hit(box,"locate",int(item.pile)):
			draw_rect(box,Color("e2be8111"))
		_icon("landmark",Vector2(mid-74,p.y+624),30,GOLD)
		_center("Show on plan",mid+16,p.y+630,166,17,BRIGHT)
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
	# Frame the architecture using original coordinates, independent of loose pieces.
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


func _plan_pin(sheet: Rect2, view: Rect2, point: Vector2, glyph: String) -> void:
	var at := _map_point(sheet,point)
	if not view.grow(-5).has_point(at):
		return
	var direction := Vector2.UP if glyph == "survey" else Vector2.DOWN
	var label := (at + direction*43).clamp(view.position+Vector2(19,19),view.end-Vector2(19,19))
	draw_line(at,label,INK,4,true)
	draw_line(at,label,GOLD,1.4,true)
	_diamond(at,4,BRIGHT)
	_badge(glyph,label,16,BRIGHT)


func _plan_markers(sheet: Rect2, view: Rect2) -> void:
	if marked_site >= 0:
		_plan_pin(sheet,view,game.points[marked_site],"landmark")
	if game.ping_time > 0:
		var point: Vector3 = game.ping_point()
		_plan_pin(sheet,view,Vector2(point.x,-point.z),"survey")


func _area_list() -> void:
	var view := _view()
	draw_rect(Rect2(36,view.position.y,332,view.size.y),Color("101c22"))
	_label("A R E A",50,view.position.y+24,100,13,GOLD)
	var row_height: float = (view.size.y - 70.0)/book.rooms.size()
	for i in book.rooms.size():
		var room: Dictionary = book.rooms[i]
		var row := Rect2(36,view.position.y+37+row_height*i,332,row_height)
		var hover := _hit(row,"area",i)
		var center := row.get_center().y
		if hover or focused_area == i:
			draw_rect(row,Color("dfb66a22") if hover else Color("dfb66a13"))
		if i == game.area:
			draw_rect(Rect2(row.position,Vector2(2,row_height)),Color("9ddfd6"))
		_icon(AREAS[i],Vector2(80,center-1),23,GOLD)
		_center(str(i+1),52,center+4,21,13,MUTED)
		_label(room.name,104,center+4,209,15,BRIGHT if hover or focused_area == i else IVORY)
		if i == book.station:
			_shield(Vector2(337,center-1),.63)
		_rule(104,row.end.y-2,247)
	_center("Select any area to zoom in",202,view.end.y-10,320,14,MUTED)


func _map() -> void:
	var view := _view()
	zoom = maxf(zoom,_fit())
	_limit_pan()
	draw_rect(Rect2(20,15,size.x-40,size.y-30),Color("0a1419fd"))
	draw_rect(Rect2(20,15,size.x-40,size.y-30),RULE,false)
	_icon("map",Vector2(61,50),32,GOLD)
	_label("Floor plan",88,57,240,25,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%s   ·   %s" % [ROMAN[game.area],book.rooms[game.area].name],43,82,386,15,GOLD)
	_area_list()
	_reconsecration(Vector2(386,64))
	var x := size.x - 743
	_button(Rect2(x,36,52,44),"−","smaller")
	_center("%.2f×" % zoom,x+97,65,83,16,GOLD)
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
	_plan_markers(sheet,view)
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
	_icon("left_mouse",Vector2(size.x*.5-143,size.y-36),23,GOLD)
	_label("Pan",size.x*.5-123,size.y-30,77,14,PAPER)
	_icon("mouse",Vector2(size.x*.5-26,size.y-36),23,GOLD)
	_label("Scroll to zoom",size.x*.5-6,size.y-30,150,14,PAPER)
	if marked_site >= 0:
		_icon("landmark",Vector2(size.x-398,size.y-36),25,GOLD)
		_label("Journal landmark",size.x-378,size.y-30,145,15,PAPER)
	if game.ping_time > 0:
		_icon("survey",Vector2(size.x-193,size.y-36),25,BRIGHT)
		_label("Survey Bell   ·   %d s" % ceili(game.ping_time),size.x-172,size.y-30,141,15,BRIGHT)
	elif marked_site < 0:
		_label("Handover within %.1f m" % book.warden_radius(),size.x-357,size.y-30,310,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)


func _action(action: String, index: int = -1) -> void:
	match action:
		"back": game.back()
		"quit": game.quit_game()
		"hide": game.hide_ui()
		"mute": game.mute()
		"reset": game.restart()
		"buy": game.buy(index)
		"buy_bell": game.buy_bell()
		"note": note = posmod(note+index,STUDIES.size())
		"page_note": note = index
		"select":
			game.selected = index
			game.sales = ""
		"single": game.trade(false)
		"review": review = true
		"cancel": review = false
		"confirm":
			review = false
			game.trade(true)
		"area":
			marked_site = -1
			_focus_area(index)
		"locate":
			marked_site = index
			game.open("map")
		"smaller": _magnify(1.0/1.5,_view().get_center())
		"larger": _magnify(1.5,_view().get_center())
		"fit":
			marked_site = -1
			focused_area = -1
			zoom = _fit()
			pan = Vector2.ZERO
		"width":
			marked_site = -1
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


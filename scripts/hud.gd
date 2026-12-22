extends Control
## Heads-up display, journal and temple plan.
## All coordinates are canvas units. The project expands a 1440 × 810 canvas.

const GOLD := Color("e2be81")
const BRIGHT := Color("ffe3a7")
const IVORY := Color("f1e9d8")
const PAPER := Color("c9c3b5")
const MUTED := Color("b9b5aa")
const RULE := Color("e6c88c52")
const INK := Color("090c10")
const ROMAN := ["I","II","III","IV","V","VI","VII","VIII","IX","X","XI","XII","XIII","XIV","XV","XVI","XVII","XVIII","XIX"]
const STUDIES := [
	["warden.png", "The Warden’s orders", "The paper bears the faction’s seal. One line survives beneath the oil. “Let him be defiled.” I asked him what it meant. He weighed my copper and counted out three coins."],
	["camp.jpg", "Under the pews", "The blanket is dry under the fold. A pair of wire spectacles rests on a book, the arms tucked neatly together."],
	["nest.jpg", "From the eaves", "Twigs, shell, a scatter of small bones. The nest came down with a strip of plaster."],
	["circle.jpg", "At the altar", "The lines cross five times. Wax has settled into the cuts, and the stone is warm."]
]
const PRINT_SIZE := Vector2(2000,2690)
const MAP_SIZE := PRINT_SIZE + Vector2(160,0)
const MAP_ORIGIN := Vector2(1000, 1215)
const MAP_SCALE := 30.0
const Levels := preload("res://scripts/levels.gd")
# The raised plans are drawn from the same obstacle cells as the compass.
# Bounds are in plan metres, with north at the top of each sheet.
const SHEETS := [Rect2(), Rect2(24,-13,76,43), Rect2(117,-14,82,48)]
const FLOOR_SCALE := 32.0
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
var orders_menu := preload("res://scripts/orders_menu.gd").new()
var shrine_menu := preload("res://scripts/shrine_menu.gd").new()
var bench_menu := preload("res://scripts/bench_menu.gd").new()
var portraits := preload("res://scripts/portraits.gd").new()
var inspect_item := ""
var inspect_at := Vector2.ZERO
var hits: Array[Dictionary] = []
var page := ""
var note := 0
var review := false
var dragging := false
var zoom := 1.0
var pan := Vector2.ZERO
var focused_area := -1
var map_floor := 0
var floor_art := {}
var marked_site := -1
var pointer := Vector2(-1, -1)
var beacon_visible := false
var beacon_wait := 0.0
var cargo_page := 0
var reader := preload("res://scripts/reader.gd").new()
const INVENTORY_PAGE := 10
const Plan := preload("res://scripts/storage_plan.gd")


const SYMBOLS := preload("res://assets/marks.svg")
const MARKS := [
	"hand","bag","broom","sort","warden","gold","trash","scrap",
	"armory","magnet","reach","station","speed","lock","check","plus",
	"compass","map","journal","notes","lamp","find","eye","arrow",
	"walk","mouse","left_mouse","right_mouse","pause","mute","sound","help",
	"gate","quit","restart","save","warning","back","trade","push",
	"nave","hall","council","archive","vestry","laundry","music","bell",
	"font","court","graves","altar","drawing","minus","fit","close",
	"survey","landmark","door","wheel","middle_mouse","kit","lamp_off","nudge",
	"storage","key","keyring","unlocked","spill","take","store","clue",
	"Bottle","PaperCup","FoodCarton","OldBook","Rag","TrashBag","Newspaper","Carton",
	"SodaCan","TinCan","Pipe","Pan","CopperCoil","Gear","Wrench","Handwheel",
	"Bedroll","Pillow","Blanket","PocketBook","Spectacles","Nest","Candle","Stubs",
	"CardboardMat","SleepingMat","LedgerBook","FlowerVase","DeskPapers","FoldedLinen","SheetMusic","BellRope",
	"IronStrap","WiltedBouquet","FontDebris","Sack","robot","roll","hold","journey"
]
const MAIN_ITEMS := [
	["hand","Hand","Take / throw","Bag / retrieve"],
	["broom","Broom","Push debris","Gather into bag"],
	["survey","Survey Bell","Ring","Silence"],
	["roll","Bag roll","Bag a clump","Untie a sack"],
	["sponge","Wash kit","Hold to scrub","Dip in bucket"]
]
const AREAS := [
	"nave", "hall", "council", "archive", "vestry", "laundry", "hall", "drawing",
	"music", "bell", "font", "court", "graves", "graves", "graves", "altar",
	"music", "archive", "bell", "altar", "graves", "font", "hall", "graves"
]
const GLYPHS := {
	"shrine":"altar","prayers":"journal","pouch":"bag","field_kit":"kit","ward":"lamp","offering":"altar","offerings":"altar","firepit":"lamp",
	"walk":"gate","quit":"quit","reset":"warning","restart":"restart","help":"help",
	"finds":"journal","map":"map","tools":"armory","notes":"notes","back":"back",
	"mute":"mute","confirm":"check","single":"trade","review":"trade",
	"cancel":"back","smaller":"minus","larger":"plus","fit":"fit","width":"reach",
	"orders":"journey","order_more":"plus","order_less":"minus","actual":"eye","bench":"storage","recipes":"storage","pause":"pause","front":"nave","lift":"gate","lift_pin":"gate",
	"kit":"kit","guide":"compass","station":"station","spill":"spill","call_robot":"robot","documents":"clue","document":"clue"
}
const VERDIGRIS := Color("9bd2c6")


func _icon(id: String, center: Vector2, diameter: float, tint: Color = GOLD) -> void:
	var subject := portraits.resolve(id, book.levels)
	if portraits.cells.has(subject):
		portraits.draw(self, subject, center, diameter, tint == MUTED)
		if page in ["tools", "kit", "storage", "bench", "orders"] and diameter >= 30 and diameter < 100:
			var square := Rect2(center - Vector2.ONE * diameter * .5, Vector2.ONE * diameter)
			if square.has_point(pointer):
				inspect_item = subject
				inspect_at = center
		return
	var index := MARKS.find(id)
	assert(index >= 0, "Missing symbol " + id)
	if index < 0:
		return
	var cell := SYMBOLS.get_size() / Vector2(8,14)
	var source := Rect2(Vector2(index % 8, floori(index / 8.0)) * cell,cell)
	var dest := Rect2((center - Vector2.ONE * diameter * .5).round(),Vector2.ONE * diameter)
	if page == "walk":
		draw_texture_rect_region(SYMBOLS,Rect2(dest.position+Vector2(1,1),dest.size),source,Color("050608d0"))
	draw_texture_rect_region(SYMBOLS,dest,source,tint)


# A larger, non-interactive inspection plate appears beside the thumbnail.
func _inspect_item() -> void:
	if inspect_item.is_empty():
		return
	var x := inspect_at.x + 153 if inspect_at.x + 257 <= size.x else inspect_at.x - 153
	var at := Vector2(x, clampf(inspect_at.y, 107, size.y - 107))
	var frame := Rect2(at-Vector2(98,98),Vector2(196,196))
	draw_rect(frame.grow(4),Color("05080a86"))
	draw_rect(frame, Color("11171b"))
	draw_rect(frame, RULE, false)
	_corners(frame, GOLD)
	portraits.draw(self, inspect_item, at, 181)


func _key(center: Vector2, text: String, width: float = 26.0, tint: Color = IVORY) -> void:
	var key := Rect2((center-Vector2(width*.5,11)).round(),Vector2(width,22))
	draw_rect(Rect2(key.position+Vector2(0,2),key.size),Color("05080bea"))
	draw_rect(key, Color("11161af8"))
	draw_rect(key,Color(tint,.57),false,1)
	_rule(key.position.x+3,key.end.y-3,key.size.x-6,Color(tint,.15))
	_center(text,center.x,center.y+4,width-4,13,tint)


func _badge(symbol: String, point: Vector2, radius: float, ink: Color = GOLD) -> void:
	if portraits.cells.has(portraits.resolve(symbol, book.levels)):
		draw_circle(point, radius + 2, Color("080f14ca"))
		_icon(symbol, point, radius * (2.38 if page in ["tools","kit","storage"] else 1.94), ink)
		return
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


func _reconsecration(at: Vector2) -> void:
	_label("Temple reconsecrated" if book.knots_untied() else "Temple restoration",at.x,at.y,182,16,PAPER)
	_label(book.progress_text(),at.x+188,at.y,78,17,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT)


func _load(at: Vector2, count: int, full: bool) -> void:
	var capacity: int = book.capacity()
	var ink := BRIGHT if full else PAPER
	_icon("hand" if capacity == 1 and (count == 0 or book.hand.x >= 0) else "bag",at,32,ink)
	_label("%d / %d" % [count,capacity],at.x+26,at.y+7,106,20,ink)
	if count > 0:
		var width := plain.get_string_size("%d / %d" % [count,capacity],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		var mark := at+Vector2(width+59,0)
		_diamond(mark-Vector2(14,0),2.5,RULE)
		_icon("gold",mark+Vector2(11,0),23,GOLD)
		_label(str(book.price()),mark.x+30,mark.y+6,98,17,GOLD)


func _lantern_symbol() -> String:
	return "lamp" if book.lantern_lit or book.ward_lit else "lamp_off"


func _ward_time() -> String:
	var left := ceili(book.rites.ward_fuel)
	return "%d:%02d" % [left/60,left%60]


func _equipment(at: Vector2) -> void:
	var hand := at
	at -= Vector2(63,0)
	var equipped: String = MAIN_ITEMS[book.equipped][0]
	if game.robots.held >= 0:
		equipped = "robot"
	elif book.equipped == book.HAND and book.hand.x >= 0:
		equipped = book.kind(book.hand)
	_badge(equipped,hand,23,BRIGHT)
	_diamond(hand-Vector2(0,30),3.5,GOLD)
	_badge(_lantern_symbol(),at,21,VERDIGRIS if book.ward_lit else BRIGHT if book.lantern_lit else Color("90897b"))
	if not book.lantern:
		var lock := at+Vector2(14,13)
		draw_circle(lock,10,INK)
		_icon("lock",lock,15,MUTED)
	if book.equipped == book.WASH:
		for i in 3:
			_diamond(at-Vector2(68-i*12,0),4,VERDIGRIS if game.suds > i else MUTED.darkened(.6))
	elif book.equipped == book.ROLL:
		_label("×%d" % book.bags_left,at.x-99,hand.y+5,58,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	elif game.ping_time > 0 or (book.equipped == book.SURVEY_BELL and game.ping_wait > 0):
		var seconds: float = game.ping_time if game.ping_time > 0 else game.ping_wait
		_label("%d s" % ceili(seconds),at.x-99,hand.y+5,58,15,BRIGHT if game.ping_time > 0 else MUTED,HORIZONTAL_ALIGNMENT_RIGHT)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	plain = ThemeDB.fallback_font
	serif = load("res://assets/display.ttf") if ResourceLoader.exists("res://assets/display.ttf") else plain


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
	if game == null or game.mode != "walk" or game.book == null \
			or game.book.voyage.away() or (game.book.cargo.is_empty() and not game.guide_warden) or game.near_warden():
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
	if at.y < 264 and at.x > size.x-460 and game.pickup >= 0:
		return
	if absf(at.x-size.x*.5) < 80 and absf(at.y-size.y*.5) < 44:
		at.y = size.y*.5-48
	_shield(at,.9)
	_center("W A R D E N",at.x,at.y-21,136,13,BRIGHT)


func _bell_marker() -> void:
	var camera: Camera3D = game.eyes
	var point: Vector3 = game.ping_point()
	if Levels.layer(Levels.plan(point)) != game.level or Levels.below(Levels.plan(point)) != _below() or Levels.cellar(Levels.plan(point)) != _cellar():
		return
	point += Vector3.UP*.32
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
	if book.voyage.away():
		return book.voyage.status()
	var caption := "Warden   →   %s" if game.warden.moving else "Warden   ·   %s"
	return caption % book.rooms[book.station].name


func _compass(to_warden: bool) -> void:
	var point := Vector2(size.x*.5, size.y-108)
	var axis := Vector2.UP.rotated(game.guide_angle)
	draw_circle(point,19,Color("090c10c9"))
	draw_circle(point,19,GOLD,false,1.0,true)
	draw_colored_polygon(PackedVector2Array([point+axis*13,point-axis.rotated(.68)*11,
			point-axis*3,point-axis.rotated(-.68)*11]),BRIGHT)
	_icon("warden" if to_warden else "survey",point-Vector2(47,0),29,BRIGHT)
	var destination := 0 if to_warden else Levels.layer(Levels.plan(game.ping_point()))
	var caption := "%.1f m" % game.guide_distance
	var target_below := not to_warden and Levels.below(Levels.plan(game.ping_point()))
	var target_cellar := not to_warden and Levels.cellar(Levels.plan(game.ping_point()))
	if _cellar() and not target_cellar:
		caption += "   ·   Climb to the Nave"
	elif _below() and not target_below:
		caption += "   ·   Exit to graveyard"
	elif destination != game.level:
		caption += "   ·   Lift to " + Levels.NAMES[destination].to_lower()
	elif target_below and not _below():
		caption += "   ·   Mausoleum"
	elif target_cellar and not _cellar():
		caption += "   ·   Nave hatch"
	_label(caption,point.x+28,point.y+5,285,15,PAPER)


func _draw() -> void:
	inspect_item = ""
	hits.clear()
	if game == null or game.book == null:
		return
	book = game.book
	var entering: bool = page != game.mode
	if entering:
		page = game.mode
		cargo_page = 0
		dragging = false
		review = false
		if page == "map":
			_set_sheet(game.level)
			if marked_site >= 0:
				_focus_area(floori(marked_site/6.0))
		else:
			marked_site = -1
	if page == "ride":
		if game.get("lift") and game.lift._queued >= 0:
			_center("Freight lift occupied   ·   Your ride is next", size.x*.5, size.y-100, 620, 21, BRIGHT, serif)
		return
	if page == "storage":
		_storage()
		_inspect_item()
		return
	if page == "walk":
		_walk()
		return
	if page == "coyote":
		game.coyote.draw_dialogue(self)
		return
	if page == "documents" and game.get("discovery_id"):
		reader.draw(self,entering,true)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("05080ac0"))
	match page:
		"front": _front()
		"pause": _pause()
		"kit": _kit()
		"character": game.effigies.draw_character(self)
		"lift": _lift()
		"map": _map()
		"tools": _tools()
		"fleet": _fleet()
		"finds": _finds()
		"documents": reader.draw(self,entering)
		"notes": _notes()
		"help": _help()
		"bench": bench_menu.draw(self)
		"recipes": bench_menu.recipes(self)
		"shrine","prayers","bless": shrine_menu.draw(self,entering)
		"pouch": _pouch()
		"field_kit": _field_kit()
		"firepit": game.firepit.draw(self)
		"offering": _offering()
		"offerings": _offerings()
		"orders": orders_menu.draw(self)
		"restart": _restart()
	_inspect_item()


func _cellar() -> bool:
	return game.get("cellar") != null and game.cellar.inside()


func _below() -> bool:
	return game.get("catacombs") != null and game.catacombs.inside()


func _at_warden() -> bool:
	return game.focus_kind == "warden" and game.near_warden() and not book.voyage.away()


func _walk() -> void:
	var mid := size.x * .5
	if game.get("lazarus") and game.lazarus.draw_signal(self):
		return
	if game.get("firepit"):
		game.firepit.draw_signal(self)
	if game.get("sanshi"):
		game.sanshi.draw_signal(self)
		if game.sanshi.striking():
			return
	if game.get("death_token"):
		if game.death_token.striking():
			game.death_token.draw_attack(self)
			return
		game.death_token.draw_signal(self)
	if book.nile.released and game.get("naddaha"):
		var line: Dictionary = game.naddaha.farewell()
		if not line.is_empty():
			var ink := Color("abcbc4")
			var top := size.y-155.
			var span := minf(size.x-128.,900.)
			draw_rect(Rect2(0,top,size.x,155),Color("070b0df5"))
			_rule(mid-span*.5,top,span,Color(ink,.58))
			_diamond(Vector2(mid,top),5.,ink)
			_center(line.speaker,mid,top+39,span,23,ink,serif)
			_copy(line.text.replace(". ",".\n"),mid-span*.5,top+81,span,26,true,IVORY)
			return
	var bottom := size.y
	var right := size.x - 46
	var room: Dictionary = book.rooms[game.area]
	var load_count: int = book.cargo.size()
	var full: bool = load_count >= book.capacity()
	var away: bool = book.voyage.away()
	var handover: bool = load_count > 0 and _at_warden()
	var to_warden: bool = game.guide_warden
	_badge(AREAS[game.area],Vector2(66,59),30,GOLD)
	_label(game.catacombs.room_name() if _below() else "Trailer office" if Levels.Courtyard.deck(game.plan()) == Levels.Courtyard.FLOOR and game.plan().x <= -19 else room.name,112,57,358,29,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_reconsecration(Vector2(112,82))
	_label(book.hours.clock(),112,109,92,15,PAPER)
	if book.nile.ears:
		shrine_menu.supply_icon(self,"cotton",Vector2(121,130),23)
		_label("Ears protected   ·   I",140,136,185,15,VERDIGRIS)
	elif book.informed("cotton") and not book.nile.released:
		_label("I   ·   Field kit",112,136,185,15,PAPER)
	if book.lantern:
		var tint := VERDIGRIS if book.ward_lit else GOLD if book.hours.oil > 60.0 else Color("f19462")
		_icon(_lantern_symbol(),Vector2(190,103),23,tint)
		_label("Ward   " + _ward_time() if book.ward_lit else book.hours.reserve(),207,109,124,15,tint)
		if book.rites.ward_fuel > 0.0 or book.rites.ward_flasks() > 0:
			_label("G   ·   Extinguish" if book.ward_lit else "G   ·   Ward",327 if book.ward_lit else 277,109,171,15,VERDIGRIS)
	_icon("gold",Vector2(right-15,44),36,BRIGHT)
	_label(str(book.gold),right-268,54,223,32,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	if away or _at_warden():
		_icon("journey" if away else "hold",Vector2(right-13,79),23,GOLD)
		_label(book.voyage.status(),right-276,84,241,15,BRIGHT if away else PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	if game.pickup >= 0:
		_discovery(right, game.pickup)
	if not _below() and not _cellar() and game.level == 0 and not away and beacon_visible and (load_count > 0 or to_warden) and not handover:
		_beacon()
	if game.ping_time > 0:
		_bell_marker()
	var center := size * .5
	if game.focus_kind == "olive":
		shrine_menu.supply_icon(self,"olive",center,32)
	elif game.focus_kind in ["bed","press","shrine"]:
		_badge({"bed":"Bedroll","press":"Bottle","shrine":"altar"}[game.focus_kind],center,15,BRIGHT)
	elif game.focus_kind in ["document","paper","devotional"]:
		_badge("clue",center,15,BRIGHT)
	elif game.focus_kind in ["font","pour","drain","haul","lay","funeral"]:
		_badge({"font":"font","pour":"Bottle","drain":"Handwheel","haul":"take","lay":"hand","funeral":"altar"}[game.focus_kind],center,15,BRIGHT)
	elif game.focus_kind == "lemon":
		_badge("Lemon",center,15,BRIGHT)
	elif game.focus_kind == "wash" or (game.focus_kind in ["bell","lazarus"] and game.scrub_fraction > 0.):
		_badge("sponge",center,15,BRIGHT)
		if game.scrub_fraction > 0.0:
			draw_arc(center,22,-PI*.5,-PI*.5+TAU*game.scrub_fraction,40,VERDIGRIS,3,true)
	elif game.focus_kind == "repair":
		_badge(["pane","tile","rail"][book.restore.Plan.PART_IDS[game.focus_index]],center,17,BRIGHT)
	elif game.focus_kind == "firepit":
		_badge("lamp",center,18,BRIGHT)
	elif game.focus_kind in ["sanshi","ink","taper","vigil","lazarus"]:
		_badge("altar" if game.focus_kind in ["sanshi","lazarus"] else "lamp" if game.focus_kind in ["taper","vigil"] else "journal",center,17,GOLD)
	elif game.focus_kind == "bench":
		_badge("bucket",center,15,BRIGHT)
	elif game.focus_kind == "lift":
		_badge("gate",center,15,BRIGHT)
	elif game.focus_kind in ["warden","find","door","storage","robot"]:
		_badge(game.focus_kind,center,15,BRIGHT)
	elif game.target >= 0 and (not full or game.broom_equipped):
		draw_circle(center, 9, Color("040509a0"))
		draw_circle(center, 9, GOLD, false, 1.1, true)
		_diamond(center, 3.5, BRIGHT)
	else:
		draw_circle(center, 3.1, Color("050609a8"))
		draw_circle(center, 1.65, IVORY)
	if not game.toast.is_empty():
		_center(game.toast, mid, bottom - 157, 670, 20, BRIGHT, serif)
	_load(Vector2(60,bottom-55),load_count,full)
	var guiding: bool = (not handover and not away) if to_warden else game.ping_time > 0
	if guiding and game.guide_distance > .05:
		_compass(to_warden)
	var prompt: String = game.prompt()
	if game.focus_kind.is_empty() and game.target >= 0 and game.target_slot >= 0 and not (book.equipped == book.HAND and book.hand.x >= 0):
		var width := minf(656, serif.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x)
		_icon(book.kind(Vector2i(game.target, game.target_slot)),Vector2(mid-width*.5-28,bottom-55),40)
	_center(prompt,mid,bottom-48,656,21,BRIGHT if game.focus_kind else IVORY,serif)
	_equipment(Vector2(right-17,bottom-55))


func _discovery(right: float, index: int) -> void:
	var item: Dictionary = book.finds[index]
	var rect := Rect2(right-344, 94, 344, 100)
	draw_rect(rect, Color("0a0c10e6"))
	draw_rect(Rect2(rect.position, Vector2(2,rect.size.y)), GOLD)
	_rule(rect.position.x, rect.position.y, rect.size.x)
	_rule(rect.position.x, rect.end.y, rect.size.x)
	_image("res://assets/finds/%s.png" % item.id, Rect2(right-335, 101, 86, 86))
	_icon("find",Vector2(right-227,136),22,GOLD)
	_label("NEW FIND",right-209,141,97,13,GOLD)
	_icon("gold",Vector2(right-90,136),21,BRIGHT)
	_label(str(item.gold),right-74,141,60,14,BRIGHT)
	_label(item.name, right-235, 171, 225, 20, IVORY, HORIZONTAL_ALIGNMENT_LEFT, serif)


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


func _lift() -> void:
	var p := _window("Freight lift",580,506)
	_center("Choose a landing",p.x+290,p.y+121,426,16,PAPER)
	var details := ["Nave   ·   West passage", "Choir Gallery   ·   The Scriptorium", "Above the nave"]
	draw_line(p+Vector2(74,186),p+Vector2(74,358),RULE,2)
	for i in range(2,-1,-1):
		var here: bool = i == game.level
		var row := Rect2(p+Vector2(111,148+(2-i)*86),Vector2(418,76))
		var hover := not here and _hit(row,"take_lift",i)
		var ink := VERDIGRIS if here else BRIGHT if hover else GOLD
		var y := row.get_center().y
		draw_rect(row,Color("162727") if here else Color("382e20") if hover else Color("1e2020"))
		draw_rect(row,ink if hover or here else RULE,false)
		_badge(["court","music","bell"][i],Vector2(p.x+74,y),21,ink)
		_label(Levels.NAMES[i],p.x+134,y-3,244,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
		_label(details[i],p.x+134,y+21,253,15,PAPER)
		if here:
			_label("You are here",p.x+391,y+5,112,15,ink,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_icon("arrow",Vector2(p.x+489,y),26,ink)
	_button(Rect2(p+Vector2(171,425),Vector2(238,44)),"Cancel   Esc","back")


func _row(rect: Rect2, title: String, shortcut: String, action: String) -> void:
	var enabled := action != "tools" or _at_warden()
	var hover := enabled and _hit(rect, action)
	if hover:
		draw_rect(rect, Color("d2b78410"))
	_rule(rect.position.x, rect.position.y, rect.size.x)
	var y := rect.get_center().y+6
	var symbol: String = GLYPHS.get(action,"gate")
	if action == "mute" and game.muted:
		symbol = "sound"
	_icon(symbol,Vector2(rect.position.x+20,y-6),27,MUTED if not enabled else BRIGHT if hover else GOLD)
	_label(title, rect.position.x+49, y, rect.size.x-110, 17, MUTED if not enabled else BRIGHT if hover else IVORY)
	if not enabled:
		var hint := "Warden away" if book.voyage.away() else "Aim at Warden"
		_label(hint,rect.end.x-154,y,135,14,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	elif shortcut:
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
	_label("v" + str(ProjectSettings.get_setting("application/config/version")), rect.end.x-115,
		rect.end.y-28, 84, 15, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_image("res://assets/rose.svg", Rect2(cx-55,cy-227,110,110))
	_center("Reconsecration", cx, cy-26, 616, 68, IVORY, serif)
	for i in 5:
		var pt := Vector2(cx-206+103*i,cy+35)
		if i:
			_rule(pt.x-75,pt.y,47,RULE)
			_icon("arrow",pt-Vector2(51.5,0),21,GOLD)
		_badge(["hand","warden","gold","broom","pane"][i],pt,25)
		_center(["Gather","Deliver","Earn","Upgrade","Restore"][i],pt.x,cy+84,101,15,PAPER)
	_button(Rect2(cx-174,cy+107,348,51), "Continue" if book.progress() > 0 else "Enter the courtyard", "walk", -1, true, true)
	_button(Rect2(cx-174,cy+170,165,40), "How to play", "help")
	_button(Rect2(cx+9,cy+170,165,40), "Quit", "quit")
	_icon("gate",Vector2(cx-88,cy+236),21,PAPER)
	_key(Vector2(cx-43,cy+236),"Enter",57)
	_button(Rect2(cx+16,cy+218,108,36),"Unmute" if game.muted else "Mute","mute")

func _pause() -> void:
	var p := _window("Paused",1180,744)
	var entries := [
		["Resume", "Esc", "walk"],
		["Inventory", "Tab", "kit"],
		["Upgrades", "", "tools"],
		["Finds", "", "finds"],
		["How to play", "", "help"],
		["Enable sound" if game.muted else "Mute sound", "", "mute"]
	]
	for i in entries.size():
		var entry: Array = entries[i]
		_row(Rect2(p.x+46,p.y+131+i*51,305,51),entry[0],entry[1],entry[2])
	_rule(p.x+46,p.y+131+entries.size()*51,305)
	_reconsecration(p+Vector2(62,482))
	_label("Washed   %d / %d      ·      Repaired   %d / %d" % [book.restore.washed.count(true),book.restore.GRIME,book.restore.fixed.count(true),book.restore.REPAIRS],p.x+62,p.y+516,270,15,VERDIGRIS)
	var status := "Progress saves automatically" if book.save_ok else "Save unavailable"
	_icon("save" if book.save_ok else "warning",p+Vector2(65,572),23,VERDIGRIS if book.save_ok else BRIGHT)
	_label(status,p.x+91,p.y+577,254,15,MUTED if book.save_ok else BRIGHT)
	_button(Rect2(p.x+46,p.y+605,305,44),"Start over","restart")
	_button(Rect2(p.x+46,p.y+661,305,44),"Quit game","quit")
	draw_line(p+Vector2(382,131),p+Vector2(382,705),RULE)
	var tabs := [
		["guide","X","Warden compass"],
		["notes","N","Field notes"],
		["map","M","Map"]
	]
	for i in tabs.size():
		var tab: Array = tabs[i]
		var box := Rect2(p+Vector2(414+i*244,131),Vector2(232,54))
		var disabled: bool = tab[0] == "guide" and book.voyage.away()
		var hover := not disabled and _hit(box,tab[0])
		draw_rect(box,Color("3a3020") if hover else Color("222222"))
		draw_rect(box,GOLD if hover else RULE,false)
		_icon("journey" if disabled else GLYPHS[tab[0]],box.position+Vector2(24,27),26,GOLD)
		if disabled:
			_label(book.voyage.status(),box.position.x+45,box.position.y+33,168,15,PAPER)
		else:
			_label(tab[2],box.position.x+45,box.position.y+33,137,15,IVORY)
			_key(box.position+Vector2(206,27),tab[1])
	_controls(p+Vector2(414,225))
	_rule(p.x+414,p.y+641,720)
	_center("Buy the wash kit from the Warden and restoration tools at the east workbench.",p.x+774,p.y+672,710,17,PAPER,serif)
	_center("Aim at damage and press E to fit a part. Hold left to wash grime with the sponge.",p.x+774,p.y+699,710,16,GOLD,serif)


func _piece_slot(box: Rect2, items: Array, index: int, store: bool, enabled: bool) -> void:
	if index >= items.size():
		draw_rect(box,Color("0c1013"))
		draw_rect(box,Color("c2a67e24"),false)
		_diamond(box.get_center(),2.5,Color("c2a67e44"))
		return
	var id: Vector2i = items[index]
	var glyph: String = book.kind(id)
	if store and id.x == book.FRUIT:
		enabled = false
	var title: String = book.title(id)
	var hover := enabled and _hit(box,"deposit" if store else "take_stored",index)
	var ink := BRIGHT if hover else (VERDIGRIS if id.x%6 in [1,4] else GOLD)
	draw_rect(box,Color("403222") if hover else Color("1c2021"))
	draw_rect(box,BRIGHT if hover else RULE,false)
	var c := Vector2(box.position.x,box.get_center().y)
	_icon(glyph,c+Vector2(22,0),39,ink if enabled else MUTED)
	_label(title,c.x+43,c.y-2,box.size.x-71,14,IVORY if enabled else MUTED)
	_icon("gold",c+Vector2(50,10),15,GOLD)
	_label(str(book.value(id)),c.x+63,c.y+14,box.size.x-90,13,GOLD)
	if enabled:
		_icon("store" if store else "take",c+Vector2(box.size.x-16,0),18,ink)


func _cargo_pages() -> int:
	var per_page := INVENTORY_PAGE if page == "kit" else Plan.CAPACITY
	return maxi(1,ceili(float(book.cargo.size())/per_page))


func _storage() -> void:
	var bin_id: int = game.active_bin
	if bin_id < 0 or bin_id >= book.bins.size():
		return
	# Keep the centre of the scene clear so the open drawer stays in view.
	var panel := Rect2(size.x-508,(size.y-758)*.5,482,758)
	var p := panel.position
	var contents: Array = book.bins[bin_id]
	var area := Plan.room(bin_id)
	var key: int = game.bin_key()
	var carried: int = book.cargo.size()
	var hand: bool = book.capacity() == 1 and book.hand.x >= 0
	var full: bool = carried >= book.capacity()
	var packed := contents.size() >= Plan.CAPACITY
	draw_rect(panel.grow(6),Color("05080b80"))
	draw_rect(panel,Color("101518fa"))
	draw_rect(panel,GOLD,false)
	draw_rect(panel.grow(-7),RULE,false)
	_corners(panel,GOLD)
	_badge("storage",p+Vector2(58,60),29,GOLD)
	_label(book.rooms[area].name.to_upper(),p.x+105,p.y+46,287,14,GOLD)
	_icon(AREAS[area],p+Vector2(431,41),27,GOLD)
	_label(game.storage.label(bin_id),p.x+104,p.y+79,339,27,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_rule(p.x+30,p.y+103,422)
	_label("Contents",p.x+31,p.y+132,150,19,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	var total := 0
	for id: Vector2i in contents:
		total += book.value(id)
	_icon("gold",p+Vector2(227,126),20,GOLD)
	_label(str(total),p.x+244,p.y+131,82,15,BRIGHT)
	_label("%d / %d" % [contents.size(),Plan.CAPACITY],p.x+336,p.y+132,113,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Plan.CAPACITY:
		var pos := p+Vector2(30+215*(i%2),145+46*floori(i/2.0))
		_piece_slot(Rect2(pos,Vector2(207,41)),contents,i,false,not full)
	var tray := Rect2(p+Vector2(30,337),Vector2(422,54))
	if key >= 0:
		var hover := _hit(tray,"take_key")
		draw_rect(tray,Color("493720") if hover else Color("302718"))
		draw_rect(tray,BRIGHT if hover else GOLD,false)
		_icon("key",p+Vector2(58,364),36,BRIGHT)
		_label("%s key" % book.door_name(key),p.x+86,p.y+371,228,20,BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,serif)
		_label("Take key",p.x+316,p.y+369,91,15,IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
		_icon("keyring",p+Vector2(428,364),25,GOLD)
	else:
		_icon("take",p+Vector2(49,364),24,GOLD)
		var note := "Select an item above to take it."
		if contents.is_empty():
			note = "Empty"
		elif full:
			note = "Your hand is full." if hand else "Your bag is full."
		_label(note,p.x+76,p.y+370,365,16,PAPER)
	_rule(p.x+30,p.y+405,422)
	_icon("hand" if hand else "bag",p+Vector2(46,434),28,GOLD)
	_label("In hand" if hand else "Bag",p.x+70,p.y+440,92,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d / %d" % [carried,book.capacity()],p.x+(156 if hand else 141),p.y+440,76,15,BRIGHT if full else GOLD)
	_icon("gold",p+Vector2(231,434),19,GOLD)
	_label(str(book.price()),p.x+244,p.y+439,42,14,BRIGHT)
	var pages := _cargo_pages()
	cargo_page = clampi(cargo_page,0,pages-1)
	if pages > 1:
		_button(Rect2(p.x+288,p.y+418,40,32),"‹","cargo_page",-1,cargo_page > 0)
		_center("%d / %d" % [cargo_page+1,pages],p.x+370,p.y+439,78,15,PAPER)
		_button(Rect2(p.x+412,p.y+418,40,32),"›","cargo_page",1,cargo_page+1 < pages)
	if carried == 0:
		_badge("hand" if hand else "bag",p+Vector2(241,527),31,MUTED)
		_center("Free hand" if hand else "Empty bag",p.x+241,p.y+596,400,19,MUTED,serif)
	elif hand:
		_piece_slot(Rect2(p.x+30,p.y+496,422,70),book.cargo,0,true,not packed)
	else:
		for i in mini(8,book.capacity()-cargo_page*8):
			var pos := p+Vector2(30+215*(i%2),461+46*floori(i/2.0))
			_piece_slot(Rect2(pos,Vector2(207,41)),book.cargo,cargo_page*8+i,true,not packed)
	var detail := "Select a carried piece to store it here." if carried else "Keys have their own ring."
	if packed:
		detail = "All eight spaces are occupied."
	_center(game.sales if game.sales else detail,p.x+241,p.y+668,414,15,BRIGHT if game.sales else PAPER)
	_button(Rect2(p.x+30,p.y+689,210,43),"Tip onto floor","spill",-1,not contents.is_empty())
	_button(Rect2(p.x+252,p.y+689,200,43),"Close","back",-1,true,true)


func _wheel_switch(at: Vector2, index: int) -> void:
	var enabled: bool = book.tool_in_wheel(index)
	var rect := Rect2(at,Vector2(56,68))
	var hover := _hit(rect,"tool_toggle",index)
	var ink := BRIGHT if hover else GOLD if enabled else MUTED
	draw_rect(rect,Color("382e20") if hover else Color("191f21") if enabled else Color("111518"))
	draw_rect(rect,ink if hover else RULE,false)
	var center := at+Vector2(28,24)
	var track := PackedVector2Array([center+Vector2(-9,0),center+Vector2(9,0)])
	var color := Color("655031") if enabled else Color("383e41")
	draw_line(track[0],track[1],color,18)
	for end in track:
		draw_circle(end,9,color,true,-1,true)
	draw_circle(track[1 if enabled else 0],6.5,ink,true,-1,true)
	_center("On" if enabled else "Skip",center.x,at.y+54,52,14,ink)


func _order_arrow(at: Vector2, index: int, up: bool, enabled: bool) -> void:
	var rect := Rect2(at,Vector2(38,33))
	var hover := enabled and _hit(rect,"tool_up" if up else "tool_down",index)
	var ink := BRIGHT if hover else GOLD if enabled else Color("555654")
	draw_rect(rect, Color("473624") if hover else Color("191f21"))
	draw_rect(rect, ink if hover else RULE, false)
	var c := rect.get_center()
	var dy := 3.0 if up else -3.0
	draw_polyline(PackedVector2Array([c+Vector2(-7,dy),c-Vector2(0,dy),c+Vector2(7,dy)]),ink,2,true)


func _kit_card(at: Vector2, index: int) -> void:
	var lamp := index == MAIN_ITEMS.size()
	var owned: bool = book.lantern if lamp else book.can_equip(index)
	var active: bool = (book.ward_lit or book.lantern_lit) if lamp else book.equipped == index
	var card := Rect2(at,Vector2(491 if lamp else 383,68))
	var hover := owned and _hit(card,"lantern" if lamp else "equip",index)
	var tint := BRIGHT if hover or active else GOLD if owned else MUTED
	draw_rect(card,Color("382e20") if hover else Color("2d261c") if active else Color("191f21") if owned else Color("101316"))
	draw_rect(card,tint if active or hover else RULE,false)
	if active:
		_corners(card,GOLD)
	var symbol: String = _lantern_symbol() if lamp else MAIN_ITEMS[index][0]
	_badge(symbol,at+Vector2(38,34),24,tint)
	var title: String = "Lantern" if lamp else MAIN_ITEMS[index][1]
	if index == 1 and owned:
		title = BROOMS[book.levels[0]]
	elif index == book.ROLL:
		title = "Bag roll   ×%d" % book.bags_left
	_label(title,at.x+78,at.y+30,190,20,IVORY if owned else MUTED,HORIZONTAL_ALIGNMENT_LEFT,serif)
	var status := "Equipped" if active else "Equip"
	var mark := "check" if active else "arrow"
	if lamp:
		mark = "lamp" if active else "lamp_off"
		status = "Warded" if book.ward_lit else "Lit" if active else "Unlit"
	if not owned:
		mark = "lock"
		status = "Warden" if index == book.WASH else "Locked"
	_icon(mark,Vector2(card.end.x-26,at.y+24),21,tint)
	_label(status,card.end.x-118,at.y+30,74,15,tint,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var icon := "left_mouse" if i == 0 else "right_mouse"
		var text: String
		if lamp:
			icon = "middle_mouse" if i == 0 else "kit"
			text = "Toggle light" if i == 0 else ("Ward   " + _ward_time() if book.ward_lit else "Oil   " + book.hours.reserve() if owned else "Left hand")
		else:
			text = MAIN_ITEMS[index][i+2]
		var row := at+Vector2(88+i*144,49)
		_icon(icon,row,22,tint)
		_label(text,row.x+18,row.y+5,130,14,PAPER if owned else MUTED)


func _category(id: Vector2i) -> String:
	if id.x == book.FRUIT:
		return "Orchard fruit"
	var salvage: String = book.salvage_label(id)
	if not salvage.is_empty():
		return salvage if book.sack_heads.has(id) else "Reclaim   ·   " + salvage
	if book.kind(id) == "Sack":
		return "Sealed sack"
	return "Scrap" if book._is_scrap(id.x) else "Trash"


func _inventory_item(box: Rect2, index: int) -> void:
	var pos := box.position
	var height := box.size.y
	var mid := box.get_center().y
	if index >= book.cargo.size():
		draw_rect(box,Color("0d1114"))
		draw_rect(box,Color("e6c88c25"),false)
		_diamond(box.get_center(),3,Color("e6c88c47"))
		return
	var id: Vector2i = book.cargo[index]
	var scrap: bool = book._is_scrap(id.x) and book.kind(id) != "Sack"
	var ink := VERDIGRIS if scrap else GOLD
	draw_rect(box,Color("192326") if scrap else Color("211f1b"))
	draw_rect(box,Color(ink,.27),false)
	draw_line(pos+Vector2(0,8),pos+Vector2(0,height-8),ink,2)
	_icon(book.kind(id),Vector2(pos.x+32,mid),55,ink)
	_label(book.title(id),pos.x+63,mid-2,box.size.x-142,16,IVORY)
	_label("In hand   ·   RMB to bag" if book.hand == id else "RMB to retrieve" if book.hand.x < 0 and index == book.cargo.size()-1 else _category(id),pos.x+63,mid+18,box.size.x-142,13,ink)
	_icon("gold",Vector2(box.end.x-55,mid),22,GOLD)
	_label(str(book.value(id)),box.end.x-40,mid+6,33,17,BRIGHT)


func _inventory_load(at: Vector2) -> void:
	var count: int = book.cargo.size()
	var capacity: int = book.capacity()
	var hand: bool = capacity == 1 and (count == 0 or book.hand.x >= 0)
	var pages := _cargo_pages()
	cargo_page = clampi(cargo_page,0,pages-1)
	_icon("hand" if hand else "bag",at+Vector2(15,0),31,GOLD)
	_label("In hand" if hand else "Bag",at.x+42,at.y+7,94,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d / %d" % [count,capacity],at.x+138,at.y+6,126,17,BRIGHT if count == capacity else PAPER)
	_label("Load value",at.x+376,at.y+5,153,16,PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	_icon("gold",at+Vector2(553,0),24,GOLD)
	_label(str(book.price()),at.x+574,at.y+7,69,20,BRIGHT)
	var field := Rect2(at+Vector2(0,30),Vector2(644,371))
	if hand or count == 0:
		draw_rect(field,Color("0e1418"))
		draw_rect(field,RULE,false)
		_corners(field,RULE)
		var center := field.get_center()
		var icon := "hand" if hand else "bag"
		var title := "Free hand" if hand else "Empty bag"
		var caption := "Take one piece at a time." if hand else "Right-click to bag a piece or retrieve the last one."
		if count > 0:
			var id: Vector2i = book.cargo[0]
			icon = book.kind(id)
			title = book.title(id)
			caption = "%s   ·   %d gold" % [_category(id),book.value(id)]
		_badge(icon,center-Vector2(0,48),67,GOLD if count else MUTED)
		_center(title,center.x,center.y+74,481,26,IVORY,serif)
		_center(caption,center.x,center.y+111,481,16,PAPER)
	else:
		var first := cargo_page*INVENTORY_PAGE
		var columns := 1 if capacity <= 5 else 2
		var width := 644 if columns == 1 else 316
		for i in mini(INVENTORY_PAGE,capacity-first):
			var slot := field.position+Vector2((i%columns)*(width+12),floori(float(i)/columns)*76)
			_inventory_item(Rect2(slot,Vector2(width,67)),first+i)
	var summary := at+Vector2(0,430)
	var trash: int = book.trash
	var scrap: int = book.scrap
	var sacks := 0
	var fruit := 0
	for id: Vector2i in book.cargo:
		if id.x == book.FRUIT:
			fruit += 1
		if book.kind(id) == "Sack":
			sacks += 1
			if book._is_scrap(id.x):
				scrap -= 1
			else:
				trash -= 1
	_icon("trash",summary+Vector2(15,0),23,GOLD)
	_label(("%d loose" if fruit else "%d trash") % trash,summary.x+34,summary.y+5,94,15,PAPER)
	_icon("scrap",summary+Vector2(153,0),23,VERDIGRIS)
	_label("%d scrap" % scrap,summary.x+172,summary.y+5,97,15,PAPER)
	if sacks:
		_icon("Sack",summary+Vector2(285,0),23,GOLD)
		_label("1 sack" if sacks == 1 else "%d sacks" % sacks,summary.x+303,summary.y+5,127,15,PAPER)
	elif fruit:
		_icon("Lemon",summary+Vector2(285,0),26)
		_label("%d fruit" % fruit,summary.x+303,summary.y+5,127,15,PAPER)
	elif book.bonus() > 0:
		_icon("sort",summary+Vector2(285,0),23,GOLD)
		_label("+%d per piece" % book.bonus(),summary.x+303,summary.y+5,127,15,PAPER)
	if pages > 1:
		_button(Rect2(summary+Vector2(460,-17),Vector2(44,34)),"‹","cargo_page",-1,cargo_page > 0)
		_center("%d / %d" % [cargo_page+1,pages],summary.x+552,summary.y+5,88,15,IVORY)
		_button(Rect2(summary+Vector2(600,-17),Vector2(44,34)),"›","cargo_page",1,cargo_page+1 < pages)


func _offering() -> void:
	var p := _window("The hungry vessel",696,435)
	var x := p.x+348
	var fruit: String = book.offering()
	var sealed: bool = book.sanshi.charms > 0
	var informed: bool = book.archive.has("sanshi") and not book.archive.unread("sanshi")
	_center(game.sanshi.PLACES[game.level]+"    ·    "+fruit.capitalize(),x,p.y+133,586,21,GOLD,serif)
	_rule(p.x+45,p.y+154,606)
	for side in 2:
		var mid := x+149*(2*side-1)
		_badge("bag" if side == 0 else "altar",Vector2(mid,p.y+207),32,BRIGHT)
		var detail := "Safe until you leave."
		if side == 1:
			detail = "Find Daoist Sanshi in the Nave." if not informed else "Break the binding forever." if sealed else "Prepare a Fu Charm at the bench."
		_center(detail,mid,p.y+276,287,16,PAPER)
		_button(Rect2(mid-135,p.y+302,270,50),"Leave fruit" if side == 0 else "Hide a charm in the fruit",
				"feed" if side == 0 else "exorcise",-1,fruit != "" and (side == 0 or (sealed and informed)),side == 1)
	_center("Fu Charms   × %d      ·      Esc   Keep the fruit" % book.sanshi.charms,x,p.y+394,600,17,GOLD)


func _offerings() -> void:
	var p := _window("Offerings",846,693)
	var x := p.x+423
	var state = book.sanshi
	var lemons := 0
	for id: Vector2i in book.cargo:
		if id.x == book.FRUIT:
			lemons += 1
	_center("Lemons   × %d        Olives   × %d        Fu Charms   × %d" % [lemons,book.rites.count("olive"),state.charms],x,p.y+141,738,21,GOLD,serif)
	for i in 3:
		var mid := x+248*(i-1)
		var clear: bool = state.cleared[i]
		var color := VERDIGRIS if clear else GOLD
		draw_rect(Rect2(mid-119,p.y+168,238,159),Color("192021"))
		_badge("altar",Vector2(mid,p.y+213),27,color)
		_center(game.sanshi.PLACES[i],mid,p.y+270,224,21,IVORY,serif)
		_center("Released" if clear else "Feeding" if game.sanshi.fed == i else "Bound",mid,p.y+301,220,16,color)
	_center("Carry a lemon or olive near the shrines. Press E to make an offering.",x,p.y+369,744,18,PAPER)
	_rule(p.x+61,p.y+397,724)
	var recipe: bool = book.archive.has("fu_recipe")
	var hint := "Look for the recipe in the Archive."
	if recipe:
		hint = "Find the prayer in the Scriptorium." if not book.rites.known.has("fu_prayer") else "Consecrate the charm at the workbench under Recipes."
	if not book.archive.has("sanshi"):
		hint = "Read the document near the entrance to the Nave."
	if state.complete():
		hint = "All three vessels stand empty."
	_center(hint,x,p.y+443,744,21,GOLD,serif)
	if recipe:
		_center("Archive   ·   Yellow paper × %d        Scriptorium   ·   Cinnabar ink × %d" % [state.paper,state.ink],x,p.y+485,756,17,PAPER)
	_rule(p.x+61,p.y+513,724)
	if book.archive.has("witch_jars"):
		for i in 2:
			var status: String = ["Jar at the roots","Jar carried","Awaiting blessing","Bearing fruit"][book.pyre.trees[i]]
			var tree: String = ["Olive","Lemon"][i]
			_center(tree+"   ·   "+status,x-184+i*368,p.y+559,356,18,VERDIGRIS if book.tree_free(i) else GOLD)
	elif book.tree_free(0) and book.tree_free(1):
		_center("The olive and lemon bear fruit.",x,p.y+559,730,19,VERDIGRIS,serif)
	else:
		_center("Look for a sealed page on the hatch in the east aisle of the Nave.",x,p.y+559,730,18,PAPER)
	_button(Rect2(x-295,p.y+599,276,49),"Journal pages","documents")
	_button(Rect2(x+19,p.y+599,276,49),"Back   Esc","back")


func _field_kit() -> void:
	var p := _window("Field kit",922,692)
	_button(Rect2(p.x+43,p.y+44,178,44),"Offerings","offerings")
	var at_shrine: bool = game.history.has("shrine")
	var state = book.nile
	var rites = book.rites
	var heard: bool = book.informed("cotton")
	var can_mix: bool = book.informed("bowl")
	var filled: bool = rites.marks.has("water")
	var sealed: bool = rites.marks.has("bowl")
	var done: bool = state.mixed or state.purified
	for i in 2:
		var x := p.x+42+i*429
		draw_rect(Rect2(x,p.y+120,408,319),Color("192123"))
		draw_rect(Rect2(x,p.y+120,408,319),RULE,false)
		shrine_menu.supply_icon(self,"cotton" if i == 0 else "bowl" if done else "water",Vector2(x+204,p.y+173),73)
		_center("Ears" if i == 0 else "Ritual bowl",x+204,p.y+238,369,26,IVORY,serif)
		_rule(x+32,p.y+254,344)
	var left := p.x+246
	var right := p.x+675
	var status := "Find the page on the sanctuary altar." if state.covenant else "Approach the sanctuary altar."
	var detail := "Look between the candles." if state.covenant else "Follow the Nave to its north end."
	if heard:
		status = "Cotton balls   ·   Warden’s supplies   ·   2 gold"
		detail = "Seal a flask at the workbench or trailer shrine."
		if state.cotton:
			status = "Cotton balls   ·   1 pair in pouch"
			detail = "Consecrated olive oil   ·   %d sealed" % rites.ward_flasks()
		if not book.informed("oil"):
			detail = "Find the oil recipe in the Nave."
		if state.anointed:
			status = "Anointed cotton   ·   " + ("Equipped" if state.ears else "In pouch")
			detail = "The voice cannot reach you." if state.ears else "Your ears are uncovered."
	_center(status,left,p.y+294,366,20,BRIGHT,serif)
	_center(detail,left,p.y+326,370,16,PAPER)
	if state.anointed:
		_button(Rect2(left-148,p.y+359,296,50),"Remove cotton" if state.ears else "Equip in ears","ears",-1,true,not state.ears)
	else:
		var ready: bool = book.informed("oil") and state.cotton and rites.ward_flasks() > 0
		_button(Rect2(left-148,p.y+359,296,50),"Anoint with oil" if heard else "Awaiting page","anoint",-1,ready,ready)
	if done:
		status = "Cistern purified" if state.purified else "Bowl consecrated" if sealed else "Mixture ready"
		detail = "The bowl is empty." if state.purified else "Keep the bowl sealed." if sealed else "Consecrate the whole bowl at the shrine."
		_center(status,right,p.y+294,364,21,VERDIGRIS,serif)
		_center(detail,right,p.y+326,374,16,PAPER)
		if at_shrine and not sealed and not state.purified:
			_button(Rect2(right-148,p.y+359,296,50),"Return to offerings","back",-1,true,true)
	elif can_mix:
		_center("Consecrate each offering",right,p.y+285,370,20,BRIGHT,serif)
		var marks := [filled,rites.marked("rock_salt")>0,rites.marked("sidr")>0]
		for i in 3:
			var x := right+(i-1)*122
			_icon("check" if marks[i] else "minus",Vector2(x-39,p.y+320),19,VERDIGRIS if marks[i] else MUTED)
			_center(["Water","Rock salt","Sidr"][i],x+14,p.y+326,88,16,IVORY)
		var advice := "Take these to the east workbench."
		if not state.water:
			advice = "Draw water from the Baptistry font."
		elif marks.has(false):
			advice = "Use the shrine in the trailer."
		_center(advice,right,p.y+388,372,17,GOLD)
	else:
		status = "Read the page on the altar first." if not heard else "Find the water recipe in the Archive."
		_center(status,right,p.y+294,368,21,BRIGHT,serif)
		_center("Check the east workbench for recipes." if heard else "",right,p.y+326,368,16,PAPER)
	_rule(p.x+43,p.y+464,835)
	var count := 0
	for id: String in state.PAGES.values():
		count += int(book.archive.has(id))
	var place := "Follow the Nave north to the sanctuary. Extinguish the ward with G to see spirits."
	if state.covenant:
		place = "Coyote has left a journal page on the altar."
	if heard:
		place = "Take the consecrated bowl to the eastern cistern. Keep your ears protected."
		for chapter: String in ["oil","water","funeral"]:
			if not book.informed(chapter):
				place = "Look for a gold seal in the " + {"oil":"Nave","water":"Archive","funeral":"Bell Chamber"}[chapter] + "."
				break
	if state.released:
		place = "The binding has been undone. El Naddaha is home."
	elif state.hauled:
		place = "Find the Ruqyah prayers in the Bell Chamber." if not book.informed("funeral") else "Return to the bier and perform Ruqyah."
	elif state.drained:
		place = "The winch stands at the north lip of the cistern. Haul the bag to the chapel bier."
	elif state.purified and book.informed("drain"):
		place = "Turn the handwheel on the north rim of the cistern."
	_center("El Naddaha    ·    %d / %d pages" % [count,state.PAGES.size()],p.x+461,p.y+510,735,25,IVORY,serif)
	_center(place,p.x+461,p.y+544,798,18,GOLD)
	_button(Rect2(p.x+176,p.y+592,274,50),"Journal pages","documents")
	_button(Rect2(p.x+472,p.y+592,274,50),"Back   Esc","back")


func _pouch() -> void:
	var p := _window("Supply pouch",884,677)
	var at_shop := _at_warden()
	_button(Rect2(p.x+45,p.y+47,133,43),"Prayers   P","prayers")
	_button(Rect2(p.x+186,p.y+47,136,43),"Field kit   I","field_kit")
	var candle_text := "White candle  × %d" % book.white_candles
	if at_shop:
		candle_text += "   ·   Buy for 1 gold"
		_button(Rect2(p.x+331,p.y+47,303,43),candle_text,"buy_white_candle",-1,
				book.can_buy_white_candle(),true)
	else:
		_center(candle_text,p.x+490,p.y+75,276,18,BRIGHT)
	_icon("gold",p+Vector2(683,70),31,GOLD)
	_label(str(book.gold),p.x+709,p.y+78,95,23,BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_rule(p.x+44,p.y+113,796)
	var descriptions := {
		"olive":"Press three olives in the trailer for one flask.",
		"olive_oil":"Consecrate a flask to keep spirits at bay.",
		"rock_salt":"Rose crystals gathered by the graveyard gate.",
		"sidr":"Dried leaves tied with a strand of flax."
	}
	var index := 0
	for id: String in book.rites.SUPPLIES:
		var row: Dictionary = book.rites.SUPPLIES[id]
		var at := p+Vector2(45,128+86*index)
		draw_rect(Rect2(at,Vector2(794,80)),Color("192021"))
		shrine_menu.supply_icon(self,id,at+Vector2(48,40),60)
		_label(row.name,at.x+100,at.y+34,245,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
		_label(descriptions[id],at.x+100,at.y+61,440,15,PAPER)
		_label("× %d" % book.rites.count(id),at.x+495,at.y+46,85,20,BRIGHT)
		if row.price and at_shop:
			_button(Rect2(at+Vector2(585,16),Vector2(187,48)),"Buy   ·   %d gold" % row.price,
					"buy_supply",index,book.can_spend(row.price) and book.rites.count(id) < book.rites.MAX_STOCK,true)
		else:
			_label("East courtyard" if not row.price else "Warden   ·   %d gold" % row.price,at.x+569,at.y+46,190,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		index += 1
	_rule(p.x+44,p.y+483,796)
	_icon("lamp",p+Vector2(92,533),46,VERDIGRIS)
	_label("Consecrated oil   ·   %d sealed   ·   %s in lantern" % [book.rites.ward_flasks(),_ward_time()],
		p.x+145,p.y+527,467,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("Ward against apparitions after dark and at all hours below the graves.",p.x+145,p.y+554,456,15,PAPER)
	var ready: bool = book.lantern and (book.rites.ward_fuel > 0 or book.rites.ward_flasks() > 0)
	_button(Rect2(p.x+623,p.y+510,207,49),"Extinguish   G" if book.ward_lit else "Light ward   G","ward",-1,ready,ready)
	_rule(p.x+44,p.y+582,796)
	var hint := "Visit the Warden for supplies." if not at_shop else "Purchases go straight into your pouch."
	var cotton_offer: bool = at_shop and book.informed("cotton") and not book.nile.cotton
	if cotton_offer:
		_button(Rect2(p.x+361,p.y+601,248,49),"Cotton balls   ·   %d gold" % book.nile.COTTON_PRICE,"buy_cotton",-1,book.can_spend(book.nile.COTTON_PRICE),true)
	if at_shop and book.needs_bundle():
		_button(Rect2(p.x+46,p.y+601,301,49),"Request fire supplies","fire_bundle")
	else:
		_label(game.sales if game.sales else hint,p.x+49,p.y+633,300 if cotton_offer else 563,17,GOLD)
	_button(Rect2(p.x+623,p.y+601,207,49),"Back","back")


func _kit() -> void:
	var p := _window("Inventory",1284,762)
	_badge("gold",p+Vector2(77,69),26,GOLD)
	_label("Gold",p.x+118,p.y+57,186,15,PAPER)
	_label(str(book.gold),p.x+117,p.y+87,126,28,BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_icon("journey" if book.voyage.away() else "hold",p+Vector2(269,69),32,GOLD)
	_label(book.voyage.status(),p.x+297,p.y+75,205,16,IVORY)
	_button(Rect2(p+Vector2(749,50),Vector2(98,42)),"Pouch","pouch")
	_button(Rect2(p+Vector2(855,50),Vector2(108,42)),"Character","character")
	var ring := Rect2(p+Vector2(972,39),Vector2(223,61))
	var hover := _hit(ring,"map")
	_icon("keyring",p+Vector2(1004,69),40,BRIGHT if hover else GOLD)
	_label("Keyring   ·   %d / %d" % [book.keys_held.count(true),Plan.ORDER.size()],p.x+1038,p.y+62,143,16,BRIGHT if hover else IVORY)
	for i in Plan.ORDER.size():
		_diamond(p+Vector2(1044+18*i,83),5,GOLD if book.keys_held[Plan.ORDER[i]] else Color("625a4a"))
	_icon("arrow",p+Vector2(1188,68),19,BRIGHT if hover else MUTED)
	_rule(p.x+48,p.y+113,1188)
	_label("Main hand",p.x+48,p.y+150,401,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	draw_line(p+Vector2(564,137),p+Vector2(564,588),RULE)
	_icon("wheel",p+Vector2(213,141),22,GOLD)
	_label("Scroll order",p.x+231,p.y+147,100,15,PAPER)
	_center("Wheel",p.x+467,p.y+147,60,15,PAPER)
	if book.tool_order != book.DEFAULT_TOOL_ORDER:
		var reset := Rect2(p+Vector2(292,121),Vector2(124,34))
		var highlight := _hit(reset,"tool_reset")
		_label("Reset order",reset.position.x,reset.position.y+26,123,15,BRIGHT if highlight else GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	for row in book.tool_order.size():
		var tool: int = book.tool_order[row]
		var at := p+Vector2(48,159+72*row)
		_kit_card(at,tool)
		_wheel_switch(at+Vector2(391,0),tool)
		_order_arrow(at+Vector2(453,0),tool,true,row > 0)
		_order_arrow(at+Vector2(453,35),tool,false,row+1 < book.tool_order.size())
	_rule(p.x+48,p.y+517,491)
	_kit_card(p+Vector2(48,522),MAIN_ITEMS.size())
	_inventory_load(p+Vector2(592,142))
	_rule(p.x+48,p.y+606,1188)
	var entries := [
		["Upgrades","tools"],["Finds","finds"],["Documents","documents"],["Floor plan","map"],
		["Field notes","notes"],["Compass","guide"],
		["Ground posts" if game.level != 0 else "Assign post" if book.levels[3] >= 2 else "Post   ·   Warden II","station"]
	]
	for i in entries.size():
		var entry: Array = entries[i]
		var available := true
		match entry[1]:
			"station": available = not _below() and not _cellar() and game.level == 0 and not book.voyage.away() and book.levels[3] >= 2
			"guide": available = not book.voyage.away()
			"tools":
				available = _at_warden()
				if not available and game.near_warden():
					entry[0] = "Aim at Warden"
		var box := Rect2(p.x+48+171*i,p.y+624,162,44)
		_button(box,entry[0],entry[1],-1,available)
		if entry[1] == "documents" and book.archive.unread_count() > 0:
			draw_circle(box.position+Vector2(153,8),3.5,BRIGHT)
	_icon("robot",p+Vector2(72,711),36,GOLD if book.robots else MUTED)
	_label(game.robots.status() if book.robots else "Salvage robots",p.x+105,p.y+716,335,15,PAPER)
	if _cellar():
		_label("Carry a robot down the ladder.",p.x+841,p.y+716,395,15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	if _below():
		return
	if book.robots:
		_button(Rect2(p.x+1014,p.y+688,222,46),"Call here","call_robot",-1,game.robots.held < 0)
	else:
		_label("Visit the Warden" if book.robot_unlocked() else "Available at 25%",p.x+899,p.y+716,337,15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	_button(Rect2(p.x+496,p.y+688,292,46),"Return to the temple","walk",-1,true,true)


func _help_cycle(p: Vector2) -> void:
	var steps := [
		["hand", "Pick up", "One piece at a time"],
		["bag", "Carry", "1 by hand   ·   5+ in a bag"],
		["warden", "Deposit", "Left-click the Warden"],
		["gold", "Earn gold", "See prices in Inventory"],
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


func _controls(at: Vector2) -> void:
	var columns := [
		[["walk","WASD","Walk"],["speed","Shift","Run"],["nudge","Space","Jump"],["mouse","Mouse","Look around"],
		["wheel","Wheel","Cycle enabled tools"],["middle_mouse","Middle","Toggle lantern"],["lamp","G","Burn consecrated oil"]],
		[["warden","LMB","Deposit with the Warden"],["armory","E","Warden’s shop, lift or bench"],
		["door","E","Doors, storage or repairs"],
		["find","E","Gather, rest or consecrate"],["robot","E / Shift+RMB","Move robot / unload"],
		["kit","Tab","Inventory"],["pause","Esc","Pause or go back"]]
	]
	for side in 2:
		var col := at+Vector2(side*376,0)
		_center("Movement & gear" if side == 0 else "Interaction & menus",col.x+172,col.y,340,21,BRIGHT,serif)
		_rule(col.x,col.y+14,344)
		for i in columns[side].size():
			var row: Array = columns[side][i]
			var origin := col+Vector2(15,33+i*27)
			_icon(row[0],origin,25,GOLD)
			_key(origin+Vector2(63,0),row[1],65 if row[1].length() > 1 else 27)
			_label(row[2],origin.x+115,origin.y+5,214,15,IVORY)
	var headers := [["kit","Equipped"],["left_mouse","Left click"],["right_mouse","Right click"]]
	for row in MAIN_ITEMS.size()+1:
		var y := at.y+229+row*30
		_rule(at.x,y-15,720)
		if row == 0:
			draw_rect(Rect2(at.x,y-15,720,30),Color("d2b78410"))
		for col in 3:
			var x := at.x+18+col*240
			var title: String
			var glyph: String
			if row == 0:
				glyph = headers[col][0]
				title = headers[col][1]
			else:
				var tool: int = book.tool_order[row-1]
				glyph = MAIN_ITEMS[tool][0] if col == 0 else [["trash","bag"],["push","bag"],["survey","mute"],["Sack","roll"],["sponge","bucket"]][tool][col-1]
				title = MAIN_ITEMS[tool][col+1]
			_icon(glyph,Vector2(x,y),26,GOLD if col == 0 or row == 0 else PAPER)
			_label(title,x+27,y+6,191,17 if row == 0 else 16,BRIGHT if row == 0 else IVORY)
	_rule(at.x,at.y+394,720)


func _help() -> void:
	var p := _window("How to play",1080,762)
	_center("M   ·   Map and keyring       J   ·   Documents       P   ·   Prayers       Tab   ·   Pouch       I   ·   Field kit       E   ·   Interact",p.x+540,p.y+119,974,17,PAPER)
	_help_cycle(p+Vector2(0,168))
	_controls(p+Vector2(180,290))
	_button(Rect2(p.x+400,p.y+690,280,45),"Return to the temple","walk",-1,true,true)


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
	match index:
		0:
			if level == 0:
				return "Hold left click to push or right click to gather into your bag."
			return "Pieces per sweep   ×   reach in metres."
		1:
			return "Carry more salvage between trips to the Warden."
		2:
			return "Extra gold for every piece of trash and scrap."
		_:
			if level < 2:
				return "Trade from farther away while aiming at the Warden."
			return "Station the Warden from Inventory. Trade with him in person."


# Availability follows the same prerequisites as purchases. Gold only
# determines whether an item on display can be bought right now.
func _shop_stock() -> Dictionary:
	var branches: Array[int] = []
	for i in [1,0,2,3]:
		if not book.locked(i):
			branches.append(i)
	var offers: Array[String] = ["lantern", "kit"]
	if book.levels[1] > 0:
		offers.append("roll")
	if book.robot_unlocked():
		offers.append("robot")
	if book.bell or (book.bell_unlocked() and not book.finished_work()):
		offers.append("bell")
	return {"branches":branches, "offers":offers, "orders":book.restore.unlocked}


func _tree_seal(at: Vector2, symbol: String, tint: Color) -> void:
	draw_circle(at,39,INK)
	draw_circle(at,39,tint,false,1.4,true)
	draw_circle(at,35,RULE,false,1.0,true)
	for direction in [Vector2.LEFT,Vector2.RIGHT]:
		_diamond(at+direction*39,4.3,tint)
	_icon(symbol,at,76 if symbol != "hand" else 57,tint)


func _tree_gate(at: Vector2, caption: String) -> void:
	draw_circle(at,15,INK)
	draw_circle(at,15,GOLD,false,1.0,true)
	_icon("check",at,18,GOLD)
	_center(caption,at.x,at.y+34,62,13,GOLD)


# Place just the revealed nodes. Once both broom branches are open the
# last column splits in two. Each link ends at an actual upgrade.
func _tree_layout(origin: Vector2, count: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	if count == 1:
		var hand := origin+Vector2(44,0)
		_rule(hand.x+39,hand.y,53,GOLD)
		_tree_seal(hand,"hand",GOLD)
		_center("By hand",hand.x,hand.y+67,110,20,IVORY,serif)
		sites.append(origin+Vector2(256,0))
		return sites
	var bag := origin+Vector2(120,0)
	var broom := bag+Vector2(321,0)
	sites.append(bag)
	sites.append(broom)
	_rule(bag.x+120,bag.y,81,GOLD)
	_tree_gate(bag+Vector2(160,0),"Bag II")
	if count == 3:
		_rule(broom.x+120,broom.y,81,GOLD)
		_tree_gate(broom+Vector2(160,0),"Broom I")
		sites.append(broom+Vector2(321,0))
	elif count == 4:
		var fork := broom+Vector2(138,0)
		_rule(broom.x+120,broom.y,18,GOLD)
		for side in [-1,1]:
			var bend := fork+Vector2(0,side*128)
			draw_polyline(PackedVector2Array([fork,bend-Vector2(0,side*10),
				bend+Vector2(10,0),bend+Vector2(63,0)]),GOLD,1.3,true)
			_tree_gate(bend+Vector2(32,0),"Broom I" if side < 0 else "Broom II")
			sites.append(bend+Vector2(183,0))
		_diamond(fork,4.5,GOLD)
	return sites


func _tree_node(i: int, at: Vector2) -> bool:
	var tool: Dictionary = book.tools[i]
	var tier: int = book.levels[i]
	var cost: int = book.cost(i)
	var done := cost < 0
	var locked := not _at_warden()
	var affordable: bool = not done and not locked and book.can_spend(cost)
	var box := Rect2(at-Vector2(120,115),Vector2(240,230))
	var hover := box.has_point(pointer)
	if affordable:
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
	var next := tier if done else tier+1
	var subject: String = ["broom","bag","sort","warden"][i]
	if i <= 1:
		subject += str(next)
	_tree_seal(at+Vector2(0,-62),subject,ink)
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
		_center("Max",price.x+10,price.y+6,85,16,IVORY)
	else:
		if locked:
			_icon("lock",price-Vector2(76,0),20,ink)
		else:
			_icon("trade",price-Vector2(76,0),22,ink)
		_icon("gold",price-Vector2(14,0),24,ink)
		_label(str(cost),price.x+5,price.y+7,52,21,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)
		if affordable:
			_icon("plus",price+Vector2(79,0),22,BRIGHT)
	return hover


func _hold_offer(at: Vector2, status_at: Vector2) -> void:
	var trip = book.voyage
	var cost: int = trip.cost()
	var available: bool = cost >= 0 and _at_warden() and book.can_spend(cost)
	var box := Rect2(at,Vector2(359,77))
	var hover := available and _hit(box,"buy_hold")
	var ink := BRIGHT if available else GOLD
	draw_rect(box,Color("382e20") if hover else Color("1e2020"))
	draw_rect(box,ink if available else RULE,false)
	_corners(box,ink if available else RULE)
	_badge("hold",at+Vector2(46,39),24,ink)
	_label("Warden cargo hold",at.x+86,at.y+34,175,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	if cost < 0:
		_label("Maximum   ·   %d slots" % trip.capacity(),at.x+86,at.y+58,199,15,VERDIGRIS)
		_icon("check",at+Vector2(307,39),26,VERDIGRIS)
	else:
		_label("%d   →   %d slots" % [trip.capacity(),trip.next_capacity()],at.x+86,at.y+58,177,15,ink)
		_icon("gold",at+Vector2(279,39),23,ink)
		_label(str(cost),at.x+296,at.y+46,49,20,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)
	var mark := "journey" if trip.away() else "warden"
	_icon(mark,status_at+Vector2(46,39),41,GOLD)
	_label(trip.status(),status_at.x+86,status_at.y+32,247,20,BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,serif)
	var detail := "Full hold   ·   1 min to unload"
	if trip.away():
		detail = "Trading resumes on return"
	elif box.has_point(pointer) and cost >= 0:
		if not _at_warden():
			detail = "Aim at the Warden to upgrade"
		elif book.gold < cost:
			detail = "%d more gold needed" % (cost-book.gold)
		else:
			detail = "Increase cargo capacity"
	_label(detail,status_at.x+86,status_at.y+58,247,15,PAPER)


func _offer(at: Vector2, item: String) -> bool:
	var box := Rect2(at,Vector2(359,89))
	var title := ""
	var mark := item
	var cost := -1
	var status := ""
	match item:
		"kit":
			title = "Wash kit"
			mark = "bucket"
			if not book.restore.kit:
				cost = book.KIT_PRICE
		"lantern":
			title = "Lantern"
			mark = "lamp"
			if not book.lantern:
				cost = book.LANTERN_PRICE
			else:
				title = "Lamp oil   ·   10 min"
				if book.hours.oil <= book.Hours.FLASK:
					cost = book.Hours.PRICE
		"bell":
			title = "Brass Survey Bell"
			mark = "survey"
			if not book.bell:
				cost = book.BELL_PRICE
		"roll":
			title = "Bag roll   ×%d" % book.ROLL_SIZE
			cost = book.ROLL_PRICE
		"robot":
			title = "Salvage robot"
			cost = book.robot_cost()
	var available := false
	if cost < 0:
		status = "Oil reserve full" if item == "lantern" else "Owned   ·   Inventory"
	elif book.voyage.away():
		status = "Trading paused"
	elif not _at_warden():
		status = "Aim at the Warden"
	elif book.gold < cost:
		status = "%d more gold needed" % (cost-book.gold)
	else:
		status = "Buy from the Warden"
		available = true
	var hover := available and _hit(box,"buy_oil" if item == "lantern" and book.lantern else "buy_"+item)
	var ink := BRIGHT if available else GOLD
	draw_rect(box,Color("362c1d") if hover else Color("1e2020"))
	draw_rect(box,ink if available else RULE,false)
	_corners(box,ink if available else RULE)
	_badge(mark,at+Vector2(46,45),25,ink)
	_label(title,at.x+86,at.y+38,167,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label(status,at.x+86,at.y+62,171,15,ink)
	if cost < 0:
		_icon("check",at+Vector2(304,44),27,VERDIGRIS)
	else:
		_icon("gold",at+Vector2(279,44),23,ink)
		_label(str(cost),at.x+296,at.y+51,49,20,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)
	return box.has_point(pointer)


func _offer_detail(item: String) -> String:
	match item:
		"roll":
			return "%d empty bags   ·   Tie up to %d nearby pieces into one slot." % [book.bags_left,book.SACK_CAPACITY]
		"robot":
			return game.robots.status() if book.robots else "Robots haul to the Warden. Open doors along their route, or use Shift + RMB to unload early."
		"lantern":
			return "Each flask gives ten minutes of light. The lantern holds twenty minutes." if book.lantern else "The lantern comes with ten minutes of lamp oil. Middle click to save oil."
		"bell":
			return "Mark debris, then grime and broken fittings. Each toll lasts 12 seconds."
		"kit":
			return "Bucket, soap and sponge   ·   Hold left to scrub. Right-click to dip the sponge."
	return ""


func _tools() -> void:
	var stock := _shop_stock()
	var branches: Array[int] = stock.branches
	var offers: Array[String] = stock.offers
	# The first bag and starting equipment fit a small counter. Grow the
	# window only when the tree branches or another item needs a shelf.
	var tree_width: int = [376,561,882,882][branches.size()-1]
	var width := tree_width + 473
	var height := maxi(496 if branches.size() == 4 else 252, offers.size()*99-10)
	var p := _window("Upgrades",width,height+267)
	var mid := p.x+width*.5
	_button(Rect2(p.x+width-337,p.y+44,138,45),"Supplies","pouch",-1,_at_warden(),true)
	if stock.orders:
		_button(Rect2(p+Vector2(32,44),Vector2(193,45)),"Order materials","orders",-1,_at_warden(),true)
	else:
		_icon("warden",p+Vector2(63,66),57,GOLD)
		_label("Warden",p.x+101,p.y+74,150,23,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	if book.robots:
		_button(Rect2(p+Vector2(240,44),Vector2(181,45)),"Robot upgrades","fleet",-1,_at_warden(),true)
	_icon("gold",p+Vector2(width-112,66),38,GOLD)
	_label(str(book.gold),p.x+width-196,p.y+75,76,23,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	_rule(p.x+32,p.y+103,width-64)
	var top := p+Vector2(32,117)
	var shelf := top+Vector2(tree_width+50,0)
	draw_line(shelf-Vector2(25,0),shelf+Vector2(-25,height),RULE)
	var sites := _tree_layout(top+Vector2(0,height*.5+2),branches.size())
	var hint := "Select an upgrade or a piece of equipment."
	for k in branches.size():
		var i := branches[k]
		if _tree_node(i,sites[k]):
			hint = _tool_detail(i,book.levels[i])
			if book.cost(i) > book.gold:
				hint += "   ·   %d more gold" % (book.cost(i)-book.gold)
	var gap := minf(18.0,(height-89.0*offers.size())/(offers.size()-1))
	var y := (height-89*offers.size()-gap*(offers.size()-1))*.5
	for item in offers:
		if _offer(shelf+Vector2(0,y),item):
			hint = _offer_detail(item)
		y += 89+gap
	if book.voyage.away():
		hint = "The Warden is away. Trading resumes on his return."
	elif not game.sales.is_empty():
		hint = game.sales
	var footer := top+Vector2(0,height)
	_center(hint,mid,footer.y+27,width-80,17,BRIGHT if game.sales else PAPER,serif)
	_rule(footer.x,footer.y+40,width-64)
	_hold_offer(footer+Vector2(0,53),shelf+Vector2(0,height+53))


func _fleet() -> void:
	var p := _window("Robot upgrades", 919, 564)
	_button(Rect2(p+Vector2(38,44),Vector2(168,44)),"Upgrades","back")
	_icon("gold",p+Vector2(793,66),34,GOLD)
	_label(str(book.gold),p.x+670,p.y+74,96,24,BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,serif)
	_rule(p.x+36,p.y+103,847)
	_icon("robot",p+Vector2(162,255),195,IVORY)
	_center("Salvage fleet",p.x+162,p.y+386,232,26,IVORY,serif)
	_center("%d / %d robots" % [book.robots,book.MAX_ROBOTS],p.x+162,p.y+418,230,17,GOLD)
	var stats := [book.ROBOT_CAPACITIES,book.ROBOT_SPEEDS,book.ROBOT_INTERVALS]
	for i in 3:
		var rank: int = book.robot_levels[i]
		var price: int = book.robot_upgrade_cost(i)
		var at := p+Vector2(295,126+116*i)
		var format: String = ["%d pieces","%.2f m/s","%.1f s per piece"][i]
		var value: String = format % stats[i][rank]
		if price >= 0:
			value += "    →    " + format % stats[i][rank+1]
		draw_rect(Rect2(at,Vector2(589,102)),Color("1e2020"))
		_label(["Bin capacity","Wheel drive","Suction"][i],at.x+23,at.y+39,233,24,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
		for j in 2:
			_diamond(at+Vector2(226+j*20,31),6,GOLD if j < rank else MUTED.darkened(.55))
		_label(value,at.x+23,at.y+74,334,17,PAPER)
		if price < 0:
			_icon("check",at+Vector2(431,51),27,VERDIGRIS)
			_label("Fully fitted",at.x+458,at.y+56,120,17,VERDIGRIS)
		else:
			var active: bool = _at_warden() and book.gold >= price
			_button(Rect2(at+Vector2(387,24),Vector2(180,54)),"%d gold" % price,"buy_refit",i,active,true)
	_rule(p.x+36,p.y+484,847)
	_center(game.sales if game.sales else "Each upgrade applies to every robot you own and every robot you buy.",p.x+460,p.y+525,846,18,BRIGHT if game.sales else PAPER,serif)


func _restart() -> void:
	var p := _window("Start over?", 586, 332)
	_copy("This clears your gold, finds, equipment and temple progress.", p.x+56,p.y+141,474,19)
	_button(Rect2(p.x+47,p.y+229,209,52), "Keep playing", "back", -1, true, true)
	_button(Rect2(p.x+275,p.y+229,264,52), "Erase progress and restart", "reset")


func _notes() -> void:
	var entry: Array = STUDIES[note]
	var p := _window(entry[1], 848, 742)
	_button(Rect2(p.x+40,p.y+38,171,43),"Documents","documents")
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


func _journal_tabs(p: Vector2) -> void:
	var titles := ["Finds","Documents","Prayers"]
	for i in titles.size():
		var action: String = ["finds","documents","prayers"][i]
		var tab := Rect2(p.x+[33,139,288][i],p.y+43,[100,143,118][i],44)
		if page == action:
			draw_rect(tab,Color("332b1f"))
			draw_rect(tab,GOLD,false)
			_icon(GLYPHS[action],tab.position+Vector2(25,22),24,BRIGHT)
			_label(titles[i],tab.position.x+42,tab.position.y+28,tab.size.x-46,15,IVORY)
		else:
			_button(tab,titles[i],action)
		if action == "documents" and book.archive.unread_count() > 0:
			draw_circle(tab.position+Vector2(134,9),4,BRIGHT)


func _find_offer() -> Vector2i:
	# The Warden accepts unsold entries in journal order until the hold fills.
	var offer := Vector2i.ZERO
	for i in book.finds.size():
		if offer.x >= book.voyage.space():
			break
		if book.discovered(i) and not book.sold[i]:
			offer.x += 1
			offer.y += int(book.finds[i].gold)
	return offer


func _finds() -> void:
	var p := _window("Journal", 990, 721)
	_journal_tabs(p)
	var offer := _find_offer()
	if book.voyage.away():
		review = false
	_rule(p.x+42,p.y+112,906)
	_icon("find",p+Vector2(61,150),33,GOLD)
	_label("%d / %d found" % [book.found_count(),book.finds.size()],p.x+89,p.y+157,173,21,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_icon("gold",p+Vector2(293,150),29,BRIGHT)
	_label(str(book.gold),p.x+316,p.y+157,116,19,IVORY)
	_icon("journey" if book.voyage.away() else "trade",p+Vector2(443,150),29,GOLD)
	_label(book.voyage.status() if book.voyage.away() else "%d from finds" % book.sale_total(),p.x+470,p.y+156,210,15,PAPER)
	var sell_label := "Trading paused" if book.voyage.away() else "Sell all"
	if offer.x > 0:
		sell_label = "Sell %d  ·  %d gold" % [offer.x,offer.y]
	_button(Rect2(p.x+716,p.y+127,232,46),sell_label,"review",-1,offer.x > 0)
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
		if found or book.exposed(i):
			_image("res://assets/finds/%s.png" % book.finds[i].id, cell.grow(-4))
			if not found:
				_badge("landmark",cell.end-Vector2(17,17),14,BRIGHT)
			elif book.sold[i]:
				var at := cell.end - Vector2(12,12)
				draw_circle(at,9,INK)
				draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(6,-4)]),Color("b1d2c5"),1.7,true)
		else:
			var location: int = floori(book.finds[i].pile/6.0)
			_icon(AREAS[location],cell.get_center(),35,Color("a69270") if chosen or hover else Color("7a705d"))
			_icon("eye",cell.end-Vector2(15,15),14,MUTED)
	_center("A gold pin marks a revealed find awaiting recovery.",p.x+260,p.y+680,433,14,MUTED)
	_entry(p,game.selected)
	if review:
		_confirm_sale()



func _entry(p: Vector2, i: int) -> void:
	var item: Dictionary = book.finds[i]
	var found: bool = book.discovered(i)
	var revealed: bool = book.exposed(i) and not found
	var place: String = book.rooms[floori(item.pile/6.0)].name
	var mid := p.x+726
	var at := Vector2(mid,p.y+326)
	_label("Nº %02d" % (i+1),p.x+532,p.y+235,68,14,GOLD)
	draw_circle(at,102,RULE,false,1,true)
	draw_circle(at,96,Color("e6c88c26"),false,1,true)
	if found or revealed:
		_image("res://assets/finds/%s.png" % item.id,Rect2(mid-122,p.y+204,244,244))
	else:
		_icon(AREAS[floori(item.pile/6.0)],at,121,GOLD)
		_badge("eye",at+Vector2(64,67),24)
	_center(place.to_upper(),mid,p.y+463,390,14,GOLD)
	_center(item.name if found or revealed else "Undiscovered",mid,p.y+503,401,27,IVORY,serif)
	var detail: String = item.note if found else "Aim at the find and press E. You can take it as soon as you reach it."
	if revealed:
		detail = "Revealed   ·   Return to this spot and press E to recover the find."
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
		_button(Rect2(mid-124,p.y+605,248,46),"Sell for %d gold" % item.gold,"single",-1,not book.voyage.away(),true)
	_center("Trading resumes when the Warden returns." if book.voyage.away() else game.sales,mid,p.y+680,393,15,BRIGHT)


func _confirm_sale() -> void:
	hits.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("030507d9"))
	var p := _window("Sell finds?", 559, 314, false)
	var offer := _find_offer()
	var label := "Sell one find" if offer.x == 1 else "Sell %d finds" % offer.x
	_center("%s for %d gold?" % [label,offer.y],size.x*.5,p.y+146,475,21,IVORY,serif)
	var fills_hold: bool = offer.x == book.voyage.space()
	_center("This fills the hold. Trading will pause for one minute." if fills_hold else "Sold finds stay in the journal.",size.x*.5,p.y+180,474,16,PAPER)
	_button(Rect2(p.x+38,p.y+223,231,49),"Cancel","cancel")
	_button(Rect2(p.x+290,p.y+223,231,49),"Confirm sale","confirm",-1,true,true)


func _view() -> Rect2:
	return Rect2(380,98,size.x-416,size.y-235)


func _set_sheet(index: int) -> void:
	map_floor = index
	zoom = _fit()
	pan = Vector2.ZERO
	focused_area = -1


func _size_on_paper() -> Vector2:
	if map_floor == 0:
		return MAP_SIZE
	return SHEETS[map_floor].size * FLOOR_SCALE


func _on_paper(point: Vector2) -> Vector2:
	if map_floor == 0:
		return MAP_ORIGIN + Vector2(point.x,-point.y)*MAP_SCALE
	var bounds: Rect2 = SHEETS[map_floor]
	return Vector2(point.x-bounds.position.x,bounds.end.y-point.y)*FLOOR_SCALE


func _upper_art() -> Texture2D:
	# Trace both the architecture and furniture in the physical navigation
	# grid once. The inked edge includes the clearance for a player's body.
	if floor_art.has(map_floor):
		return floor_art[map_floor]
	var dims := Vector2i(_size_on_paper())
	var art := Image.create(dims.x,dims.y,false,Image.FORMAT_RGB8)
	art.fill(Color("091a22"))
	for x in range(0,dims.x,32):
		art.fill_rect(Rect2i(x,0,1,dims.y),Color("122931"))
	for y in range(0,dims.y,32):
		art.fill_rect(Rect2i(0,y,dims.x,1),Color("122931"))
	var grid: AStarGrid2D = game.grid
	var bounds: Rect2 = SHEETS[map_floor]
	var step := grid.cell_size.x
	var run := Rect2i(Vector2i(bounds.position/step),Vector2i(bounds.size/step)).intersection(grid.region)
	var cells: Array[Rect2i] = []
	var pitch := roundi(step*FLOOR_SCALE)
	var tile := Vector2i.ONE*pitch
	for x in range(run.position.x,run.end.x):
		if Levels.layer(Vector2(x*step,0)) != map_floor:
			continue
		for y in range(run.position.y,run.end.y):
			var cell := Vector2i(x,y)
			if grid.is_point_solid(cell):
				continue
			var at := Vector2i(_on_paper(Vector2(cell)*step))
			cells.append(Rect2i(at-tile/2,tile))
	for r in cells:
		art.fill_rect(r.grow(10),Color("d6bb8a"))
	for r in cells:
		art.fill_rect(r.grow(7),Color("705e43"))
	for r in cells:
		var scriptorium := map_floor == 1 and r.position.y < _on_paper(Vector2(0,13)).y
		var color := Color("3f382e") if scriptorium else Color("20404a") if map_floor == 1 else Color("253642")
		art.fill_rect(r,color)
		if (r.position.x+pitch/2) % 32 == 0:
			art.fill_rect(Rect2i(r.position,Vector2i(1,pitch)),color.lightened(.1))
		if (r.position.y+pitch/2) % 32 == 0:
			art.fill_rect(Rect2i(r.position,Vector2i(pitch,1)),color.lightened(.1))
	# Trace a route from the lift to the far side of each room.
	var start := Vector2i((Levels.STOPS[map_floor]/step).round())
	for area in range(Levels.GROUND_ROOMS,Levels.CRYPT_ROOM):
		var point: Vector2 = game.points[area*6+5]
		if Levels.layer(point) != map_floor:
			continue
		var finish := Vector2i((point/step).round())
		var route := grid.get_id_path(start,finish)
		for i in range(0,route.size(),2):
			var at := Vector2i(_on_paper(Vector2(route[i])*step))
			art.fill_rect(Rect2i(at-Vector2i(4,4),Vector2i(8,8)),INK)
			art.fill_rect(Rect2i(at-Vector2i(2,2),Vector2i(4,4)),BRIGHT)
	art.generate_mipmaps()
	var ink := ImageTexture.create_from_image(art)
	floor_art[map_floor] = ink
	return ink


func _fit() -> float:
	var extent := _view().size
	var dims := _size_on_paper()
	return minf(extent.x/dims.x,extent.y/dims.y)


func _limit_pan() -> void:
	var limit := ((_size_on_paper() * zoom - _view().size) * .5).max(Vector2.ZERO)
	pan = pan.clamp(-limit, limit)


func _magnify(factor: float, at: Vector2) -> void:
	var point := at - _view().get_center()
	var old := zoom
	zoom = clampf(zoom*factor,_fit(),3)
	pan = point - (point-pan)*(zoom/old)
	_limit_pan()


func _map_point(sheet: Rect2, point: Vector2) -> Vector2:
	return sheet.position + _on_paper(point)*zoom


func _focus_area(index: int) -> void:
	# Frame the architecture using original coordinates, independent of loose pieces.
	focused_area = index
	map_floor = Levels.layer(game.points[index*6])
	var bounds := Rect2(game.points[index*6], Vector2.ZERO)
	for i in range(index*6+1, index*6+6):
		bounds = bounds.expand(game.points[i])
	if index == 9:
		bounds = bounds.expand(Vector2(36.90,8.))
	var door := Plan.door_for_room(index)
	if door >= 0:
		bounds = bounds.expand(game.doors._doors[door].center)
	var extent := bounds.grow(4.5).size*(FLOOR_SCALE if map_floor else MAP_SCALE)
	var view_size := _view().size
	zoom = clampf(minf(view_size.x/extent.x,view_size.y/extent.y),_fit(),1.0)
	pan = (_size_on_paper()*.5-_on_paper(bounds.get_center()))*zoom
	_limit_pan()


func _plan_pin(sheet: Rect2, view: Rect2, point: Vector2, glyph: String) -> void:
	if Levels.layer(point) != map_floor:
		return
	var at := _map_point(sheet,point)
	if not view.grow(-5).has_point(at):
		return
	var direction := Vector2.UP if glyph == "survey" else Vector2.DOWN
	var label := (at + direction*43).clamp(view.position+Vector2(19,19),view.end-Vector2(19,19))
	draw_line(at,label,INK,4,true)
	draw_line(at,label,GOLD,1.4,true)
	_diamond(at,4,BRIGHT)
	_badge(glyph,label,16,BRIGHT)


func _lock_glyph(door: int) -> String:
	if book.opened[door]:
		return "unlocked"
	return "key" if book.keys_held[door] else "lock"


func _lock_color(door: int) -> Color:
	if book.opened[door]:
		return VERDIGRIS
	return BRIGHT if book.keys_held[door] else MUTED


func _keyring(sheet: Rect2, view: Rect2) -> void:
	var strip := Rect2(36,view.end.y+9,size.x-72,71)
	draw_rect(strip,Color("111d22"))
	draw_rect(strip,RULE,false)
	var y := strip.get_center().y
	_badge("keyring",Vector2(77,y),23,GOLD)
	_label("Keyring",116,y-1,96,20,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%d / %d" % [book.keys_held.count(true),Plan.ORDER.size()],116,y+20,85,14,GOLD)
	var selected := -1
	for i in Plan.ORDER.size():
		var door: int = Plan.ORDER[i]
		var center := Vector2(233+i*51,y)
		var at := _map_point(sheet,game.doors._doors[door].center)
		var inside := map_floor == 0 and view.grow(-12).has_point(at)
		var hover := _hit(Rect2(center-Vector2(23,26),Vector2(46,52)),"area",Plan.room_for_door(door))
		var marker_hover := inside and _hit(Rect2(at-Vector2(11,11),Vector2(22,22)),"area",Plan.room_for_door(door))
		if hover or marker_hover:
			selected = door
		var tint := BRIGHT if selected == door else _lock_color(door)
		var symbol := _lock_glyph(door)
		_badge(symbol,center,21 if selected == door else 18,tint)
		if inside:
			draw_circle(at,11,INK)
			draw_circle(at,10,tint,false,1.1,true)
			_icon(symbol,at,16,tint)
	draw_line(Vector2(636,y-23),Vector2(636,y+23),RULE)
	_icon("clue" if selected < 0 else "door",Vector2(670,y),28,GOLD)
	var subtitle := "Next key"
	var clue: String = game.key_hint()
	if book.keys_held.count(true) == Plan.ORDER.size():
		subtitle = "Keyring complete"
		if clue.is_empty():
			clue = "All eight keys are in your keeping."
	if selected >= 0:
		subtitle = book.door_name(selected)
		clue = "Key missing"
		if book.keys_held[selected]:
			clue = "Key held   ·   Door open" if book.opened[selected] else "Key held   ·   Door closed"
		clue += "   ·   Select to locate on the plan"
	_label(subtitle,699,y-4,size.x-763,17,BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label(clue,699,y+19,size.x-763,15,PAPER)


func _sheet_tabs() -> void:
	var ping_floor := Levels.layer(Levels.plan(game.ping_point())) if game.ping_time > 0 else -1
	for i in Levels.NAMES.size():
		var box := Rect2(380+i*100,28,95,36)
		var hover := _hit(box,"sheet",i)
		var active := i == map_floor
		draw_rect(box,Color("473523") if hover else Color("2f2a21") if active else Color("111d22"))
		draw_rect(box,BRIGHT if hover else GOLD if active else RULE,false)
		var c := box.get_center()
		_center(["Ground","Second","Roof"][i],c.x,c.y+5,79,15,BRIGHT if active or hover else PAPER)
		if i == game.level:
			_diamond(c+Vector2(0,18),4,VERDIGRIS)
		if i == ping_floor:
			_badge("survey",box.position+Vector2(82,2),10,BRIGHT)


func _upper_labels(sheet: Rect2, view: Rect2) -> void:
	var bounds: Rect2 = SHEETS[map_floor]
	var head := _map_point(sheet,Vector2(bounds.position.x+3,bounds.end.y-4))
	if view.encloses(Rect2(head-Vector2(0,24),Vector2(242,65))):
		_label("R E C O N S E C R A T I O N",head.x,head.y-5,232,13,GOLD)
		_label(Levels.NAMES[map_floor],head.x,head.y+28,235,26,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
		_rule(head.x,head.y+39,207)
	var north := _map_point(sheet,bounds.end-Vector2(5,5))
	if view.grow(-30).has_point(north):
		_badge("compass",north,25,GOLD)
	for i in range(Levels.GROUND_ROOMS,Levels.CRYPT_ROOM):
		if Levels.layer(game.points[i*6]) != map_floor:
			continue
		var y: float = [8.25,19.5,16.0][i-Levels.GROUND_ROOMS]
		var x := 52.0 if map_floor == 1 else 148.5
		var at := _map_point(sheet,Vector2(x,y))
		var box := Rect2(at-Vector2(291,21),Vector2(253,42))
		if not view.encloses(box):
			continue
		var hover := _hit(box,"area",i)
		var ink := BRIGHT if hover or focused_area == i else GOLD
		_badge(AREAS[i],box.position+Vector2(22,21),18,ink)
		_label("%d   %s" % [i+1,book.rooms[i].name],box.position.x+52,at.y+6,195,20,ink,HORIZONTAL_ALIGNMENT_LEFT,serif)
		if view.grow(-5).has_point(at):
			_rule(box.end.x,at.y,38)
			_diamond(at,3.0,ink)
	var key := _map_point(sheet,Vector2(bounds.position.x+3,bounds.position.y+4))
	if view.encloses(Rect2(key-Vector2(0,16),Vector2(245,32))):
		draw_dashed_line(key,key+Vector2(52,0),GOLD,2,4)
		_label("Route from lift",key.x+67,key.y+5,159,15,PAPER)


func _lift_pin(sheet: Rect2, view: Rect2) -> void:
	var at := _map_point(sheet,Levels.SHAFT + Vector2(Levels.STRIDE*map_floor,0))
	if not view.grow(-7).has_point(at):
		return
	var marker := at
	if map_floor == 0:
		# A short leader leaves the tower's east-facing entrance visible.
		marker -= Vector2(42,0)
	marker = marker.clamp(view.position+Vector2(19,19),view.end-Vector2(19,19))
	var hover := _hit(Rect2(marker-Vector2(18,18),Vector2(36,36)),"lift_pin")
	if marker != at:
		draw_line(at,marker,INK,4,true)
		draw_line(at,marker,BRIGHT,1.25,true)
		_diamond(at,4,GOLD)
	_badge("gate",marker,15,BRIGHT if hover else GOLD)
	var x := marker.x-125.0 if map_floor == 0 else marker.x+24.0
	var plate := Rect2(x,marker.y-13,101,26)
	if view.encloses(plate):
		draw_rect(plate,Color("090c10d0"))
		_center("Freight lift",plate.get_center().x,marker.y+5,97,15,BRIGHT if hover else IVORY)


func _plan_markers(sheet: Rect2, view: Rect2) -> void:
	if game.get("sanshi") and map_floor in [0,1,2] and book.archive.has("sanshi"):
		var vessel := _map_point(sheet,Levels.plan(game.sanshi.SITES[map_floor]))
		if view.grow(-17.).has_point(vessel):
			_badge("altar",vessel,14,VERDIGRIS if book.sanshi.cleared[map_floor] else GOLD)
	if map_floor == 0:
		# Carry the printed belfry across the former outer wall.
		var bay := Rect2(_map_point(sheet,Vector2(18.9,12.5)),Vector2(18.,9.)*MAP_SCALE*zoom)
		for inset in [0.,.16]:
			var ink := bay.grow(-inset*MAP_SCALE*zoom).intersection(view)
			if ink.has_area():
				draw_rect(ink,GOLD if inset == 0. else Color("20404a"))
		var opening := Rect2(_map_point(sheet,Vector2(18.75,10.5)),Vector2(.54,2.6)*MAP_SCALE*zoom).intersection(view)
		if opening.has_area():
			draw_rect(opening,Color("20404a"))
		var bell_at := _map_point(sheet,Vector2(35.78,8.))
		if view.grow(-16.).has_point(bell_at):
			_badge("bell",bell_at,13,GOLD)
		# Redraw the widened court over the two former fence lines.
		for wing in [Rect2(-27,0,15.45,18),Rect2(11.55,0,15.45,18),Rect2(-23,-4,4,10),Rect2(-19,-8.25,2.6,1.5)]:
			var origin := _map_point(sheet,wing.position)
			for inset in [0.0,.14]:
				var area := Rect2(origin,wing.size*MAP_SCALE*zoom).grow(-inset*MAP_SCALE*zoom).intersection(view)
				if area.has_area():
					draw_rect(area,GOLD if inset == 0.0 else Color("25444b") if wing.size.x > 10 else Color("44382d"))
		# Extend the printed ground plan through the new west doorway.
		for block in [Rect2(-16.3, 3.6, 8.2, 3.6),Rect2(-12.8, 2.96, 5.2, 2.32)]:
			var start := _map_point(sheet,block.position)
			var outline := Rect2(start,block.size*MAP_SCALE*zoom)
			for inset in [0.,.16]:
				var rect := outline.grow(-inset*MAP_SCALE*zoom).intersection(view)
				if rect.has_area():
					draw_rect(rect,GOLD if inset == 0. else Color("20404a"))
	else:
		_upper_labels(sheet,view)
	_keyring(sheet,view)
	_lift_pin(sheet,view)
	if map_floor == 0:
		_plan_pin(sheet,view,Levels.plan(Levels.Courtyard.SPAWN),"altar")
		var tree := _map_point(sheet,Levels.plan(Levels.Courtyard.OLIVE))
		if view.grow(-21).has_point(tree):
			draw_circle(tree,18,INK)
			shrine_menu.supply_icon(self,"olive",tree,35)
		_plan_pin(sheet,view,Vector2(9.65,-9),"bucket")
		_plan_pin(sheet,view,Vector2(5.65,-18.9),"Lemon")
	for i in book.robots:
		var position_on_plan := Levels.plan(game.robots.point(i))
		if Levels.layer(position_on_plan) == map_floor:
			var at := _map_point(sheet,position_on_plan)
			if view.grow(-13).has_point(at):
				_badge("robot",at,11,VERDIGRIS)
	if marked_site >= 0:
		_plan_pin(sheet,view,game.points[marked_site],"landmark")
	if game.ping_time > 0:
		_plan_pin(sheet,view,Levels.plan(game.ping_point()),"survey")


func _area_list() -> void:
	var view := _view()
	draw_rect(Rect2(36,view.position.y,332,view.size.y),Color("101c22"))
	_label("A R E A",50,view.position.y+24,100,13,GOLD)
	var row_height: float = (view.size.y - 70.0)/Levels.CRYPT_ROOM
	for i in Levels.CRYPT_ROOM:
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
		_label(room.name,104,center+4,181,15,BRIGHT if hover or focused_area == i else IVORY)
		var door := Plan.door_for_room(i)
		if door >= 0:
			_icon(_lock_glyph(door),Vector2(302,center-1),20,_lock_color(door))
		elif i >= Levels.GROUND_ROOMS:
			var floor_id := Levels.layer(game.points[i*6])
			_center("2F" if floor_id == 1 else "Roof",328,center+4,53,13,GOLD if floor_id == map_floor else MUTED)
		if i == book.station and not book.voyage.away():
			_shield(Vector2(337,center-1),.63)
		_rule(104,row.end.y-2,247)
	_center("Select any area to zoom in",202,view.end.y-10,320,14,MUTED)


func _map() -> void:
	if _cellar():
		game.cellar.draw_map(self)
		return
	if _below():
		game.catacombs.draw_map(self)
		return
	var view := _view()
	zoom = maxf(zoom,_fit())
	_limit_pan()
	draw_rect(Rect2(20,15,size.x-40,size.y-30),Color("0a1419fd"))
	draw_rect(Rect2(20,15,size.x-40,size.y-30),RULE,false)
	_icon("map",Vector2(61,50),32,GOLD)
	_label("Floor plan",88,57,240,25,IVORY,HORIZONTAL_ALIGNMENT_LEFT,serif)
	_label("%s   ·   %s" % [ROMAN[game.area],book.rooms[game.area].name],43,82,386,15,GOLD)
	_area_list()
	_sheet_tabs()
	_reconsecration(Vector2(392,87))
	var x := size.x - 743
	_button(Rect2(x,36,52,44),"−","smaller")
	_center("%.2f×" % zoom,x+97,65,83,16,GOLD)
	_button(Rect2(x+142,36,52,44),"+","larger")
	_button(Rect2(x+213,36,106,44),"Fit   0","fit")
	_button(Rect2(x+332,36,106,44),"Width   W","width")
	_button(Rect2(x+451,36,106,44),"1 : 1","actual")
	_button(Rect2(x+570,36,131,44),"Close   Esc","back")
	var center := view.get_center()+pan
	var extent := _size_on_paper()*zoom
	var sheet := Rect2(center-extent*.5,extent)
	draw_rect(view,Color("050e12"))
	var tex := _art("res://assets/plan.png") if map_floor == 0 else _upper_art()
	if tex:
		var print_area := Rect2(sheet.position,PRINT_SIZE*zoom) if map_floor == 0 else sheet
		var crop := print_area.intersection(view)
		if crop.has_area():
			var source := Rect2((crop.position-sheet.position)/zoom,crop.size/zoom)
			draw_texture_rect_region(tex,crop,source)
	_plan_markers(sheet,view)
	if map_floor == 0 and game.get("cellar"):
		_plan_pin(sheet,view,game.cellar.HATCH_PLAN,"gate")
	if map_floor == 0 and game.get("catacombs"):
		for gate_x in [-8.5,8.5]:
			_plan_pin(sheet,view,Vector2(gate_x,-36.025),"unlocked" if game.catacombs.unlocked() else "key")
	var pos := _map_point(sheet, game.plan())
	var drone := _map_point(sheet, game.warden_plan())
	if map_floor == 0 and not book.voyage.away() and view.grow(-14).has_point(drone):
		var marker := drone
		# Preserve the true position with a leader when the two glyphs overlap.
		if pos.distance_to(drone) < 31:
			var offset := Vector2.RIGHT if drone.x < view.get_center().x else Vector2.LEFT
			marker += offset*55
			draw_line(drone,marker,INK,4,true)
			draw_line(drone,marker,GOLD,1,true)
			_diamond(drone,3,GOLD)
		_shield(marker)
	if map_floor == game.level and view.grow(-12).has_point(pos):
		draw_circle(pos,11,INK)
		draw_circle(pos,10,Color("9ddfd6"),false,2,true)
		var axis := Vector2.UP.rotated(-game.player.rotation.y)
		draw_colored_polygon(PackedVector2Array([pos+axis*8,pos-axis.rotated(.68)*7,pos-axis*2,pos-axis.rotated(-.68)*7]),Color("c7fff6"))
	draw_rect(view,RULE,false)
	draw_circle(Vector2(62,size.y-36),7,Color("9ddfd6"),false,2,true)
	_label("You",80,size.y-30,81,15,PAPER)
	if book.voyage.away():
		_icon("journey",Vector2(167,size.y-36),24,GOLD)
	else:
		_shield(Vector2(167,size.y-36),.8)
	_label(_station_label(),187,size.y-30,272,15,GOLD)
	_button(Rect2(471,size.y-53,143,34),"Find lift","lift_pin")
	_icon("left_mouse",Vector2(size.x*.5-48,size.y-36),23,GOLD)
	_label("Pan",size.x*.5-28,size.y-30,77,14,PAPER)
	_icon("mouse",Vector2(size.x*.5+69,size.y-36),23,GOLD)
	_label("Scroll to zoom",size.x*.5+89,size.y-30,150,14,PAPER)
	if marked_site >= 0:
		_icon("landmark",Vector2(size.x-398,size.y-36),25,GOLD)
		_label("Journal landmark",size.x-378,size.y-30,145,15,PAPER)
	if game.ping_time > 0:
		_icon("survey",Vector2(size.x-193,size.y-36),25,BRIGHT)
		_label("Survey Bell   ·   %d s" % ceili(game.ping_time),size.x-172,size.y-30,141,15,BRIGHT)
	elif marked_site < 0 and not book.voyage.away():
		_label("Aim at Warden within %.1f m" % book.warden_radius(),size.x-357,size.y-30,310,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)


func _action(action: String, index: int = -1) -> void:
	if action == "fire_bundle" and page == "pouch" and _at_warden():
		if book.emergency_bundle():
			game.sales = "Supplies set aside for the fire."
			queue_redraw()
		return
	if action.begins_with("pyre_") and page == "firepit":
		game.firepit.action(action)
		queue_redraw()
		return
	if action.begins_with("rite_") and page in ["shrine","prayers","bless"]:
		shrine_menu.action(self,action,index)
		queue_redraw()
		return
	if (action in ["tools","orders","fleet"] or action.begins_with("buy")) and not _at_warden():
		return
	if action == "orders" and not book.restore.unlocked:
		return
	if action == "buy" and book.locked(index):
		return
	if action.begins_with("buy_") and action not in ["buy_hold","buy_oil","buy_refit","buy_supply","buy_cotton","buy_white_candle"] and action.trim_prefix("buy_") not in _shop_stock().offers:
		return
	if (action.begins_with("buy") or action in ["single","review","confirm","guide","station"]) and game.book.voyage.away():
		return
	match action:
		"back": game.back()
		"quit": game.quit_game()
		"mute": game.mute()
		"reset": game.restart()
		"buy": game.buy(index)
		"buy_bell": game.buy_bell()
		"buy_hold": game.buy_hold()
		"buy_roll": game.buy_roll()
		"buy_robot": game.buy_robot()
		"fleet": game.open("fleet")
		"buy_refit": game.upgrade_robot(index)
		"call_robot": game.call_robot()
		"buy_oil": game.buy_oil()
		"buy_cotton": game.buy_cotton()
		"buy_white_candle":
			if game.targeting_warden() and book.buy_white_candle():
				game.play("sell",-3,1.12)
				game.sales = "Press E at an empty candle spot."
		"recipe_fu": game.begin_recipe("fu")
		"feed","exorcise": game.sanshi.offer(action == "exorcise")
		"anoint","ears": game.prepare(action)
		"ruqyah_text":
			if book.informed("funeral"):
				reader.requested_page = maxi(0,index)
				game.read_document("nile_funeral")
				game.open("documents")
		"recipe_oil": game.begin_recipe("oil")
		"recipe_water": game.begin_recipe("water")
		"buy_supply":
			if index >= 0 and index < book.rites.SUPPLIES.size():
				game.buy_supply(book.rites.SUPPLIES.keys()[index])
		"ward": game.toggle_ward()
		"buy_lantern": game.buy_lantern()
		"tool_toggle": book.toggle_wheel_tool(index)
		"tool_up": book.move_tool(index,-1)
		"tool_down": book.move_tool(index,1)
		"tool_reset": book.reset_tool_order()
		"equip": game.equip(index)
		"lantern": game.toggle_lantern()
		"guide": game.toggle_guide()
		"station": game.order_station()
		"take_lift": game.take_lift(index)
		"buy_kit": game.buy_kit()
		"orders": game.open("orders")
		"order_less": game.adjust_order(index,-1)
		"order_more": game.adjust_order(index,1)
		"place_order": game.place_order()
		"unlock_bench", "take_kit", "reclaim", "craft": game.bench_action(action,index)
		"take_key": game.take_key()
		"spill": game.spill_bin()
		"take_stored": game.take_stored(book.bins[game.active_bin][index])
		"deposit": game.deposit(book.cargo[index])
		"cargo_page": cargo_page = clampi(cargo_page+index,0,_cargo_pages()-1)
		"note": note = posmod(note+index,STUDIES.size())
		"page_note": note = index
		"document":
			if index >= 0 and index < reader.records.size():
				game.read_document(reader.records[index].id)
		"index_page": reader.turn_index(index)
		"paper_page": reader.turn_paper(index)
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
		"sheet":
			marked_site = -1
			_set_sheet(index)
		"lift_pin":
			marked_site = -1
			focused_area = -1
			zoom = clampf(1.0,_fit(),3.0)
			pan = (_size_on_paper()*.5-_on_paper(Levels.STOPS[map_floor]))*zoom
			_limit_pan()
		"locate":
			marked_site = index
			game.open("map")
		"smaller": _magnify(1.0/1.5,_view().get_center())
		"larger": _magnify(1.5,_view().get_center())
		"fit":
			marked_site = -1
			_set_sheet(map_floor)
		"width":
			marked_site = -1
			focused_area = -1
			var extent := _size_on_paper()
			zoom = _view().size.x/extent.x
			pan = Vector2(0,(extent.y*zoom-_view().size.y)*.5)
		"actual": _magnify(1.0/zoom,_view().get_center())
		_: game.open(action)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if game == null or game.mode in ["walk","coyote"] or game.mode != page:
		return
	if event is InputEventKey and event.pressed:
		if page in ["shrine","prayers","bless"] and shrine_menu.key(self,event):
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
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
		if page == "finds" and not book.voyage.away() and not event.echo:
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
		elif page == "documents" and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			_action("paper_page",1 if event.keycode == KEY_RIGHT else -1)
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
		elif page == "documents" and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var paper: bool = reader.paper_rect.has_point(pointer) or reader.index_pages() == 1
			_action("paper_page" if paper else "index_page",1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()
			hits.clear()
		elif page in ["kit","storage"] and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_action("cargo_page",1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()
			hits.clear()
		elif page == "map" and event.pressed and _view().has_point(pointer):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				_magnify(1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .8,pointer)
				get_viewport().set_input_as_handled()
				queue_redraw()


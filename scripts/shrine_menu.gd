extends RefCounted
## A draft belongs to the offering on the altar. Only the final seal calls
## the controller, so leaving or changing the offering is always safe.

const ROWS := 9
const ROW_HEIGHT := 48
const COLUMN := 408
const JOURNAL_ROWS := 4
const INK := Color("38291b")
const SEPIA := Color("70502d")

var items: Array = []
var item := -1
var prayer := 0
var chosen: Array[String] = []
var message := ""


func _known(book) -> Array[String]:
	var available: Array[String] = []
	for id: String in book.rites.known:
		var page: String = book.rites.PRAYERS[id].get("document","")
		if page.is_empty() or book.archive.has_read(page):
			available.append(id)
	return available


func _select(index: int) -> void:
	item = index if index >= 0 and index < items.size() else -1
	chosen.clear()
	if item >= 0:
		chosen.assign(items[item].prayers)
		if items[item].id == "fu_charm":
			chosen.assign(["fu_prayer"])
	message = ""


func _changed() -> bool:
	if item < 0 or chosen.is_empty():
		return false
	var previous: Array = items[item].prayers
	for id in chosen:
		if id not in previous:
			return true
	return previous.size() != chosen.size()


func action(hud, command: String, index: int) -> void:
	var known := _known(hud.book)
	if hud.page == "prayers":
		if command == "rite_read" and index >= 0 and index < known.size():
			prayer = index
		return
	if hud.page not in ["shrine","bless"]:
		return
	match command:
		"rite_item":
			if index != item and index >= 0 and index < items.size():
				_select(index)
				if items[item].id == "fu_charm":
					prayer = known.find("fu_prayer")
		"rite_focus":
			if item >= 0 and items[item].id != "fu_charm":
				prayer = clampi(index,0,known.size()-1)
		"rite_prayer":
			if item < 0 or index < 0 or index >= known.size() or items[item].id == "fu_charm":
				return
			prayer = index
			var id: String = known[index]
			if hud.page == "bless" and id == hud.game.recipe_prayer():
				return
			if id in chosen:
				chosen.erase(id)
			else:
				chosen.append(id)
			message = ""
		"rite_confirm":
			if not _changed():
				return
			var target: String = items[item].id
			if hud.game.consecrate(target,chosen.duplicate()):
				if target == "fu_charm":
					# Sealing moves the draft straight into the pouch.
					if hud.game.mode == "bless":
						hud.game.back()
					else:
						items = hud.book.shrine_items()
						_select(0)
						message = "Fu Charm consecrated."
					return
				items[item].prayers = chosen.duplicate()
				message = ""
			else:
				message = "Consecration failed."


func key(hud, event: InputEventKey) -> bool:
	if event.echo:
		return false
	var code := event.keycode
	var count := _known(hud.book).size()
	if hud.page == "prayers":
		if code not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			return false
		action(hud,"rite_read",posmod(prayer+(-1 if code in [KEY_UP,KEY_LEFT] else 1),count))
		return true
	match code:
		KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN:
			var step := ROWS if code in [KEY_PAGEUP,KEY_PAGEDOWN] else 1
			var shift := -step if code in [KEY_UP,KEY_PAGEUP] else step
			action(hud,"rite_item",clampi(item+shift,0,items.size()-1))
		KEY_LEFT, KEY_RIGHT:
			action(hud,"rite_focus",posmod(prayer+(-1 if code == KEY_LEFT else 1),count))
		KEY_SPACE: action(hud,"rite_prayer",prayer)
		KEY_ENTER, KEY_KP_ENTER: action(hud,"rite_confirm",-1)
		_: return false
	return true


# Hand-drawn inventory miniatures in a common 48-unit frame.
func supply_icon(hud, id: String, center: Vector2, diameter: float) -> void:
	hud.draw_set_transform(center,0,Vector2.ONE*diameter/48.0)
	match id:
		"paper","fu_charm":
			var red := Color("a72a16")
			var w := 10 if id == "fu_charm" else 15
			if id == "paper":
				hud.draw_rect(Rect2(-w+3,-17,w*2,39),Color("a4772b"))
			hud.draw_rect(Rect2(-w,-21,w*2,40),Color("ffd044"))
			hud.draw_line(Vector2(-w,-21),Vector2(w,-21),Color("fff3a1"),1.4,true)
			if id == "fu_charm":
				hud.draw_rect(Rect2(-8,-19,16,36),red,false,.75)
				for y in [-16,-13,-10]:
					hud.draw_polyline(PackedVector2Array([Vector2(-5,y+2),Vector2(0,y),Vector2(5,y+2)]),red,1.3,true)
				hud.draw_line(Vector2(0,-16),Vector2(0,8),red,1.4,true)
				hud.draw_line(Vector2(-5,-6),Vector2(5,-6),red,1.3,true)
				hud.draw_polyline(PackedVector2Array([Vector2(0,-5),Vector2(-5,0),
					Vector2(0,4),Vector2(5,0),Vector2(0,-5)]),red,1.2,true)
				hud.draw_line(Vector2(-5,8),Vector2(5,5),red,1.5,true)
				hud.draw_rect(Rect2(-2,10,5,5),red)
		"ink":
			var pot := PackedVector2Array([Vector2(-8,-10),Vector2(8,-10),Vector2(17,-3),
				Vector2(15,15),Vector2(10,19),Vector2(-10,19),Vector2(-15,15),Vector2(-17,-3)])
			hud.draw_colored_polygon(pot,Color("b42d1b"))
			pot.append(pot[0])
			hud.draw_polyline(pot,Color("f89d68"),1.6,true)
			hud.draw_rect(Rect2(-8,-19,16,8),Color("a97a4b"))
			hud.draw_rect(Rect2(-11,-13,22,5),hud.GOLD)
			hud.draw_line(Vector2(-12,-2),Vector2(-11,9),Color("ffbb90"),2,true)
			hud._diamond(Vector2(0,5),6,hud.BRIGHT)
		"cotton":
			for puff: Vector2 in [Vector2(-9,5),Vector2(9,5),Vector2(0,-7)]:
				hud.draw_circle(puff,12,Color("a68e67"),true,-1.,true)
				for angle in 7:
					var tuft := Vector2.from_angle(TAU*angle/7.)*5.7
					hud.draw_circle(puff+tuft-Vector2(0,1),6.6,Color("e6dfca"),true,-1.,true)
				hud.draw_circle(puff-Vector2(2,3),7,Color("fff8e5"),true,-1.,true)
		"water","bowl":
			hud.draw_colored_polygon(PackedVector2Array([Vector2(-21,-3),Vector2(21,-3),Vector2(16,9),Vector2(8,16),Vector2(-8,16),Vector2(-16,9)]),Color("baa06c"))
			hud.draw_polyline(PackedVector2Array([Vector2(-18,3),Vector2(-10,11),Vector2(10,11),Vector2(18,3)]),hud.IVORY,1.6,true)
			hud.draw_rect(Rect2(-22,-5,44,4),hud.BRIGHT)
			hud.draw_rect(Rect2(-18,-7,36,4),Color("6aa7ba"))
			if id == "bowl":
				hud.draw_colored_polygon(PackedVector2Array([Vector2(-9,-5),Vector2(-6,-16),Vector2(9,-19),Vector2(6,-9)]),Color("9cad67"))
				hud.draw_line(Vector2(-10,-4),Vector2(8,-18),hud.IVORY,1.3,true)
				hud._diamond(Vector2(11,-10),4,hud.IVORY)
			else:
				hud._diamond(Vector2(0,-15),6,Color("a7dce5"))
		"olive_oil":
			var bottle := PackedVector2Array([Vector2(-5,-17),Vector2(5,-17),Vector2(5,-7),
				Vector2(12,0),Vector2(12,16),Vector2(8,20),Vector2(-8,20),Vector2(-12,16),
				Vector2(-12,0),Vector2(-5,-7)])
			hud.draw_colored_polygon(bottle,Color("40503e"))
			hud.draw_rect(Rect2(-10,1,20,16),Color("bd8a28"))
			hud.draw_rect(Rect2(-10,1,20,2),hud.BRIGHT)
			bottle.append(bottle[0])
			hud.draw_polyline(bottle,Color("b9ceb3"),1.5,true)
			hud.draw_rect(Rect2(-5,-21,10,5),Color("b77b49"))
			hud.draw_rect(Rect2(-7,-17,14,3),hud.GOLD)
			hud.draw_line(Vector2(-8,-1),Vector2(-8,11),hud.IVORY,2,true)
			hud._diamond(Vector2(1,9),5,hud.BRIGHT)
		"sidr", "olive":
			hud.draw_line(Vector2(-17,18),Vector2(12,-14),Color("b69c67"),2,true)
			for i in 3:
				var at := Vector2(-10+i*7,10-i*7)
				var axis: Vector2 = [Vector2(-6,-20),Vector2(22,2),Vector2(11,-15)][i]
				var vein := axis.orthogonal()*(.24 if id == "sidr" else .13)
				var mid := at+axis*.47
				var leaf := PackedVector2Array([at,mid+vein,at+axis,mid-vein])
				hud.draw_colored_polygon(leaf,Color("729555") if id == "sidr" else Color("76967a"))
				hud.draw_line(at,at+axis,Color("d3d9a5"),1,true)
			if id == "olive":
				for p: Vector2 in [Vector2(-7,7),Vector2(6,12)]:
					hud.draw_circle(p,8,Color("384325"))
					hud.draw_circle(p-Vector2(0,2),7,Color("969b48"))
					hud.draw_circle(p-Vector2(2,5),2,Color("ece2aa"))
		"rock_salt":
			for p: Vector2 in [Vector2(0,-7),Vector2(-10,6),Vector2(9,8)]:
				hud._diamond(p,12,Color("97afb3"))
				hud._diamond(p-Vector2(1,3),10,Color("e7e2da"))
				hud._diamond(p-Vector2(3,5),5,Color.WHITE)
	hud.draw_set_transform(Vector2.ZERO)


func _portrait(hud, row: Dictionary, at: Vector2, diameter: float) -> void:
	if row.icon in ["olive","olive_oil","sidr","rock_salt","water","bowl","cotton","fu_charm"]:
		supply_icon(hud,row.icon,at,diameter)
	elif row.id.begins_with("find:"):
		var box := Rect2(at-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
		hud._image("res://assets/finds/%s.png" % row.id.trim_prefix("find:"),box)
	else:
		hud._icon(row.icon,at,diameter)


func _pager(hud, p: Vector2, command: String, start: int, count: int) -> void:
	if count <= ROWS:
		return
	if start > 0:
		hud._button(Rect2(p,Vector2(108,36)),"Previous",command,start-ROWS)
	hud._center("%d – %d   /   %d" % [start+1,mini(start+ROWS,count),count],p.x+COLUMN*.5,p.y+24,162,15,hud.PAPER)
	if start+ROWS < count:
		hud._button(Rect2(p+Vector2(COLUMN-108,0),Vector2(108,36)),"Next",command,start+ROWS)


func _objects(hud, p: Vector2) -> void:
	hud._label("Object",p.x,p.y+25,COLUMN,23,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._rule(p.x,p.y+35,COLUMN)
	var start := floori(float(maxi(0,item))/ROWS)*ROWS
	for i in range(start,mini(items.size(),start+ROWS)):
		var row: Dictionary = items[i]
		var at := p+Vector2(0,45+(i-start)*ROW_HEIGHT)
		var box := Rect2(at,Vector2(COLUMN,ROW_HEIGHT-4))
		var hover: bool = hud._hit(box,"rite_item",i)
		var active := item == i
		hud.draw_rect(box,Color("372e21") if active else Color("1a2327"))
		hud.draw_rect(box,hud.BRIGHT if hover else hud.GOLD if active else hud.RULE,false)
		_portrait(hud,row,at+Vector2(25,22),35)
		hud._label(row.name,at.x+52,at.y+29,COLUMN-96,20,hud.BRIGHT if active else hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		if not row.prayers.is_empty():
			hud._icon("check",at+Vector2(COLUMN-24,22),23,hud.VERDIGRIS)
	_pager(hud,p+Vector2(0,51+ROWS*ROW_HEIGHT),"rite_item",start,items.size())


func _prayers(hud, p: Vector2, known: Array[String], charm: bool) -> void:
	hud._label("Prayers",p.x,p.y+25,COLUMN,23,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._rule(p.x,p.y+35,COLUMN)
	var start := floori(float(prayer)/ROWS)*ROWS
	for i in range(start,mini(known.size(),start+ROWS)):
		if charm and known[i] != "fu_prayer":
			continue
		var row := 0 if charm else i-start
		var at := p+Vector2(0,45+row*ROW_HEIGHT)
		var box := Rect2(at,Vector2(COLUMN,ROW_HEIGHT-4))
		var hover: bool = not charm and hud._hit(box,"rite_prayer",i)
		var active := known[i] in chosen
		hud.draw_rect(box,Color("213333") if active else Color("1b2024"))
		hud.draw_rect(box,hud.BRIGHT if hover else hud.GOLD if i == prayer else hud.RULE,false)
		hud.draw_rect(Rect2(at+Vector2(15,12),Vector2(20,20)),hud.VERDIGRIS if active else hud.MUTED,false)
		if active:
			hud._icon("check",at+Vector2(25,22),23,hud.VERDIGRIS)
		var title: String = hud.book.rites.PRAYERS[known[i]].name
		hud._label(title,at.x+52,at.y+29,COLUMN-64,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	if not charm:
		_pager(hud,p+Vector2(0,51+ROWS*ROW_HEIGHT),"rite_focus",start,known.size())


func _shrine(hud) -> void:
	var title := "Shrine of Jesus Christ"
	if hud.page == "bless":
		match hud.game.recipe_item:
			"fu_charm": title = "Daoist Fu Charm"
			"bowl": title = "Consecrated Water"
			_: title = "Consecrated Oil"
	var known := _known(hud.book)
	var charm: bool = item >= 0 and items[item].id == "fu_charm"
	var count := maxi(items.size(),1 if charm and items.size() == 1 else known.size())
	var height := 248 + mini(count,ROWS)*ROW_HEIGHT + (44 if count > ROWS else 0)
	var p: Vector2 = hud._window(title,924,height)
	_objects(hud,p+Vector2(42,113))
	_prayers(hud,p+Vector2(474,113),known,charm)
	var ready := _changed()
	var sealed := not ready and not chosen.is_empty()
	hud._button(Rect2(p.x+342,p.y+height-73,240,48),"Consecrated" if sealed else "Consecrate","rite_confirm",-1,ready,true)
	if not message.is_empty():
		hud._label(message,p.x+42,p.y+height-43,282,17,hud.IVORY)


func _prayer_index(hud, p: Vector2, w: float) -> void:
	var known := _known(hud.book)
	var first := floori(float(prayer)/JOURNAL_ROWS)*JOURNAL_ROWS
	hud._label("Book of prayers",p.x,p.y+25,w,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._rule(p.x,p.y+38,w)
	for i in range(first,mini(known.size(),first+JOURNAL_ROWS)):
		var record: Dictionary = hud.book.rites.PRAYERS[known[i]]
		var at := p+Vector2(0,48+(i-first)*84)
		var box := Rect2(at,Vector2(w,79))
		var hover: bool = hud._hit(box,"rite_read",i)
		hud.draw_rect(box,Color("213333") if i == prayer else Color("1b2024"))
		hud.draw_rect(box,hud.BRIGHT if hover else hud.GOLD if i == prayer else hud.RULE,false)
		hud._icon("journal",at+Vector2(27,39),30,hud.GOLD)
		hud._label(record.name,at.x+51,at.y+32,w-65,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._label(record.source,at.x+51,at.y+58,w-64,15,hud.VERDIGRIS if i == prayer else hud.PAPER)
	if first > 0:
		hud._button(Rect2(p.x,p.y+390,102,34),"Previous","rite_read",first-JOURNAL_ROWS)
	if first+JOURNAL_ROWS < known.size():
		hud._button(Rect2(p.x+w-102,p.y+390,102,34),"Next","rite_read",first+JOURNAL_ROWS)


func _journal(hud) -> void:
	var p: Vector2 = hud._window("Journal",1140,740)
	hud._journal_tabs(p)
	hud._rule(p.x+43,p.y+109,1054)
	_prayer_index(hud,p+Vector2(43,129),509)
	var rites = hud.book.rites
	var record: Dictionary = rites.PRAYERS[_known(hud.book)[prayer]]
	var page := Rect2(p+Vector2(608,120),Vector2(470,598))
	var mid := page.get_center().x
	hud._image("res://assets/folio_document.svg",page)
	hud._center(record.name,mid,page.position.y+97,375,26,INK,hud.serif)
	hud._center(record.source,mid,page.position.y+127,369,15,SEPIA)
	hud._rule(mid-168,page.position.y+145,336,Color(SEPIA,.48))
	var sheet: Dictionary = hud.book.archive.find(record.get("document",""))
	var sections: Array = sheet.get("sections",[])
	if sections.is_empty():
		var body: String = sheet.get("body",record.text)
		var px := 20
		while px > 12 and hud.serif.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_CENTER,380,px).y > 288:
			px -= 1
		hud._copy(body,mid-190,page.position.y+181,380,px,true,INK)
	else:
		hud._button(Rect2(p.x+128,p.y+605,341,57),"Read the full entry","ruqyah_text")
		hud._center(sheet.get("short_title",sheet.title),mid,page.position.y+182,377,17,SEPIA,hud.serif)
		for i in sections.size():
			var row := Rect2(mid-177,page.position.y+206+i*59,354,53)
			var hover: bool = hud._hit(row,"ruqyah_text",i)
			if hover:
				hud.draw_rect(row,Color(SEPIA,.12))
			hud._label(sections[i],row.position.x+16,row.position.y+34,292,21,INK,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
			hud._icon("arrow",row.end-Vector2(21,26),24,SEPIA)
			if i+1 < sections.size():
				hud._rule(mid-161,row.end.y+3,322,Color(SEPIA,.24))
	hud._rule(mid-168,page.position.y+464,336,Color(SEPIA,.48))
	hud._diamond(Vector2(mid,page.position.y+464),5,SEPIA)
	if not record.has("document"):
		hud._center(record.effect,mid,page.position.y+495,375,16,SEPIA)


func draw(hud, entering: bool) -> void:
	if entering:
		prayer = 0
		if hud.page in ["shrine","bless"]:
			var known := _known(hud.book)
			items = hud.book.shrine_items()
			if hud.page == "bless":
				items = items.filter(func(row: Dictionary) -> bool: return row.id == hud.game.recipe_item)
			if not known.has("fu_prayer"):
				items = items.filter(func(row: Dictionary) -> bool: return row.id != "fu_charm")
			_select(0)
			if item >= 0 and items[item].id == "fu_charm":
				prayer = known.find("fu_prayer")
			if hud.page == "bless" and item >= 0:
				var required: String = hud.game.recipe_prayer()
				if known.has(required):
					prayer = known.find(required)
					if required not in chosen:
						chosen.append(required)
	if hud.page == "prayers":
		_journal(hud)
	else:
		_shrine(hud)

extends RefCounted
## A draft belongs to the offering on the altar. Only the final seal calls
## the controller, so leaving or changing the offering is always safe.

const OBJECT_ROWS := 7
const PRAYER_ROWS := 4
const POINTS := [Vector2(0,-106), Vector2(0,146), Vector2(-118,0), Vector2(118,0)]
const TONES := [.75, .9375, 1.125, 1.5]
const INK := Color("38291b")
const SEPIA := Color("70502d")

var items: Array = []
var item := -1
var prayer := 0
var chosen: Array[String] = []
var lights := 0
var message := ""


func _select(index: int) -> void:
	item = index if index >= 0 and index < items.size() else -1
	chosen.clear()
	if item >= 0:
		chosen.assign(items[item].prayers)
		if items[item].id == "fu_charm":
			chosen.assign(["fu_prayer"])
	lights = 0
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
	var known: Array = hud.book.rites.known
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
			prayer = clampi(index,0,known.size()-1)
		"rite_prayer":
			if item < 0 or index < 0 or index >= known.size():
				return
			prayer = index
			var id: String = known[index]
			if items[item].id == "fu_charm":
				message = "The Fu Charm takes its own prayer."
				return
			if hud.page == "bless" and id == hud.game.recipe_prayer():
				message = "This prayer is part of the recipe."
				return
			if id in chosen:
				chosen.erase(id)
			else:
				chosen.append(id)
			lights = 0
			message = ""
		"rite_point":
			if not _changed() or lights >= POINTS.size():
				return
			if index != lights:
				message = "Follow the gold light. Touch point %d." % (lights+1)
				return
			if hud.game.has_method("play"):
				hud.game.play("bell",-17,TONES[lights])
			lights += 1
			message = ""
		"rite_confirm":
			if lights != POINTS.size() or not _changed():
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
						message = "Fu Charm sealed and stowed."
					return
				items[item].prayers = chosen.duplicate()
				message = "%s consecrated." % items[item].name
			else:
				lights = 0
				message = "Check the offering and choose your prayers again."


func key(hud, event: InputEventKey) -> bool:
	if event.echo:
		return false
	var code := event.keycode
	var count: int = hud.book.rites.known.size()
	if hud.page == "prayers":
		if code not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			return false
		action(hud,"rite_read",posmod(prayer+(-1 if code in [KEY_UP,KEY_LEFT] else 1),count))
		return true
	match code:
		KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN:
			var step := OBJECT_ROWS if code in [KEY_PAGEUP,KEY_PAGEDOWN] else 1
			var shift := -step if code in [KEY_UP,KEY_PAGEUP] else step
			action(hud,"rite_item",clampi(item+shift,0,items.size()-1))
		KEY_LEFT, KEY_RIGHT:
			action(hud,"rite_focus",posmod(prayer+(-1 if code == KEY_LEFT else 1),count))
		KEY_SPACE: action(hud,"rite_prayer",prayer)
		KEY_1, KEY_2, KEY_3, KEY_4: action(hud,"rite_point",code-KEY_1)
		KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4: action(hud,"rite_point",code-KEY_KP_1)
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


func _objects(hud, p: Vector2) -> void:
	hud._label("Offering",p.x,p.y+25,210,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	# Skip long stacks of supplies with one click.
	var jump := -1
	if items.size() > OBJECT_ROWS:
		for step in items.size():
			var index := (item+step+1)%items.size()
			if items[index].category != items[item].category:
				jump = index
				break
	if jump >= 0:
		hud._button(Rect2(p.x+174,p.y+1,168,32),"Go to " + items[jump].category,"rite_item",jump)
	else:
		hud._label("Up / Down",p.x+205,p.y+24,137,14,hud.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(p.x,p.y+38,342)
	var start := floori(float(maxi(0,item))/OBJECT_ROWS)*OBJECT_ROWS
	for i in range(start,mini(items.size(),start+OBJECT_ROWS)):
		var row: Dictionary = items[i]
		var box := Rect2(p+Vector2(0,48+(i-start)*61),Vector2(342,57))
		var hover: bool = hud._hit(box,"rite_item",i)
		var active := item == i
		var at := box.position
		hud.draw_rect(box,Color("372e21") if active else Color("1a2327"))
		hud.draw_rect(box,hud.BRIGHT if hover else hud.GOLD if active else hud.RULE,false)
		_portrait(hud,row,at+Vector2(31,28),47)
		hud._label(row.name,at.x+65,at.y+25,239,18,hud.BRIGHT if active else hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._label(row.category,at.x+65,at.y+46,235,14,hud.PAPER)
		if not row.prayers.is_empty():
			hud._icon("check",at+Vector2(319,29),24,hud.VERDIGRIS)
	if items.is_empty():
		hud._center("Bring an object to the shrine.",p.x+171,p.y+245,328,17,hud.PAPER)
	if hud.page == "bless":
		var mid := p.x+171
		hud._rule(p.x+24,p.y+198,294)
		hud._diamond(Vector2(mid,p.y+198),4,hud.GOLD)
		hud._center("Workbench",mid,p.y+260,330,24,hud.IVORY,hud.serif)
		var blessing: Dictionary = hud.book.rites.PRAYERS[hud.game.recipe_prayer()]
		hud._center(blessing.name,mid,p.y+302,338,20,hud.GOLD,hud.serif)
		if hud.game.recipe_item == "fu_charm":
			hud._center("Learned in the Scriptorium",mid,p.y+329,338,16,hud.PAPER)
			hud._center("Yellow paper and red cinnabar ink",mid,p.y+380,338,16,hud.PAPER)
			hud._center("The draft keeps until you seal it.",mid,p.y+405,338,16,hud.PAPER)
		else:
			hud._center("Included in this recipe",mid,p.y+329,338,16,hud.PAPER)
			hud._center("You may add other prayers.",mid,p.y+380,338,16,hud.PAPER)
			hud._center("The offering keeps until you seal it.",mid,p.y+405,338,16,hud.PAPER)
	elif items.size() <= 4:
		var mid := p.x+171
		hud._rule(p.x+24,p.y+315,294)
		hud._diamond(Vector2(mid,p.y+315),4,hud.GOLD)
		supply_icon(hud,"olive",p+Vector2(118,369),54)
		hud._icon("arrow",p+Vector2(171,369),28)
		supply_icon(hud,"olive_oil",p+Vector2(224,369),54)
		hud._center("Oil for the lantern",mid,p.y+426,332,20,hud.BRIGHT,hud.serif)
		hud._center("Press %d olives in the trailer or buy a flask" % hud.book.rites.OLIVES_PER_FLASK,mid,p.y+456,332,15,hud.PAPER)
		hud._center("from the Warden. Consecrate the oil here",mid,p.y+478,332,15,hud.PAPER)
		hud._center("to ward off spirits after dark.",mid,p.y+500,332,15,hud.PAPER)
	if items.size() > OBJECT_ROWS:
		hud._button(Rect2(p.x,p.y+486,92,38),"Previous","rite_item",start-OBJECT_ROWS,start > 0)
		hud._center("%d – %d   /   %d" % [start+1,mini(start+OBJECT_ROWS,items.size()),items.size()],p.x+171,p.y+510,146,15,hud.PAPER)
		hud._button(Rect2(p.x+250,p.y+486,92,38),"Next","rite_item",start+OBJECT_ROWS,start+OBJECT_ROWS < items.size())


func _prayers(hud, p: Vector2, w: float, journal: bool) -> void:
	var rites = hud.book.rites
	var known: Array = rites.known
	var charm: bool = not journal and item >= 0 and items[item].id == "fu_charm"
	var first := floori(float(prayer)/PRAYER_ROWS)*PRAYER_ROWS
	var title := "Book of prayers" if journal else "Prayers"
	var caption := "%d / %d learned" % [known.size(),rites.PRAYERS.size()] if journal else "%d selected" % chosen.size()
	hud._label(title,p.x,p.y+25,w-135,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label(caption,p.x+w-133,p.y+24,133,15,hud.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(p.x,p.y+38,w)
	for i in range(first,mini(known.size(),first+PRAYER_ROWS)):
		var record: Dictionary = rites.PRAYERS[known[i]]
		var box := Rect2(p+Vector2(0,48+(i-first)*84),Vector2(w,79))
		var hover: bool = hud._hit(box,"rite_read" if journal else "rite_prayer",i)
		var active: bool = i == prayer if journal else known[i] in chosen
		var at := box.position
		hud.draw_rect(box,Color("213333") if active else Color("1b2024"))
		hud.draw_rect(box,hud.BRIGHT if hover else hud.GOLD if i == prayer else hud.RULE,false)
		if journal:
			hud._icon("journal",at+Vector2(27,39),30,hud.GOLD)
		else:
			hud.draw_rect(Rect2(at+Vector2(16,15),Vector2(21,21)),hud.VERDIGRIS if active else hud.MUTED,false)
			if active:
				hud._icon("check",at+Vector2(27,25),23,hud.VERDIGRIS)
		hud._label(record.name,at.x+51,at.y+32,w-65,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		var caption_text: String = record.source if journal else record.effect
		if charm:
			caption_text = "Required for the charm" if known[i] == "fu_prayer" else "For other offerings"
		elif hud.page == "bless" and known[i] == hud.game.recipe_prayer():
			caption_text = "Included in the recipe"
		hud._label(caption_text,at.x+51,at.y+58,w-64,15,hud.VERDIGRIS if active else hud.PAPER)
	if known.size() > PRAYER_ROWS:
		var command := "rite_read" if journal else "rite_focus"
		hud._button(Rect2(p.x,p.y+390,102,34),"Previous",command,first-PRAYER_ROWS,first>0)
		hud._button(Rect2(p.x+w-102,p.y+390,102,34),"Next",command,first+PRAYER_ROWS,first+PRAYER_ROWS<known.size())
	if not journal:
		if known.size() <= 2:
			var verse: Dictionary = rites.PRAYERS[known[prayer]]
			var mid := p.x+w*.5
			hud.draw_line(Vector2(mid,p.y+250),Vector2(mid,p.y+286),hud.GOLD,2,true)
			hud._rule(mid-12,p.y+261,24,hud.GOLD)
			var sample: String = verse.text.get_slice(".",0)+"." if verse.text else "Read the prayers in your journal."
			hud._copy(sample,p.x+13,p.y+322,w-26,18,true,hud.IVORY)
			hud._center(verse.source,mid,p.y+408,w,15,hud.GOLD)
		hud._rule(p.x,p.y+441,w)
		var help := "Fu prayer selected   •   Press 1 to 4" if charm else "Left / Right to focus   •   Space to select"
		hud._center(help,p.x+w*.5,p.y+467,w,15,hud.PAPER)
		hud._center("Find more prayers throughout the temple." if known.size() < rites.PRAYERS.size() else "Your book of prayers is complete.",p.x+w*.5,p.y+504,w,16,hud.GOLD,hud.serif)


func _cross(hud, at: Vector2) -> void:
	var ready := _changed()
	# Four pools of light surround the offering in the order of the sign
	# of the cross. The changing marks also convey progress without colour.
	for i in 48:
		var dir := Vector2.RIGHT.rotated(i*TAU/48)
		var radius := 99 if i%3 == 0 else 86
		hud.draw_line(at+dir*72,at+dir*radius,hud.RULE,1,true)
	for i in POINTS.size():
		var pos: Vector2 = at+POINTS[i]
		var lit := i < lights
		var next := i == lights and ready
		var hover: bool = ready and hud._hit(Rect2(pos-Vector2(25,25),Vector2(50,50)),"rite_point",i)
		var ink: Color = hud.VERDIGRIS if lit else hud.BRIGHT if next or hover else hud.MUTED
		hud.draw_line(at,pos,hud.RULE,9,true)
		hud.draw_line(at,pos,ink if lit else hud.RULE,3,true)
		if next or lit:
			hud.draw_circle(pos,29,Color(ink,.13))
			hud.draw_circle(pos,26,ink,false,1,true)
		hud.draw_circle(pos,21,hud.BRIGHT if next else hud.INK)
		hud.draw_circle(pos,21,ink,false,1.5,true)
		if lit:
			hud._icon("check",pos,27,ink)
		else:
			hud._center(str(i+1),pos.x,pos.y+7,35,20,hud.INK if next else ink)
	hud.draw_circle(at,71,Color("182225"))
	hud.draw_circle(at,71,hud.GOLD,false,1.5,true)
	hud.draw_circle(at,65,hud.RULE,false,1,true)
	if item >= 0:
		_portrait(hud,items[item],at,110)


func _shrine(hud) -> void:
	var title := "Shrine of Jesus Christ"
	if hud.page == "bless":
		match hud.game.recipe_item:
			"fu_charm": title = "Daoist Fu Charm"
			"bowl": title = "Consecrated Water"
			_: title = "Consecrated Oil"
	var p: Vector2 = hud._window(title,1260,748)
	var mid := p.x+630
	hud._rule(p.x+43,p.y+111,1174)
	_objects(hud,p+Vector2(43,117))
	_prayers(hud,p+Vector2(875,117),342,false)
	var row: Dictionary = items[item] if item >= 0 else {}
	hud._center(row.get("name",""),mid,p.y+151,428,25,hud.BRIGHT,hud.serif)
	_cross(hud,p+Vector2(630,317))
	var ready := _changed()
	var complete := lights == POINTS.size()
	var prompt := message
	if prompt.is_empty():
		if item < 0:
			prompt = "Choose an offering."
		elif chosen.is_empty():
			prompt = "Choose one or more prayers."
		elif not ready:
			prompt = "The selected prayers are already in place."
		elif complete:
			prompt = "The cross is lit. Seal your offering."
		else:
			prompt = "Touch the cross in order or press 1 to 4."
	hud._center(prompt,mid,p.y+529,444,19,hud.VERDIGRIS if complete else hud.IVORY,hud.serif)
	var note := "Each prayer grants its effect once."
	if row.get("id","") == "fu_charm":
		note = "The prayer seals the cinnabar marks."
	if item >= 0 and not row.prayers.is_empty() and ready:
		note = "These prayers will replace the earlier ones."
	hud._center(note,mid,p.y+559,444,15,hud.PAPER)
	hud._button(Rect2(mid-142,p.y+584,284,51),"Consecrate   Enter","rite_confirm",-1,complete and ready,true)
	hud._rule(p.x+43,p.y+658,1174)
	var hint := "A green check marks a consecrated object. Read your prayers in the Journal."
	if row.get("icon","") == "olive_oil":
		hint = "Press G to burn consecrated olive oil in the lantern. Its flame wards off spirits at half brightness."
	if hud.book.informed("bowl") and not hud.book.nile.purified and row.get("icon","") != "olive_oil":
		hint = "Seal the whole bowl with prayer." if hud.book.nile.mixed else "Consecrate salt, sidr and water separately. Mix them at the east workbench."
	if row.get("id","") == "fu_charm":
		hint = "Read Daoist Sanshi to learn how to use the charm."
		if hud.book.archive.has("sanshi") and not hud.book.archive.unread("sanshi"):
			hint = "Hide the sealed charm inside an olive or lemon at a Sanshi shrine."
	if hud.page != "bless":
		hud._button(Rect2(p.x+795,p.y+676,184,44),"Field kit   I","field_kit")
	hud._label(hint,p.x+43,p.y+704,738,17,hud.GOLD if row.get("icon","") == "olive_oil" else hud.PAPER)
	hud._button(Rect2(p.x+995,p.y+676,222,44),"Close   Esc","back")


func _journal(hud) -> void:
	var p: Vector2 = hud._window("Journal",1140,740)
	hud._journal_tabs(p)
	hud._rule(p.x+43,p.y+109,1054)
	_prayers(hud,p+Vector2(43,129),509,true)
	var rites = hud.book.rites
	var record: Dictionary = rites.PRAYERS[rites.known[prayer]]
	hud._rule(p.x+43,p.y+579,509)
	if rites.known[prayer] == "fu_prayer":
		hud._center("At the workbench",p.x+297,p.y+622,500,22,hud.GOLD,hud.serif)
		hud._center("Find the Fu Charm recipe, yellow paper and red cinnabar ink.",p.x+297,p.y+656,500,16,hud.PAPER)
		hud._center("Select the recipe to write and seal the charm.",p.x+297,p.y+682,500,16,hud.PAPER)
	elif rites.known[prayer] != "ruqyah":
		hud._center("At the shrine in your trailer",p.x+297,p.y+622,500,22,hud.GOLD,hud.serif)
		hud._center("Choose an offering and mark its prayers.",p.x+297,p.y+656,500,16,hud.PAPER)
		hud._center("Light the four points of the cross to consecrate it.",p.x+297,p.y+682,500,16,hud.PAPER)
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
		hud._center(sheet.title,mid,page.position.y+182,377,17,SEPIA,hud.serif)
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
	hud._center(record.effect,mid,page.position.y+495,375,16,SEPIA)


func draw(hud, entering: bool) -> void:
	if entering:
		prayer = 0
		if hud.page in ["shrine","bless"]:
			items = hud.book.shrine_items()
			if hud.page == "bless":
				items = items.filter(func(row: Dictionary) -> bool: return row.id == hud.game.recipe_item)
			_select(0)
			if item >= 0 and items[item].id == "fu_charm":
				prayer = hud.book.rites.known.find("fu_prayer")
			if hud.page == "bless" and item >= 0:
				var required: String = hud.game.recipe_prayer()
				prayer = hud.book.rites.known.find(required)
				if required not in chosen:
					chosen.append(required)
	if hud.page == "prayers":
		_journal(hud)
	else:
		_shrine(hud)

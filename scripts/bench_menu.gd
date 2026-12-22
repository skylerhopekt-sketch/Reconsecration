extends RefCounted
## The workbench reads the ledger on every redraw. Only the game controller
## can consume a carried piece, unlock the bench or craft a part.

const PART_IMAGES := ["pane", "tile", "rail"]


func _found(book) -> Array[String]:
	var result: Array[String] = []
	for kind in ["oil","water"]:
		if book.informed(kind):
			result.append(kind)
	if book.archive.has("fu_recipe"):
		result.append("fu")
	return result


# Keep both tabs in the same place, even before the restoration tools are bought.
func _workbench(hud, found: int) -> Vector2:
	var at: Vector2 = hud._window("Workbench",1240,752)
	for i in 2:
		var tab := Rect2(at+Vector2(48+i*179,42),Vector2(171,45))
		var current: bool = (hud.page == "recipes") == (i == 1)
		var hover: bool = not current and hud._hit(tab,"recipes" if i else "back")
		hud.draw_rect(tab,Color("332b1f") if current else Color("262725") if hover else Color("15181b"))
		hud.draw_rect(tab,hud.GOLD if current else hud.BRIGHT if hover else hud.RULE,false)
		hud._icon("journal" if i else "storage",tab.position+Vector2(24,22),24,hud.BRIGHT if current else hud.GOLD)
		hud._label("Recipes   ·   %d" % found if i else "Restoration",tab.position.x+44,tab.position.y+28,115,16,hud.IVORY)
	hud._reconsecration(at+Vector2(791,69))
	hud._icon("gold",at+Vector2(1101,63),32,hud.BRIGHT)
	hud._label(str(hud.book.gold),at.x+1123,at.y+70,69,23,hud.BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,hud.serif)
	return at


func _locked(hud, at: Vector2) -> void:
	var mid := at.x+370
	var price: int = hud.book.BENCH_PRICE
	var gold: int = hud.book.gold
	var affordable := gold >= price
	hud._center("Reclaim loose or bagged materials and craft windows, floor tiles and woodwork.",mid,at.y+125,658,17,hud.PAPER)
	var example := Rect2(at+Vector2(53,153),Vector2(634,157))
	hud.draw_rect(example,Color("192327"))
	hud.draw_rect(example,hud.RULE,false)
	hud._corners(example,hud.GOLD)
	# Show the actual woodwork recipe, including the two material quantities.
	var recipe: Array = hud.book.restore.RECIPES[2]
	var captions := ["%d Lumber" % recipe[0],"%d Metal" % recipe[3],"Woodwork"]
	for i in 3:
		var x := mid+(i-1)*206
		hud._icon(["Lumber","Metal","rail"][i],Vector2(x,at.y+213),94)
		hud._center(captions[i],x,at.y+286,176,20,hud.BRIGHT if i == 2 else hud.IVORY,hud.serif)
	hud._icon("plus",at+Vector2(267,221),24,hud.GOLD)
	hud._icon("arrow",at+Vector2(473,221),32,hud.GOLD)
	hud._icon("lock",at+Vector2(74,355),28,hud.GOLD)
	hud._label("Permanent unlock",at.x+102,at.y+361,194,19,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("%d gold" % price,at.x+287,at.y+361,139,18,hud.BRIGHT)
	hud._icon("gold",at+Vector2(514,355),28,hud.GOLD)
	hud._label("%d available" % gold,at.x+539,at.y+361,147,17,hud.BRIGHT)
	hud._rule(at.x+53,at.y+386,634)
	var hint := "Bring materials here in your hand or bag to start crafting."
	if not affordable:
		hint = "You need %d more gold. Try the lemon tree in the graveyard." % (price-gold)
	hud._center(hint,mid,at.y+426,632,17,hud.PAPER)
	hud._button(Rect2(at+Vector2(53,461),Vector2(246,52)),"Close   Esc","back")
	hud._button(Rect2(at+Vector2(319,461),Vector2(368,52)),"Restoration tools   ·   %d gold" % price,"unlock_bench",-1,affordable,true)


func _wash_kit(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	var strip := Rect2(at,Vector2(1144,106))
	hud.draw_rect(strip,Color("192327"))
	hud.draw_rect(strip,hud.RULE,false)
	hud._corners(strip,hud.GOLD)
	hud._icon("bucket",at+Vector2(59,51),88)
	hud._icon("soap",at+Vector2(127,54),52)
	hud._icon("sponge",at+Vector2(186,54),61)
	hud._label("Wash kit",at.x+244,at.y+46,265,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("Bucket, soap and sponge",at.x+245,at.y+73,253,16,hud.PAPER)
	if restoration.kit:
		hud._button(Rect2(at+Vector2(491,29),Vector2(226,48)),"Equip wash kit","take_kit",-1,true,true)
	else:
		hud._center("Buy from the Warden   ·   %d gold" % hud.book.KIT_PRICE,at.x+598,at.y+59,265,16,hud.GOLD)
	hud.draw_line(at+Vector2(753,19),at+Vector2(753,87),hud.RULE)
	for i in 2:
		var tasks: Array = restoration.washed if i == 0 else restoration.fixed
		var count := tasks.count(true)
		var x := at.x+851+i*178
		hud._center("%d / %d" % [count,tasks.size()],x,at.y+48,153,25,hud.VERDIGRIS if count == tasks.size() else hud.BRIGHT,hud.serif)
		hud._center("Washed" if i == 0 else "Repaired",x,at.y+74,150,15,hud.PAPER)


func _materials(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	hud._label("Materials",at.x,at.y,162,24,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("Includes materials inside tied sacks.",at.x+151,at.y,415,15,hud.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(at.x,at.y+15,566)
	hud._label("Material",at.x+10,at.y+43,127,15,hud.GOLD)
	hud._center("Carried",at.x+187,at.y+43,64,14,hud.GOLD)
	hud._center("Stock",at.x+255,at.y+43,58,14,hud.GOLD)
	hud._center("In transit",at.x+329,at.y+43,78,14,hud.GOLD)
	hud._center("Short",at.x+401,at.y+43,58,14,hud.GOLD)
	hud._center("To stock",at.x+503,at.y+43,110,14,hud.GOLD)
	for i in restoration.MATERIALS.size():
		var name: String = restoration.MATERIALS[i]
		var carried: int = hud.book.reclaimable(i)
		var stock: int = restoration.stock[i]
		var pending: int = restoration.pending[i]
		var needed: int = restoration.needed(i)
		var row := at+Vector2(0,97+82*i)
		hud._rule(row.x,row.y-41,566)
		hud._icon(name,row+Vector2(33,0),61)
		hud._label(name,row.x+72,row.y+7,87,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._center(str(carried),row.x+187,row.y+7,63,19,hud.IVORY if carried else hud.MUTED)
		hud._center(str(stock),row.x+255,row.y+7,58,19,hud.BRIGHT if stock else hud.MUTED)
		hud._center(str(pending),row.x+329,row.y+7,66,19,hud.VERDIGRIS if pending else hud.MUTED)
		hud._center(str(needed),row.x+401,row.y+7,58,19,hud.BRIGHT if needed else hud.MUTED)
		var reclaim := Rect2(row+Vector2(441,-22),Vector2(125,44))
		var allowed: bool = hud.book.can_reclaim(i)
		hud._button(reclaim,"Reclaim all","reclaim",i,allowed,allowed)


func _parts(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	hud._label("Replacement parts",at.x,at.y,283,24,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("Craft from stock",at.x+290,at.y,234,15,hud.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(at.x,at.y+15,524)
	for i in restoration.PARTS.size():
		var row := at+Vector2(0,80+123*i)
		var ready: int = restoration.parts[i]
		var required: int = restoration.required(i)
		var installed: int = restoration._made(i) - ready
		var craftable: bool = restoration.can_craft(i)
		hud._icon(PART_IMAGES[i],row+Vector2(46,0),89)
		hud._label(restoration.PARTS[i],row.x+106,row.y-23,160,21,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._label("%d ready" % ready,row.x+273,row.y-24,108,15,hud.VERDIGRIS if ready else hud.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
		var material_x := row.x+119.0
		for material in restoration.MATERIALS.size():
			var cost: int = restoration.RECIPES[i][material]
			if cost == 0:
				continue
			if material_x > row.x+119:
				hud._icon("plus",Vector2(material_x-27,row.y+5),16,hud.MUTED)
			var name: String = restoration.MATERIALS[material]
			var enough: bool = restoration.stock[material] >= cost
			hud._icon(name,Vector2(material_x,row.y+5),33)
			hud._label("%d %s" % [cost,name],material_x+21,row.y+10,94,15,hud.VERDIGRIS if enough else hud.PAPER)
			material_x += 158
		hud.draw_rect(Rect2(row+Vector2(106,36),Vector2(60,4)), Color("5e594c"))
		hud.draw_rect(Rect2(row+Vector2(106,36),Vector2(60.0*installed/required,4)), hud.VERDIGRIS)
		hud._label("%d of %d fitted" % [installed,required],row.x+178,row.y+43,198,14,hud.MUTED)
		var action := "Complete" if installed == required else "All ready" if installed+ready >= required else "Craft one"
		hud._button(Rect2(row+Vector2(398,-22),Vector2(126,44)),action,"craft",i,craftable,craftable)
		if i < 2:
			hud._rule(row.x,row.y+61,524)


func _ingredient(hud, at: Vector2, width: float, icon: String, label: String,
		status: String, present: bool) -> void:
	var mid := at.x+width*.5
	hud.shrine_menu.supply_icon(hud,icon,Vector2(mid,at.y+110),34)
	hud._center(label,mid,at.y+142,width-4,15,hud.IVORY)
	hud._center(status,mid,at.y+160,width-4,14,hud.VERDIGRIS if present else hud.BRIGHT)


func _craft_button(hud, at: Vector2, width: float, label: String, action: String, ready: bool) -> void:
	var w := minf(358,width-42)
	hud._button(Rect2(at+Vector2((width-w)*.5,468),Vector2(w,48)),label,action,-1,ready,true)


func _water(hud, at: Vector2, width: float) -> void:
	var book = hud.book
	var state = book.nile
	var combined: bool = state.mixed or state.purified
	var sealed: bool = book.rites.marks.has("bowl") or state.purified
	var ready := true
	for i in 3:
		var kind: String = ["water","rock_salt","sidr"][i]
		var name: String = ["Water","Rock salt","Sidr leaves"][i]
		var carried: bool = state.water if i == 0 else book.rites.count(kind) > 0
		var blessed: bool = book.rites.marks.has("water") if i == 0 else book.rites.marked(kind) > 0
		var status := "Combined" if combined else "Consecrated" if blessed else "Needs blessing" if carried else "Missing"
		var span := (width-22)/3.0
		_ingredient(hud,at+Vector2(11+i*span,0),span,kind,"1 × "+name,status,blessed or combined)
		ready = ready and blessed
	var detail := "Bless each ingredient at the trailer shrine."
	var action := "Mix and consecrate the bowl"
	if sealed:
		detail = "The cistern has been purified." if state.purified else "Pour the consecrated water into the cistern."
		action = "Cistern purified" if state.purified else "Bowl consecrated"
	elif combined:
		detail = "Seal the mixed bowl with prayer."
		action = "Consecrate the bowl"
	elif ready:
		detail = "Mix the ingredients, then bless the bowl."
	elif not state.water:
		detail = "Draw water from the Baptistry font."
	elif not book.rites.count("rock_salt") or not book.rites.count("sidr"):
		detail = "The Warden sells rock salt and sidr leaves."
	hud._center(detail,at.x+width*.5,at.y+184,width-32,15,hud.PAPER)
	_craft_button(hud,at,width,action,"recipe_water",(ready or combined) and not sealed)


func _oil(hud, at: Vector2, width: float) -> void:
	var rites = hud.book.rites
	var sealed: int = rites.ward_flasks()
	var plain: int = rites.count("olive_oil")-sealed
	hud._center("1 × Plain olive oil",at.x+width*.5,at.y+119,width-32,21,hud.IVORY,hud.serif)
	hud._center("%d plain   ·   %d consecrated" % [plain,sealed],at.x+width*.5,at.y+144,width-32,15,hud.VERDIGRIS if plain else hud.BRIGHT)
	hud._center("Press %d olives in the trailer or buy a flask from the Warden." % rites.OLIVES_PER_FLASK,at.x+width*.5,at.y+179,width-32,16,hud.PAPER)
	_craft_button(hud,at,width,"Consecrate one flask" if plain else "Bring a plain flask","recipe_oil",plain > 0)


func _fu(hud, at: Vector2, width: float, learned: bool) -> void:
	var stock = hud.book.sanshi
	var penned: int = stock.cleared.count(true)+stock.charms
	var ready: bool = stock.pending or (stock.paper > 0 and stock.ink > 0 and penned < stock.SHRINES)
	var span := (width-22)*.5
	_ingredient(hud,at+Vector2(11,0),span,"paper","1 × Yellow paper",
		"On charm" if stock.pending else "%d in pouch" % stock.paper,stock.pending or stock.paper>0)
	_ingredient(hud,at+Vector2(11+span,0),span,"ink","1 × Red cinnabar ink",
		"On charm" if stock.pending else "%d in pouch" % stock.ink,stock.pending or stock.ink>0)
	var hint := "%d sealed   ·   %d of %d shrines cleared" % [stock.charms,stock.cleared.count(true),stock.SHRINES]
	var action := "Write and consecrate a charm"
	if stock.pending:
		action = "Resume consecration"
	elif penned >= stock.SHRINES:
		action = "All charms sealed"
	elif not ready:
		hint = "Paper in the Archive   ·   Ink in the Scriptorium"
		action = "Gather the ingredients"
	if not learned:
		action = "Prayer required"
	hud._center(hint,at.x+width*.5,at.y+184,width-32,15,hud.PAPER)
	_craft_button(hud,at,width,action,"recipe_fu",ready and learned)


func _card(hud, at: Vector2, kind: String, width: float) -> void:
	var fu := kind == "fu"
	var prayer: Dictionary = hud.book.rites.PRAYERS["fu_prayer" if fu else kind+"_blessing"]
	var record: Dictionary = hud.book.archive.find("fu_recipe" if fu else prayer.document)
	var icon: String = {"water":"bowl","oil":"olive_oil","fu":"fu_charm"}[kind]
	var mid := at.x+width*.5
	var box := Rect2(at,Vector2(width,536))
	hud.draw_rect(box,Color("192327"))
	hud.draw_rect(box,hud.RULE,false)
	hud._corners(box,hud.GOLD)
	hud.shrine_menu.supply_icon(hud,icon,at+Vector2(48,45),63)
	hud._label(record.title,at.x+94,at.y+43,width-116,26,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	var subtitle := "Found in the Archive" if fu else "Found in the "+str(prayer.source)
	hud._label(subtitle,at.x+94,at.y+68,width-116,15,hud.GOLD)
	hud._rule(at.x+22,at.y+86,width-44)
	var learned: bool = hud.book.rites.known.has("fu_prayer")
	match kind:
		"water": _water(hud,at,width)
		"oil": _oil(hud,at,width)
		"fu": _fu(hud,at,width,learned)
	hud._rule(at.x+22,at.y+197,width-44)
	hud._diamond(Vector2(mid,at.y+197),4,hud.GOLD)
	hud._center(prayer.name,mid,at.y+229,width-38,21,hud.BRIGHT,hud.serif)
	# The Fu recipe and its prayer are recovered from different rooms.
	if fu and not learned:
		hud._icon("lock",Vector2(mid,at.y+309),50,hud.GOLD)
		var filed: bool = hud.book.archive.has("fu_prayer")
		var clue := "Read the prayer in your journal." if filed else "Seek the prayer in the Scriptorium."
		hud._center(clue,mid,at.y+378,width-32,18,hud.IVORY,hud.serif)
		return
	var body: String = hud.book.archive.find(prayer.document).body
	var text_width := width-44
	var size := 19
	var height: float = hud.serif.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_CENTER,text_width,size).y
	while size > 12 and height > 207:
		size -= 1
		height = hud.serif.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_CENTER,text_width,size).y
	var baseline: float = at.y+344-height*.5+hud.serif.get_ascent(size)
	hud._copy(body,at.x+22,baseline,text_width,size,true,hud.IVORY)


func recipes(hud) -> void:
	var found := _found(hud.book)
	var p := _workbench(hud,found.size())
	if found.is_empty():
		hud._icon("journal",p+Vector2(620,304),87,hud.GOLD)
		hud._center("No recipes found",p.x+620,p.y+411,590,31,hud.IVORY,hud.serif)
		hud._rule(p.x+443,p.y+439,354)
		hud._diamond(p+Vector2(620,439),4,hud.GOLD)
		hud._center("Collect recipe pages in the temple to learn their ingredients and prayers.",p.x+620,p.y+483,790,17,hud.PAPER)
	else:
		var width := minf(560.,(1144.-20*(found.size()-1))/found.size())
		for i in found.size():
			var x := 620-width*.5+(i-(found.size()-1)*.5)*(width+20)
			_card(hud,p+Vector2(x,115),found[i],width)
	var hint := "Recipes are free to use at the workbench." if found.is_empty() else "Gather the ingredients and learn the prayer. Light all four points to seal the offering."
	hud._label(hint,p.x+48,p.y+703,879,18,hud.PAPER,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._button(Rect2(p+Vector2(954,673),Vector2(238,47)),"Back   Esc","back")


func draw(hud) -> void:
	var at := _workbench(hud,_found(hud.book).size())
	if not hud.book.restore.unlocked:
		hud._rule(at.x+48,at.y+115,1144)
		hud._center("Restoration tools",at.x+620,at.y+173,632,28,hud.IVORY,hud.serif)
		_locked(hud,at+Vector2(250,85))
		hud._rule(at.x+48,at.y+648,1144)
		hud._center("You can use found recipes here before buying the tools.",at.x+620,at.y+703,900,18,hud.PAPER,hud.serif)
		return
	_wash_kit(hud,at+Vector2(48,115))
	_materials(hud,at+Vector2(48,263))
	hud.draw_line(at+Vector2(641,243),at+Vector2(641,647),hud.RULE)
	_parts(hud,at+Vector2(668,263))
	hud._rule(at.x+48,at.y+648,1144)
	var message: String = hud.game.sales
	if message.is_empty():
		if hud.book.voyage.ordering:
			message = hud.book.voyage.status() + "   ·   The Warden will deliver your materials here."
		elif hud.book.gold < hud.book.supply_price() or (not hud.book.restore.kit and hud.book.gold < hud.book.KIT_PRICE):
			message = "Short on gold? Pick fruit from the lemon tree in the graveyard."
		else:
			message = "Reclaimed materials stay at the bench. Crafted parts travel with you."
	hud._label(message,at.x+48,at.y+703,879,18,hud.BRIGHT if hud.game.sales else hud.PAPER,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._button(Rect2(at+Vector2(954,673),Vector2(238,47)),"Close   Esc","back")

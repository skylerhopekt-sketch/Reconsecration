extends RefCounted
## The workbench reads the ledger on every redraw. Only the game controller
## can consume a carried piece, unlock the bench or craft a part.

const PART_IMAGES := ["pane", "tile", "rail"]


func _found(book) -> Array[String]:
	var result: Array[String] = []
	for kind in ["oil","water"]:
		if book.informed(kind) and book.archive.has_read(book.nile.entry(kind)):
			result.append(kind)
	if book.archive.has_read("fu_recipe"):
		result.append("fu")
	return result


func _workbench(hud, found: int, height: float) -> Vector2:
	var at: Vector2 = hud._window("Workbench",1240,height)
	if found > 0:
		for i in 2:
			var tab := Rect2(at+Vector2(48+i*179,42),Vector2(171,45))
			var current: bool = (hud.page == "recipes") == (i == 1)
			var hover: bool = not current and hud._hit(tab,"recipes" if i else "back")
			hud.draw_rect(tab,Color("332b1f") if current else Color("262725") if hover else Color("15181b"))
			hud.draw_rect(tab,hud.GOLD if current else hud.BRIGHT if hover else hud.RULE,false)
			hud._icon("journal" if i else "storage",tab.position+Vector2(24,22),24,hud.BRIGHT if current else hud.GOLD)
			hud._label("Recipes" if i else "Restoration",tab.position.x+44,tab.position.y+28,115,16,hud.IVORY)
	hud._icon("gold",at+Vector2(1050,63),32,hud.BRIGHT)
	hud._label(str(hud.book.gold),at.x+1075,at.y+70,100,23,hud.BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,hud.serif)
	return at


func _locked(hud, at: Vector2) -> void:
	var price: int = hud.book.BENCH_PRICE
	hud._rule(at.x+48,at.y+114,1144)
	hud._icon("storage",at+Vector2(140,195),110)
	hud._label("Restoration tools",at.x+242,at.y+187,460,28,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("%d gold" % price,at.x+242,at.y+222,460,21,hud.BRIGHT)
	if hud.book.gold >= price:
		hud._button(Rect2(at+Vector2(888,169),Vector2(270,52)),"Buy tools","unlock_bench",-1,true,true)
	hud._rule(at.x+48,at.y+276,1144)
	hud._button(Rect2(at+Vector2(954,302),Vector2(238,47)),"Close   Esc","back")


func _wash_kit(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	var strip := Rect2(at,Vector2(1144,106))
	hud.draw_rect(strip,Color("192327"))
	hud.draw_rect(strip,hud.RULE,false)
	hud._corners(strip,hud.GOLD)
	if restoration.kit:
		hud._icon("bucket",at+Vector2(59,51),88)
		hud._icon("soap",at+Vector2(127,54),52)
		hud._icon("sponge",at+Vector2(186,54),61)
		hud._label("Wash kit",at.x+244,at.y+61,226,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._button(Rect2(at+Vector2(491,29),Vector2(226,48)),"Equip wash kit","take_kit",-1,true,true)
		hud.draw_line(at+Vector2(753,19),at+Vector2(753,87),hud.RULE)
	for i in 2:
		var tasks: Array = restoration.washed if i == 0 else restoration.fixed
		var count := tasks.count(true)
		var x := at.x+(851+i*178 if restoration.kit else 286+i*572)
		hud._center("%d / %d" % [count,tasks.size()],x,at.y+48,153,25,hud.VERDIGRIS if count == tasks.size() else hud.BRIGHT,hud.serif)
		hud._center("Washed" if i == 0 else "Repaired",x,at.y+74,150,15,hud.PAPER)


func _materials(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	hud._label("Materials",at.x,at.y,162,24,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._rule(at.x,at.y+15,566)
	hud._label("Material",at.x+10,at.y+43,127,15,hud.GOLD)
	hud._center("Carried",at.x+187,at.y+43,64,14,hud.GOLD)
	hud._center("Stock",at.x+255,at.y+43,58,14,hud.GOLD)
	hud._center("In transit",at.x+329,at.y+43,78,14,hud.GOLD)
	hud._center("Short",at.x+401,at.y+43,58,14,hud.GOLD)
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
		if hud.book.can_reclaim(i):
			hud._button(Rect2(row+Vector2(441,-22),Vector2(125,44)),"Reclaim all","reclaim",i,true,true)


func _parts(hud, at: Vector2) -> void:
	var restoration = hud.book.restore
	hud._label("Replacement parts",at.x,at.y,283,24,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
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
		if craftable:
			hud._button(Rect2(row+Vector2(398,-22),Vector2(126,44)),"Craft one","craft",i,true,true)
		if i < 2:
			hud._rule(row.x,row.y+61,524)


func _recipe(hud, at: Vector2, kind: String) -> void:
	var book = hud.book
	var rites = book.rites
	var record: Dictionary = book.archive.find("fu_recipe" if kind == "fu" else book.nile.entry(kind))
	var icon: String = {"water":"bowl","oil":"olive_oil","fu":"fu_charm"}[kind]
	var status := ""
	var action := ""
	match kind:
		"oil":
			var sealed: int = rites.ward_flasks()
			var plain: int = rites.count("olive_oil") - sealed
			status = "Plain oil  × %d      Consecrated oil  × %d" % [plain,sealed]
			if plain > 0 and rites.known.has("oil_blessing"):
				action = "Consecrate flask"
		"water":
			if book.nile.purified:
				status = "Used"
			elif rites.marks.has("bowl"):
				status = "Consecrated"
			elif book.nile.mixed:
				status = "Mixed"
				action = "Consecrate bowl"
			else:
				var water := int(rites.marks.has("water"))
				var salt: int = rites.marked("rock_salt")
				var sidr: int = rites.marked("sidr")
				status = "Consecrated    ·    Water  × %d      Rock salt  × %d      Sidr  × %d" % [water,salt,sidr]
				if water and salt and sidr and rites.known.has("water_blessing"):
					action = "Mix bowl"
		"fu":
			var stock = book.sanshi
			status = "Yellow paper  × %d      Cinnabar ink  × %d      Charms  × %d" % [stock.paper,stock.ink,stock.charms]
			# The prayer is a separate discovery. Leave its name and action
			# out of the workbench until the corresponding page has been read.
			if book.archive.has_read("fu_prayer") and rites.known.has("fu_prayer"):
				if stock.pending:
					action = "Resume charm"
				elif stock.paper > 0 and stock.ink > 0 and stock.cleared.count(true)+stock.charms < stock.SHRINES:
					action = "Write charm"
	hud._rule(at.x,at.y,1144)
	hud.shrine_menu.supply_icon(hud,icon,at+Vector2(63,65),84)
	hud._label(record.title,at.x+132,at.y+56,680,27,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label(status,at.x+132,at.y+89,680,17,hud.PAPER)
	if action:
		hud._button(Rect2(at+Vector2(853,40),Vector2(270,50)),action,"recipe_"+kind,-1,true,true)


func recipes(hud) -> void:
	var found := _found(hud.book)
	if found.is_empty():
		draw(hud)
		return
	var end := 114+130*found.size()
	var p := _workbench(hud,found.size(),end+100.)
	for i in found.size():
		_recipe(hud,p+Vector2(48,114+i*130),found[i])
	hud._rule(p.x+48,p.y+end,1144)
	hud._button(Rect2(p+Vector2(954,end+24),Vector2(238,47)),"Back   Esc","back")


func draw(hud) -> void:
	var at := _workbench(hud,_found(hud.book).size(),752. if hud.book.restore.unlocked else 378.)
	if not hud.book.restore.unlocked:
		_locked(hud,at)
		return
	_wash_kit(hud,at+Vector2(48,115))
	_materials(hud,at+Vector2(48,263))
	hud.draw_line(at+Vector2(641,243),at+Vector2(641,647),hud.RULE)
	_parts(hud,at+Vector2(668,263))
	hud._rule(at.x+48,at.y+648,1144)
	var message: String = hud.game.sales
	if message.is_empty() and hud.book.voyage.ordering:
		message = hud.book.voyage.status()
	hud._label(message,at.x+48,at.y+703,879,18,hud.BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._button(Rect2(at+Vector2(954,673),Vector2(238,47)),"Close   Esc","back")

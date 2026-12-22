extends RefCounted
## The workbench reads the ledger on every redraw. Only the game controller
## can consume a carried piece, unlock the bench or craft a part.

const PART_IMAGES := ["pane", "tile", "rail"]


func _locked(hud) -> void:
	var at: Vector2 = hud._window("Restoration workbench",740,556)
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
	if hud.book.informed("cotton"):
		hud._button(Rect2(at+Vector2(53,461),Vector2(246,52)),"Ritual recipes","recipes",-1,true,true)
	else:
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


func recipes(hud) -> void:
	var book = hud.book
	var p: Vector2 = hud._window("Ritual recipes",1072,640)
	hud._rule(p.x+48,p.y+111,976)
	for i in 2:
		var at := p+Vector2(48+498*i,135)
		var mid := at.x+239.
		var box := Rect2(at,Vector2(478,368))
		hud.draw_rect(box,Color("192327"))
		hud.draw_rect(box,hud.RULE,false)
		hud._corners(box,hud.GOLD)
		var learned: bool = book.informed("water" if i else "oil")
		hud.shrine_menu.supply_icon(hud,"bowl" if i else "olive_oil",at+Vector2(239,65),83)
		hud._center("Consecrated Water" if i else "Consecrated Oil",mid,at.y+149,421,26,hud.IVORY,hud.serif)
		hud._rule(at.x+46,at.y+167,386)
		var label := "Find the recipe in the Archive." if i else "Find the recipe in the Nave."
		var detail := "Look for a gold seal."
		var action := "Recipe locked"
		var ready := false
		if learned and i == 0:
			var sealed: int = book.rites.ward_flasks()
			var plain: int = book.rites.count("olive_oil")-sealed
			label = "Olive oil   ·   %d plain   ·   %d consecrated" % [plain,sealed]
			detail = "Press three olives or buy oil from the Warden."
			ready = plain > 0
			action = "Consecrate one flask" if ready else "Bring a plain flask"
		elif learned:
			if book.nile.purified:
				label = "Cistern purified"
				detail = "The bowl is empty."
				action = "Complete"
			elif book.nile.mixed:
				var sealed: bool = book.rites.marks.has("bowl")
				label = "Water, salt and sidr combined"
				detail = "Bowl consecrated" if sealed else "The entire bowl still needs a prayer."
				action = "Complete" if sealed else "Consecrate the bowl"
				ready = not sealed
			else:
				var water: bool = book.rites.marks.has("water")
				var salt: bool = book.rites.marked("rock_salt") > 0
				var leaves: bool = book.rites.marked("sidr") > 0
				label = "Water %d/1     ·     Rock salt %d/1     ·     Sidr %d/1" % [int(water),int(salt),int(leaves)]
				detail = "Draw water from the Baptistry font." if not book.nile.water else "Consecrate each ingredient at the trailer shrine."
				ready = water and salt and leaves
				action = "Mix the bowl"
		hud._center(label,mid,at.y+211,433,19,hud.BRIGHT,hud.serif)
		hud._center(detail,mid,at.y+243,433,16,hud.PAPER)
		hud._button(Rect2(at+Vector2(78,283),Vector2(322,52)),action,"recipe_water" if i else "recipe_oil",-1,ready,ready)
	hud._label("Choose prayers and light the four points of the cross to seal your offering.",p.x+51,p.y+577,683,17,hud.PAPER)
	hud._button(Rect2(p.x+793,p.y+544,231,49),"Back   Esc","back")


func draw(hud) -> void:
	if not hud.book.restore.unlocked:
		_locked(hud)
		return
	var at: Vector2 = hud._window("Workbench",1240,752)
	hud._reconsecration(at+Vector2(48,69))
	hud._icon("gold",at+Vector2(1125,63),35,hud.BRIGHT)
	hud._label(str(hud.book.gold),at.x+888,at.y+72,206,27,hud.BRIGHT,HORIZONTAL_ALIGNMENT_RIGHT,hud.serif)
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
	if hud.book.informed("cotton"):
		hud._button(Rect2(at+Vector2(705,673),Vector2(233,47)),"Ritual recipes","recipes",-1,true,true)
	hud._label(message,at.x+48,at.y+703,638 if hud.book.informed("cotton") else 879,18,hud.BRIGHT if hud.game.sales else hud.PAPER,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._button(Rect2(at+Vector2(954,673),Vector2(238,47)),"Close   Esc","back")

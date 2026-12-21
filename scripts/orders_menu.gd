extends RefCounted
## The basket is a quote. The ledger charges for one mixed consignment
## when the player sends the Warden to collect the materials.


func _delivery(hud, at: Vector2) -> void:
	var strip := Rect2(at,Vector2(904,94))
	hud.draw_rect(strip,Color("192327"))
	hud.draw_rect(strip,hud.RULE,false)
	hud._corners(strip,hud.GOLD)
	hud._icon("warden",at+Vector2(52,46),77)
	var minutes := roundi(hud.book.voyage.ROUND_TRIP / 60.0)
	hud._label("The Warden leaves for %d minutes" % minutes,at.x+103,at.y+40,319,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("All sales and purchases pause until he returns.",at.x+103,at.y+65,325,15,hud.PAPER)
	hud._icon("arrow",at+Vector2(455,47),30,hud.GOLD)
	hud._icon("storage",at+Vector2(521,47),48,hud.GOLD)
	hud._label("Delivery to the workbench",at.x+564,at.y+40,314,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("Pay now. Materials go straight into stock.",at.x+564,at.y+65,314,15,hud.PAPER)


func _materials(hud, at: Vector2, active: bool, can_add: bool) -> void:
	var restoration = hud.book.restore
	var price: int = hud.book.supply_price()
	hud._label("Material",at.x+11,at.y,161,15,hud.GOLD)
	hud._center("Stock",at.x+231,at.y,82,15,hud.GOLD)
	hud._center("Short",at.x+331,at.y,82,15,hud.GOLD)
	hud._center("Order",at.x+498,at.y,168,15,hud.GOLD)
	hud._center("Each",at.x+698,at.y,99,15,hud.GOLD)
	hud._center("Subtotal",at.x+840,at.y,126,15,hud.GOLD)
	for i in restoration.MATERIALS.size():
		var row := at+Vector2(0,52+76*i)
		var name: String = restoration.MATERIALS[i]
		var quantity: int = hud.game.basket[i]
		var need: int = restoration.needed(i)
		if quantity > 0:
			hud.draw_rect(Rect2(row-Vector2(0,38),Vector2(904,76)),Color("dfb66a0d"))
		hud._rule(row.x,row.y-38,904)
		hud._icon(name,row+Vector2(40,0),67)
		hud._label(name,row.x+88,row.y+7,108,21,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		hud._center(str(restoration.stock[i]),row.x+231,row.y+6,78,18,hud.PAPER)
		hud._center(str(need),row.x+331,row.y+6,78,18,hud.BRIGHT if need else hud.VERDIGRIS)
		hud._button(Rect2(row+Vector2(412,-22),Vector2(46,44)),"−","order_less",i,active and quantity > 0)
		hud._center(str(quantity),row.x+498,row.y+8,66,24,hud.BRIGHT if quantity else hud.MUTED,hud.serif)
		hud._button(Rect2(row+Vector2(538,-22),Vector2(46,44)),"+","order_more",i,can_add and quantity < need)
		hud._icon("gold",row+Vector2(678,0),22,hud.GOLD)
		hud._center(str(price),row.x+715,row.y+6,52,17,hud.PAPER)
		hud._center(str(quantity*price),row.x+840,row.y+7,119,20,hud.BRIGHT if quantity else hud.MUTED)
	hud._rule(at.x,at.y+318,904)


func draw(hud) -> void:
	var book = hud.book
	var basket: Array = hud.game.basket
	var price: int = book.supply_price()
	var limit: int = book.ORDER_LIMIT
	var total := 0
	var shortage := 0
	var valid := true
	for i in basket.size():
		var needed: int = book.restore.needed(i)
		shortage += needed
		total += int(basket[i])
		if basket[i] < 0 or basket[i] > needed:
			valid = false
	var cost := total*price
	var active: bool = book.restore.unlocked and hud._at_warden()
	var can_add: bool = active and total < limit and book.can_spend(cost+price)
	var can_order: bool = active and valid and total > 0 and total <= limit and book.can_spend(cost)
	var at: Vector2 = hud._window("Order materials",994,752)
	hud._icon("gold",at+Vector2(65,65),36,hud.BRIGHT)
	hud._label("Available",at.x+97,at.y+54,145,15,hud.PAPER)
	hud._label(str(book.gold),at.x+96,at.y+85,165,26,hud.BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	_delivery(hud,at+Vector2(45,116))
	_materials(hud,at+Vector2(45,244),active,can_add)
	hud._label("One trip",at.x+53,at.y+606,124,20,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	for i in limit:
		hud._diamond(at+Vector2(165+18*i,599),5,hud.GOLD if i < total else Color("555045"))
	hud._label("%d / %d pieces" % [total,limit],at.x+395,at.y+605,173,17,hud.PAPER)
	hud._label("Total due",at.x+632,at.y+605,130,17,hud.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._icon("gold",at+Vector2(806,599),29,hud.BRIGHT)
	hud._label(str(cost),at.x+835,at.y+607,101,25,hud.BRIGHT,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	var hint: String = hud.game.sales
	if book.voyage.away():
		hint = book.voyage.status()
	elif not book.restore.unlocked:
		hint = "Unlock the workbench in the east courtyard before ordering materials."
	elif not active:
		hint = "Stand near the Warden and aim at his armor to place an order."
	elif shortage == 0:
		hint = "You have enough materials for every remaining repair."
	elif hint.is_empty():
		if total == limit:
			hint = "This trip is full. Lower a quantity to make room for another material."
		elif not can_add and total < shortage:
			hint = "For more gold, sell lemons from the tree in the graveyard."
		else:
			hint = "Mix up to %d pieces in one trip. Order only what is still missing." % limit
	hud._center(hint,at.x+497,at.y+648,893,16,hud.PAPER)
	hud._button(Rect2(at+Vector2(142,674),Vector2(262,47)),"Back   Esc","back")
	hud._button(Rect2(at+Vector2(422,674),Vector2(430,47)),"Place order   ·   Pay %d gold" % cost,"place_order",-1,can_order,true)

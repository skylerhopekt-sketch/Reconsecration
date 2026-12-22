extends RefCounted
## Complete a fresh set of repairs using Warden orders. Test routes can
## still sell every pickup and check all receipts against the full catalogue.
const Ledger := preload("res://scripts/ledger.gd")
const SUPPLIES := [12, 16, 44, 36]
const MATERIAL_COST := 108 * 45
const COST := Ledger.KIT_PRICE + Ledger.BENCH_PRICE + MATERIAL_COST


static func finish(book: Ledger) -> bool:
	var balance := book.gold
	if not book.take_kit() or book.equipped != Ledger.WASH or not book.unlock_bench():
		return false
	return apply_work(book) and book.gold == balance - COST


static func delivery(book: Ledger, amounts: Array) -> bool:
	var balance := book.gold
	var held := book.voyage.load_count
	var count := 0
	for amount in amounts:
		count += amount
	if not book.order_materials(amounts) or not book.voyage.ordering or book.restore.pending != amounts:
		return false
	if not book.voyage.tick(60.0) or not book.receive_order():
		return false
	return book.voyage.load_count == held and book.gold == balance - 45 * count and book.save_game()


static func apply_work(book: Ledger) -> bool:
	var before := book.work_done()
	var balance := book.gold
	for spot in book.restore.GRIME:
		if not book.wash(spot):
			return false
	for m in SUPPLIES.size():
		var need: int = SUPPLIES[m]
		while need > 0:
			var order := [0,0,0,0]
			order[m] = mini(need, Ledger.ORDER_LIMIT)
			if not delivery(book, order):
				return false
			need -= order[m]
	for repair in book.restore.REPAIRS:
		if not book.craft(book.restore.Plan.PART_IDS[repair]) or not book.repair(repair):
			return false
	return book.work_done() == before + book.restore.TOTAL and book.gold == balance - MATERIAL_COST

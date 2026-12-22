extends RefCounted
## One stable identity per findable piece. Both the save ledger and the
## renderer use this table, including when the item is in a drawer or sack.
const PRICES := {
	"PaperCup": 1, "Newspaper": 2, "FoodCarton": 3, "Bottle": 4,
	"Candle": 5, "Rag": 6, "Carton": 7, "SodaCan": 8, "TinCan": 9,
	"TrashBag": 10, "OldBook": 11, "Pipe": 12, "Pan": 13, "Gear": 14,
	"Wrench": 16, "CopperCoil": 17, "Handwheel": 18,
	"Stubs": 19, "Nest": 20, "CardboardMat": 21, "SleepingMat": 22,
	"Pillow": 23, "Blanket": 24, "PocketBook": 25, "Bedroll": 26,
	"Spectacles": 27, "LedgerBook": 28, "FlowerVase": 29, "DeskPapers": 31,
	"FoldedLinen": 32, "SheetMusic": 33, "BellRope": 34, "IronStrap": 37,
	"WiltedBouquet": 38, "FontDebris": 39,
	"Lumber":40, "Stone":30, "Glass":35, "Metal":36
}
# Stock indices follow Restoration.MATERIALS. One piece yields one unit.
const RECLAIM := {
	"Lumber":0, "Stone":1, "FontDebris":1,
	"Glass":2, "Bottle":2, "Spectacles":2, "FlowerVase":2,
	"Metal":3, "TinCan":3, "SodaCan":3, "Pipe":3, "Pan":3, "Gear":3, "Wrench":3,
	"CopperCoil":3, "Handwheel":3, "IronStrap":3
}
const TITLES := {
	"Candle":"Candle", "Stubs":"Spent tapers", "Nest":"Bird’s nest",
	"CardboardMat":"Cardboard mat", "SleepingMat":"Sleeping mat",
	"Pillow":"Pillow", "Blanket":"Blanket", "PocketBook":"Pocket book",
	"Bedroll":"Bedroll", "Spectacles":"Reading glasses", "LedgerBook":"Ledger",
	"FlowerVase":"Flower vase", "DeskPapers":"Desk papers", "FoldedLinen":"Folded linen",
	"SheetMusic":"Sheet music", "BellRope":"Spare rope", "IronStrap":"Iron strap",
	"WiltedBouquet":"Wilted bouquet", "FontDebris":"Font debris",
	"Lumber":"Salvaged lumber", "Stone":"Cut stone", "Glass":"Stained glass", "Metal":"Scrap iron"
}
# Order corresponds to the extraction passes in camp, candles and room_clutter.
# Append after the original slots on sites without a journal find.
const GROUPS := [
	[2,"CardboardMat",1],[2,"SleepingMat",1],[2,"Pillow",1],[2,"Bedroll",1],
	[2,"Blanket",1],[2,"Spectacles",1],[2,"PocketBook",1],[1,"TinCan",2],
	[3,"Bottle",1],[3,"Newspaper",1],[5,"Nest",1],[90,"Nest",1],[5,"Nest",1],[12,"Nest",1],
	[90,"Candle",15],[93,"Candle",10],[93,"Stubs",1],[93,"Candle",6],[60,"Candle",10],
	[14,"LedgerBook",2],[14,"FlowerVase",2],[18,"DeskPapers",1],[18,"LedgerBook",4],
	[24,"FoldedLinen",5],[32,"FoldedLinen",5],[42,"LedgerBook",2],[42,"FlowerVase",4],
	[50,"SheetMusic",5],[54,"BellRope",2],[54,"IronStrap",10],[60,"FontDebris",2],
	[72,"WiltedBouquet",2],[78,"WiltedBouquet",7],[84,"WiltedBouquet",6]
]
static var titles := {}
static var variants: Array[Array] = []
static var extras: Array[Array] = []
static var decor: Array[Vector2i] = []


static func _static_init() -> void:
	var groups := {"trash": [], "scrap": []}
	titles = TITLES.duplicate()
	for item: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/items.json")):
		titles[item.node] = item.name
		groups[item.kind].append(item.node)
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/temple.json")).rooms
	for i in range(rooms.size() * 6):
		var pool: Array = groups["scrap" if i % 6 in [1,4] else "trash"]
		var rng := RandomNumberGenerator.new()
		rng.seed = 729533 + 104729 * i
		var deck := []
		var entries := []
		for slot in int(rooms[floori(i / 6.0)].units):
			if deck.is_empty():
				deck = pool.duplicate()
			entries.append([deck.pop_at(rng.randi_range(0, deck.size() - 1)), rng.randf_range(.82,.99), rng.randf_range(-PI,PI)])
		# One building fragment in each cluster. Consume the original
		# random sequence first to keep the rest of the debris stable.
		var material: String = ["Lumber","Metal","Stone","Glass","Metal","Lumber"][i%6]
		entries[4][0] = material
		variants.append(entries)
		extras.append([])
	for group: Array in GROUPS:
		var pile: int = group[0]
		for count in group[2]:
			decor.append(Vector2i(pile, variants[pile].size() + extras[pile].size()))
			extras[pile].append([group[1], decor.size() - 1])


static func units(pile: int, base_count: int) -> int:
	return base_count + extras[pile].size()


static func kind(id: Vector2i) -> String:
	var row: Array = variants[id.x]
	return row[id.y][0] if id.y < row.size() else extras[id.x][id.y - row.size()][0]


static func title(id: Vector2i) -> String:
	return titles[kind(id)]


static func value(id: Vector2i) -> int:
	return PRICES[kind(id)]

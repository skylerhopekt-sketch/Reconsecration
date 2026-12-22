extends RefCounted
## The shrine records a prayer on a particular object. The pouch keeps its
## own receipts so the Warden never buys the player's provisions as salvage.

const Hours := preload("res://scripts/hours.gd")
const Restoration := preload("res://scripts/restoration.gd")
const Binding := preload("res://scripts/binding.gd")
const Sanshi := preload("res://scripts/sanshi_state.gd")
const Pyre := preload("res://scripts/pyre_state.gd")
const OLIVES_PER_FLASK := 3
const WARD_TIME := 240.0
const MAX_STOCK := 256
const SUPPLIES := {
	"olive": {"name":"Olive", "price":0},
	"olive_oil": {"name":"Olive oil", "price":8},
	"rock_salt": {"name":"Rock salt", "price":3},
	"sidr": {"name":"Sidr (lote) leaves", "price":4}
}
const PRAYERS := {
	"lord": {
		"name":"The Lord’s Prayer", "source":"Matthew 6:9–13",
		"text":"Our Father which art in heaven, Hallowed be thy name. Thy kingdom come. Thy will be done in earth, as it is in heaven. Give us this day our daily bread. And forgive us our debts, as we forgive our debtors. And lead us not into temptation, but deliver us from evil. For thine is the kingdom, and the power, and the glory, for ever. Amen.",
		"effect":"Gather from half a metre farther away."
	},
	"light": {
		"name":"Prayer for Light", "source":"Psalm 18:28",
		"text":"For thou wilt light my candle. The LORD my God will enlighten my darkness.",
		"effect":"The lantern burns 25% less ordinary oil."
	},
	"peace": {
		"name":"Prayer for Peace", "source":"Psalm 122:6–7",
		"text":"Pray for the peace of Jerusalem. They shall prosper that love thee. Peace be within thy walls, and prosperity within thy palaces.",
		"effect":"Trade from 0.75 metres farther away."
	},
	"oil_blessing": {
		"name":"Consecration of Olive Oil", "source":"Nave",
		"document":"nile_oil", "text":"", "effect":"Bless oil for the lantern or cotton."
	},
	"water_blessing": {
		"name":"Consecration of Water", "source":"Archive",
		"document":"nile_water", "text":"", "effect":"Bless the water for the cistern."
	},
	"ruqyah": {
		"name":"Ruqyah Prayers", "source":"Bell Chamber", "document":"nile_funeral",
		"text":"", "effect":"Perform the rite at the chapel bier."
	},
	"fu_prayer": {
		"name":"Consecration of a Fu Charm", "source":"Scriptorium", "document":"fu_prayer",
		"text":"", "effect":"Seal a Fu Charm to hide inside an offering."
	},
	"michael": {
		"name":"St. Michael the Archangel", "source":"Vestry", "document":"michael",
		"text":"", "effect":"A prayer of intercession."
	},
	"labor": {
		"name":"Prayer for Labor", "source":"Psalm 90:17",
		"text":"And let the beauty of the LORD our God be upon us. And establish thou the work of our hands upon us. Yea, the work of our hands establish thou it.",
		"effect":"Gather one more piece with each broom stroke."
	}
}

var known: Array[String] = ["lord"]
var marks: Dictionary[String, Array] = {}
var active: Dictionary[String, bool] = {}
var collected: Dictionary[String, String] = {}
var bought: Dictionary[String, int] = {}
var olive_time: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var harvested := 0
var pressed := 0
var burned := 0
var ward_fuel := 0.0
var ward_lit := false
var nile := Binding.new()
var sanshi := Sanshi.new()
var pyre := Pyre.new()


func count(kind: String) -> int:
	match kind:
		"olive": return harvested - pressed * OLIVES_PER_FLASK - sanshi.olives
		"olive_oil": return pressed + int(bought.get(kind, 0)) - burned - int(nile.anointed) - int(pyre.lit and not pyre.donated_oil)
		"rock_salt", "sidr":
			return int(bought.get(kind, 0)) + collected.values().count(kind) - int(nile.mixed or nile.purified)
		_: return 0


func spent() -> int:
	var gold := Binding.COTTON_PRICE if nile.cotton else 0
	for kind in bought:
		gold += bought[kind] * int(SUPPLIES[kind].price)
	return gold


func advance(delta: float) -> void:
	for i in olive_time.size():
		if pyre.trees[Pyre.OLIVE] == Pyre.RootStage.BLESSED and olive_time[i] > 0.0:
			olive_time[i] -= delta
			if olive_time[i] <= 0.000001:
				olive_time[i] = 0.0
	if ward_lit:
		ward_fuel = maxf(0.0, ward_fuel - delta)
		ward_lit = ward_fuel > 0.0


func ward_flasks() -> int:
	return marked("olive_oil")


func marked(kind: String) -> int:
	var prefix := "supply:%s:" % kind
	var total := 0
	for key in marks:
		if key.begins_with(prefix):
			total += 1
	return total


# Use the last plain unit first. If a marked unit is needed, close the
# gap by moving the last remaining unit into its slot, along with its rite.
func consume(prefix: String, quantity: int, amount: int, consecrated := false) -> void:
	for step in amount:
		var last := prefix + str(quantity - step)
		var chosen := last
		for i in range(quantity - step, 0, -1):
			var key := prefix + str(i)
			if marks.has(key) == consecrated:
				chosen = key
				break
		marks.erase(chosen)
		if marks.has(last):
			marks[chosen] = marks[last]
			marks.erase(last)


func light_ward() -> bool:
	if ward_fuel <= 0.0:
		if ward_flasks() == 0:
			return false
		consume("supply:olive_oil:", count("olive_oil"), 1, true)
		burned += 1
		ward_fuel = WARD_TIME
	ward_lit = true
	return true


func _item(rows: Array[Dictionary], id: String, label: String, category: String, icon: String) -> void:
	var prayers: Array[String] = []
	if marks.has(id):
		prayers.assign(marks[id])
	rows.append({"id":id, "name":label, "category":category, "icon":icon, "prayers":prayers})


func _stack(rows: Array[Dictionary], prefix: String, label: String, quantity: int, category: String, icon: String) -> void:
	for slot in range(1, quantity + 1):
		var title := "%s · %d" % [label, slot] if quantity > 1 else label
		_item(rows, prefix + str(slot), title, category, icon)


func items(book) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if sanshi.pending:
		_item(rows, "fu_charm", "Fu Charm", "Supplies", "fu_charm")
	if nile.water:
		_item(rows, "water", "Bowl of water", "Supplies", "water")
	if nile.mixed:
		_item(rows, "bowl", "Water with salt and sidr", "Supplies", "bowl")
	if nile.cotton:
		_item(rows, "cotton", "Anointed cotton" if nile.anointed else "Cotton balls", "Gear", "cotton")
	for kind in SUPPLIES:
		_stack(rows, "supply:%s:" % kind, SUPPLIES[kind].name, count(kind), "Supplies", kind)
	_item(rows, "gloves", "Work gloves", "Gear", "hand")
	if book.lantern:
		_item(rows, "lantern", "Lantern", "Gear", "lamp")
	if book.levels[0] > 0:
		_item(rows, "broom", "Broom", "Gear", "broom")
	if book.levels[1] > 0:
		_item(rows, "bag", "Backpack", "Gear", "bag")
	if book.bell:
		_item(rows, "bell", "Survey Bell", "Gear", "survey")
	if book.restore.kit:
		_item(rows, "kit", "Wash kit", "Gear", "sponge")
	if book.bags_left > 0:
		_item(rows, "roll", "Bag roll", "Gear", "roll")
	_stack(rows, "robot:", "Vacuum bot", book.robots, "Gear", "robot")
	for piece: Vector2i in book.cargo:
		var key := "cargo:%d:%d" % [piece.x, piece.y]
		_item(rows, key, book.title(piece), "Cargo", book.kind(piece))
	for i in book.finds.size():
		if book.discovered(i) and not book.sold[i]:
			var find: Dictionary = book.finds[i]
			_item(rows, "find:" + find.id, find.name, "Finds", "find")
	for i in book.keys_held.size():
		if book.keys_held[i]:
			_item(rows, "key:%d" % i, book.door_name(i) + " key", "Keys", "key")
	for i in Restoration.MATERIALS.size():
		var material: String = Restoration.MATERIALS[i]
		_stack(rows, "stock:%d:" % i, material, book.restore.stock[i], "Workshop", material)
	for i in Restoration.PARTS.size():
		_stack(rows, "part:%d:" % i, Restoration.PARTS[i], book.restore.parts[i], "Workshop", ["pane","tile","rail"][i])
	return rows


func _valid_prayers(prayers: Variant) -> bool:
	if not prayers is Array or prayers.is_empty() or prayers.size() > known.size():
		return false
	for id in prayers:
		if not id is String or not known.has(id) or prayers.count(id) != 1:
			return false
	return true


func apply_to(book, id: String, prayers: Array) -> bool:
	if not _valid_prayers(prayers):
		return false
	if id == "fu_charm":
		return prayers.has("fu_prayer") and sanshi.seal()
	if id in ["water", "bowl", "cotton"] and not book.informed(id):
		return false
	var selected: Array[String] = []
	for key in known:
		if prayers.has(key):
			selected.append(key)
	if marks.get(id, []) == selected:
		return false
	for row in items(book):
		if row.id == id:
			marks[id] = selected
			return true
	return false


# The same piece can pass through a drawer, the floor and a sack. Retain
# its mark while it is out of hand, and retire it on sale or reclamation.
func _on_ground(book, key: String) -> bool:
	var fields := key.split(":")
	if fields.size() != 3 or fields[0] != "cargo" or not fields[1].is_valid_int() or not fields[2].is_valid_int():
		return false
	var pile := fields[1].to_int()
	var slot := fields[2].to_int()
	if pile == book.FRUIT:
		return book.poses.has(Vector2i(pile, slot))
	return slot >= 0 and slot < book.units(pile) and (book.masks[pile] & (1 << slot)) == 0


# Rebuild on inventory changes, never in the per-frame targeting loop.
func sync(book) -> void:
	active.clear()
	if marks.is_empty():
		return
	var owned := {}
	for row in items(book):
		owned[row.id] = true
	for key in marks.keys():
		if owned.has(key):
			for prayer in marks[key]:
				active[prayer] = true
		elif not _on_ground(book, key):
			marks.erase(key)


func snapshot() -> Dictionary:
	return {"known":known, "marks":marks, "collected":collected, "bought":bought,
		"olive_time":olive_time, "harvested":harvested, "pressed":pressed, "burned":burned,
		"ward_fuel":ward_fuel, "ward_lit":ward_lit, "nile":nile.snapshot(), "sanshi":sanshi.snapshot()}


func _amount(n: Variant, maximum: float) -> bool:
	return (n is float or n is int) and n >= 0 and n <= maximum and is_finite(float(n))


func _whole(n: Variant) -> bool:
	return _amount(n, 2147483647) and n == floorf(n)


# Read into a fresh instance before committing any change to the ledger.
func read(data: Variant, lantern: bool, ordinary_lit: bool) -> bool:
	if not data is Dictionary or not data.get("known") is Array or not data.known.has("lord"):
		return false
	known.clear()
	for id in data.known:
		if not id is String or not PRAYERS.has(id) or known.has(id):
			return false
		known.append(id)
	if not data.get("marks") is Dictionary or not data.get("collected") is Dictionary or not data.get("bought") is Dictionary:
		return false
	for key in data.marks:
		if not key is String or key.is_empty() or not _valid_prayers(data.marks[key]):
			return false
		marks[key] = data.marks[key].duplicate()
	for site in data.collected:
		if not site is String or site.is_empty() or data.collected[site] not in ["rock_salt", "sidr"]:
			return false
		collected[site] = data.collected[site]
	for kind in data.bought:
		if not SUPPLIES.has(kind) or SUPPLIES[kind].price == 0 or not _whole(data.bought[kind]):
			return false
		bought[kind] = int(data.bought[kind])
	for key in ["harvested", "pressed", "burned"]:
		if not _whole(data.get(key)):
			return false
	harvested = int(data.harvested)
	pressed = int(data.pressed)
	burned = int(data.burned)
	# Earlier v8 saves predate the cistern. A new quest starts empty there.
	if data.has("nile") and not nile.read(data.nile):
		return false
	if data.has("sanshi") and not sanshi.read(data.sanshi):
		return false
	# Sealing always consumes the draft. It never carries a passive blessing.
	if marks.has("fu_charm"):
		return false
	if marks.has("cotton") and not nile.cotton or marks.has("water") and not nile.water or marks.has("bowl") and not nile.mixed:
		return false
	for kind in SUPPLIES:
		if count(kind) < 0 or count(kind) > MAX_STOCK:
			return false
	if not data.get("olive_time") is Array or data.olive_time.size() != olive_time.size():
		return false
	for i in olive_time.size():
		if not _amount(data.olive_time[i], Hours.CYCLE):
			return false
		olive_time[i] = float(data.olive_time[i])
	if olive_time.size() - olive_time.count(0.0) > harvested:
		return false
	if not _amount(data.get("ward_fuel"), WARD_TIME) or not data.get("ward_lit") is bool:
		return false
	ward_fuel = float(data.ward_fuel)
	ward_lit = data.ward_lit
	if burned > 0 and not lantern or ward_fuel > 0.0 and burned == 0:
		return false
	return not ward_lit or (ward_fuel > 0.0 and not ordinary_lit)

extends RefCounted
## Authored records stay in file order. Saves carry only stable IDs and read status.

const SOURCE := "res://assets/documents.json"
const KINDS := ["flyer", "document", "letter", "report"]

var records: Array[Dictionary] = []
var _by_id: Dictionary[String, Dictionary] = {}
var _read: Dictionary[String, bool] = {}


func _init() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	var pages: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/nile.json"))
	if data is Array and pages is Array:
		for row: Dictionary in pages:
			# Display the objective until the writer supplies the actual entry.
			if row.body.strip_edges().is_empty():
				row.body = row.objective
				row.byline = "Field objective"
			data.append(row)
	if not data is Array or not load_records(data):
		push_warning("Invalid document catalogue at %s" % SOURCE)


func _valid_id(id: Variant) -> bool:
	return id is String and not id.is_empty() and id == id.strip_edges()


func _triple(values: Variant) -> bool:
	if not values is Array or values.size() != 3:
		return false
	for n: Variant in values:
		if not (n is int or n is float):
			return false
	return Vector3(values[0], values[1], values[2]).is_finite()


func load_records(rows: Array) -> bool:
	var ordered: Array[Dictionary] = []
	var indexed: Dictionary[String, Dictionary] = {}
	for row: Variant in rows:
		if not row is Dictionary or not _valid_id(row.get("id")) or indexed.has(row.id):
			return false
		if not row.get("kind") in KINDS:
			return false
		for field in ["title", "byline", "date", "body"]:
			if not row.get(field) is String:
				return false
		if row.title.strip_edges().is_empty() or row.body.strip_edges().is_empty():
			return false
		if row.has("placement"):
			var placement: Variant = row.placement
			if not placement is Dictionary or not _triple(placement.get("position")) or not _triple(placement.get("rotation")):
				return false
		var record: Dictionary = row.duplicate(true)
		ordered.append(record)
		indexed[record.id] = record
	records = ordered
	_by_id = indexed
	return true


func reset() -> void:
	_read.clear()


func find(id: String) -> Dictionary:
	return _by_id.get(id, {})


func discover(id: String) -> bool:
	if not _by_id.has(id) or _read.has(id):
		return false
	_read[id] = false
	return true


func has(id: String) -> bool:
	return _by_id.has(id) and _read.has(id)


func has_read(id: String) -> bool:
	return _read.get(id,false)


func unread(id: String) -> bool:
	return has(id) and not _read[id]


func mark_read(id: String) -> bool:
	if not unread(id):
		return false
	_read[id] = true
	return true


func collected() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for record in records:
		if has(record.id):
			result.append(record)
	return result


func unread_count() -> int:
	var count := 0
	for record in records:
		if unread(record.id):
			count += 1
	return count


func snapshot() -> Dictionary:
	var read: Array[String] = []
	for id in _read:
		if _read[id]:
			read.append(id)
	return {"collected": _read.keys(), "read": read}


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("collected") is Array or not data.get("read") is Array:
		return false
	# Retain progress for records temporarily removed from the catalogue.
	var next: Dictionary[String, bool] = {}
	for id: Variant in data.collected:
		if not _valid_id(id) or next.has(id):
			return false
		next[id] = false
	for id: Variant in data.read:
		if not _valid_id(id) or not next.has(id) or next[id]:
			return false
		next[id] = true
	_read = next
	return true

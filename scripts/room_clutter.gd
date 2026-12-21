extends RefCounted
## Recover loose tabletop objects from the material batches in temple.glb.
## _inventory follows the ledger's stable sequence, independently of the
## order of the room meshes, their surfaces and the imported triangle indices.

const Parts = preload("res://scripts/candles.gd")
const LINEN := ["rag", "upholstery", "paper"]
const VASE := ["ivory", "brass", "moss", "velvet", "rag"]
const FLOWERS := ["bronze", "ash", "moss", "rag", "red", "wax", "paper"]


class Item:
	var source: String
	var kind: String
	var box: AABB
	var materials: Array
	var parts: Array = []
	var placement := Vector3.INF

	# Positions are the original Blender plan coordinates and height range.
	func _init(node: String, label: String, x: float, y: float, half_x: float,
			half_y: float, low: float, high: float, slots: Array, at := Vector3.INF):
		source = node
		kind = label
		box = AABB(Vector3(x-half_x, low, -y-half_y), Vector3(2*half_x, high-low, 2*half_y))
		materials = slots
		placement = at

	func region(material: String) -> AABB:
		if kind != "WiltedBouquet":
			return box
		# The vase and lid share materials with inscriptions and metalwork.
		# The stems begin above the flat patches of moss on the grave.
		if material in ["bronze", "ash"]:
			var center := box.get_center()
			return AABB(Vector3(center.x-.1, .077, center.z-.1), Vector3(.2, .34, .2))
		if material == "moss":
			return AABB(Vector3(box.position.x, .215, box.position.z), box.size)
		return box

	func gather_flecks(part: Array) -> void:
		# Draw the flecks into a patch small enough to hold or tip out of a
		# drawer. Move each whole fleck, preserving its size and orientation.
		var data: Array = part[0].duplicate()
		data[Mesh.ARRAY_INDEX] = part[1]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for island: PackedInt32Array in Parts._groups(data):
			var bounds := AABB(points[island[0]], Vector3.ZERO)
			var vertices := {}
			for i in island:
				vertices[i] = true
				bounds = bounds.expand(points[i])
			var offset := (box.get_center() - bounds.get_center()) * Vector3(.50, 0, .74)
			for i: int in vertices:
				points[i] += offset
		data[Mesh.ARRAY_VERTEX] = points
		part[0] = data

	func build(node: MeshInstance3D) -> Dictionary:
		var bounds := AABB()
		var first := true
		for part: Array in parts:
			if kind == "FontDebris":
				gather_flecks(part)
			var points: PackedVector3Array = part[0][Mesh.ARRAY_VERTEX]
			for index in part[1]:
				if first:
					bounds.position = points[index]
					first = false
				bounds = bounds.expand(points[index])
		var pivot := bounds.get_center()
		pivot.y = bounds.position.y
		var mesh := ArrayMesh.new()
		for part: Array in parts:
			Parts._add(mesh, Parts._part(part[0], part[1], pivot), part[2], part[3])
		var origin := pivot if placement == Vector3.INF else placement
		return {"type": kind, "mesh": mesh, "transform": node.global_transform.translated_local(origin)}


static func _inventory() -> Array[Item]:
	var list: Array[Item] = []
	# galleries.py builds the two seating ranks in reflected frames.
	for side in [-1, 1]:
		list.append(Item.new("West Seating", "LedgerBook", -25.383+side*.412,
				17.5-side*2.484, .17, .19, .7731, .833, ["walnut", "paper"]))
	for side in [-1, 1]:
		list.append(Item.new("West Seating", "FlowerVase", -28.39, 17.5+side*2.323,
				.34, .34, .619, 1.53, VASE))

	var desk := "Archive • Keeper’s desk"
	list.append(Item.new(desk, "DeskPapers", -14.12, 27.13, .28, .24, .873, .933, ["paper"]))
	# Lay all four ledgers flat so picking up one never suspends another.
	for i in range(4):
		var at := Vector3(-13.64 + (i%2)*.39, .870, -27.43 + floori(i*.5)*.39)
		list.append(Item.new(desk, "LedgerBook", -13.482, 27.30, .2, .2,
				.869+i*.058, .927+i*.058, ["paper", "red", "walnut", "rag"], at))

	# Each folded bundle retains its wrap and all layers of cloth.
	var vestry := "Vestry • Changing bench and linen press"
	list.append(Item.new(vestry, "FoldedLinen", -14.147, 7.921, .32, .23, .485, .65, LINEN))
	for i in range(4):
		list.append(Item.new(vestry, "FoldedLinen", -10.166, 12.075-(i-1.5)*.81,
				.25, .38, 1.119, 1.51, LINEN))
	var laundry := "Laundry • Drums and hampers"
	for side in [-1, 1]:
		list.append(Item.new(laundry, "FoldedLinen", -23.4+side*1.908, 11.763,
				.31, .23, .55, .80, LINEN))
	for dx in [-.834, .041, .899]:
		list.append(Item.new(laundry, "FoldedLinen", -23.4+dx, 11.778, .40, .24, .92, 1.33, LINEN))

	for side in [-1, 1]:
		list.append(Item.new("East Seating", "LedgerBook", 22.522, 17.5+side*3.131,
				.15, .18, .621, .704, ["walnut", "paper", "brass"]))
	for side in [-1, 1]:
		list.append(Item.new("East Seating", "FlowerVase", 26.478, 17.5+side*3.131,
				.34, .34, .619, 1.53, VASE))
		list.append(Item.new("East Seating", "FlowerVase", 28.39, 17.5+side*2.323,
				.34, .34, .619, 1.53, VASE))

	var choir := "Music room - choir rehearsal"
	for side in [-1, 1]:
		list.append(Item.new(choir, "SheetMusic", 14+side*.105, 7.375,
				.104, .012, .95, 1.23, ["paper", "ash", "black"]))
	for point in [Vector2(10.847,9.42), Vector2(10.847,12.21), Vector2(17.153,12.08)]:
		list.append(Item.new(choir, "SheetMusic", point.x, point.y, .013, .19, 1.07, 1.32, ["paper", "ash"]))

	var bell := "Bell chamber - the great bell"
	for side in [-1, 1]:
		list.append(Item.new(bell, "BellRope", 21.827, 8+side*3.784, .36, .36, 1.03, 1.29, ["rag"]))
	for side in [-1, 1]:
		for i in range(5):
			list.append(Item.new(bell, "IronStrap", 22.7+i*.161, 8+side*3.784,
					.080, .29, 1.026, 1.08, ["iron", "rust", "black"]))

	# Skim the two halves of the water, keeping the moss on the font itself.
	for side in [-1, 1]:
		list.append(Item.new("Baptistry - the still water", "FontDebris", 14+side*.39,
				27.38, .39, .77, 1.207, 1.211, ["ash", "rag", "moss"],
				Vector3(14+side*.31, 1.212, -27.1)))

	# graves.py plot register. The solid plot boxes extend up to the tops
	# of the monuments. Place the wilted offerings in the gaps at their feet.
	for plot in [[-5.971,3], [6.680,2], [-20.766,1], [-10.366,2], [-25.138,2],
			[-20.828,3], [-10.369,4], [-25.137,4], [-20.843,5], [25.809,1],
			[21.540,2], [11.001,3], [25.827,3], [21.457,4], [25.858,5]]:
		var x: float = plot[0]
		var row: int = plot[1]
		var y := -24.25 - (row-1)*3.15
		var group := "Churchyard • Row %s%02d" % ["W" if x < 0 else "E", row]
		# Between rows three and four no grid cell has full player clearance.
		var gap := -1.575 if row == 3 else 1.575
		var at := Vector3(x, .015, snappedf(-y+gap, .25))
		list.append(Item.new(group, "WiltedBouquet", x, y-.293, .272, .272, .077, .86, FLOWERS, at))
	return list


static func _split(source: ArrayMesh, items: Array) -> ArrayMesh:
	var retained := ArrayMesh.new()
	for surface in source.get_surface_count():
		var name := source.surface_get_name(surface)
		var material := source.surface_get_material(surface)
		var arrays := source.surface_get_arrays(surface)
		var candidates: Array[Item] = []
		var regions: Array[AABB] = []
		var pieces: Array[PackedInt32Array] = []
		for item: Item in items:
			if name in item.materials:
				candidates.append(item)
				regions.append(item.region(name))
				pieces.append(PackedInt32Array())
		if candidates.is_empty():
			Parts._add(retained, arrays, material, name)
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var rest := PackedInt32Array()
		for start in range(0, indices.size(), 3):
			var a := indices[start]
			var b := indices[start+1]
			var c := indices[start+2]
			var target := -1
			for i in candidates.size():
				var box := regions[i]
				if box.has_point(points[a]) and box.has_point(points[b]) and box.has_point(points[c]):
					target = i
					break
			if target == -1:
				rest.append(a)
				rest.append(b)
				rest.append(c)
			else:
				pieces[target].append(a)
				pieces[target].append(b)
				pieces[target].append(c)
		for i in candidates.size():
			if not pieces[i].is_empty():
				candidates[i].parts.append([arrays, pieces[i], material, name])
		if not rest.is_empty():
			arrays[Mesh.ARRAY_INDEX] = rest
			Parts._add(retained, arrays, material, name)
	return retained


static func extract(architecture: Node3D) -> Array[Dictionary]:
	var items := _inventory()
	var rooms := {}
	for item in items:
		if not rooms.has(item.source):
			rooms[item.source] = []
		rooms[item.source].append(item)
	var sources := {}
	var replacements := {}
	for name: String in rooms:
		var node := architecture.find_child(name, true, false) as MeshInstance3D
		if not node:
			push_error("Missing furniture group " + name)
			return []
		sources[name] = node
		replacements[node] = _split(node.mesh, rooms[name])
	var result: Array[Dictionary] = []
	for item in items:
		if item.parts.is_empty():
			push_error("Missing %s in %s" % [item.kind, item.source])
			return []
		result.append(item.build(sources[item.source]))
	for node: MeshInstance3D in replacements:
		node.mesh = replacements[node]
	return result

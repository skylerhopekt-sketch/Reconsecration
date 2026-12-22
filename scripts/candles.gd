extends RefCounted
## The Blender sets combine many objects by room and material. Recover the
## individual tapers without mutating the imported resource shared by scenes.
## Order is part of the save format. See traces.py, cathedral.py, east_decor.py.

const CENTRE := Vector3(0, 0, -24.25)
const FLOOR := "Traces"
const ALTAR := "Organ and altar"
const FONT := "Baptistry - the still water"


class Taper:
	var axis: Vector3
	var mesh := ArrayMesh.new()
	var light: int
	var type: String
	var flame := Vector3.ZERO

	func _init(base: Vector3, group: int = -1, kind: String = "Candle") -> void:
		axis = base
		light = group
		type = kind


static func _tapers(set_name: String) -> Array[Taper]:
	var result: Array[Taper] = []
	if set_name == FLOOR:
		# Start at the south point and follow the five groups in authored order.
		var offsets := [Vector2(.12,-.09), Vector2(.105,.089), Vector2(-.045,-.135),
				Vector2(-.04,.025), Vector2(-.041,.16)]
		for arm in range(5):
			var angle := -PI * .5 + TAU * arm / 5
			for j in range(5):
				var p: Vector2 = (Vector2(1.661,0) + offsets[j]).rotated(angle)
				var group := 19 + arm if j in [0,1,3] else -1
				result.append(Taper.new(CENTRE + Vector3(p.x, 0, -p.y), group))
		result.append(Taper.new(CENTRE, -1, "Stubs"))
	elif set_name == ALTAR:
		for side in [-1, 1]:
			for j in range(3):
				result.append(Taper.new(Vector3(side * (1.13 + .32*j), 1.849, -27.09),
						16 if side < 0 else 17))
	elif set_name == FONT:
		for side in [-1, 1]:
			for i in range(-2, 3):
				result.append(Taper.new(Vector3(14 + 1.72*side + .245*i, 1.858 - .161*absi(i), -27.30)))
	return result


static func _root(parents: PackedInt32Array, index: int) -> int:
	while parents[index] != index:
		parents[index] = parents[parents[index]]
		index = parents[index]
	return index


static func _groups(arrays: Array) -> Array:
	# Weld by position only for finding connected islands. Hard normals, UV
	# seams and tangents on the original face corners survive the actual split.
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parents := PackedInt32Array()
	parents.resize(vertices.size())
	var seen: Dictionary[Vector3, int] = {}
	for i in range(vertices.size()):
		var v := vertices[i]
		if not seen.has(v):
			seen[v] = i
		parents[i] = seen[v]
	for t in range(0, indices.size(), 3):
		var base := _root(parents, indices[t])
		parents[_root(parents, indices[t+1])] = base
		parents[_root(parents, indices[t+2])] = base
	var groups := {}
	for index in indices:
		var key := _root(parents, index)
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(index)
	return groups.values()


static func _owner(set_name: String, label: String, bounds: AABB, tapers: Array[Taper]) -> int:
	if set_name == FLOOR:
		# Washing removes the marks on the stone. A taper keeps its own
		# dripping sides, wick and flame. The low wax pools stay on Traces.
		if bounds.size.y < .010 or (label == "wax" and bounds.end.y < .030 and bounds.size.x > .10):
			return -1
	var best := INF
	var owner := -1
	var center := bounds.get_center()
	for i in range(tapers.size()):
		var d := center - tapers[i].axis
		var distance := d.x*d.x + d.z*d.z
		if distance < best:
			best = distance
			owner = i
	return owner


static func _part(src: Array, indices: PackedInt32Array, pivot: Vector3) -> Array:
	# These glTF surfaces use positions, normals, tangents and one UV channel.
	var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var dst: Array = []
	dst.resize(Mesh.ARRAY_MAX)
	var positions := PackedVector3Array()
	var ns := PackedVector3Array()
	var ts := PackedFloat32Array()
	var tex := PackedVector2Array()
	var faces := PackedInt32Array()
	var remap: Dictionary[int, int] = {}
	for index in indices:
		if not remap.has(index):
			remap[index] = positions.size()
			positions.append(points[index] - pivot)
			ns.append(normals[index])
			tex.append(uv[index])
			for k in range(4):
				ts.append(tangents[4*index + k])
		faces.append(remap[index])
	dst[Mesh.ARRAY_VERTEX] = positions
	dst[Mesh.ARRAY_NORMAL] = ns
	dst[Mesh.ARRAY_TANGENT] = ts
	dst[Mesh.ARRAY_TEX_UV] = tex
	dst[Mesh.ARRAY_INDEX] = faces
	return dst


static func _add(target: ArrayMesh, arrays: Array, material: Material, label: String) -> void:
	var slot := target.get_surface_count()
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	target.surface_set_material(slot, material)
	target.surface_set_name(slot, label)


static func _split(node: MeshInstance3D, set_name: String, tapers: Array[Taper]) -> ArrayMesh:
	var retained := ArrayMesh.new()
	var source := node.mesh as ArrayMesh
	var parts: Array = ["wax", "flame"]
	if set_name != ALTAR:
		parts.append("black")
	if set_name == FLOOR:
		parts.append("ash")
	for surface in range(source.get_surface_count()):
		var label := source.surface_get_name(surface)
		var material := source.surface_get_material(surface)
		if label == "wax" and material is StandardMaterial3D:
			material = material.duplicate()
			material.albedo_color = Color("28242b")
			material.roughness = .49
		var arrays := source.surface_get_arrays(surface)
		if label not in parts:
			_add(retained, arrays, material, label)
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var grouped := {}
		for island: PackedInt32Array in _groups(arrays):
			var bounds := AABB(vertices[island[0]], Vector3.ZERO)
			for index in island:
				bounds = bounds.expand(vertices[index])
			var id := _owner(set_name, label, bounds, tapers)
			if not grouped.has(id):
				grouped[id] = PackedInt32Array()
			grouped[id].append_array(island)
			if label == "flame" and id >= 0:
				tapers[id].flame = bounds.get_center() - tapers[id].axis
		for id: int in grouped:
			if id < 0:
				_add(retained, _part(arrays, grouped[id], Vector3.ZERO), material, label)
			else:
				var taper := tapers[id]
				var finish := material
				if label == "ash" and taper.type == "Stubs" and material is StandardMaterial3D:
					finish = material.duplicate()
					finish.albedo_color = Color("28242b")
				_add(taper.mesh, _part(arrays, grouped[id], taper.axis), finish, label)
	return retained


static func extract(architecture: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var replacements := {}
	for set_name: String in [FLOOR, ALTAR, FONT]:
		var node := architecture.find_child(set_name, true, false) as MeshInstance3D
		if not node:
			push_error("Missing candle set " + set_name)
			return []
		var tapers := _tapers(set_name)
		replacements[node] = _split(node, set_name, tapers)
		for taper in tapers:
			if taper.mesh.get_surface_count() == 0 or (taper.light >= 0 and taper.flame.is_zero_approx()):
				push_error("Incomplete candle at %s" % taper.axis)
				return []
			var entry := {"type":taper.type, "mesh":taper.mesh,
					"transform":node.global_transform.translated_local(taper.axis)}
			if taper.light >= 0:
				entry["light"] = taper.light
				entry["flame"] = taper.flame
			result.append(entry)
	for node: MeshInstance3D in replacements:
		node.mesh = replacements[node]
	return result


static func attach_light(node: Node3D, entry: Dictionary) -> void:
	if not entry.has("light") or node.has_node("WickLight"):
		return
	# Split the existing group illumination across its three burning wicks.
	var altar := int(entry.light) < 19
	var light := OmniLight3D.new()
	light.name = "WickLight"
	light.position = entry.flame + Vector3.UP * .035
	light.light_color = Color(1, .545, .189) if altar else Color(1, .56, .23)
	light.light_energy = (49.0 / 65.0 if altar else .25) / 3.0
	light.light_size = .14 if altar else .077
	light.omni_range = 4.25 if altar else 1.12
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 14.0
	node.add_child(light)

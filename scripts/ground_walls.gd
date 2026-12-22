extends RefCounted
## The GLB batches each room by material. A single surface can contain a
## floor, wainscot and loose plaster from every wall. Classify its triangles
## once at load, then rebuild only the affected batches as walls are washed.

const Plan := preload("res://scripts/wall_plan.gd")

const WEST := 2
const EAST := 3
const NAVE := -1
# Room bounds in the mirrored Blender plan (|x| min/max, north min/max).
const HALL := Vector4(8, 20, 15.75, 19.25)
const PARLOR := Vector4(20, 29, 13, 22)
const NORTH := Vector4(9.5, 18.5, 19.45, 28.45)
const SOUTH := Vector4(9.5, 18.5, 6.55, 15.55)
const OUTER := Vector4(18.9, 27.9, 3.5, 12.5)
const ROOMS := {
	24: ["West Passage", HALL, 3.8],
	25: ["West Council Room", PARLOR, 5.0],
	26: ["West Archive masonry", NORTH, 5.0],
	27: ["West Vestry masonry", SOUTH, 5.0],
	28: ["West Laundry masonry", OUTER, 5.0],
	29: ["East Passage", HALL, 3.8],
	30: ["East Drawing Room", PARLOR, 5.0],
	31: ["East Music Room masonry", SOUTH, 5.0],
	32: ["East Bell Chamber masonry", Vector4(18.9, 36.9, 3.5, 12.5), 7.5],
	33: ["East Baptistry masonry", NORTH, 6.5],
}
const FINISHES := ["plaster", "limestone", "stone2", "stone3", "ivory",
		"marble", "slate", "walnut", "oak"]
# galleries.py spall() draws three thin layers and black fissures at
# distinct offsets from the wall. The same materials occur in the intact
# stone courses, broken windows and floorboards farther from the plaster.
const SPALL := {
	"stone3": Vector2(.0020, .0036), "stone2": Vector2(.0039, .0054),
	"leak": Vector2(.0056, .0073), "rag": Vector2(.0056, .0073),
	"ash": Vector2(.0040, .0140),
}
var _finishes
var _nodes: Dictionary[int, MeshInstance3D] = {}
var _original: Dictionary[int, ArrayMesh] = {}
var _groups: Dictionary[int, Dictionary] = {}
var _marks: Dictionary[int, Array] = {}
var _states: Dictionary[int, int] = {}


func setup(architecture: Node, finishes) -> void:
	_finishes = finishes
	_nodes[NAVE] = architecture.get_node("Sanctuary shell")
	_nodes[WEST] = architecture.get_node("West lancets")
	_nodes[EAST] = architecture.get_node("East lancets")
	for mark: int in ROOMS:
		_nodes[mark] = architecture.get_node(ROOMS[mark][0])
	var filtered := {}
	for mark in _nodes:
		var mesh := _nodes[mark].mesh.duplicate() as ArrayMesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat.resource_name not in FINISHES and not SPALL.has(mat.resource_name):
				continue
			if not filtered.has(mat):
				var local := mat.duplicate() as BaseMaterial3D
				local.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				filtered[mat] = local
			mesh.surface_set_material(i, filtered[mat])
		if mark in [NAVE, 24, 29]:
			_separate_joints(mesh, mark == NAVE)
		_original[mark] = mesh
		_nodes[mark].mesh = mesh
		_states[mark] = 0
		if mark in [WEST, EAST]:
			_marks[mark] = [mark]
		else:
			_classify(mark)


static func _separate_joints(mesh: ArrayMesh, nave: bool) -> void:
	# The passage ceiling and side walls end flush with the parlor wall.
	# Bury their caps 4 mm inside its 20 cm slab. At the nave entrances
	# the stone lintel overlaps the limestone by 25 mm at each shoulder.
	# Give that block a 4 mm reveal on both faces. Leave the trim intact.
	var key := "stone2" if nave else "plaster"
	var i := mesh.surface_find_by_name(key)
	var arrays := mesh.surface_get_arrays(i)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for j in points.size():
		var p := points[j]
		if nave:
			if absf(absf(p.z + 17.5) - 1.575) < .001 and p.y > 3.7:
				p.x = signf(p.x) * (7.951 if absf(p.x) < 8.155 else 8.359)
		elif absf(absf(p.x) - HALL.y) < .001:
			p.x = signf(p.x) * (HALL.y - .004)
		points[j] = p
	arrays[Mesh.ARRAY_VERTEX] = points
	var material := mesh.surface_get_material(i)
	mesh.shadow_mesh = null
	mesh.surface_remove(i)
	_add(mesh, arrays, arrays[Mesh.ARRAY_INDEX], material, key)


func refresh(washed: Array[bool]) -> void:
	for mark in _nodes:
		var state := 0
		for face: int in _marks[mark]:
			state = state * 2 + int(washed[face])
		if _states[mark] != state:
			_states[mark] = state
			_nodes[mark].mesh = _original[mark] if state == 0 else _washed_mesh(mark, washed)


static func _side(center: Vector3, bounds: Vector4) -> int:
	var north := bounds.w + center.z
	var south := -center.z - bounds.z
	var inner := absf(center.x) - bounds.x
	var outer := bounds.y - absf(center.x)
	if bounds == HALL or minf(north, south) < minf(inner, outer):
		return Plan.NORTH if north < south else Plan.SOUTH
	return Plan.WEST if (inner < outer) == (center.x > 0) else Plan.EAST


static func _nave_face(center: Vector3) -> int:
	var sides: Array = Plan.FACES[0]
	if absf(center.x) > 7.5 and center.z >= -30.01 and center.z <= .01:
		return sides[Plan.WEST if center.x < 0 else Plan.EAST]
	return sides[Plan.NORTH if center.z < -15 else Plan.SOUTH]


func _classify(mark: int) -> void:
	var source := _original[mark]
	var bounds: Vector4 = ROOMS[mark][1] if ROOMS.has(mark) else Vector4.ZERO
	var height: float = ROOMS[mark][2] if ROOMS.has(mark) else 0.
	var room := mark - 23
	var batches := {}
	var affected := {}
	for i in source.get_surface_count():
		var key := source.surface_get_material(i).resource_name
		if key not in FINISHES and not SPALL.has(key):
			continue
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var band: Vector2 = SPALL.get(key, Vector2.ZERO)
		var finish := key in FINISHES
		# Zero stays as authored. Positive IDs change material. Negative
		# IDs identify the thin runoff and spall that vanish on that face.
		var groups := {}
		for j in range(0, indices.size(), 3):
			var a := vertices[indices[j]]
			var b := vertices[indices[j+1]]
			var c := vertices[indices[j+2]]
			var center := (a + b + c) / 3.
			var id := 0
			if mark == NAVE:
				if not (key == "stone2" and center.y > 15.):
					id = _nave_face(center)
			elif center.y > .03 and center.y < height:
				var da := _depth(a, bounds)
				var db := _depth(b, bounds)
				var dc := _depth(c, bounds)
				var lo := minf(da, minf(db, dc))
				var hi := maxf(da, maxf(db, dc))
				var side := _side(center, bounds)
				if center.y > 1.05 and lo > band.x and hi < band.y:
					id = -Plan.FACES[room][side]
				elif finish and hi < .24:
					id = Plan.FACES[room][side]
					# The back of each passage forms the lower part of
					# the adjoining room, with its own opposite normal.
					if bounds == HALL and key == "plaster" and hi < -.18:
						if side == Plan.NORTH:
							id = Plan.FACES[3 if room == 1 else 10][Plan.SOUTH]
						else:
							id = Plan.FACES[4 if room == 1 else 8][Plan.NORTH]
			if not groups.has(id):
				groups[id] = PackedInt32Array()
				if id != 0:
					affected[absi(id)] = true
			var faces: PackedInt32Array = groups[id]
			faces.append(indices[j])
			faces.append(indices[j+1])
			faces.append(indices[j+2])
		if groups.size() > 1 or not groups.has(0):
			batches[i] = groups
	_groups[mark] = batches
	_marks[mark] = affected.keys()


func _washed_mesh(mark: int, washed: Array[bool]) -> ArrayMesh:
	var source := _original[mark]
	var result := source.duplicate() as ArrayMesh
	# The imported shadow proxy still contains the grime.
	result.shadow_mesh = null
	for i in range(source.get_surface_count() - 1, -1, -1):
		var material := source.surface_get_material(i) as BaseMaterial3D
		var key := material.resource_name
		if mark == WEST or mark == EAST:
			# cathedral.py batches exactly 102 runoff strips per side here.
			if key in ["ash", "stone2", "moss"]:
				result.surface_remove(i)
			elif key in FINISHES:
				result.surface_set_material(i, _finishes.clean(material))
				result.surface_set_name(i, key + " clean")
			continue
		if not _groups[mark].has(i):
			continue
		var groups: Dictionary = _groups[mark][i]
		var keep := PackedInt32Array()
		var clean := PackedInt32Array()
		for id: int in groups:
			if id == 0 or not washed[absi(id)]:
				keep.append_array(groups[id])
			elif id > 0:
				clean.append_array(groups[id])
		if keep.size() == source.surface_get_array_index_len(i):
			continue
		var arrays := source.surface_get_arrays(i)
		result.surface_remove(i)
		if not keep.is_empty():
			_add(result, arrays, keep, material, key)
		if not clean.is_empty():
			_add(result, arrays, clean, _finishes.clean(material), key + " clean")
	return result


static func _depth(p: Vector3, bounds: Vector4) -> float:
	return minf(minf(absf(p.x) - bounds.x, bounds.y - absf(p.x)),
			minf(-p.z - bounds.z, bounds.w + p.z))


static func _add(mesh: ArrayMesh, arrays: Array, faces: PackedInt32Array,
		material: Material, label: String) -> void:
	arrays[Mesh.ARRAY_INDEX] = faces
	var index := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(index, material)
	mesh.surface_set_name(index, label)

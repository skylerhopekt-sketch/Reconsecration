extends RefCounted
## The temple GLB batches geometry by material. Detach the damage once,
## before wall cleaning takes its snapshots. Every pane has intact glass
## behind the boards and impact marks, so it needs no second layer of glass.

const Candles := preload("res://scripts/candles.gd")
const GROUPS := {
	"West Passage": [12, 13, 14, 15],
	"East Passage": [16, 17, 18, 19],
	"West Council Room": [20, 21],
	"East Drawing Room": [22, 23],
	"West Archive masonry": [24, 34],
	"East Baptistry masonry": [25],
	"West Vestry masonry": [26],
	"East Music Room masonry": [27, 35],
	"West Laundry masonry": [28],
	"East Bell Chamber masonry": [29],
	"Burial ground • Pilgrim walks": [30, 31, 32, 33],
}
const GLASS := ["ash", "black", "crystal", "steel"]
const TIMBER := ["oak", "walnut", "rust", "iron"]
const WOODS := {34: "oak", 35: "walnut"}
var debris: Dictionary[int, ArrayMesh] = {}
var floors: Dictionary[int, ArrayMesh] = {}
var planks: Dictionary[int, Array] = {34: [], 35: []}


func prepare(architecture: Node, sites: Array) -> void:
	for group: String in GROUPS:
		var node: MeshInstance3D = architecture.get_node(group)
		var ids: Array = GROUPS[group]
		for id: int in ids:
			debris[id] = ArrayMesh.new()
			if WOODS.has(id):
				floors[id] = ArrayMesh.new()
		var mesh := node.mesh.duplicate() as ArrayMesh
		mesh.shadow_mesh = null
		for s in range(mesh.get_surface_count() - 1, -1, -1):
			var key := mesh.surface_get_name(s)
			var walks: bool = ids[0] == 30
			var floor_id: int = ids[-1] if key == "leak" and WOODS.has(ids[-1]) else -1
			if walks or floor_id >= 0 or key in GLASS or (ids[0] >= 20 and key in TIMBER):
				_split(mesh, s, key, sites, ids, walks, floor_id)
		node.mesh = mesh


func _split(mesh: ArrayMesh, s: int, key: String, sites: Array, ids: Array, walks: bool, floor_id: int) -> void:
	var data := mesh.surface_get_arrays(s)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# Group -1 retains every face outside the repair volumes.
	var groups := {-1: PackedInt32Array()}
	var glass := key in GLASS
	for j in range(0, indices.size(), 3):
		var a := points[indices[j]]
		var b := points[indices[j + 1]]
		var c := points[indices[j + 2]]
		var p := (a + b + c) / 3.
		var id := -1
		if walks:
			# Leave the original mortar bed and raised stone kerbs in place.
			# Their walls are vertical, their flat tops at .0175 or .019.
			var low := minf(a.y, minf(b.y, c.y))
			var high := maxf(a.y, maxf(b.y, c.y))
			if low > .007 and (high < .017 or high - low > .001):
				id = 33 if p.z >= 19.5 and p.z <= 22.5 else 31 + roundi(p.x / 17.)
		elif floor_id >= 0:
			if p.y < .001:
				id = floor_id
				if minf(a.y, minf(b.y, c.y)) > -.001:
					var lo := a.min(b).min(c)
					var hi := a.max(b).max(c)
					var board := Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z).grow(.016)
					if not planks[id].has(board):
						planks[id].append(board)
		elif p.y >= 1.43 and p.y <= 4.26:
			id = _glass_site(sites, ids, p, glass)
		if not groups.has(id):
			groups[id] = PackedInt32Array()
		for k in 3:
			groups[id].append(indices[j + k])
	if groups.size() == 1:
		return
	var material := mesh.surface_get_material(s)
	mesh.surface_remove(s)
	if not groups[-1].is_empty():
		data[Mesh.ARRAY_INDEX] = groups[-1]
		Candles._add(mesh, data, material, key)
	for id: int in groups:
		if id < 0:
			continue
		# Reuse the taper extractor's glTF remapping so each fragment
		# carries just its own triangles and culls to its own bounds.
		var fragment := Candles._part(data, groups[id], Vector3.ZERO)
		Candles._add(debris[id], fragment, material, key)
		if id == floor_id:
			var wood: String = WOODS[id]
			var finish := mesh.surface_get_material(mesh.surface_find_by_name(wood))
			Candles._add(floors[id], fragment, finish, wood)


static func _glass_site(sites: Array, ids: Array, p: Vector3, glass: bool) -> int:
	# galleries.py and additions.py place the impact at the pane face.
	# The timber and nail heads sit between 5 and 19 cm proud of it.
	for id: int in ids:
		if id >= 30:
			continue
		var site: Array = sites[id]
		var normal: Vector3 = site[2]
		var local: Vector3 = p - site[1]
		var depth := local.dot(normal)
		if glass:
			if absf(depth) > .0065:
				continue
		else:
			var transom := id == 20 or id == 22
			if id < 24 and not transom:
				continue
			if depth < (.055 if transom else .072) or depth > .19:
				continue
		if absf(local.dot(Vector3.UP.cross(normal))) <= site[3].x and absf(local.y) <= site[3].y:
			return id
	return -1


func on_plank(id: int, point: Vector3) -> bool:
	var sample := Vector2(point.x, point.z)
	for panel: Rect2 in planks[id]:
		if panel.has_point(sample):
			return true
	return false

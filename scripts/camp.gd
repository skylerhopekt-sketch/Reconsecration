extends RefCounted
## Split the original shelter still life into ledger-sized objects once.
## Blender/source/debris.py builds the shelter as one object. Its material
## slots interleave separate parts, especially the blanket and printed paper.
const Parts := preload("res://scripts/candles.gd")
const TYPES := [
	"CardboardMat", "SleepingMat", "Pillow", "Bedroll", "Blanket",
	"Spectacles", "PocketBook", "TinCan", "TinCan", "Bottle", "Newspaper"
]


static func extract(architecture: Node3D) -> Array[Dictionary]:
	var shelter := architecture.find_child("Bedroll",true,false) as MeshInstance3D
	var nests := architecture.find_children("Nest*","MeshInstance3D",true,false)
	nests.sort_custom(func(a,b): return String(a.name) < String(b.name))
	if not shelter or nests.size() != 4:
		push_error("Expected the nave shelter and four nests in temple.glb")
		return []
	var groups: Array[Array] = []
	for i in TYPES.size():
		groups.append([])
	var source := shelter.mesh as ArrayMesh
	for surface in source.get_surface_count():
		var slot := source.surface_get_name(surface)
		var data := source.surface_get_arrays(surface)
		var batches := _split(data,slot)
		if batches.is_empty():
			push_error("Recheck the Blender shelter export for " + slot)
			return []
		for id: int in batches:
			groups[id].append([data,batches[id],source.surface_get_material(surface),slot])
	var result: Array[Dictionary] = []
	for i in TYPES.size():
		var part := _center(groups[i])
		result.append({"type":TYPES[i],"mesh":part.mesh,
				"transform":shelter.global_transform.translated_local(part.origin)})
	# Four instances of one mesh. Preserve the pew's elevated nest and all
	# four original rotations, including the scattered twigs and eggshells.
	var nest := (nests[0] as MeshInstance3D).mesh as ArrayMesh
	var surfaces: Array = []
	for surface in nest.get_surface_count():
		var data := nest.surface_get_arrays(surface)
		surfaces.append([data,data[Mesh.ARRAY_INDEX],nest.surface_get_material(surface),
				nest.surface_get_name(surface)])
	var bowl := _center(surfaces)
	for node: MeshInstance3D in nests:
		result.append({"type":"Nest","mesh":bowl.mesh,
				"transform":node.global_transform.translated_local(bowl.origin)})
		node.hide()
	shelter.hide()
	return result


# Reconstruct the blanket's authored wrinkle grid in local XZ. Its striped
# border and the newspaper use the same material and overlap in plan.
# A material's vertex order may change when Godot optimizes the import.
static func _blanket(p: Vector3) -> bool:
	var i := roundi(((p.x-.069)/1.20+.5)*38.0)
	var x := (i/38.0-.5)*1.20+.069
	var ripple := .022*cos(5*x)
	var j := roundi(((-p.z-ripple)/.898+.5)*26.0)
	var y := (j/26.0-.5)*.898
	ripple += .012*sin(13*x+7*y)
	return i >= 0 and i <= 38 and j >= 0 and j <= 26 and absf(p.z+y+ripple) < .00015 and absf(p.x-x-.012*sin(11*y+3*x)) < .00015


static func _owner(slot: String, p: Vector3) -> int:
	match slot:
		"cardboard": return 0
		"upholstery": return 2
		"velvet": return 4
		"rag", "paper":
			if _blanket(p):
				return 4
			if slot == "rag":
				return 1 if absf(p.x) > .8 else 10
			if p.x < -.49 and absf(p.z) < .365:
				return 2
	# Bottle and tins sit on opposite sides of the pillow. The remaining
	# brass is the spectacle frame or the buckle on the rolled bedding.
	if p.x > .53:
		return 3
	if p.x < -.56:
		if p.z < 0:
			return 9
		return 7 if p.x < -.778 else 8
	if p.x < 0:
		return 5 if slot == "brass" else 6
	return 10


static func _split(data: Array, slot: String) -> Dictionary:
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var batches := {}
	var owners := PackedInt32Array()
	for p in positions:
		var id := _owner(slot,p)
		owners.append(id)
		if not batches.has(id):
			batches[id] = PackedInt32Array()
	for i in range(0,indices.size(),3):
		var id := owners[indices[i]]
		for j in range(i,i+3):
			if owners[indices[j]] != id:
				return {}
			batches[id].append(indices[j])
	return batches


static func _center(surfaces: Array) -> Dictionary:
	var bounds := AABB(surfaces[0][0][Mesh.ARRAY_VERTEX][surfaces[0][1][0]],Vector3.ZERO)
	for entry: Array in surfaces:
		var vertices: PackedVector3Array = entry[0][Mesh.ARRAY_VERTEX]
		for index in entry[1]:
			bounds = bounds.expand(vertices[index])
	var base := bounds.get_center()
	base.y = bounds.position.y
	var mesh := ArrayMesh.new()
	for entry: Array in surfaces:
		Parts._add(mesh, Parts._part(entry[0],entry[1],base), entry[2],entry[3])
	return {"mesh":mesh,"origin":base}

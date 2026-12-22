extends RefCounted
## A second nine-metre bay in the eastern belfry. Work on the imported
## batches before repair, wash and loose-object extraction take snapshots.

const Parts := preload("res://scripts/candles.gd")
const Timber := preload("res://scripts/roof.gd")
const BAY := 9.
const CENTER := Vector3(26.78 + BAY, 0, -8)
const NEAR := 1
const FAR := 2


static func fit(architecture: Node3D, layout: Dictionary) -> void:
	_masonry(architecture.get_node("East Bell Chamber masonry"))
	_frame(architecture.get_node("Bell chamber - the great bell"))
	_arch(architecture)
	# Plan coordinates use north as positive Y. Keep the original doorway,
	# sorting benches, damage and all six debris groups at their old addresses.
	for box: Array in layout.boxes:
		var at: Array = box[0]
		var size: Array = box[1]
		if is_equal_approx(at[0],23.4) and is_equal_approx(size[0],BAY) and at[1] < 13:
			# Both long walls and the floor slab span the two bays.
			at[0] += BAY*.5
			size[0] += BAY
		elif is_equal_approx(at[1],8.) and (is_equal_approx(at[0],28.) or is_equal_approx(at[0],26.78)):
			at[0] += BAY
	var lights: Array = layout.lights
	for i in lights.size():
		if str(lights[i][0]).begins_with("East Bell Chamber "):
			var lamp: Array = lights[i].duplicate(true)
			lamp[1][0] += BAY
			lights.append(lamp)


static func _frame(node: MeshInstance3D) -> void:
	# The clear strip between the benches and bents separates the two sets
	# even in shared batches of iron strapping, rope and carved timber.
	var source := node.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for i in source.get_surface_count():
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for j in points.size():
			if points[j].x > 25.:
				points[j] += Vector3.RIGHT*BAY
		data[Mesh.ARRAY_VERTEX] = points
		Parts._add(out,data,source.surface_get_material(i),source.surface_get_name(i))
	node.mesh = out


static func _bays(key: String, lo: Vector3, hi: Vector3) -> int:
	# Preserve the slate tiles and both inlaid borders all the way to
	# their bevels. The largest projecting cornice at either end is 189 mm.
	if hi.y <= .003 and key in ["ash","slate","bronze","stone2"]:
		return NEAR | FAR
	if hi.x < 19.13:
		return NEAR
	if lo.x > 27.69:
		return FAR
	# Only the near window was boarded and broken. The next one has the
	# same tracery and leadwork, with light coming through intact glass.
	if lo.z > -3.85 and hi.y < 4.3 and lo.y > 1.4:
		if key in ["ash","black","crystal","steel","oak","walnut","rust"]:
			return NEAR
		if key == "iron" and hi.z < -3.64:
			return NEAR
	return NEAR | FAR


static func _masonry(node: MeshInstance3D) -> void:
	var source := node.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for i in source.get_surface_count():
		var key := source.surface_get_name(i)
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var faces := PackedInt32Array()
		var repeat := false
		for j in range(0,ids.size(),3):
			var a := points[ids[j]]
			var b := points[ids[j+1]]
			var c := points[ids[j+2]]
			var bays := _bays(key,a.min(b).min(c),a.max(b).max(c))
			# Keep each triangle's three corners in the same bay. Interleaving
			# the two copies stretches faces and their UVs across the seam.
			if bays & NEAR:
				for k in 3:
					faces.append(ids[j+k])
			if bays & FAR:
				repeat = true
				for k in 3:
					faces.append(points.size()+ids[j+k])
		# Retain the original UVs, normals, surface names and materials
		# for both bays so each long wall can still be washed as one face.
		if repeat:
			var shifted := points.duplicate()
			for j in shifted.size():
				shifted[j] += Vector3.RIGHT*BAY
			data[Mesh.ARRAY_VERTEX] = points + shifted
			for slot in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV]:
				if data[slot] != null:
					data[slot] = data[slot] + data[slot]
		data[Mesh.ARRAY_INDEX] = faces
		Parts._add(out,data,source.surface_get_material(i),key)
	node.mesh = out


static func _arch(architecture: Node3D) -> void:
	var work := Timber.new()
	work.name = "BelfryArch"
	architecture.add_child(work)
	work._rng.seed = 1891
	for side: int in [-1,1]:
		# Capped pilasters at the joint of the two bays, clear of the aisle.
		var pier := Vector3(27.9,0,-8+side*4.413)
		work._box("stone2",pier+Vector3.UP*3.74,Vector3(.37,7.48,.227))
		work._box("bronze",pier+Vector3(0,3.78,-side*.118),Vector3(.043,6.78,.022))
		for y: float in [.135,7.16]:
			work._box("limestone",pier+Vector3.UP*y,Vector3(.495,.254,.29))
		# Two shallow arcs meet over the yoke. Brass follows the inside
		# edge and catches the rising light when the eye opens.
		var foot := CENTER+Vector3(-.44,3.27,side*2.66)
		work._box("iron",foot+Vector3(.18,0,0),Vector3(.52,.33,.49))
		work._box("bronze",foot+Vector3(0,-.13,0),Vector3(.264,.055,.514))
		var p := foot
		for j in range(1,19):
			var theta := j*1.50/18.
			var q := foot+Vector3(0,2.35*sin(theta),-side*2.66*(1.-cos(theta))/(1.-cos(1.50)))
			work._beam("iron",p,q,.237)
			var edge := Vector3(-.123,-.052,-side*.052)
			work._beam("brass",p+edge,q+edge,.037)
			if j%3 == 0:
				work._box("bronze",q+Vector3.LEFT*.128,Vector3(.049,.086,.086))
			p = q
	work._box("bronze",CENTER+Vector3(-.44,5.59,0),Vector3(.33,.45,.28))
	work._commit()

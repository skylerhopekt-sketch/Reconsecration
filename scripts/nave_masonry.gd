extends "res://scripts/roof.gd"
## Fit the new passage into the original batched Blender model. Work on a
## private mesh before the washing system caches the unwashed stone.
const BAYS := ["Sanctuary shell", "West lancets", "South porch", "South wheel",
	"Western steeple", "Eastern steeple", "West Passage", "East Passage",
	"West Council Room", "East Drawing Room"]


func fit(architecture: Node3D) -> void:
	name = "WestPortal"
	for bay: String in BAYS:
		_recut(architecture.get_node(bay), bay)
	_rng.seed = 618
	# The southern return and header sit either side of the 2.32 m opening.
	_box("limestone",Vector3(-8.155,7.55,-.32),Vector3(.4,15.1,.64))
	_box("limestone",Vector3(-8.155,9.25,-1.8),Vector3(.4,11.7,2.32))
	_box("slate",Vector3(-8.13,-.025,-1.8),Vector3(.55,.062,2.32))
	for side in [-1,1]:
		var foot := Vector3(-7.922,0,-1.8+side*1.28)
		_box("stone3",foot+Vector3.UP*1.663,Vector3(.227,3.326,.233))
		_box("limestone",foot+Vector3(.094,1.737,0),Vector3(.166,2.99,.185),"ring")
		for h in [.17,.4,3.172,3.29]:
			_box("stone2",foot+Vector3(.046,h,0),Vector3(.335,.112,.316))
		_box("brass",foot+Vector3(.052,3.232,0),Vector3(.336,.015,.32))
	_box("stone3",Vector3(-7.886,3.554,-1.8),Vector3(.303,.4,2.94))
	_box("limestone",Vector3(-7.846,3.8,-1.8),Vector3(.434,.107,3.108))
	_box("brass",Vector3(-7.722,3.559,-1.8),Vector3(.036,.315,1.815))
	_box("black",Vector3(-7.701,3.559,-1.8),Vector3(.024,.276,1.776))
	_commit()
	var sign_text := Label3D.new()
	sign_text.text = "F R E I G H T    L I F T"
	sign_text.font_size = 64
	sign_text.pixel_size = .00235
	sign_text.modulate = Color("f6d492")
	sign_text.outline_size = 0
	sign_text.position = Vector3(-7.675,3.557,-1.8)
	sign_text.rotation.y = PI*.5
	add_child(sign_text)


func _recut(node: MeshInstance3D, bay: String) -> void:
	var source := node.mesh as ArrayMesh
	var result := ArrayMesh.new()
	for i in source.get_surface_count():
		var key := source.surface_get_name(i)
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if bay in ["Sanctuary shell","West lancets"] or key in ["brass","stone2"]:
			for j in vertices.size():
				vertices[j] = _fit_point(bay,key,vertices[j])
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(i,source.surface_get_material(i))
		result.surface_set_name(i,key)
	node.mesh = result


static func _fit_point(bay: String, key: String, p: Vector3) -> Vector3:
	var x := absf(p.x)
	match bay:
		"Sanctuary shell":
			if key == "limestone" and absf(p.z) < .001 and (absf(p.x+8.355)<.001 or absf(p.x+7.955)<.001):
				p.z = -2.96
			elif key in ["stone2","stone3"] and p.x < -7.7 and p.y < .6 and absf(p.z)<.04:
				p.z -= 2.96
			# Paired door mouldings share the same two long faces. Give the
			# inner pilaster a small reveal on each side of the cross aisle.
			elif key == "ivory" and x < 7.89 and absf(absf(p.z+17.5)-1.56)<.15 and p.y<3.83:
				p.z += .007 * signf(p.z+17.5)
		"West lancets":
			# Keep the stained glass of the first bay as a transom.
			if p.x < -7.6 and p.z > -4.9 and p.y < 7.8:
				p.z = -1.80 + (p.z+2.5)*.51
				p.y = 3.94 + (p.y-1.48)*.51
		"South porch":
			if key == "stone2":
				# The backs of the four engaged shafts were flush with the
				# backing slab. Bury both sets of caps inside the nave wall.
				if absf(p.z)<.003:
					if absf(x-2.05)<.002 or absf(x-4.61)<.002:
						p.z = .025
					else:
						p.z = .04 + .01 * floorf((x-2.1)/.245)
				if absf(x-2.05)<.002:
					p.x -= signf(p.x)*.009
		"South wheel":
			if key == "stone2" and absf(p.z)<.005:
				p.z = .017
		"Western steeple","Eastern steeple":
			if key == "stone2" and absf(p.z)<.005:
				p.z = .048 if absf(x-7.762)<.002 or absf(x-4.433)<.002 else .034
		_:
			if key == "brass":
				if p.y > -.01 and p.y < .01:
					p.y += .005
				elif absf(x-19.8)<.001 and p.y > 3.55:
					p.x -= signf(p.x)*.006
	return p

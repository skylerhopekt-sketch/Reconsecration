extends SceneTree
## Run after importing the project. The destination is an absolute staging
## directory outside res://, passed after -- on the Godot command line.
## models.json maps each portrait ID to triangle surfaces in models.bin.
## Arrays are little-endian float32 attributes or int32 indices, with byte
## offsets. A missing index array means consecutive triples of vertices.

const Temple := preload("res://temple.tscn")
const Catalog := preload("res://scripts/salvage.gd")
const Bags := preload("res://scripts/bag_models.gd")
var game
var _models := {}
var _buffer: FileAccess


func _initialize() -> void:
	_export.call_deferred()


func _export() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		push_error("Pass the absolute portrait staging directory after --")
		quit(1)
		return
	var folder := args[0]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot create " + folder)
		quit(1)
		return
	_buffer = FileAccess.open(folder.path_join("models.bin"), FileAccess.WRITE)
	if not _buffer:
		push_error("Cannot write models.bin")
		quit(1)
		return

	# Let the game extract split meshes from the imported temple using its
	# actual placement and salvage rules, isolated from the player's ledger.
	game = Temple.instantiate()
	var slot := "user://portraits-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	game.save_path = slot
	root.add_child(game)
	_catalogue()
	game.free()
	if FileAccess.file_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))

	var success := _buffer.get_error() == OK
	_buffer.close()
	for id: String in Catalog.PRICES:
		if not _models.has(id):
			push_error("Missing salvage model " + id)
			success = false
	if not success or _models.size() != Catalog.PRICES.size()+33:
		push_error("Incomplete portrait export")
		quit(1)
		return
	var manifest := FileAccess.open(folder.path_join("models.json"), FileAccess.WRITE)
	if not manifest:
		push_error("Cannot write models.json")
		quit(1)
		return
	manifest.store_string(JSON.stringify(_models, "\t"))
	manifest.close()
	print("Exported %d portrait models to %s" % [_models.size(),folder])
	quit()


func _catalogue() -> void:
	for site in game.points.size():
		for slot in game.book.units(site):
			var kind := Catalog.kind(Vector2i(site,slot))
			if not _models.has(kind):
				# Raw mesh only. Scene poses include random scale and yaw.
				_mesh(kind, game.loose.piece(site,slot).mesh)
	_mesh("Lemon", preload("res://scripts/orchard.gd").lemon())
	_mesh("Sack", Bags.sack())
	_mesh("roll", Bags.roll())
	for id: String in ["bucket","soap","sponge","pane","tile","rail"]:
		_mesh(id, preload("res://scripts/work_models.gd").model(id))
	var robot = game.robots._units[0]
	game.robots._signal_lamp(robot, false)
	_parts("robot", robot.body)
	_parts("warden", game.warden._frame)
	game.storage._contents = Node3D.new()
	game.storage.add_child(game.storage._contents)
	game.storage._add_key(false)
	_parts("key", game.storage._contents.get_node("BrassKey"))

	var gear = game.gear
	gear.set_accessories(true, true, true)
	_parts("survey", gear._bell)
	_parts("lamp", gear._lantern)
	gear.set_accessories(true, false, false)
	_parts("lamp_off", gear._lantern)
	for rank in range(1,10):
		gear.equip(rank, rank, true)
		_parts("broom%d" % rank, gear._tool)
		_parts("bag%d" % rank, gear._bag)


func _parts(id: String, node: Node3D, pose := Transform3D.IDENTITY) -> void:
	# Drop the root's gameplay pose. Preserve relative poses of the clapper,
	# brushes and lenses. Visibility on each child excludes empty-bag contents
	# and the extinguished lantern's flame.
	if node is MeshInstance3D:
		_mesh(id, node.mesh, pose, node)
	for child in node.get_children():
		if child is Node3D and child.visible:
			_parts(id, child, pose * child.transform)


func _mesh(id: String, model: Mesh, pose := Transform3D.IDENTITY,
		instance: MeshInstance3D = null) -> void:
	if not _models.has(id):
		_models[id] = []
	for i in model.get_surface_count():
		var data := model.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals = data[Mesh.ARRAY_NORMAL]
		if pose != Transform3D.IDENTITY:
			points = pose * points
			if normals != null:
				var normal_basis := pose.basis.inverse().transposed()
				for j in normals.size():
					normals[j] = (normal_basis * normals[j]).normalized()
		var indices = data[Mesh.ARRAY_INDEX]
		var surface := {
			"count": points.size(), "vertices": _store(points),
			"normals": _store(normals), "colors": _store(data[Mesh.ARRAY_COLOR]),
			"uv": _store(data[Mesh.ARRAY_TEX_UV]), "uv2": _store(data[Mesh.ARRAY_TEX_UV2]),
			"indices": _store(indices), "length": indices.size() if indices != null else 0,
			"albedo": [1.,1.,1.], "texture": "", "metal": 0., "rough": 1., "shader": ""
		}
		var mat := instance.get_active_material(i) if instance else model.surface_get_material(i)
		if mat is BaseMaterial3D:
			var tint: Color = mat.albedo_color
			surface.albedo = [tint.r,tint.g,tint.b]
			surface.metal = mat.metallic
			surface.rough = mat.roughness
			if mat.albedo_texture:
				surface.texture = ProjectSettings.globalize_path(mat.albedo_texture.resource_path)
		elif mat == game.gear._material:
			surface.shader = "gear"
		elif mat == game.gear._panes:
			surface.shader = "glass"
		elif id in ["Sack","roll"]:
			surface.shader = "film"
		_models[id].append(surface)


func _store(array: Variant) -> int:
	if array == null or array.is_empty():
		return -1
	var offset := _buffer.get_position()
	_buffer.store_buffer(array.to_byte_array())
	return offset

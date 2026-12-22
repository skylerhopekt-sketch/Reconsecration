extends Node3D
## Static stone rainspouts and an isolated, on-demand inventory portrait.
## Each mesh is rebuilt by Blender/Priest/sculpt.py.
const Levels := preload("res://scripts/levels.gd")
const GARGOYLE := "res://assets/gargoyle.glb"
const PRIEST := "res://assets/priest.glb"
const FRAME := Vector2(500, 568)
const REST_ANGLE := -.26

var _game
var _portrait: SubViewport
var _figure: Node3D
var _camera: Camera3D
var _pack: MeshInstance3D
var _frame: Rect2
var _zoom := 0.0
var _pan := 0.0


func setup(game) -> void:
	name = "Effigies"
	_game = game
	if not ResourceLoader.exists(GARGOYLE):
		return
	var stone := (load(GARGOYLE) as PackedScene).instantiate() as Node3D
	_detail(stone, true)
	for side: int in [-1, 1]:
		# The rear foot of each corbel sits in the masonry above a porch sconce.
		_mount(stone, Vector3(side * 3.83, 4.06, 1.04), -side * .21)
		# Set the roof pair beyond each coping, clear of the walk and pier lamps.
		for pier: int in [1, 5]:
			var outer := -11.85 if side < 0 else 8.35
			var north := 1.7 + pier * 28.6 / 6
			_mount(stone, Vector3(outer, Levels.HEIGHTS[2] + 1.24, -north), side * 1.31)
	stone.free()


func _mount(stone: Node3D, at: Vector3, yaw: float) -> void:
	var statue := stone.duplicate() as Node3D
	statue.position = at
	statue.rotation.y = yaw
	add_child(statue)


func _detail(model: Node3D, stone: bool) -> void:
	# Share one set of textured surface overrides among all six stone figures.
	var tex := load("res://assets/temple_stone_n.png" if stone else "res://assets/temple_cloth_n.png") as Texture2D
	var color := load("res://assets/temple_stone3.jpg") as Texture2D if stone else null
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not mat or (not stone and mat.resource_name not in ["Brocade", "Velvet", "Cassock", "Twill", "Webbing", "Binding"]):
				continue
			var detail := mat.duplicate() as StandardMaterial3D
			detail.uv1_triplanar = true
			detail.uv1_scale = Vector3.ONE * (.87 if stone else 3.7)
			detail.normal_enabled = true
			detail.normal_texture = tex
			detail.normal_scale = .65 if stone else .32
			if stone:
				detail.albedo_texture = color
				detail.albedo_color *= Color(1.36, 1.36, 1.36)
			part.set_surface_override_material(i, detail)


func _studio() -> void:
	if not ResourceLoader.exists(PRIEST):
		return
	_portrait = SubViewport.new()
	_portrait.name = "CharacterStudy"
	_portrait.own_world_3d = true
	_portrait.transparent_bg = true
	_portrait.size = Vector2i(FRAME * 1.5)
	_portrait.msaa_3d = Viewport.MSAA_2X
	_portrait.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_portrait)
	_figure = (load(PRIEST) as PackedScene).instantiate() as Node3D
	_detail(_figure, false)
	_portrait.add_child(_figure)
	_figure.rotation.y = REST_ANGLE
	_pack = _game.gear._bag.duplicate() as MeshInstance3D
	_figure.add_child(_pack)
	_pack.position = Vector3(0,1.432,-.281)
	_pack.rotation = Vector3(.046,PI,0)
	_sync_pack()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color("c3ccdb")
	_camera.environment.ambient_light_energy = .53
	_camera.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_portrait.add_child(_camera)
	_light(Vector3(-1, 1.1, 1), Color("ffe1c2"), 2.25)
	_light(Vector3(1, .64, -1), Color("bbd7ff"), 3.6)
	_light(Vector3(1, .14, 1), Color("ccdfff"), .74)
	_update_pose()


func _sync_pack() -> void:
	var live: MeshInstance3D = _game.gear._bag
	var cargo := _pack.get_node("Salvage") as MeshInstance3D
	if _pack.visible == live.visible and _pack.mesh == live.mesh and cargo.visible == _game.gear._cargo.visible and is_equal_approx(cargo.position.y,_game.gear._cargo.position.y):
		return
	_pack.mesh = live.mesh
	_pack.visible = live.visible
	_pack.scale = live.scale
	cargo.mesh = _game.gear._cargo.mesh
	cargo.visible = _game.gear._cargo.visible
	cargo.position = _game.gear._cargo.position
	_portrait.render_target_update_mode = SubViewport.UPDATE_ONCE


func _light(direction: Vector3, tint: Color, strength: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = strength
	light.basis = Basis.looking_at(-direction)
	_portrait.add_child(light)


func _update_pose() -> void:
	_camera.size = lerpf(2.06, .55, _zoom)
	_pan = clampf(_pan, -.01, 1.5 * _zoom)
	_camera.position = Vector3(0, .968 + .755 * _zoom - _pan, 3)
	_portrait.render_target_update_mode = SubViewport.UPDATE_ONCE
	_game.hud.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _game or _game.mode != "character" or not _figure:
		return
	if event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT) or not _frame.has_point(event.position):
			return
		_figure.rotate_y(event.relative.x * .012)
		_pan -= event.relative.y * _camera.size / FRAME.y
	elif event is InputEventMouseButton and event.pressed and _frame.has_point(event.position):
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var step := .2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -.2
				_zoom = clampf(_zoom + step, 0, 1)
			MOUSE_BUTTON_RIGHT:
				_figure.rotation.y = REST_ANGLE
				_zoom = 0
				_pan = 0
			_: return
	else:
		return
	_update_pose()
	get_viewport().set_input_as_handled()


func draw_character(hud) -> void:
	var origin: Vector2 = hud._window("The Exorcist", 568, 760)
	_frame = Rect2(origin + Vector2(34, 113), FRAME)
	hud.draw_rect(_frame, Color("10141a"))
	hud.draw_rect(_frame, hud.RULE, false)
	hud._corners(_frame, hud.RULE)
	if not _portrait:
		_studio()
	if _portrait:
		_sync_pack()
		var mid := _frame.get_center()
		for i in range(18, 0, -1):
			hud.draw_circle(mid, 12.3 * i, Color("ab967108"))
		hud.draw_texture_rect(_portrait.get_texture(), _frame, false)
		hud._center("Drag to turn or pan    ·    Scroll to zoom    ·    Right-click to reset", mid.x, origin.y + 723, 528, 16, hud.PAPER)
	else:
		hud._center("Character model unavailable", _frame.get_center().x, _frame.get_center().y, 464, 18, hud.MUTED)

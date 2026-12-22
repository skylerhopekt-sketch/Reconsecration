extends Node3D
## The pact and the act of taking the paper on the altar are separate saves.
const Model := preload("res://scripts/coyote_model.gd")
const ALTAR := Vector3(0,1.443,-27.09)
const APPROACH := 3.85
const REVEAL := .98
const END := 2.65

var _game
var model := Model.new()
var camera := Camera3D.new()
var _aura := OmniLight3D.new()
var _motes: Array[MeshInstance3D] = []
var _parts: Array[MeshInstance3D] = []
var _time := 0.
var _age := 0.
var _shot := 0.
var _zoom := 0.
var _ward_hint := false
var lines: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/coyote.json"))
var line := -1


func setup(game) -> void:
	name = "Coyote"
	_game = game
	position = ALTAR
	add_child(model)
	model.build()
	_parts.assign(model.find_children("*","MeshInstance3D",true,false))
	add_child(_aura)
	_aura.position = Vector3(0,1.18,.89)
	_aura.omni_range = 3.85
	_aura.light_size = .35
	_aura.light_color = Color("ffc578")
	_aura.light_specular = .4
	add_child(camera)
	camera.near = .045
	camera.far = 85.
	camera.environment = game.sky_world
	var ember := SphereMesh.new()
	ember.height = .019
	ember.radius = .006
	ember.radial_segments = 5
	ember.rings = 2
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffda80")
	gold.emission_enabled = true
	gold.emission = Color("ffaf3c")
	gold.emission_energy_multiplier = 4.
	ember.material = gold
	for i in 53:
		var glint := MeshInstance3D.new()
		add_child(glint)
		glint.mesh = ember
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motes.append(glint)
	reset()


func reset() -> void:
	line = -1
	_ward_hint = false
	_game.eyes.visible = true
	_game.eyes.make_current()
	model.show()
	for part in _parts:
		part.transparency = 0.
	visible = not _game.book.nile.covenant
	_animate(0.)


func tick(_delta: float) -> bool:
	var player: CharacterBody3D = _game.player
	var distance := Vector2(player.position.x,player.position.z-ALTAR.z).length()
	if _game.book.nile.covenant or _game.level != 0 or distance > 41.:
		hide()
		return false
	var held_back: bool = _game.spirits.protects(ALTAR+Vector3.UP*.66,.91)
	visible = not held_back
	if distance > APPROACH or player.position.z < ALTAR.z or not player.is_on_floor():
		_ward_hint = false
		return false
	if not _game._visible_from_here(ALTAR+Vector3(0,.96,.3)):
		return false
	if held_back:
		if not _ward_hint:
			_game.notify("Your ward keeps the altar spirit away   ·   G to extinguish",5.)
			_ward_hint = true
		return false
	_game._show("coyote")
	_game.eyes.hide()
	_game.loose.highlight(-1,-1)
	_game.target = -1
	_game.focus_kind = ""
	_game.toast = ""
	_game.player.velocity = Vector3.ZERO
	_game.play("bell",-13,.7)
	line = 0
	_age = 0.
	_shot = 0.
	_zoom = 0.
	_frame(0.)
	camera.make_current()
	return true


func handle(event: InputEvent) -> void:
	if line < 0 or line >= lines.size():
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_RIGHT: step = 1
			KEY_LEFT,KEY_BACKSPACE: step = -1
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			step = 1
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			step = -1
	if step == 0 or line+step < 0:
		return
	line += step
	_age = 0.
	if line == lines.size():
		_game.play("bell",-8,1.16)
	_game.hud.queue_redraw()


func _animate(delta: float) -> void:
	_time += delta
	var leaving := line == lines.size()
	var flare := sin(PI*clampf(_age/REVEAL,0.,1.)) if leaving else 0.
	var drift := smoothstep(0.,1.98,_age) if leaving else 0.
	var talking: bool = line >= 0 and not leaving and line%2 == 1 and _age < lines[line].text.length()*.054
	model.pose(_time,talking)
	_aura.light_energy = (1.32+.12*sin(_time*2.1)+flare*3.2)*(1.-drift*.88)
	for i in _motes.size():
		var f := fmod(i*.618034+_time*(.18+.021*(i%5)),1.)
		var phi := i*2.4+f*1.21+drift*2.
		var radius := (.29+.23*sin(i*.63)+.17*f)+drift*(.3+.18*(i%6))
		var mote := _motes[i]
		mote.position = Vector3(cos(phi)*radius,.09+1.47*f+drift*f*1.8,sin(phi)*radius)
		mote.scale = Vector3.ONE*maxf(.001,sin(PI*f)*(.84+flare*2.45)*(1.-drift))
	if leaving:
		for part in _parts:
			part.transparency = smoothstep(.25,REVEAL,_age)


# A low approach for Denis, a closer eye-level shot for Coyote, then a tilt
# down to the paper. Keep the bottom of each shot free for subtitles.
func _frame(delta: float) -> void:
	_shot += delta
	var leaving := line == lines.size()
	_zoom = move_toward(_zoom,1. if line%2 and not leaving else 0.,delta*1.35)
	var close := smoothstep(0.,1.,_zoom)
	var entry := 1.-smoothstep(0.,1.6,_shot)
	var tilt := smoothstep(.64,2.22,_age) if leaving else 0.
	var view := Vector3(.19*sin(_shot*.245),.72+.29*close,2.87-.76*close+.86*entry)
	var aim := Vector3(0,.47+.33*close,.15)
	camera.position = view.lerp(Vector3(.07,1.05,1.38),tilt)
	camera.look_at(ALTAR+aim.lerp(Vector3(0,.025,.29),tilt))
	camera.fov = lerpf(42.-8.*close,32.,tilt)


func _process(delta: float) -> void:
	if not visible:
		return
	if _game.mode != "coyote":
		if _game.mode == "walk":
			_animate(delta)
		return
	_age += delta
	_animate(delta)
	_frame(delta)
	if line != lines.size():
		return
	if _age >= REVEAL and not _game.book.nile.covenant:
		model.hide()
		_game.book.accept_covenant()
		_game.papers.refresh()
		_game.play("paper1",-5,.82)
	if _age >= END:
		line = -1
		hide()
		_game.eyes.show()
		_game.eyes.make_current()
		var to_page: Vector3 = ALTAR+Vector3(0,.06,.29)-_game.eyes.global_position
		_game.player.rotation.y = atan2(-to_page.x,-to_page.z)
		_game.eyes.rotation.x = atan2(to_page.y,Vector2(to_page.x,to_page.z).length())
		_game._show("walk")
		_game.notify("El Naddaha   ·   A journal page lies on the altar",5.)


func draw_dialogue(hud) -> void:
	var w: float = hud.size.x
	var h: float = hud.size.y
	var mid := w*.5
	var fade := 1. - smoothstep(1.78,END,_age) if line == lines.size() else 1.
	var bar := 43.*fade
	hud.draw_rect(Rect2(0,0,w,bar),Color("050709"))
	if line < 0 or line >= lines.size():
		hud.draw_rect(Rect2(0,h-bar,w,bar),Color("050709"))
		return
	var row: Dictionary = lines[line]
	var ink: Color = hud.GOLD if line%2 else Color("abcbc4")
	var top := h-232.
	var span := minf(w-128.,1064.)
	hud.draw_rect(Rect2(0,top,w,h-top),Color("070b0df5"))
	hud._rule(mid-span*.5,top,span,Color(ink,.58))
	hud._diamond(Vector2(mid,top),5.,ink)
	hud._center(row.speaker,mid,top+41,span,25,ink,hud.serif)
	hud._copy(row.text,mid-span*.5,top+83,span,25,true,hud.IVORY)
	for i in lines.size():
		hud._diamond(Vector2(mid+(i-4)*19.,h-31.),4. if i == line else 2.,ink if i <= line else hud.RULE)
	if line > 0:
		hud._label("←   Previous",mid-span*.5,h-25,220,16,hud.PAPER)
	hud._label("E   /   Click     Continue   →",mid+span*.5-290,h-25,290,16,hud.PAPER,HORIZONTAL_ALIGNMENT_RIGHT)

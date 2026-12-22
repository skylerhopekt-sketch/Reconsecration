extends Node3D
## A pair of black candles on every bank. The inner four bind the vigil.
const Altar := preload("res://scripts/lazarus_altar.gd")
const Model := preload("res://scripts/lazarus_model.gd")
const Stage := preload("res://scripts/lazarus_state.gd").Stage
const Rites := preload("res://scripts/consecration.gd")
const CENTER := Vector3(-20.2,-13,54.05)
const BED := Vector3(-29.806,-12.02,54.87)
const BLOOD := Altar.BLOOD
const APPROACH := Vector3(-28.28,-12.97,53.74)
const STRIKE := 1.05
const REST := 2.8
var _game
var actor: Model
var altar: Altar
var _bank := -1
var _inner := false
var _clock := 0.
var _prayer := 0.
var _lines := PackedStringArray()
var _camera: Camera3D
var _fill: OmniLight3D
var _shot := 0.
var _dying := false


func setup(game) -> void:
	_game = game
	name = "Dimidium-Lazarus"
	hide()


func visit(below: bool) -> void:
	visible = below
	_prayer = 0.
	_bank = -1
	if not below:
		if busy():
			_end_shot()
		return
	if not actor:
		actor = Model.new()
		add_child(actor)
		actor.setup()
		altar = Altar.new()
		add_child(altar)
		altar.setup(_game.white_candles)
		_fill = OmniLight3D.new()
		add_child(_fill)
		_fill.omni_range = 3.2
		_fill.light_size = .28
		_lines = str(Rites.PRAYERS.lord.text).split(". ",false)
	altar.refresh(_game.book.lazarus)
	actor.position = CENTER
	actor.rotation = Vector3.ZERO
	actor.show()
	if _game.book.lazarus.released:
		_rest(1.)
	else:
		_stand(0.)
	actor.reset_physics_interpolation()


func taper_point(i: int, inner := true) -> Vector3:
	return Altar.socket(i,inner) + Vector3.UP*.16


func taper_approach(i: int, inner := true) -> Vector3:
	var p := taper_point(i,inner)
	return Vector3(p.x,-12.97,p.z+(1.15 if i<2 else -1.15))


func focus() -> String:
	_bank = -1
	if not visible or busy():
		return ""
	var eye: Camera3D = _game.eyes
	var origin := eye.global_position
	var aim := -eye.global_basis.z
	if aim.x < -.15 and origin.distance_squared_to(BLOOD) < 8.41:
		var dist := (BLOOD.x-origin.x)/aim.x
		var hit := origin+aim*dist
		if dist > 0. and dist < 2.9 and absf(hit.z-BLOOD.z) < 1.1 and absf(hit.y-BLOOD.y) < .68 and _game._visible_from_here(hit):
			return "lazarus"
	var best := .987
	for i in 4:
		for inner in [true,false]:
			var at := taper_point(i,inner)
			var towards := at-origin
			if towards.length_squared() > 6.76:
				continue
			var score := aim.dot(towards.normalized())
			if score > best and _game._visible_from_here(at):
				best = score
				_bank = i
				_inner = inner
	return "vigil" if _bank >= 0 else ""


func label(kind: String) -> String:
	var book = _game.book
	var vigil = book.lazarus
	if not book.knows_lazarus():
		return "Dimidium-Lazarus   ·   Search the Council Room before touching the blood"
	if kind == "vigil":
		if not _inner or _bank < 0:
			return "Outer vigil   ·   Leave this flame burning"
		match vigil.tapers[_bank]:
			Stage.BLACK:
				return "E   ·   Take the inner black taper"
			Stage.CARRIED:
				return "Burn this taper in the blessed courtyard fire"
			Stage.BURNED:
				return "E   ·   Place a white candle" if book.white_candles else "Empty socket   ·   White candles at the Warden"
			Stage.WHITE:
				return "White flames   ·   %d of 4" % vigil.lit()
	if vigil.released:
		return "Dimidium-Lazarus   ·   At rest"
	if not vigil.prayed:
		return "E   ·   Say the Lord’s Prayer   ·   Leave the blood untouched"
	if not vigil.ready():
		return "Leave the blood untouched   ·   %d of 4 white flames" % vigil.lit()
	if not book.restore.kit:
		return "Four white flames   ·   Wash kit at the Warden"
	if book.equipped != book.WASH:
		return "E   ·   Equip the wash kit"
	return "Hold left   ·   Wash the blood from the tomb" if _game.suds else "Right click   ·   Lather the sponge"


func interact(kind: String) -> void:
	if focus() != kind:
		return
	var book = _game.book
	if not book.knows_lazarus():
		_game.notify("Find Black Candles and White in the Council Room.")
		return
	if kind == "vigil":
		if not _inner:
			return
		if book.take_taper(_bank):
			_game.gear.action("open")
			_game.play("paper2",-6,.81)
			_game.notify("Inner taper taken   ·   Burn it in the blessed courtyard fire")
		elif book.replace_taper(_bank):
			_game.gear.action("set")
			_game.play("ignite",-5,1.07)
			_game.notify("White flames   ·   %d of 4" % book.lazarus.lit())
		altar.refresh(book.lazarus)
	elif book.pray_lazarus():
		_prayer = .001
		_game.play("bell",-11,.72)
	elif book.lazarus.ready() and not book.lazarus.released and book.restore.kit:
		_game.equip(book.WASH)


func _pose(attack: float, rest: float) -> void:
	var wax: Array[int] = _game.book.lazarus.tapers
	actor.pose(_clock,wax[0] == Stage.WHITE and wax[2] == Stage.WHITE,
		wax[1] == Stage.WHITE and wax[3] == Stage.WHITE,attack,rest)


func _light(at: Vector3, color: Color, power: float) -> void:
	_fill.position = at
	_fill.light_color = color
	_fill.light_energy = power


func _stand(dt: float) -> void:
	var toward: Vector3 = _game.player.position-CENTER
	toward.y = 0.
	var distance := toward.length()
	var front := toward.normalized()
	var retreat := maxf(0.,1.48-distance) if _game.book.ward_lit else 0.
	actor.position = CENTER-front*retreat
	actor.visible = distance > .55 or (retreat > 0. and distance > .08)
	actor.rotation.y = lerp_angle(actor.rotation.y,atan2(front.x,front.z),minf(dt*3.2,1.))
	_pose(0.,0.)
	_light(actor.position+Vector3.UP*1.96+actor.basis.z*.84,Color("cedbea"),.46)


func _rest(part: float) -> void:
	actor.position = BED
	actor.rotation = Vector3.ZERO
	actor.show()
	_pose(0.,part)
	_light(BLOOD+Vector3(1.12,.98,.23),Color("ffd29c"),lerpf(1.7,.45,part))


func busy() -> bool:
	return is_instance_valid(_camera)


func _start_shot(dying: bool) -> void:
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game.focus_kind = ""
	_game.loose.highlight(-1,-1)
	_prayer = 0.
	_dying = dying
	_shot = 0.
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.environment = _game.eyes.environment
	_game.eyes.hide()
	_camera.make_current()
	actor.show()
	actor.rotation = Vector3.ZERO
	_game.play("creak" if dying else "bell",-3,.66)
	_frame(0.)


func _end_shot() -> void:
	_game.eyes.show()
	_game.eyes.make_current()
	_camera.queue_free()
	_camera = null


func strike() -> void:
	_start_shot(true)


func lay_to_rest() -> void:
	_start_shot(false)


func _frame(t: float) -> void:
	if _dying:
		actor.position = CENTER
		_pose(t,0.)
		var rush := smoothstep(.06,.78,t)
		_camera.fov = 49.
		_camera.position = CENTER + Vector3(.06*(1.-rush),1.90,lerpf(1.83,.75,rush))
		_camera.look_at(CENTER+Vector3(0,lerpf(1.71,2.054,rush),.43*rush))
		_light(CENTER+Vector3(-.29,1.97,.94),Color("ff9376"),.64)
	else:
		_rest(smoothstep(.04,.89,t))
		_camera.fov = 54.
		_camera.position = BLOOD+Vector3(3.25,1.2+.36*t,-.47)
		_camera.look_at(BLOOD+Vector3(.3,.35-.84*t,.34*(1.-t)))


func tick(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if busy():
		_shot += delta
		var t := minf(1.,_shot/(STRIKE if _dying else REST))
		_frame(t)
		if t >= 1.:
			_end_shot()
			if _dying:
				_game._wake_after_death("Dimidium-Lazarus took you at the tomb. You wake in the trailer.")
			else:
				_game.notify(_game._completion() if _game.book.finished_work() else "The vigil ends. Dimidium-Lazarus lies at rest.",5.)
		return
	if _prayer > 0.:
		_prayer += delta
		if _prayer >= _lines.size()*3.3 or _game.player.position.distance_squared_to(BLOOD) > 36.:
			_prayer = 0.
	if not _game.book.lazarus.released and _game.player.position.distance_squared_to(CENTER) < 361.:
		_stand(delta)


func draw_signal(hud) -> bool:
	if busy():
		if _dying:
			hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color(.12,.006,.01,smoothstep(.69,.96,_shot/STRIKE)))
		return true
	if _prayer > 0.:
		var mid: float = hud.size.x*.5
		var y: float = hud.size.y-303.
		var i := floori(_prayer/3.3)
		hud.draw_rect(Rect2(mid-385,y,770,124),Color("0b1113ed"))
		hud._center("Elder Denis Fague",mid,y+32,720,17,hud.GOLD)
		hud._copy(_lines[i]+("." if i < _lines.size()-1 else ""),mid-350,y+66,700,22,true,hud.IVORY)
	return false

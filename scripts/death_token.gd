extends Node3D
## The great bell's omen belongs to its unbidden peal. Its ordinary clapper,
## the roof bell and the survey bell never start a watch.
enum Phase { IDLE, QUIET, WARNING, WATCH, STRIKE }
const CHAMBER := Rect2(18.90,3.50,18.,9.)
const ARCH := Vector3(34.80,4.90,-8.)
const FIRST_PAUSE := .95
const WARNING := 1.25
const TOLL := 3.55
const HIT := .34
const CLOSE := .76
const LUNGE := .89
const WASH_TIME := 1.65

var eye := preload("res://scripts/bell_eye.gd").new()
var apparition := preload("res://scripts/bell_apparition.gd").new()
var phase := Phase.IDLE
var elapsed := 0.
var _game
var _quiet := FIRST_PAUSE
var _anchor := Vector3.ZERO
var _glow := OmniLight3D.new()
var _attack_origin := Vector3.ZERO
var _target := Vector3.ZERO
var _camera: Camera3D
var _stop := .42
var _impact := false


func setup(game) -> void:
	_game = game
	name = "DeathToken"
	add_child(eye)
	var center: Vector3 = game.bells.POINTS[0]
	eye.setup(Vector3(center.x,0.,center.z))
	add_child(apparition)
	apparition.setup()
	add_child(_glow)
	_glow.position = eye.position+Vector3(-1.12,3.,0.)
	_glow.light_color = Color("fd3925")
	_glow.omni_range = 6.8
	_glow.light_size = .28
	_glow.shadow_enabled = false
	reset()


func reset() -> void:
	if _camera:
		_game.eyes.show()
		_game.eyes.make_current()
		_camera.queue_free()
		_camera = null
	_impact = false
	phase = Phase.IDLE
	elapsed = 0.
	_quiet = FIRST_PAUSE
	apparition.hide()
	_glow.hide()
	eye.set_open(0.)
	eye.set_wash(float(_game.book.restore.bell_clean))


func watching() -> bool:
	return phase == Phase.WATCH


func striking() -> bool:
	return phase == Phase.STRIKE


func can_wash() -> bool:
	return phase in [Phase.QUIET, Phase.WARNING] and not _game.book.restore.bell_clean


func _light(amount: float) -> void:
	eye.set_open(amount)
	_glow.visible = amount > .001
	_glow.light_energy = amount*(2.35+.21*sin(elapsed*8.))


func _inside(at: Vector3) -> bool:
	return _game.level == 0 and at.y > -1. and at.y < 4. and CHAMBER.has_point(Vector2(at.x,-at.z))


# Called after move_and_slide. Test displacement from a fixed point so that
# creeping counts. Head rotation, idle sway and tiny floor corrections do not.
func tick(delta: float) -> bool:
	if _game.mode != "walk":
		return false
	if striking():
		_lunge(delta)
		return true
	var feet: Vector3 = _game.player.position
	if _game.book.restore.bell_clean or not _inside(feet):
		if phase != Phase.IDLE:
			reset()
		return false
	if phase == Phase.IDLE:
		phase = Phase.QUIET
	elapsed += delta
	match phase:
		Phase.QUIET:
			if elapsed >= _quiet:
				phase = Phase.WARNING
				elapsed = 0.
				_game.play("creak",-7,.64)
		Phase.WARNING:
			_light(.78*smoothstep(.1,WARNING,elapsed))
			var windup: float = _game.bells.WINDUP[0]
			if elapsed-delta < WARNING-windup and elapsed >= WARNING-windup:
				_game.bells.automatic_strike()
			if elapsed >= WARNING:
				phase = Phase.WATCH
				_anchor = feet
				elapsed = 0.
				_light(1.)
		Phase.WATCH:
			var moved := feet-_anchor
			if Vector2(moved.x,moved.z).length() > .018 or absf(moved.y) > .045:
				_begin_strike()
				return true
			if elapsed >= TOLL:
				phase = Phase.QUIET
				elapsed = 0.
				_quiet = randf_range(3.5,5.15)
				_light(0.)
			else:
				_light(1.-.8*smoothstep(TOLL-.21,TOLL,elapsed))
	return false


func _begin_strike() -> void:
	phase = Phase.STRIKE
	elapsed = 0.
	_impact = false
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game._walk_speed = 0.
	_game.focus_kind = ""
	_game.toast = ""
	_game.loose.highlight(-1,-1)
	_light(1.)
	_attack_origin = ARCH
	_target = _game.eyes.global_position
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.near = .025
	_camera.environment = _game.eyes.environment
	_stop = .42
	if _game.book.ward_lit:
		_limit_by_light()
	_game.eyes.hide()
	_camera.make_current()
	apparition.show()
	_lunge(0.)


func _limit_by_light() -> void:
	# The sound carries the omen through the ward. The body stops at
	# the edge of the light and the lens takes up the rest of the distance.
	if _game.spirits.protects(ARCH,1.1):
		# If even the arch is lit, stage the vision beyond the world. Keep
		# the same sightline and let only the luminous mask break the dark.
		var offset := Vector3.UP*(_camera.far+100.)
		_attack_origin += offset
		_target += offset
		var night := Environment.new()
		night.background_mode = Environment.BG_COLOR
		night.background_color = Color("080509")
		_camera.environment = night
		return
	var distance := ARCH.distance_to(_target)
	for step in range(1,65):
		if _game.spirits.protects(ARCH.lerp(_target,step/64.),1.1):
			_stop = distance*(1.-(step-1)/64.)
			break


func _lunge(delta: float) -> void:
	elapsed += delta
	var axis := _target.direction_to(_attack_origin)
	var up := Vector3.BACK if absf(axis.y) > .999 else Vector3.UP
	# Cross the long aisle in one dive, then snap the jaws at arm's length.
	var rush := smoothstep(.025,.25,elapsed)
	var snap := smoothstep(.24,HIT,elapsed)
	var grip := smoothstep(HIT+.03,HIT+.28,elapsed)
	var distance := lerpf(_target.distance_to(_attack_origin),.95,rush)
	distance = lerpf(distance,.42,snap)-.035*grip
	apparition.global_position = _target+axis*maxf(_stop,distance)
	_camera.global_position = apparition.global_position-axis*distance
	_camera.look_at(apparition.global_position,up)
	_camera.fov = 46.+11.*snap
	apparition.look_at(_camera.global_position,up,true)
	apparition.scale = Vector3.ONE*lerpf(.58,1.,smoothstep(0.,.15,elapsed))
	apparition.pose(.57*rush+.43*snap,elapsed)
	if not _impact and elapsed >= HIT:
		_impact = true
		_game.scare.hit("bell")
	if elapsed >= LUNGE:
		_game.die_at_bell()


func draw_attack(hud) -> void:
	if elapsed > CLOSE:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color(.015,.004,.005,smoothstep(CLOSE,LUNGE,elapsed)))

extends Node3D
## The great bell hangs in the east chamber. A smaller bell crowns the nave.
const LABELS := ["Great bell", "Roof bell"]
const CENTER := preload("res://scripts/bell_extension.gd").CENTER
const POINTS := [CENTER + Vector3.UP * 2.62, Vector3(0, 18.1, -30.22)]
const APPROACHES := [CENTER + Vector3(-1.98, .03, 0), Vector3(0, 15.63, -28.35)]
const PIVOTS := [CENTER + Vector3.UP * 4.315, Vector3(0, 19.445, -30.22)]
const HULLS := [CENTER + Vector3.UP * 2.925, Vector3(0, 17.8, -30.22)]
const SHELLS := [
	AABB(CENTER + Vector3(-.95, 2.11, -.95), Vector3(1.9, 2.26, 1.9)),
	AABB(Vector3(-.82, 17.785, -31.04), Vector3(1.64, 1.6, 1.64)),
]
const TONGUES := [
	AABB(CENTER + Vector3(-.21, 1.36, -.21), Vector3(.42, .77, .42)),
	AABB(Vector3(-.14, 17.4, -30.36), Vector3(.28, .4, .28)),
]
const WINDUP := [.265, .18]
const THROW := [.26, .38]
const RATE := 22050
var _game
var _arms: Array[Node3D] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _time: Array[float] = [-1., -1.]


func setup(game) -> void:
	_game = game
	name = "Bells"
	for i in 2:
		var arm := Node3D.new()
		arm.name = "GreatClapper" if i == 0 else "RoofClapper"
		arm.position = PIVOTS[i]
		add_child(arm)
		_arms.append(arm)
		var voice := AudioStreamPlayer3D.new()
		voice.position = POINTS[i]
		voice.unit_size = 5. if i == 0 else 3.
		voice.max_distance = 58. if i == 0 else 38.
		voice.max_polyphony = 3
		voice.stream = _tone(82.41, 6.5) if i == 0 else _tone(174.61, 4.2)
		add_child(voice)
		_voices.append(voice)
	_split_chamber(game.get_node("Architecture/Bell chamber - the great bell"))
	_split_roof(game.get_node("NaveRoof"))


# Only the original iron tongue and its rusted tip move. The cast shell,
# yoke, haul rope, benches and loose salvage keep their original locations.
func _split_chamber(node: MeshInstance3D) -> void:
	var frame := node.mesh.duplicate() as ArrayMesh
	var tongue := ArrayMesh.new()
	frame.shadow_mesh = null
	for key: String in ["iron", "rust"]:
		var surface := frame.surface_find_by_name(key)
		var material := frame.surface_get_material(surface)
		var arrays := frame.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var fixed := PackedInt32Array()
		var swinging := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var movable := true
			for j in 3:
				var p := verts[faces[f + j]]
				if p.y < 1.36 or p.y > 4.316 or Vector2(p.x-CENTER.x, p.z-CENTER.z).length_squared() > .041:
					movable = false
					break
			var indices := swinging if movable else fixed
			indices.append(faces[f])
			indices.append(faces[f + 1])
			indices.append(faces[f + 2])
		assert(not swinging.is_empty())
		frame.surface_remove(surface)
		_rebuild(frame, arrays, fixed, material, key)
		_rebuild(tongue, arrays, swinging, material, key)
	node.mesh = frame
	var clapper := MeshInstance3D.new()
	clapper.mesh = tongue
	clapper.position = -PIVOTS[0]
	_arms[0].add_child(clapper)


func _rebuild(mesh: ArrayMesh, arrays: Array, indices: PackedInt32Array, mat: Material, key: String) -> void:
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := mesh.get_surface_count()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_name(surface, key)
	mesh.surface_set_material(surface, mat)


func _split_roof(roof: Node3D) -> void:
	# roof.gd builds the spindle last in the iron batch and the striker
	# first among the bronze rings. Move those two instances onto one hinge.
	for key: String in ["iron_block", "bronze_ring"]:
		var batch := roof.get_node(key) as MultiMeshInstance3D
		var mesh := batch.multimesh
		var spindle := key == "iron_block"
		var index := mesh.instance_count - 1 if spindle else 0
		var pose := mesh.get_instance_transform(index)
		# Godot's headless renderer discards MultiMesh transforms.
		if DisplayServer.get_name() == "headless":
			var scale3 := Vector3(.095, 1.91, .095) if spindle else Vector3(.239, .26, .239)
			pose = Transform3D(Basis.from_scale(scale3), Vector3(0, 2.89 if spindle else 1.94, -30.22))
		assert(absf(pose.origin.z + 30.22) < .001 and absf(pose.origin.x) < .001)
		var part := MeshInstance3D.new()
		part.mesh = mesh.mesh
		part.material_override = batch.material_override
		part.transform = _arms[1].global_transform.affine_inverse() * roof.global_transform * pose
		_arms[1].add_child(part)
		mesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0,3.88,-30.22)))


func label(index: int) -> String:
	return LABELS[index]


func focus() -> int:
	if _game.level != 0 and _game.level != 2:
		return -1
	var i := 0 if _game.level == 0 else 1
	var eyes: Camera3D = _game.eyes
	var origin := eyes.global_position
	var end := origin - eyes.global_basis.z * 3.2
	var shell: AABB = SHELLS[i]
	var tongue: AABB = TONGUES[i]
	var hit: Variant = shell.intersects_segment(origin, end)
	if hit == null:
		hit = tongue.intersects_segment(origin, end)
	if hit == null:
		return -1
	# The standing frame has a solid hull enclosing both clapper and lip.
	var query := PhysicsRayQueryParameters3D.create(origin, hit, 1, [_game.player.get_rid()])
	var block := get_world_3d().direct_space_state.intersect_ray(query)
	if not block.is_empty() and block.collider.global_position.distance_to(HULLS[i]) > .01:
		return -1
	return i


func ring(index: int) -> void:
	if _time[index] < 0. or _time[index] > WINDUP[index] * 4.:
		_time[index] = 0.


func silence_great_bell() -> void:
	_time[0] = -1.
	_voices[0].stop()
	_arms[0].rotation = Vector3.ZERO


func automatic_strike() -> void:
	# The omen takes the clapper even if the previous peal is dying away.
	_time[0] = 0.


func _physics_process(delta: float) -> void:
	for i in 2:
		var voice := _voices[i]
		if voice.stream_paused != (_game.mode != "walk"):
			voice.stream_paused = _game.mode != "walk"
		if _game.muted and voice.playing:
			voice.stop()
		if _time[i] < 0. or _game.mode != "walk":
			continue
		var t := _time[i] + delta
		var strike: float = WINDUP[i]
		if _time[i] < strike and t >= strike and not _game.muted:
			voice.play()
		# Strike at the first extremum, then let the clapper rebound and
		# settle. The larger bell has a longer arm and slower period.
		var angle: float = THROW[i] * sin(t * PI / (2. * strike)) * exp(-maxf(0., t - strike) * 1.8)
		_time[i] = t if t < strike * 16. else -1.
		if _time[i] < 0.:
			angle = 0.
		_arms[i].rotation = (Vector3.RIGHT if i == 0 else Vector3.BACK) * angle


# Hum, split prime, minor third, fifth and nominal. The high partials die
# first. A slightly detuned second prime gives the decay a slow beat.
static func _tone(hum: float, duration: float) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var count := roundi(duration * RATE)
	pcm.resize(2 * count)
	for i in count:
		var t := float(i) / RATE
		var p := TAU * hum * t
		var decay := exp(-4.2 * t / duration)
		var body := .207 * sin(p) + .249 * sin(2. * p) + .114 * sin(2.009 * p)
		var chord := .133 * sin(2.377 * p) + .088 * sin(2.995 * p) + .122 * sin(4.013 * p)
		var strike := .09 * sin(5.406 * p) + .071 * sin(6.819 * p) + .047 * sin(9.57 * p)
		var sound := decay * (body + decay * chord + exp(-7. * t) * strike)
		sound *= (1. - exp(-580. * t)) * smoothstep(0., .15, duration - t)
		pcm.encode_s16(i * 2, roundi(sound * 28400.))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.data = pcm
	return sample

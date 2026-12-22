extends RefCounted
## Fit each prop once, in the coordinates of the right glove. Local Y runs
## along a handle, X runs toward the palm and +Z is the thumb side.
const FINISH := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D surface_map : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool painted;
uniform float rough = 0.65;
uniform float metal;
uniform vec4 glow : source_color = vec4(0.0);
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	POSITION.z = mix(POSITION.z,POSITION.w,.92);
}
void fragment() {
	vec3 dye = tint.rgb * texture(surface_map,UV).rgb;
	if (painted) { dye *= COLOR.rgb; }
	ALBEDO = dye;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow.rgb + dye * (0.12 + 0.23 * max(dot(NORMAL,normalize(vec3(-0.6,0.68,0.5))),0.0));
}
"""
# Sideways models in Blender/Items/items.py have their resting turn baked
# into their vertices. Undo that turn before measuring the grip.
const TURNS := {
	"Bottle":Vector2(PI*.5+.075,.23), "PaperCup":Vector2(PI*.5-.177,-.17),
	"Pipe":Vector2(PI*.5+.027,-.261), "SodaCan":Vector2(PI*.5-.014,.327),
	"Carton":Vector2(PI*.5,.133), "TinCan":Vector2(0.,.25),
	"Wrench":Vector2(0.,.55), "Pan":Vector2(0.,.331)
}
var _shader := Shader.new()
var _skins := {}
var _boxes := {}
var grasp := 0.
var cup := 1.
var upright := false


func _init() -> void:
	_shader.code = FINISH


func _finish(source: Material) -> Material:
	if _skins.has(source):
		return _skins[source]
	var skin := ShaderMaterial.new()
	if source is ShaderMaterial:
		# Sealed sacks already provide a view-model switch.
		skin = source.duplicate()
		skin.set_shader_parameter("held",true)
	else:
		skin.shader = _shader
		if source is BaseMaterial3D:
			skin.set_shader_parameter("tint",source.albedo_color)
			skin.set_shader_parameter("painted",source.vertex_color_use_as_albedo)
			skin.set_shader_parameter("rough",source.roughness)
			skin.set_shader_parameter("metal",source.metallic)
			if source.albedo_texture:
				skin.set_shader_parameter("surface_map",source.albedo_texture)
			if source.emission_enabled:
				skin.set_shader_parameter("glow",source.emission*source.emission_energy_multiplier)
	_skins[source] = skin
	return skin


func mount(prop: MeshInstance3D, fruit: bool, material: Material) -> void:
	if prop.ignore_occlusion_culling:
		return
	prop.ignore_occlusion_culling = true
	if fruit:
		prop.material_override = material
		return
	for i in prop.mesh.get_surface_count():
		prop.set_surface_override_material(i,_finish(prop.mesh.surface_get_material(i)))


func unmount(prop: MeshInstance3D) -> void:
	prop.ignore_occlusion_culling = false
	prop.material_override = null
	for i in prop.mesh.get_surface_count():
		prop.set_surface_override_material(i,null)


func _bounds(mesh: Mesh, rotation: Basis) -> AABB:
	if not _boxes.has(mesh):
		var box := AABB()
		for i in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			if i == 0:
				box.position = rotation*vertices[0]
			for vertex in vertices:
				box = box.expand(rotation*vertex)
		_boxes[mesh] = box
	return _boxes[mesh]


func fit(mesh: Mesh, kind: String) -> Transform3D:
	var box := mesh.get_aabb()
	var frame := Basis.IDENTITY
	var offset := Vector3.ZERO
	var factor := .086/maxf(.001,box.size[box.size.max_axis_index()])
	grasp = 0.
	cup = 1.
	upright = TURNS.has(kind) or kind in ["Candle","FlowerVase","IronStrap"]
	if upright:
		var tilt: Vector2 = TURNS.get(kind,Vector2.ZERO)
		frame = Basis(Vector3.BACK,tilt.x)*Basis(Vector3.UP,-tilt.y)
		if kind in ["Wrench","Pan"]:
			frame = Basis(Vector3.BACK,-PI*.5)*frame
		elif kind == "IronStrap":
			frame = Basis(Vector3.RIGHT,PI*.5)
		box = _bounds(mesh,frame)
		# Height in metres, contact measured from the heel, finger closure.
		var shape: Vector3 = {
			"Bottle": Vector3(.226,.36,.56), "Pipe": Vector3(.186,.44,.65),
			"Candle": Vector3(.172,.36,.78), "Wrench": Vector3(.317,.52,1.),
			"Pan": Vector3(.348,.19,1.), "IronStrap": Vector3(.224,.41,.94),
			"PaperCup": Vector3(.155,.32,.32), "SodaCan": Vector3(.128,.47,.37),
			"TinCan": Vector3(.124,.31,.30), "Carton": Vector3(.133,.38,.33),
			"FlowerVase": Vector3(.172,.38,.39)
		}[kind]
		factor = shape.x/maxf(box.size.y,.001)
		grasp = shape.z
		cup = 1.-grasp
		offset.y = shape.x*(.5-shape.y)-.018*grasp
		if kind == "TinCan":
			offset.z = -.021 # The folded lid extends beyond the rim.
		elif kind == "PaperCup":
			offset.x = .005 # Straw overhang.
	else:
		# Turn a broad face onto the upturned palm. Support thin objects
		# on the leather, closing the fingertips over the far edge.
		var thin := box.size.min_axis_index()
		if box.size[thin] < .56*box.size[box.size.max_axis_index()]:
			if thin == Vector3.AXIS_Y:
				frame = Basis(Vector3.BACK,PI*.5)
			elif thin == Vector3.AXIS_Z:
				frame = Basis(Vector3.UP,-PI*.5)
			if (frame*box.size).abs().z > (frame*box.size).abs().y:
				frame = Basis(Vector3.RIGHT,PI*.5)*frame
			box = Transform3D(frame,Vector3.ZERO)*box
			factor = minf(.144/maxf(.001,box.size.y),.079/maxf(.001,box.size.z))
			offset.x = .034-box.size.x*factor*.5
			offset.z = .002
			cup = .84
			grasp = .16
	return Transform3D(frame*factor,offset-box.get_center()*factor)

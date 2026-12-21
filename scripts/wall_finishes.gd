extends RefCounted
## Shared, tileable colour and relief for washed walls. The imported plaster
## stores damp in both maps. Start with fresh lime and a separate mineral grain.
const PIGMENTS := {
	"plaster": "f4e7cb", "limestone": "c9bda5", "ivory": "f8ebd2",
	"stone2": "afa596", "stone3": "d6cbb2",
}

var _maps := {}
var _materials := {}


func _grain(plaster: bool) -> Array:
	if _maps.has(plaster):
		return _maps[plaster]
	# Keep the trowelled lime fine and soft. Cut stone has deeper pores,
	# broader colour variation and a different repeat from the plaster.
	var noise := FastNoiseLite.new()
	noise.seed = 2718 if plaster else 6113
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = .022 if plaster else .012
	noise.fractal_octaves = 6 if plaster else 7
	noise.fractal_gain = .74 if plaster else .81
	var height := noise.get_seamless_image(512,512,false,false,.16)
	var pixels := height.get_data()
	var tones := PackedByteArray()
	for i in 256:
		var n := i / 255.0
		var shade := .78 + .28*n if plaster else .65 + .48*n
		shade -= (.06 if plaster else .14) * (1. - smoothstep(.12,.3,n))
		tones.append(clampi(roundi(255*shade),0,255))
	for i in pixels.size():
		pixels[i] = tones[pixels[i]]
	var color := Image.create_from_data(512,512,false,Image.FORMAT_L8,pixels)
	color.convert(Image.FORMAT_RGB8)
	color.generate_mipmaps()
	height.bump_map_to_normal_map(.85 if plaster else 1.5)
	height.generate_mipmaps(true)
	_maps[plaster] = [ImageTexture.create_from_image(color),ImageTexture.create_from_image(height)]
	return _maps[plaster]


func clean(original: BaseMaterial3D) -> BaseMaterial3D:
	# Upper walls share pigments with the nave, but use world triplanar
	# projection and instance tint. Keep each source's UVs and shading flags.
	if _materials.has(original):
		return _materials[original]
	var key := original.resource_name
	var finish := original.duplicate() as BaseMaterial3D
	finish.resource_name = key + " clean"
	if PIGMENTS.has(key):
		var maps := _grain(key == "plaster")
		finish.albedo_color = Color(PIGMENTS[key])
		finish.albedo_texture = maps[0]
		finish.normal_enabled = true
		finish.normal_texture = maps[1]
		finish.normal_scale = .38 if key == "plaster" else .53
		finish.roughness = clampf(original.roughness - .09,.36,.76)
	else:
		# Washing exposes the original grain and veining of polished
		# timber, marble and slate. Preserve their scale and direction.
		finish.albedo_color = original.albedo_color * Color(1.13,1.12,1.09)
		finish.normal_scale *= .68
		finish.roughness = maxf(.24,original.roughness - .12)
	_materials[original] = finish
	return finish

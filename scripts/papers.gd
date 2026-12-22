extends Node3D
## Collectible paper, independent of the scrap simulation and its economy.
## The pivot is the centre of a 22 × 28 cm sheet. Print faces local +Y and
## the top edge points toward -Z. For a wall facing +Z use [90, 0, 0].

const REACH := 2.5
const SEALED := ["dane_letter","lazarus","death_token","sanshi","fu_recipe","fu_prayer","michael","firepit","witch_jars"]
const WIDTH := .22
const HEIGHT := .28
const FONT := preload("res://assets/display.ttf")
const STOCK := "res://assets/folio_document.svg"
const POSTER := "res://assets/folio_flyer.svg"

var _game
var _pages: Dictionary[String, MeshInstance3D] = {}
var _mesh: ArrayMesh
var _faces: PackedVector3Array


func setup(game) -> void:
	_game = game
	name = "Papers"
	reset()


func reset() -> void:
	for page in _pages.values():
		page.free()
	_pages.clear()
	var archive = _game.book.archive
	for record: Dictionary in archive.records:
		if not record.has("placement") or archive.has(record.id):
			continue
		if not _mesh:
			_mesh = _sheet()
			_faces = _mesh.get_faces()
		var page := MeshInstance3D.new()
		page.mesh = _mesh
		page.material_override = _print_page(record)
		add_child(page)
		_pages[record.id] = page
		var p: Array = record.placement.position
		var r: Array = record.placement.get("rotation", [0, 0, 0])
		var angles := Vector3(r[0], r[1], r[2]) * (PI / 180.0)
		page.global_transform = Transform3D(Basis.from_euler(angles), Vector3(p[0], p[1], p[2]))
		if record.id.begins_with("nile_") or record.id in SEALED:
			_sign(page)
	refresh()


func refresh() -> void:
	var book = _game.book
	for id: String in book.nile.PAGES.values():
		if not _pages.has(id):
			continue
		var ready: bool = book.nile.covenant if id == "nile_cotton" else book.informed("cotton")
		_pages[id].visible = ready and not book.archive.has(id)


# A small gold seal and its floating glint distinguish the pages from litter.
func _sign(page: MeshInstance3D) -> void:
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color("b8803a")
	wax.emission_enabled = true
	wax.emission = Color("e7af55")
	wax.emission_energy_multiplier = .82
	for i in 2:
		var signet := MeshInstance3D.new()
		var gem := SphereMesh.new()
		gem.radial_segments = 8 if i == 0 else 4
		gem.rings = 1
		gem.radius = .023 if i == 0 else .028
		gem.height = .012 if i == 0 else .107
		gem.material = wax
		signet.mesh = gem
		signet.position = Vector3(0,.008,.084) if i == 0 else Vector3(0,.23,0)
		signet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		page.add_child(signet)


func take(id: String) -> void:
	if _pages.has(id):
		_pages[id].hide()


func focus() -> String:
	var eye: Camera3D = _game.eyes
	var closest := REACH
	var target := ""
	for id in _pages:
		var page := _pages[id]
		if not page.visible or page.global_position.distance_to(eye.global_position) > closest + .19:
			continue
		if id.begins_with("nile_") or id in SEALED:
			# The altar collision cap extends 57 mm above its ivory slab.
			var spot := page.global_position + Vector3.UP * (.105 if id == "nile_cotton" else .03)
			var offset := spot - eye.global_position
			var distance := offset.length()
			if distance <= closest and offset.dot(-eye.global_basis.z) > distance * .982 and _game._visible_from_here(spot):
				closest = distance
				target = id
				continue
		# Test the curled sheet itself so an edge-on page cannot steal E.
		var inverse := page.global_transform.inverse()
		var start := inverse * eye.global_position
		var ray := inverse.basis * -eye.global_basis.z
		if page.get_aabb().intersects_ray(start, ray) == null:
			continue
		for i in range(0, _faces.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(start, ray, _faces[i], _faces[i+1], _faces[i+2])
			if hit == null:
				continue
			var distance := start.distance_to(hit)
			if distance <= closest and _game._visible_from_here(page.to_global(hit)):
				closest = distance
				target = id
	return target


func _sheet() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLUMNS := 10
	const ROWS := 12
	for j in range(ROWS + 1):
		for i in range(COLUMNS + 1):
			var u := float(i) / COLUMNS
			var v := float(j) / ROWS
			var curl := maxf(0.0, (u + .8*v - 1.45) / .35)
			var y := .015 * curl * curl + .004 * pow(1.0-u, 5) * (1.0-v)
			y += .001 * pow(sin(2.0 * PI * u), 2) * v
			surface.set_uv(Vector2(u, v))
			surface.add_vertex(Vector3((u-.5) * WIDTH, y, (v-.5) * HEIGHT))
			if i < COLUMNS and j < ROWS:
				var a := j*(COLUMNS+1) + i
				var b := a + COLUMNS + 1
				for index in [a, a+1, b+1, a, b+1, b]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


# Bake the opening lines onto the stationery once. Godot shapes and wraps the
# text with the HUD's font. This avoids a live viewport for every page.
func _draw_block(image: Image, text: String, size: int, top: int, limit: int, centred: bool) -> int:
	var paragraph := TextParagraph.new()
	paragraph.width = 496
	paragraph.alignment = HORIZONTAL_ALIGNMENT_LEFT
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(text, FONT, size)
	var ts := TextServerManager.get_primary_interface()
	var scale := Vector2i(size, 0)
	var letters := {}
	for row in range(mini(limit, paragraph.get_line_count())):
		var h := ceili(paragraph.get_line_size(row).y)
		if top + h > 748:
			break
		var x := 330.0 - .5 * paragraph.get_line_width(row) if centred else 82.0
		var baseline := top + paragraph.get_line_ascent(row)
		for g in ts.shaped_text_get_glyphs(paragraph.get_line_rid(row)):
			var font: RID = g.font_rid
			var index: int = g.index
			if font.is_valid() and index > 0:
				if not letters.has(index):
					ts.font_render_glyph(font, scale, index)
					var slot := ts.font_get_glyph_texture_idx(font, scale, index)
					if slot >= 0:
						var uv := Rect2i(ts.font_get_glyph_uv_rect(font, scale, index))
						var ink := ts.font_get_texture_image(font, scale, slot).get_region(uv)
						ink.convert(Image.FORMAT_RGBA8)
						ink.adjust_bcs(.16, 1, 1)
						letters[index] = ink
				if letters.has(index):
					var glyph: Image = letters[index]
					var pos: Vector2 = Vector2(x, baseline) + g.offset + ts.font_get_glyph_offset(font, scale, index)
					image.blend_rect(glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), Vector2i(pos.round()))
			x += g.advance * g.repeat
		top += h
	return top


func _print_page(record: Dictionary) -> StandardMaterial3D:
	var flyer: bool = record.kind == "flyer"
	var blank: Texture2D = load(POSTER if flyer else STOCK)
	var paper := blank.get_image()
	if paper.is_compressed():
		paper.decompress()
	paper.convert(Image.FORMAT_RGBA8)
	var cursor := _draw_block(paper, record.title.left(128), 40 if flyer else 31, 102, 2, true)
	var details := "     ".join([record.byline, record.date]).strip_edges()
	if not details.is_empty():
		cursor = _draw_block(paper, details.left(100), 16, cursor+8, 1, true)
	_draw_block(paper, record.body.left(1800), 24 if flyer else 16, cursor+28, 30, flyer)
	paper.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(paper)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = .5
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .91
	return material

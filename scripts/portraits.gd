extends RefCounted
## Orthographic studies of the actual meshes. Rank-specific views share a
## transparent sheet, so no 3D cameras or lights have to run behind the UI.
const SHEET := preload("res://assets/portraits.webp")
const REPRESENTATIVE := {
	"sort":"CopperCoil", "hold":"warden", "keyring":"key",
	"scrap":"Gear", "trash":"TrashBag"
}
var cells := {}


func _init() -> void:
	var names: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/portraits.json"))
	var cell := SHEET.get_size() / Vector2(9,8)
	for index in names.size():
		cells[names[index]] = Rect2(Vector2(index % 9, floori(index / 9.0)) * cell, cell)


func resolve(id: String, levels: Array) -> String:
	if id == "broom" or id == "bag":
		return id + str(maxi(1, levels[0 if id == "broom" else 1]))
	return REPRESENTATIVE.get(id, id)


func draw(canvas: Control, id: String, at: Vector2, diameter: float, faded := false) -> void:
	var rect := Rect2((at - Vector2.ONE * diameter * .5).round(), Vector2.ONE * diameter)
	var src: Rect2 = cells[id]
	canvas.draw_texture_rect_region(SHEET, Rect2(rect.position + Vector2(1,2),rect.size), src, Color("050608bd"))
	var tint := Color("d4d8dcf4") if faded else Color.WHITE
	if id in ["Candle","Stubs"]:
		tint *= Color("4c5266")
	canvas.draw_texture_rect_region(SHEET, rect, src, tint)

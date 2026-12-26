extends BaseButton
## Bouton d’atelier, échantillon de peinture ou vignette issue du modèle Blender.
const Pixel := preload("res://ui/pixel.gd")
const ICONS := [preload("res://ui/hangar/paint.svg"), preload("res://ui/hangar/wheel.svg"),
	preload("res://ui/hangar/sticker.svg")]
const CATEGORIES := ["Peinture", "Roues", "Autocollants"]
const GOLD := Color("ffd16b")
const CREAM := Color("fff3dc")
const MINT := Color("8bebcc")
const INK := Color("162e3e")
const SURFACE := Color("1a3043f7")
const EDGE := Color("537c84")
enum Kind { ACTION, BACK, SWATCH, MODEL, HOOK, ARROW }

var kind: Kind
var index: int
var pigment: Color
var thumbnail: Texture2D
var chosen := false:
	set(value):
		chosen = value
		queue_redraw()


func _init(type: Kind, number: int) -> void:
	kind = type
	index = number
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		event.connect(queue_redraw)


static func frame(fill: Color, edge: Color, radius: int, border := 2) -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color = fill
	surface.set_corner_radius_all(radius)
	surface.border_color = edge
	surface.set_border_width_all(border)
	return surface


func _arrow(center: Vector2, direction: int, tint: Color, stem := true) -> void:
	var tip := center + Vector2(11 * direction if stem else 5 * direction, 0)
	draw_polyline(PackedVector2Array([tip + Vector2(-11 * direction, -11), tip,
		tip + Vector2(-11 * direction, 11)]), tint, 3.6, true)
	if stem:
		draw_line(center - Vector2(direction * 13, 0), tip, tint, 3.6, true)


func _draw() -> void:
	var hot := not disabled and (is_hovered() or has_focus())
	var rect := Rect2(Vector2.ZERO, size)
	var center := rect.get_center()
	var empty := Color.TRANSPARENT
	var highlight := GOLD if hot else MINT
	match kind:
		Kind.ACTION:
			var face := (GOLD if hot else SURFACE) if not disabled else Color("243447e3")
			var ink := (INK if hot else CREAM) if not disabled else Color("adbecb")
			var accent := (INK if hot else MINT) if not disabled else Color("8aa2aa")
			draw_style_box(frame(face, CREAM if hot else EDGE, 17, 3), rect)
			draw_texture_rect(ICONS[index], Rect2(26, center.y - 20, 40, 40), false, accent)
			draw_string(Pixel.font(700), Vector2(87, center.y + 9), CATEGORIES[index],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
			if not disabled:
				_arrow(Vector2(size.x - 35, center.y), 1, accent)
		Kind.BACK:
			if hot:
				draw_style_box(frame(SURFACE, GOLD, 15), rect)
			_arrow(Vector2(39, center.y), -1, GOLD)
			var pos := Vector2(82, center.y + 8)
			draw_string_outline(Pixel.font(700), pos, "Retour", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, INK)
			draw_string(Pixel.font(700), pos, "Retour", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CREAM)
		Kind.SWATCH:
			draw_style_box(frame(pigment, pigment.lightened(.18), 12), rect)
			var shade := Color(0, 0, 0, .13)
			draw_line(Vector2(10, size.y - 5), size - Vector2(10, 5), shade, 3, true)
			if chosen:
				var color := CREAM if pigment.get_luminance() < .61 else INK
				draw_polyline(PackedVector2Array([center + Vector2(-10, 0), center + Vector2(-3, 7),
					center + Vector2(11, -8)]), color, 5, true)
		Kind.MODEL:
			draw_style_box(frame(Color("466374") if hot or chosen else Color("2c455a"), EDGE, 11, 1), rect)
			var extent := thumbnail.get_size()
			extent *= minf((size.x - 10) / extent.x, (size.y - 8) / extent.y)
			draw_texture_rect(thumbnail, Rect2(center - extent * .5, extent), false)
		Kind.ARROW:
			if hot:
				draw_style_box(frame(Color("314b59"), GOLD, 10), rect)
			_arrow(center, index, CREAM if hot else GOLD, false)
	if kind in [Kind.MODEL, Kind.SWATCH, Kind.HOOK] and (chosen or hot):
		var pad := -3 if kind == Kind.HOOK else 4
		draw_style_box(frame(empty, highlight, 13, 3), rect.grow(pad))

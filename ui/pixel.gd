extends RefCounted
## Palette des panneaux et du HUD. Les boutons animent une variation locale de Quicksand.

const ButtonWeight := preload("res://ui/button_weight.gd")
const FACE := preload("res://assets/Quicksand.ttf")
const INK := Color("390d2a")
const PAPER := Color("fff3d4")
const MINT := Color("89ed9b")
const GOLD := Color("ffdb38")
const RED := Color("ff7980")
const LILAC := Color("d7b8ff")
const BLUE := Color("92e7ff")
const MUTED := Color("cdc3d6")
const WHITE := Color("fffbea")
const PLUM := Color("24182e")
const UI_SCALE := 0.8
const FILL := {
	"gold": GOLD, "cream": PAPER, "mint": MINT, "coral": RED, "off": Color("66556e"),
	"dark": Color("43334f"), "blue": BLUE, "solo": Color("de5100"), "coop": Color("00b2e8"),
	"panel": Color(PLUM, 0.94),
}

static var _faces := {700: preload("res://ui/quicksand_bold.tres")}
static var _boxes := {}


## Appliquer une seule fois à chaque groupe d’interface, indépendamment de la caméra.
static func fit(area: Vector2, reference := Vector2(1280, 720)) -> float:
	return UI_SCALE * minf(area.x / reference.x, area.y / reference.y)


static func font(weight: int = 600) -> Font:
	if not _faces.has(weight):
		var face := FontVariation.new()
		face.base_font = FACE
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		face.variation_opentype = {tag: weight}
		_faces[weight] = face
	return _faces[weight]


static func font_size(px: int) -> int:
	# Les maquettes utilisent la grille condensée de la première version du jeu.
	return maxi(12, roundi(px * 0.8))


static func button_font(b: Control) -> ButtonWeight:
	if b.has_meta(ButtonWeight.KEY):
		return b.get_meta(ButtonWeight.KEY)
	var face := ButtonWeight.new()
	face.attach(b, FACE)
	return face


static func button_label(b: Button, caption: Label) -> void:
	caption.add_theme_font_override("font", button_font(b))


static func box(kind: String, state := "normal", margin := 10) -> StyleBoxFlat:
	var key := kind + "/" + state + "/" + str(margin)
	if _boxes.has(key):
		return _boxes[key]
	var style := StyleBoxFlat.new()
	var fill: Color = FILL.get(kind, PAPER)
	if state.contains("pressed"):
		fill = fill.lerp(INK, 0.12)
	elif state.contains("hover"):
		fill = fill.darkened(0.09) if kind in ["solo", "coop"] else fill.lerp(WHITE, 0.25)
	style.bg_color = fill
	style.set_corner_radius_all(16 if kind == "panel" else 12)
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	style.content_margin_left = margin
	style.content_margin_right = margin
	if kind == "focus":
		style.draw_center = false
		style.set_expand_margin_all(4)
		style.set_corner_radius_all(16)
		style.set_border_width_all(3)
		style.border_color = WHITE
	elif kind != "panel":
		style.set_border_width_all(1)
		style.border_color = Color(PAPER, 0.26) if kind == "dark" else Color(INK, 0.20)
	_boxes[key] = style
	return style


static func button(b: Button, kind: String = "cream", size: int = 24, margin := 10) -> void:
	var color := PAPER if kind in ["panel", "dark"] else INK
	if kind in ["solo", "coop"]:
		color = Color.WHITE
	b.add_theme_font_override("font", button_font(b))
	b.add_theme_font_size_override("font_size", font_size(size))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, box("off" if state == "disabled" else kind, state, margin))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(item, color)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_constant_override("outline_size", 2 if kind == "coop" else 0)
	if kind == "coop":
		b.add_theme_color_override("font_outline_color", Color("005577bf"))
	b.add_theme_stylebox_override("focus", box("focus"))


static func label(l: Label, size: int, weight := 600, color := PAPER, outline := 0) -> void:
	l.add_theme_font_override("font", font(weight))
	l.add_theme_font_size_override("font_size", font_size(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(PLUM, 0.88))
	l.add_theme_constant_override("outline_size", roundi(outline * 0.4))
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)


static func install(theme: Theme) -> void:
	if theme.default_font == font(500):
		return
	theme.default_font = font(500)
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_outline_color", "Label", INK)
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", Color("785169"))
	theme.set_color("caret_color", "LineEdit", INK)
	theme.set_stylebox("normal", "LineEdit", box("cream"))
	theme.set_stylebox("focus", "LineEdit", box("focus"))
	theme.set_stylebox("panel", "PanelContainer", box("panel"))
	theme.set_stylebox("panel", "PopupMenu", box("panel"))
	theme.set_stylebox("hover", "PopupMenu", box("gold"))
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_hover_color", "PopupMenu", INK)
	theme.set_stylebox("panel", "TooltipPanel", box("panel"))
	theme.set_color("font_color", "TooltipLabel", PAPER)

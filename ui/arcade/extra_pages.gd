extends RefCounted
## Composition des pages annexes. Les contrôles et les signaux restent ceux de la scène.

const Pixel := preload("res://ui/pixel.gd")
const ICONS := preload("res://ui/cockpit/visor.svg")
const MARKS := {
	&"CreditsPanel": 2, &"ScoresPanel": 4, &"RunSaves": 10, &"Guide": 11,
	&"SettingsPanel": 12, &"UpdatePanel": 13, &"BenchmarkPanel": 14,
}
const INK := Color("501f36")
const TEAL := Color("007979")
const GOLD := Color("ffbd34")
const CREAM := Color("ffefce")
const RADIUS := 13
const FOCUS_MARGIN := 4
const TIPS := [
	[preload("res://assets/pickups/shield.webp"), "Va le plus loin possible",
		"Avec le guidage, le bus suit les virages. Déplace-toi à gauche ou à droite pour éviter les obstacles et garder tes trois cœurs."],
	[preload("res://assets/pickups/spring.webp"), "Multiplie tes points",
		"En vol, braque pour faire un tonneau. Accélère ou ralentis pour un salto. Utilise le drift pour faire un 360°."],
	[preload("res://assets/pickups/repair.webp"), "Récupère tes cœurs",
		"Freine à l’approche d’un arrêt pour te garer. Quand les passagers montent, tu récupères tes trois cœurs."],
]


# Les tailles suivent le repère du papier, sans la réduction propre au HUD.
static func label(control: Label, px: int, weight := 600, color := INK) -> void:
	control.add_theme_font_override("font", Pixel.font(weight))
	control.add_theme_font_size_override("font_size", px)
	control.add_theme_color_override("font_color", color)
	control.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	control.add_theme_constant_override("outline_size", 0)
	control.add_theme_stylebox_override("normal", StyleBoxEmpty.new())


static func box(fill: Color, radius := RADIUS) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	return style


static func focus() -> StyleBoxFlat:
	var style := box(Color.TRANSPARENT, RADIUS + FOCUS_MARGIN)
	style.draw_center = false
	style.border_color = TEAL
	style.set_border_width_all(3)
	style.set_expand_margin_all(FOCUS_MARGIN)
	return style


static func button(control: Button, primary := false, px := 24) -> void:
	control.add_theme_font_override("font", Pixel.button_font(control))
	control.add_theme_font_size_override("font_size", px)
	control.add_theme_constant_override("outline_size", 0)
	var base := GOLD if primary else CREAM
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fill := base
		if state.contains("pressed"):
			fill = base.lerp(INK, .12)
		elif state == "hover":
			fill = base.lerp(Color.WHITE if primary else GOLD, .32)
		elif state == "disabled":
			fill = Color(CREAM, .56)
		var style := box(fill)
		style.set_content_margin_all(7)
		style.set_border_width_all(1)
		style.border_width_bottom = 1 if state.contains("pressed") else 3
		style.border_color = Color(INK, .27)
		control.add_theme_stylebox_override(state, style)
	control.add_theme_stylebox_override("focus", focus())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(key, INK)
	control.add_theme_color_override("font_disabled_color", Color(INK, .65))


static func rule() -> HSeparator:
	var line := HSeparator.new()
	line.add_theme_constant_override("separation", 2)
	var stroke := box(Color(TEAL, .34), 1)
	stroke.set_content_margin_all(1)
	line.add_theme_stylebox_override("separator", stroke)
	return line


static func mark(page: StringName) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = ICONS
	var unit := ICONS.get_height()
	icon.region = Rect2(MARKS.get(page, 1) * unit, 0, unit, unit)
	return icon


func setup(menu: Control) -> void:
	_guide(menu.get_node("%Guide"))
	_credits(menu.get_node("%CreditsPanel"))
	_level(menu.get_node("%CompletedLaps"))


func _guide(guide: VBoxContainer) -> void:
	var blocks := guide.get_children()
	for i in TIPS.size():
		if i > 0:
			guide.add_child(rule())
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 22)
		guide.add_child(row)
		var icon := TextureRect.new()
		icon.texture_filter = Control.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.texture = TIPS[i][0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.x = 110
		row.add_child(icon)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_theme_constant_override("separation", 2)
		row.add_child(copy)
		var heading: Label = blocks[i * 2]
		heading.reparent(copy, false)
		heading.text = TIPS[i][1]
		label(heading, 28, 700, TEAL)
		var text: Label = blocks[i * 2 + 1]
		text.reparent(copy, false)
		text.text = TIPS[i][2]
		label(text, 22)
	var keys: Button = guide.get_node("%SeeKeys")
	guide.move_child(keys, -1)
	keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keys.custom_minimum_size = Vector2(358, 56)
	button(keys, true)


func _credits(panel: VBoxContainer) -> void:
	var split: HBoxContainer = panel.get_node("Feature")
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 34)
	var ticket: PanelContainer = split.get_node("Ticket")
	ticket.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var intro := VBoxContainer.new()
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_theme_constant_override("separation", 18)
	ticket.add_child(intro)
	var by := Label.new()
	by.text = "Un jeu de"
	by.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(by, 25)
	intro.add_child(by)
	var author: Label = panel.get_node("%CreditsAuthor")
	author.reparent(intro, false)
	author.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(author, 49, 700, TEAL)
	var trailer: Button = panel.get_node("%TrailerButton")
	trailer.reparent(intro, false)
	trailer.custom_minimum_size = Vector2(396, 58)
	trailer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var fallback := trailer.get_theme_font("font").fallbacks
	button(trailer, true, 23)
	if not fallback.is_empty():
		Pixel.button_font(trailer).fallbacks = fallback

	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 11)
	split.add_child(contents)
	var header: HBoxContainer = panel.get_node("LicensesHeader")
	header.reparent(contents, false)
	header.add_theme_constant_override("separation", 10)
	var heading: Label = header.get_node("Licenses")
	heading.text = "Ressources et licences"
	label(heading, 26, 700, TEAL)
	var emoji := SystemFont.new()
	emoji.font_names = PackedStringArray(["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"])
	var unicorn: Button = panel.get_node("%LevelTest")
	unicorn.text = "🦄"
	unicorn.accessibility_name = "Level Test"
	for entry: Button in [panel.get_node("%BossDebug"), panel.get_node("%GiantDebug"), unicorn]:
		button(entry)
		entry.custom_minimum_size = Vector2(52, 48)
		entry.add_theme_font_override("font", emoji)
		entry.tooltip_text = entry.accessibility_name
	contents.add_child(rule())
	var licenses: TextEdit = panel.get_node("%CreditsText")
	licenses.reparent(contents, false)
	licenses.add_theme_font_override("font", Pixel.font(500))
	licenses.add_theme_font_size_override("font_size", 19)
	licenses.add_theme_stylebox_override("read_only", StyleBoxEmpty.new())
	licenses.add_theme_stylebox_override("focus", focus())
	licenses.add_theme_color_override("font_readonly_color", INK)
	licenses.add_theme_color_override("font_color", INK)
	licenses.add_theme_color_override("selection_color", Color(GOLD, .64))
	licenses.add_theme_color_override("font_selected_color", INK)


func _level(field: SpinBox) -> void:
	var form: VBoxContainer = field.get_parent()
	form.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.alignment = BoxContainer.ALIGNMENT_CENTER
	form.add_theme_constant_override("separation", 22)
	var heading: Label = form.get_node("CompletedLapsLabel")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(heading, 26)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	form.add_child(row)
	form.move_child(row, field.get_index())
	field.reparent(row, false)
	field.custom_minimum_size = Vector2(196, 74)
	var edit := field.get_line_edit()
	edit.add_theme_font_size_override("font_size", 42)
	edit.add_theme_font_override("font", Pixel.font(700))
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("caret_color", INK)
	edit.add_theme_stylebox_override("normal", box(CREAM))
	edit.add_theme_stylebox_override("focus", focus())
	for step in [-1, 1]:
		var arrow := Button.new()
		arrow.custom_minimum_size.x = 76
		arrow.text = "<" if step < 0 else ">"
		arrow.accessibility_name = "Un tour de moins" if step < 0 else "Un tour de plus"
		button(arrow, false, 36)
		arrow.pressed.connect(func():
			field.apply()
			field.value += step
		)
		row.add_child(arrow)
		if step < 0:
			row.move_child(arrow, 0)
	var preview: Label = form.get_node("%LevelTestPreview")
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(preview, 34, 700, TEAL)
	var start: Button = form.get_node("%LevelTestStart")
	start.icon = null
	start.custom_minimum_size = Vector2(380, 60)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button(start, true, 25)

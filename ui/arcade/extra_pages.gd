extends RefCounted
## Composition des pages annexes. Les contrôles et les signaux restent ceux de la scène.

const Pixel := preload("res://ui/pixel.gd")
const CARDS := [
	[preload("res://assets/pickups/shield.webp"), Pixel.BLUE, "Va le plus loin possible",
		"Avec le guidage, le bus suit les virages. Évite les obstacles en allant à gauche ou à droite pour garder tes trois cœurs."],
	[preload("res://assets/pickups/spring.webp"), Pixel.GOLD, "Multiplie tes points",
		"En vol, braque pour un tonneau. Accélère ou ralentis pour un salto. Utilise le drift pour faire un 360°."],
	[preload("res://assets/pickups/repair.webp"), Pixel.MINT, "Récupère tes cœurs",
		"À l’approche d’un arrêt, freine pour te garer. Les passagers montent et tu récupères tes trois cœurs."],
]


func setup(menu: Control) -> void:
	_guide(menu.get_node("%Guide"))
	_credits(menu.get_node("%CreditsPanel"))
	_level(menu.get_node("%CompletedLaps"))


func _guide(guide: VBoxContainer) -> void:
	var blocks := guide.get_children()
	for i in CARDS.size():
		var card := PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Pixel.box("panel"))
		guide.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		card.add_child(row)
		var icon := TextureRect.new()
		icon.texture = CARDS[i][0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.x = 132
		row.add_child(icon)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_theme_constant_override("separation", 1)
		row.add_child(copy)
		var heading: Label = blocks[i * 2]
		heading.reparent(copy, false)
		heading.text = CARDS[i][2]
		Pixel.label(heading, 32, 700, CARDS[i][1])
		var text: Label = blocks[i * 2 + 1]
		text.reparent(copy, false)
		text.text = CARDS[i][3]
		Pixel.label(text, 24, 500)
	var keys: Button = guide.get_node("%SeeKeys")
	guide.move_child(keys, -1)
	keys.size_flags_horizontal = Control.SIZE_SHRINK_END
	keys.custom_minimum_size = Vector2(384, 58)
	Pixel.button(keys, "gold", 28)


func _credits(panel: VBoxContainer) -> void:
	var split: HBoxContainer = panel.get_node("Feature")
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 34)
	var ticket: PanelContainer = split.get_node("Ticket")
	ticket.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ticket.size_flags_stretch_ratio = 0.72
	var intro := VBoxContainer.new()
	intro.add_theme_constant_override("separation", 16)
	ticket.add_child(intro)
	var by := Label.new()
	by.text = "Un jeu de"
	Pixel.label(by, 29, 500, Pixel.PAPER, 7)
	intro.add_child(by)
	var author: Label = panel.get_node("%CreditsAuthor")
	author.reparent(intro, false)
	Pixel.label(author, 51, 700, Pixel.MINT, 8)
	var trailer: Button = panel.get_node("%TrailerButton")
	trailer.reparent(intro, false)
	trailer.custom_minimum_size = Vector2(412, 62)
	trailer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var fallback := trailer.get_theme_font("font").fallbacks
	Pixel.button(trailer, "gold", 25)
	if not fallback.is_empty():
		var face := FontVariation.new()
		face.base_font = Pixel.font(700)
		face.fallbacks = fallback
		trailer.add_theme_font_override("font", face)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Pixel.box("panel").duplicate() as StyleBox
	bg.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", bg)
	split.add_child(card)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	card.add_child(contents)
	var header: HBoxContainer = panel.get_node("LicensesHeader")
	header.reparent(contents, false)
	var heading: Label = header.get_node("Licenses")
	heading.text = "Ressources et licences"
	Pixel.label(heading, 30, 700)
	var emoji := SystemFont.new()
	emoji.font_names = PackedStringArray(["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"])
	var unicorn: Button = panel.get_node("%LevelTest")
	unicorn.text = "🦄"
	unicorn.accessibility_name = "Level Test"
	for button: Button in [panel.get_node("%BossDebug"), panel.get_node("%GiantDebug"), unicorn]:
		Pixel.button(button, "cream", 30)
		button.custom_minimum_size = Vector2(56, 54)
		button.add_theme_font_override("font", emoji)
		button.tooltip_text = button.accessibility_name
	contents.add_child(HSeparator.new())
	var licenses: TextEdit = panel.get_node("%CreditsText")
	licenses.reparent(contents, false)
	licenses.add_theme_font_override("font", Pixel.font(500))
	licenses.add_theme_font_size_override("font_size", 21)
	licenses.add_theme_stylebox_override("read_only", StyleBoxEmpty.new())
	licenses.add_theme_stylebox_override("focus", Pixel.box("focus"))
	licenses.add_theme_color_override("font_readonly_color", Pixel.PAPER)


func _level(field: SpinBox) -> void:
	var form: VBoxContainer = field.get_parent()
	form.get_parent().add_theme_constant_override("margin_top", 58)
	form.add_theme_constant_override("separation", 24)
	Pixel.label(form.get_node("CompletedLapsLabel"), 32, 600, Pixel.PAPER, 7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	form.add_child(row)
	form.move_child(row, field.get_index())
	field.reparent(row, false)
	field.custom_minimum_size = Vector2(196, 74)
	field.get_line_edit().add_theme_font_size_override("font_size", 44)
	field.get_line_edit().add_theme_font_override("font", Pixel.font(700))
	for step in [-1, 1]:
		var button := Button.new()
		button.custom_minimum_size.x = 80
		button.text = "<" if step < 0 else ">"
		button.accessibility_name = "Un tour de moins" if step < 0 else "Un tour de plus"
		Pixel.button(button, "cream", 40)
		button.pressed.connect(func():
			field.apply()
			field.value += step
		)
		row.add_child(button)
		if step < 0:
			row.move_child(button, 0)
	Pixel.label(form.get_node("%LevelTestPreview"), 38, 700, Pixel.MINT, 7)
	var start: Button = form.get_node("%LevelTestStart")
	start.icon = null
	start.custom_minimum_size = Vector2(380, 62)
	Pixel.button(start, "gold", 29)

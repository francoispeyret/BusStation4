extends Button
## Guidage de la trajectoire, avec un interrupteur au garage et sur les deux fiches du salon coop.

const Pixel := preload("res://ui/pixel.gd")
const CHECKED := preload("res://ui/icons/guidance-check-on.svg")
const EMPTY := preload("res://ui/icons/guidance-check-off.svg")
const ON := preload("res://ui/icons/guidance-on.svg")
const OFF := preload("res://ui/icons/guidance-off.svg")
const HELP := "Le bus suit les virages. Dirige-le à gauche ou à droite pour éviter les obstacles."

var player := -1


func _ready() -> void:
	theme_type_variation = &"Guidance"
	toggle_mode = true
	if player < 0:
		Pixel.button(self, "cream", 23)
		icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		# L’alignement bas du bouton natif réserve aussi la hauteur de l’icône au-dessus du texte.
		var title := Label.new()
		title.text = "Guidage"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = MOUSE_FILTER_IGNORE
		Pixel.label(title, 23, 600, Pixel.INK)
		Pixel.button_label(self, title)
		add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		title.offset_top = 6
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var skin := Pixel.box("cream", state).duplicate() as StyleBox
			skin.content_margin_bottom = 10
			add_theme_stylebox_override(state, skin)
	else:
		Pixel.button(self, "dark", 21)
		add_theme_color_override("font_pressed_color", Pixel.MINT)
		add_theme_color_override("font_hover_pressed_color", Pixel.MINT)
		add_theme_constant_override("h_separation", 6)
		text = "Guidage"
	accessibility_description = HELP if player >= 0 else HELP + "\nEn solo, le score reste local avec le guidage."
	toggled.connect(sync)
	sync(button_pressed)


func sync(enabled: bool) -> void:
	set_pressed_no_signal(enabled)
	var indicator := ON if enabled else OFF
	if player >= 0:
		indicator = CHECKED if enabled else EMPTY
	if icon == indicator:
		return
	icon = indicator
	accessibility_name = "Guidage activé" if enabled else "Guidage désactivé"
	if player >= 0:
		accessibility_name += " · Joueur %d" % (player + 1)
	tooltip_text = accessibility_name + "\n" + accessibility_description
	# L’état du joueur distant reste lisible même si son bouton est en lecture seule.
	add_theme_stylebox_override("disabled", get_theme_stylebox("pressed" if enabled else "normal"))
	add_theme_color_override("font_disabled_color", get_theme_color("font_pressed_color" if enabled else "font_color"))

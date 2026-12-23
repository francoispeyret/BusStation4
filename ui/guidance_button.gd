extends Button
## La même antenne au garage et sur les deux fiches du salon coop.

const ON := preload("res://ui/icons/guidance-on.svg")
const OFF := preload("res://ui/icons/guidance-off.svg")
const HELP := "Le bus suit les virages. Dirige-le à gauche ou à droite pour éviter les obstacles."

var player := -1


func _ready() -> void:
	theme_type_variation = &"Guidance"
	toggle_mode = true
	text = "Guidage"
	accessibility_description = HELP if player >= 0 else HELP + "\nEn solo, le score reste local avec le guidage."
	toggled.connect(sync)
	sync(button_pressed)


func sync(enabled: bool) -> void:
	set_pressed_no_signal(enabled)
	var antenna := ON if enabled else OFF
	if icon == antenna:
		return
	icon = antenna
	accessibility_name = "Guidage activé" if enabled else "Guidage désactivé"
	if player >= 0:
		accessibility_name += " · Joueur %d" % (player + 1)
	tooltip_text = accessibility_name + "\n" + accessibility_description
	# L’état du joueur distant reste lisible même si son bouton est en lecture seule.
	add_theme_stylebox_override("disabled", get_theme_stylebox("pressed" if enabled else "normal"))
	add_theme_color_override("font_disabled_color", get_theme_color("font_pressed_color" if enabled else "font_color"))

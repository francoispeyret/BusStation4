extends "res://ui/garage_panel.gd"
## La fosse présente le nouveau solde avant toute modification du profil.

const EXTENT := Vector2(586, 568)

var _profile: Node
var _title: Label
var _detail: Label
var _values: Array[Label] = []
var _cancel: Button
var _confirm: Button


func _ready() -> void:
	_setup_frame(EXTENT, "Fermer la fenêtre des talents")
	var heading := _label(self, Rect2(0, 0, 586, 56), 45, PALE, true, 9)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.text = "Fosse d’entretien"
	_title = _label(self, Rect2(0, 74, 586, 56), 38, PALE, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in 3:
		var x := i * 213
		var number := _label(self, Rect2(x, 152, 160, 88), 70, [PALE, GOLD, MINT][i], true, 10)
		_values.append(number)
		var caption := _label(self, Rect2(x, 240, 160, 36), 22, PALE)
		caption.text = ["Solde initial", "Récupérés", "Nouveau solde"][i]
	_label(self, Rect2(165, 165, 42, 60), 44, PALE, true).text = "+"
	_label(self, Rect2(378, 165, 42, 60), 44, PALE, true).text = "="
	_detail = _label(self, Rect2(0, 308, 586, 116), 24, PALE)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_cancel = Button.new()
	_cancel.name = "Cancel"
	_cancel.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_cancel.pressed.connect(dismissed.emit)
	add_child(_cancel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.position = Vector2(192, 484)
	_confirm.size = Vector2(394, 63)
	Pixel.button(_confirm, "gold", 26)
	_confirm.pressed.connect(_reset)
	add_child(_confirm)
	_close.focus_neighbor_bottom = _close.get_path_to(_cancel)
	for button in [_cancel, _confirm]:
		button.focus_neighbor_top = button.get_path_to(_close)
	_confirm.focus_neighbor_left = _confirm.get_path_to(_cancel)


func open(profile: Node) -> void:
	_profile = profile
	show()
	_refresh()
	_cancel.grab_focus()


func _refresh(receipt := false) -> void:
	var points: int = _profile.talent_points if _profile else 0
	var refund: int = _profile.talent_refund if _profile else 0
	_title.text = "Réinitialiser les talents ?"
	_title.add_theme_color_override("font_color", MINT if receipt else PALE)
	if not receipt:
		_values[0].text = str(points)
		_values[1].text = str(refund)
	_values[2].text = str(points + refund)
	_confirm.visible = refund > 0
	_cancel.position = Vector2(0, 484)
	_cancel.size = Vector2(172 if refund else 586, 63)
	Pixel.button(_cancel, "cream" if refund else "gold", 26)
	_cancel.text = "Annuler" if refund else "Retour au garage"
	_cancel.focus_neighbor_right = _cancel.get_path_to(_confirm) if refund else NodePath()
	_confirm.text = "Récupérer 1 point" if refund == 1 else "Récupérer %d points" % refund
	_detail.add_theme_color_override("font_color", PALE)
	_detail.text = "Tous les talents reviendront au rang zéro.\nTu garderas tes objectifs et tes sauvegardes."
	if not refund:
		_detail.text = "Aucun point à récupérer pour le moment."


func _reset() -> void:
	if not _profile or not _confirm.visible:
		return
	var success: bool = _profile.reset_talents()
	_refresh(success)
	_cancel.grab_focus()
	if success:
		_title.text = "Talents réinitialisés"
		_detail.text = "Tous tes points sont disponibles.\nRépartis-les dans les quatre branches du garage."
		_detail.add_theme_color_override("font_color", MINT)
	else:
		_detail.text = "Réinitialisation impossible. Vérifie ton solde et ta sauvegarde avant de réessayer."
		_detail.add_theme_color_override("font_color", GOLD)


func _draw() -> void:
	draw_style_box(Pixel.box("panel"), Rect2(Vector2.ZERO, size).grow(18))

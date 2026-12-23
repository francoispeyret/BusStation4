extends "res://ui/garage_panel.gd"
## La fosse présente le nouveau solde avant toute modification du profil.

const TreePanel := preload("res://ui/talent_tree.gd")
const EXTENT := Vector2(504, 352)

var _profile: Node
var _title: Label
var _detail: Label
var _values: Array[Label] = []
var _cancel: Button
var _confirm: Button
var _star := TreePanel.icon(TreePanel.STAR_ICON)


func _ready() -> void:
	_setup_frame(EXTENT, "Fermer la fenêtre des talents")
	var heading := _label(self, Rect2(26, 16, 300, 22), 14, GOLD, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.text = "FOSSE D’ENTRETIEN"
	_title = _label(self, Rect2(24, 37, 404, 40), 26, PALE, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in 3:
		var x := 24 + i * 156
		var number := _label(self, Rect2(x, 100, 144, 43), 31, [PALE, GOLD, MINT][i], true)
		_values.append(number)
		var caption := _label(self, Rect2(x, 143, 144, 22), 15, COOL)
		caption.text = ["Solde initial", "Remboursés", "Nouveau solde"][i]
	_label(self, Rect2(156, 108, 36, 36), 23, COOL, true).text = "+"
	_label(self, Rect2(312, 108, 36, 36), 23, COOL, true).text = "="
	_detail = _label(self, Rect2(32, 180, 440, 82), 18, PALE)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_cancel = Button.new()
	_cancel.name = "Cancel"
	_cancel.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_cancel.pressed.connect(dismissed.emit)
	add_child(_cancel)
	_confirm = Button.new()
	_confirm.name = "Confirm"
	_confirm.position = Vector2(188, 274)
	_confirm.size = Vector2(292, 52)
	TreePanel.style_action(_confirm)
	_confirm.pressed.connect(_reset)
	add_child(_confirm)
	_fit_focus(_confirm)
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
	_title.text = "Réinitialiser les talents"
	if not receipt:
		_values[0].text = str(points)
		_values[1].text = str(refund)
	_values[2].text = str(points + refund)
	_confirm.visible = refund > 0
	_cancel.position = Vector2(24, 274)
	_cancel.size = Vector2(148 if refund else 456, 52)
	_cancel.text = "Annuler" if refund else "Retour au garage"
	_cancel.focus_neighbor_right = _cancel.get_path_to(_confirm) if refund else NodePath()
	_confirm.text = "Récupérer 1 point" if refund == 1 else "Récupérer %d points" % refund
	_detail.add_theme_color_override("font_color", PALE)
	_detail.text = "Tous tes talents reviendront au rang zéro. Tu garderas tes objectifs et tes courses sauvegardées."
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
		_detail.text = "Tous tes points sont disponibles. Tu peux les répartir dans les quatre branches du garage."
		_detail.add_theme_color_override("font_color", MINT)
	else:
		_detail.text = "Réinitialisation impossible. Vérifie ton solde et ta sauvegarde avant de réessayer."
		_detail.add_theme_color_override("font_color", GOLD)


func _draw() -> void:
	draw_style_box(plate(Color("1d2b41"), 13), Rect2(24, 91, 456, 84))
	draw_texture_rect(_star, Rect2(388, 46, 22, 22), false, GOLD)

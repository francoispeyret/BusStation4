extends Panel
## Une branche par poste. Les trois branches utilisent le même solde de carrière.

signal dismissed

const Talents := preload("res://arcade/talents.gd")
const DISPLAY := preload("res://assets/archivo-black.woff2")
const ICONS := preload("res://ui/icons/talents.svg")
const TITLES := ["Esquive", "Vitesse de pointe", "File de pouvoirs"]
const NAMES := {
	"dodge": "Esquive", "offroad": "Tout-terrain", "hydro": "Hydrophobe",
	"speed": "Vitesse max.", "rocket": "Fusée",
	"capacity": "Capacité", "swap": "Permutation", "direct": "Accès direct",
}
const HINTS := {
	"dodge": "Chaque rang ajoute 0,3 voie à la première esquive. Les suivantes sont plus courtes si tu les enchaînes.",
	"offroad": "Récupère jusqu’à 10 km/h par rang sur le bas-côté, sans dépasser ta vitesse de consigne.",
	"hydro": "Chaque rang réduit de 10 % la durée du dérapage dans une flaque d’eau.",
	"speed": "Augmente de 5 km/h par rang la vitesse maximale du régulateur.",
	"rocket": "Ajoute 5 % de chance de trouver une fusée sur chaque tour où elle peut apparaître.",
	"capacity": "Tu commences avec une place. Chaque rang en ajoute une, jusqu’à trois pouvoirs.",
	"swap": "Avec Tab ou Y / triangle, décale le premier pouvoir en fin de file.",
	"direct": "Utilise les touches 1 à 3 ou le bouton de chaque pouvoir pour le déclencher directement.",
}
const GOLD := Color("ffbf52")
const PALE := Color("fffaef")
const COOL := Color("b8c5dd")
const MINT := Color("68ecc4")
const ORANGE := Color("ff722c")
const WIDTH := 456
const HEIGHT := 534

var _profile: Node
var _branch: Array
var _index := 0
var _nodes: Array[Button] = []
var _close: Button
var _title: Label
var _balance: Label
var _detail: Label
var _value: Label
var _buy: Button
var _notice: Label


static func icon(index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ICONS
	texture.region = Rect2(index * 96, 0, 96, 96)
	return texture


static func plate(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if border.a > 0.0:
		box.set_border_width_all(2)
		box.border_color = border
	return box


# Le contour est dessiné à l’extérieur du bouton. Ajouter ce décalage
# au rayon du fond pour que les deux arcs partagent le même centre.
func _fit_focus(button: Button) -> void:
	var fill := button.get_theme_stylebox("normal") as StyleBoxFlat
	var ring: StyleBoxFlat = button.get_theme_stylebox("focus").duplicate()
	ring.set_corner_radius_all(fill.corner_radius_top_left + roundi(ring.expand_margin_left))
	button.add_theme_stylebox_override("focus", ring)


static func style_action(button: Button) -> void:
	button.add_theme_font_override("font", DISPLAY)
	button.add_theme_font_size_override("font_size", 19)
	for state in ["hover", "pressed", "focus"]:
		button.add_theme_color_override("font_" + state + "_color", Color.WHITE)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", plate(Color("eb5c22"), 12))
	button.add_theme_stylebox_override("hover", plate(ORANGE, 12))
	button.add_theme_stylebox_override("pressed", plate(Color("ca4511"), 12))
	button.add_theme_stylebox_override("disabled", plate(Color("293448"), 12))
	button.add_theme_color_override("font_disabled_color", COOL)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _label(parent: Control, rect: Rect2, font_size: int, tint: Color, heavy := false) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if heavy:
		label.add_theme_font_override("font", DISPLAY)
	parent.add_child(label)
	return label


func _ready() -> void:
	size = Vector2(WIDTH, HEIGHT)
	var panel := plate(Color("10192bfa"), 22, Color("43516a"))
	panel.shadow_color = Color("050c1b96")
	panel.shadow_size = 24
	add_theme_stylebox_override("panel", panel)
	var heading := _label(self, Rect2(24, 16, 300, 22), 14, GOLD, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.text = "ARBRE DE TALENTS"
	_title = _label(self, Rect2(23, 36, 365, 40), 29, PALE, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_close = Button.new()
	_close.name = "Close"
	_close.text = "×"
	_close.accessibility_name = "Fermer l’arbre de talents"
	_close.position = Vector2(WIDTH - 62, 18)
	_close.size = Vector2(42, 42)
	_close.add_theme_font_size_override("font_size", 26)
	_close.add_theme_stylebox_override("normal", plate(Color("29374e"), 21))
	_close.add_theme_stylebox_override("hover", plate(Color("405573"), 21))
	_close.add_theme_stylebox_override("pressed", plate(Color("1d2b41"), 21))
	_close.pressed.connect(dismissed.emit)
	add_child(_close)
	_fit_focus(_close)

	_balance = _label(self, Rect2(0, 90, WIDTH, 28), 18, GOLD, true)
	for i in 3:
		var button := Button.new()
		button.name = "Talent%d" % i
		button.size = Vector2(128, 120)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(i))
		button.focus_entered.connect(_select.bind(i))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		add_child(button)
		var art := TextureRect.new()
		art.name = "Icon"
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = Vector2(42, 11)
		art.size = Vector2(44, 44)
		button.add_child(art)
		_label(button, Rect2(0, 57, 128, 25), 17, PALE).name = "Name"
		_label(button, Rect2(0, 84, 128, 24), 16, COOL, true).name = "Rank"
		_nodes.append(button)
	_value = _label(self, Rect2(20, 286, WIDTH - 40, 35), 23, PALE, true)
	_detail = _label(self, Rect2(24, 340, WIDTH - 48, 68), 17, COOL)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.position = Vector2(24, 423)
	_buy.size = Vector2(WIDTH - 48, 53)
	style_action(_buy)
	_buy.pressed.connect(_purchase)
	add_child(_buy)
	_fit_focus(_buy)
	_notice = _label(self, Rect2(14, 481, WIDTH - 28, 38), 15, COOL)


func open(station: int, profile: Node) -> void:
	_profile = profile
	_branch = Talents.BRANCHES[station]
	_title.text = TITLES[station]
	for i in _nodes.size():
		var button := _nodes[i]
		button.visible = i < _branch.size()
		if button.visible:
			var id: String = _branch[i]
			button.position = Vector2(WIDTH * 0.5 - 64 + (i - (_branch.size() - 1) * 0.5) * 140, 150)
			button.get_node("Icon").texture = icon(NAMES.keys().find(id))
			button.get_node("Name").text = NAMES[id]
	show()
	_select(0)
	_nodes[0].grab_focus()


func _select(index: int) -> void:
	_index = index
	_refresh()


func _refresh() -> void:
	var ranks: Dictionary = _profile.talent_ranks if _profile else {}
	var points: int = _profile.talent_points if _profile else 0
	_balance.text = "1 point disponible" if points == 1 else "%d points disponibles" % points
	if points == 0:
		_balance.text = "Aucun point disponible"
	for i in _branch.size():
		var key: String = _branch[i]
		var rank: int = ranks.get(key, 0)
		var button := _nodes[i]
		var tint := GOLD if i == _index else (MINT if rank > 0 else COOL)
		var border := GOLD if i == _index else Color("384965")
		var normal := Color("413328") if i == _index else Color("1d2b41")
		button.add_theme_stylebox_override("normal", plate(normal, 13, border))
		button.add_theme_stylebox_override("hover", plate(normal.lightened(0.08), 13, tint))
		button.add_theme_stylebox_override("pressed", plate(normal, 13, tint))
		button.get_node("Icon").modulate = tint
		var level: Label = button.get_node("Rank")
		level.text = "%d / %d" % [rank, Talents.LIMITS[key]]
		level.add_theme_color_override("font_color", tint)
		button.accessibility_name = "%s, rang %d sur %d" % [NAMES[key], rank, Talents.LIMITS[key]]
	var id: String = _branch[_index]
	var current: int = ranks.get(id, 0)
	var full: bool = current >= Talents.LIMITS[id]
	_value.text = _benefit(id, current)
	if not full:
		_value.text += "   →   " + _benefit(id, current + 1)
	_detail.text = HINTS[id]
	var refocus := _buy.has_focus()
	_buy.disabled = full or points == 0
	_buy.mouse_default_cursor_shape = Control.CURSOR_ARROW if _buy.disabled else Control.CURSOR_POINTING_HAND
	_buy.text = "Débloquer   ·   1 pt" if Talents.LIMITS[id] == 1 else "Améliorer   ·   1 pt"
	_notice.text = "Actif dès la prochaine course solo"
	_notice.add_theme_color_override("font_color", COOL)
	if full:
		_buy.text = "Rang maximum"
	elif points == 0:
		_notice.text = "Il te manque un point pour acquérir ce rang."
	if _buy.disabled and refocus:
		_nodes[_index].grab_focus()
	_buy.focus_neighbor_top = _buy.get_path_to(_nodes[_index])
	_close.focus_neighbor_bottom = _close.get_path_to(_nodes[_index])
	for i in _branch.size():
		var button := _nodes[i]
		button.focus_neighbor_top = button.get_path_to(_close)
		button.focus_neighbor_bottom = button.get_path_to(_close if _buy.disabled else _buy)
		button.focus_neighbor_left = button.get_path_to(_nodes[posmod(i - 1, _branch.size())])
		button.focus_neighbor_right = button.get_path_to(_nodes[(i + 1) % _branch.size()])
	queue_redraw()


func _purchase() -> void:
	if _buy.disabled or not _profile:
		return
	var success: bool = _profile.buy_talent(_branch[_index])
	_refresh()
	if success:
		_notice.add_theme_color_override("font_color", MINT)
		_notice.text = "Rang acquis pour la prochaine course solo !"
	else:
		_notice.text = "Achat impossible. Vérifie ton solde et ta sauvegarde."


func _benefit(id: String, rank: int) -> String:
	match id:
		"dodge":
			return ("%.1f" % (0.6 + 0.3 * rank)).replace(".", ",") + (" voie" if rank < 2 else " voies")
		"offroad": return "+%d km/h" % (10 * rank)
		"hydro": return "−%d %%" % (10 * rank) if rank else "0 %"
		"speed": return "%d km/h" % (90 + rank * 5)
		"rocket": return "+5 %" if rank else "0 %"
		"capacity":
			var slots := Talents.BASE_SPELL_CAPACITY + rank
			return "1 place" if slots == 1 else "%d places" % slots
		_: return "Débloqué" if rank else "Verrouillé"


func _draw() -> void:
	if _branch.is_empty():
		return
	var center := WIDTH * 0.5
	var ink := _balance.get_theme_font("font")
	var half_text := ink.get_string_size(_balance.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5
	draw_texture_rect(icon(9), Rect2(center - half_text - 29, 94, 20, 20), false, GOLD)
	draw_line(Vector2(24, 81), Vector2(WIDTH - 24, 81), Color("364660"), 1)
	draw_line(Vector2(center, 120), Vector2(center, 133), GOLD, 3)
	for i in _branch.size():
		var x := _nodes[i].position.x + 64
		var color := GOLD if i == _index else Color("546887")
		draw_line(Vector2(center, 133), Vector2(x, 133), color, 3)
		draw_line(Vector2(x, 132), Vector2(x, 151), color, 3)
	draw_circle(Vector2(center, 133), 5, GOLD)
	var id: String = _branch[_index]
	var count: int = _profile.talent_ranks.get(id, 0) if _profile else 0
	var total: int = Talents.LIMITS[id]
	var segment := minf(55, 280.0 / total)
	for i in total:
		var x := center + (i - total * 0.5) * segment
		var tint := MINT if i < count else Color("40536d")
		if i == count and not _buy.disabled:
			tint = GOLD
		draw_style_box(plate(tint, 3), Rect2(x + 2, 327, segment - 4, 7))

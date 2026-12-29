extends "res://ui/garage_panel.gd"
## Une branche par poste. Toutes les branches utilisent le même solde de carrière.

const Talents := preload("res://arcade/talents.gd")
const TITLES := ["Esquive", "Vitesse de pointe", "File de pouvoirs", "AIRSTYLE"]
const NAMES := {
	"dodge": "Esquive", "offroad": "Tout-terrain", "hydro": "Hydrophobe",
	"speed": "Vitesse max.", "rocket": "Fusée",
	"capacity": "Capacité", "swap": "Permutation", "direct": "Accès direct",
	"airstyle_small": "Petit combo", "airstyle_big": "Grand combo", "airstyle_ultra": "ULTRA combo",
	"jump_height": "Toujours plus haut",
}
const HINTS := {
	"dodge": "Gagne 0,1 voie par rang, jusqu’à une voie. Chaque esquive réduit ta portée pendant 5 s.",
	"offroad": "Récupère jusqu’à 10 km/h par rang sur le bas-côté, sans dépasser ta vitesse de consigne.",
	"hydro": "Chaque rang réduit de 10 % la durée du dérapage dans une flaque d’eau.",
	"speed": "Augmente de 5 km/h par rang la vitesse maximale du régulateur.",
	"rocket": "Ajoute 5 % de chance de trouver une fusée sur chaque tour où elle peut apparaître.",
	"capacity": "Tu commences avec une place. Chaque rang en ajoute une, jusqu’à trois pouvoirs.",
	"swap": "Avec Tab ou Y / triangle, décale le premier pouvoir en fin de file.",
	"direct": "Appuie sur 1, 2 ou 3 pour utiliser un pouvoir directement depuis sa place dans la file.",
	"jump_height": "Sauts et relances en vol : +10 % de hauteur et de durée par rang, jusqu’à 30 %.",
	"airstyle_ultra": "Dès cinq figures en un même vol, gagne un ULTRA ou la MÉGA poule parmi les pouvoirs débloqués.",
	"airstyle_small": "Dès deux figures en un même vol, gagne un pouvoir commun ou peu commun à la réception.",
	"airstyle_big": "Avec trois figures, tu as 5 % de chances de gagner un ULTRA ou la MÉGA poule parmi tes pouvoirs débloqués.",
}
const WIDTH := 546
const RIGHT_PAGE := 614
const CARDS_Y := 194

var _profile: Node
var _branch: Array
var _index := 0
var _nodes: Array[Button] = []
var _selection: Label
var _balance: Label
var _detail: Label
var _value: Label
var _buy: Button
var _notice: Label


func _ready() -> void:
	_setup_frame("", "Fermer l’arbre de talents")
	_balance = _label(self, Rect2(RIGHT_PAGE, 0, 360, 56), 25, TEAL, true)
	_balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label(self, Rect2(0, 95, WIDTH, 44), 27, INK, true).text = "Choisis un talent"
	for i in 3:
		var button := Button.new()
		button.name = "Talent%d" % i
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(i))
		button.focus_entered.connect(_select.bind(i))
		add_child(button)
		button.draw.connect(_draw_icon.bind(button, i))
		var caption := _label(button, Rect2(8, 71, 156, 31), 21, INK, true)
		caption.name = "Name"
		Pixel.button_label(button, caption)
		_label(button, Rect2(0, 102, 172, 31), 20, MUTED).name = "Rank"
		_nodes.append(button)
	_value = _label(self, Rect2(0, 384, WIDTH, 56), 34, INK, true)
	_selection = _label(self, Rect2(RIGHT_PAGE, 108, WIDTH, 54), 35, TEAL, true)
	_detail = _label(self, Rect2(RIGHT_PAGE, 166, WIDTH, 152), 24)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.position = Vector2(RIGHT_PAGE, 340)
	_buy.size = Vector2(WIDTH, 64)
	Page.button(_buy, true, 27)
	_buy.pressed.connect(_purchase)
	add_child(_buy)
	_notice = _label(self, Rect2(RIGHT_PAGE, 418, WIDTH, 42), 21)


func open(station: int, profile: Node) -> void:
	_profile = profile
	_branch = Talents.BRANCHES[station]
	_header.text = TITLES[station]
	var step := (WIDTH + 15.0) / _branch.size()
	for i in _nodes.size():
		var button := _nodes[i]
		button.visible = i < _branch.size()
		if button.visible:
			var id: String = _branch[i]
			button.position = Vector2(roundf(i * step), CARDS_Y)
			button.size = Vector2(roundf(step - 15), 147)
			var label: Label = button.get_node("Name")
			label.text = NAMES[id]
			_fit(label, roundi(button.size.x) - 16, 21)
			button.get_node("Rank").size.x = button.size.x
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
	_fit(_balance, 360, 25)
	for i in _branch.size():
		var key: String = _branch[i]
		var rank: int = ranks.get(key, 0)
		var button := _nodes[i]
		var focused := i == _index
		var tint := INK if focused else (TEAL if rank > 0 else MUTED)
		Page.button(button, focused)
		button.queue_redraw()
		var level: Label = button.get_node("Rank")
		level.text = "%d / %d" % [rank, Talents.LIMITS[key]]
		level.add_theme_color_override("font_color", tint)
		button.accessibility_name = "%s, rang %d sur %d" % [NAMES[key], rank, Talents.LIMITS[key]]
	var id: String = _branch[_index]
	var current: int = ranks.get(id, 0)
	var cost := Talents.cost(id)
	var full: bool = current >= Talents.LIMITS[id]
	_value.text = _benefit(id, current)
	if not full:
		_value.text += "   →   " + _benefit(id, current + 1)
	_value.add_theme_color_override("font_color", TEAL if full else INK)
	_fit(_value, WIDTH, 34)
	_selection.text = NAMES[id]
	_detail.text = HINTS[id]
	var refocus := _buy.has_focus()
	_buy.disabled = full or points < cost
	_buy.mouse_default_cursor_shape = Control.CURSOR_ARROW if _buy.disabled else Control.CURSOR_POINTING_HAND
	var action := "Débloquer" if Talents.LIMITS[id] == 1 else "Améliorer"
	_buy.text = "%s   ·   %s" % [action, "1 pt" if cost == 1 else "%d pts" % cost]
	_notice.text = "Actif dès la prochaine course solo ou coop"
	_notice.add_theme_color_override("font_color", TEAL if full else MUTED)
	if full:
		_buy.text = "Rang maximum"
	elif points < cost:
		_notice.text = "Il te manque 1 point." if cost - points == 1 else "Il te manque %d points." % (cost - points)
	_fit(_notice, WIDTH, 21)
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
		_notice.add_theme_color_override("font_color", TEAL)
		_notice.text = "Rang acquis pour la prochaine course solo ou coop !"
	else:
		_notice.text = "Achat impossible. Vérifie ton solde et ta sauvegarde."
	_fit(_notice, WIDTH, 21)


func _benefit(id: String, rank: int) -> String:
	match id:
		"dodge":
			var width := Talents.dodge_width(rank)
			return "1 voie" if width == 1.0 else ("%.1f voie" % width).replace(".", ",")
		"offroad": return "+%d km/h" % (10 * rank)
		"hydro": return "−%d %%" % (10 * rank) if rank else "0 %"
		"speed": return "%d km/h" % (90 + rank * 5)
		"rocket": return "+5 %" if rank else "0 %"
		"airstyle_small": return "%d figures" % Talents.airstyle_small_threshold({id: rank})
		"airstyle_big": return "%d figures" % Talents.airstyle_big_threshold({id: rank})
		"airstyle_ultra": return "%d figures" % Talents.airstyle_ultra_threshold({id: rank})
		"jump_height": return "+%d %%" % (10 * rank) if rank else "0 %"
		"capacity":
			var slots := Talents.BASE_SPELL_CAPACITY + rank
			return "1 place" if slots == 1 else "%d places" % slots
		_: return "Débloqué" if rank else "Verrouillé"


func _draw() -> void:
	if _branch.is_empty():
		return
	var mid := WIDTH * 0.5
	var first := _nodes[0].get_rect().get_center().x
	var last := _nodes[_branch.size() - 1].get_rect().get_center().x
	var selected := _nodes[_index].get_rect().get_center().x
	draw_line(Vector2(first, CARDS_Y - 22), Vector2(last, CARDS_Y - 22), TEAL, 2, true)
	draw_line(Vector2(mid, CARDS_Y - 41), Vector2(mid, CARDS_Y - 22), TEAL, 2, true)
	draw_circle(Vector2(mid, CARDS_Y - 41), 5, TEAL, true, -1, true)
	for i in _branch.size():
		var x := _nodes[i].get_rect().get_center().x
		draw_line(Vector2(x, CARDS_Y - 22), Vector2(x, CARDS_Y), TEAL, 2, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(selected - 10, 353), Vector2(selected + 10, 353), Vector2(selected, 364)
	]), TEAL)


func _draw_icon(button: Button, index: int) -> void:
	if index >= _branch.size():
		return
	var center := Vector2(button.size.x * 0.5, 43)
	var ink := INK if index == _index else TEAL
	button.draw_set_transform(center)
	match _branch[index]:
		"dodge":
			for x in [-15, 2]:
				button.draw_polyline(PackedVector2Array([
					Vector2(x, -15), Vector2(x + 14, 0), Vector2(x, 15)
				]), ink, 5, true)
		"offroad":
			var ridge := PackedVector2Array([
				Vector2(-23, 14), Vector2(-7, -15), Vector2(2, 1),
				Vector2(10, -9), Vector2(23, 14), Vector2(-23, 14)
			])
			button.draw_colored_polygon(ridge, Pixel.BLUE)
			button.draw_polyline(ridge, ink, 3, true)
		"hydro":
			var drop := PackedVector2Array([Vector2(0, -21)])
			for i in 25:
				drop.append(Vector2(0, 5) + Vector2.RIGHT.rotated(lerpf(-0.55, PI + 0.55, i / 24.0)) * 14)
			drop.append(drop[0])
			button.draw_colored_polygon(drop, Pixel.BLUE)
			button.draw_polyline(drop, ink, 3, true)
		"airstyle_small", "airstyle_big", "airstyle_ultra":
			if _branch[index] == "airstyle_ultra":
				button.draw_set_transform(center + Vector2(0, 4))
			button.draw_arc(Vector2.ZERO, 17, PI * 0.34, TAU, 40, ink, 3.5, true)
			button.draw_polyline(PackedVector2Array([
				Vector2(10, -5), Vector2(17, 3), Vector2(24, -5)
			]), ink, 3.5, true)
			if _branch[index] != "airstyle_small":
				for side in [-1, 1]:
					button.draw_line(Vector2(side * 19, -20), Vector2(side * 37, -33), ink, 3.5, true)
					button.draw_line(Vector2(side * 21, -11), Vector2(side * 35, -20), ink, 3.5, true)
			if _branch[index] == "airstyle_ultra":
				button.draw_polyline(PackedVector2Array([
					Vector2(-10, -24), Vector2(-13, -35), Vector2(-5, -30), Vector2(0, -38),
					Vector2(5, -30), Vector2(13, -35), Vector2(10, -24), Vector2(-10, -24)
				]), ink, 2.8, true)
		"jump_height":
			for y in [-21, -8]:
				button.draw_polyline(PackedVector2Array([
					Vector2(-15, y + 13), Vector2(0, y), Vector2(15, y + 13)
				]), ink, 4, true)
			button.draw_line(Vector2(0, -6), Vector2(0, 14), ink, 4, true)
			button.draw_line(Vector2(-18, 20), Vector2(18, 20), ink, 3, true)
		"speed":
			var origin := Vector2(0, 6)
			button.draw_arc(origin, 20, PI * 0.9, TAU + PI * 0.1, 36, ink, 3.5, true)
			for i in 5:
				var ray := Vector2.RIGHT.rotated(PI + i * PI / 4.0)
				button.draw_line(origin + ray * 14, origin + ray * 18, ink, 2.5, true)
			button.draw_line(origin, origin + Vector2(10, -10), ink, 4, true)
			button.draw_circle(origin, 4, ink, true, -1, true)
		"rocket":
			button.draw_set_transform(center, PI * 0.25)
			var hull := PackedVector2Array([
				Vector2(0, -24), Vector2(9, -11), Vector2(9, 2), Vector2(15, 12),
				Vector2(5, 9), Vector2(-5, 9), Vector2(-15, 12), Vector2(-9, 2),
				Vector2(-9, -11), Vector2(0, -24)
			])
			button.draw_colored_polygon(hull, Pixel.RED)
			button.draw_polyline(hull, ink, 3, true)
			button.draw_circle(Vector2(0, -6), 4, Page.CREAM, true, -1, true)
			button.draw_line(Vector2(0, 13), Vector2(0, 23), ink, 4, true)
		"capacity":
			for i in 3:
				var card := Rect2(-20 + i * 6, -17 + i * 6, 28, 22)
				button.draw_rect(card, [Pixel.BLUE, Pixel.RED, Pixel.MINT][i])
				button.draw_rect(card, ink, false, 2, true)
		"swap":
			for direction in [-1, 1]:
				button.draw_set_transform(center, PI if direction < 0 else 0)
				button.draw_line(Vector2(-20, -8), Vector2(19, -8), ink, 3.5, true)
				button.draw_polyline(PackedVector2Array([
					Vector2(11, -16), Vector2(19, -8), Vector2(11, 0)
				]), ink, 3.5, true)
		"direct":
			button.draw_circle(Vector2.ZERO, 19, ink, false, 3, true)
			button.draw_string(Pixel.font(700), Vector2(-16, 9), "1", HORIZONTAL_ALIGNMENT_CENTER, 32, 26, ink)
	button.draw_set_transform(Vector2.ZERO)

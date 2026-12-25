extends "res://ui/garage_panel.gd"
## Une branche par poste. Toutes les branches utilisent le même solde de carrière.

const Talents := preload("res://arcade/talents.gd")
const ICON_IDS := ["dodge", "offroad", "hydro", "airstyle_small", "airstyle_big", "speed", "rocket", "capacity", "swap", "direct"]
const TITLES := ["Esquive", "Vitesse de pointe", "File de pouvoirs", "AIRSTYLE"]
const NAMES := {
	"dodge": "Esquive", "offroad": "Tout-terrain", "hydro": "Hydrophobe",
	"speed": "Vitesse max.", "rocket": "Fusée",
	"capacity": "Capacité", "swap": "Permutation", "direct": "Accès direct",
	"airstyle_small": "Petit combo", "airstyle_big": "Grand combo",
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
	"airstyle_small": "Dès deux figures en un saut, gagne un pouvoir commun ou peu commun à la réception.",
	"airstyle_big": "Enchaîne trois figures en un saut pour avoir 5 % de chances de gagner un ULTRA débloqué.",
}
const WIDTH := 546
const HEIGHT := 568

var _profile: Node
var _branch: Array
var _index := 0
var _nodes: Array[Button] = []
var _title: Label
var _balance: Label
var _detail: Label
var _value: Label
var _buy: Button
var _notice: Label


func _ready() -> void:
	_setup_frame(Vector2(WIDTH, HEIGHT), "Fermer l’arbre de talents")
	_title = _label(self, Rect2(0, 0, 315, 54), 45, PALE, true, 9)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_balance = _label(self, Rect2(323, 0, 223, 54), 21, MINT, true)
	_balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in 3:
		var button := Button.new()
		button.name = "Talent%d" % i
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(i))
		button.focus_entered.connect(_select.bind(i))
		add_child(button)
		var art := TextureRect.new()
		art.name = "Icon"
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(art)
		_label(button, Rect2(8, 71, 156, 31), 23, PALE, true, 0).name = "Name"
		_label(button, Rect2(0, 102, 172, 31), 21, COOL, false, 0).name = "Rank"
		_nodes.append(button)
	_value = _label(self, Rect2(0, 290, WIDTH, 48), 36, PALE, true)
	_detail = _label(self, Rect2(0, 342, WIDTH, 90), 22, PALE)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy = Button.new()
	_buy.name = "Buy"
	_buy.position = Vector2(0, 448)
	_buy.size = Vector2(WIDTH, 64)
	Pixel.button(_buy, "gold", 29)
	_buy.pressed.connect(_purchase)
	add_child(_buy)
	_notice = _label(self, Rect2(0, 522, WIDTH, 42), 22, PALE)


func open(station: int, profile: Node) -> void:
	_profile = profile
	_branch = Talents.BRANCHES[station]
	_title.text = TITLES[station]
	_fit(_title, 315, 45)
	var step := (WIDTH + 15.0) / _branch.size()
	for i in _nodes.size():
		var button := _nodes[i]
		button.visible = i < _branch.size()
		if button.visible:
			var id: String = _branch[i]
			button.position = Vector2(roundf(i * step), 115)
			button.size = Vector2(roundf(step - 15), 147)
			var label: Label = button.get_node("Name")
			label.text = NAMES[id]
			_fit(label, roundi(button.size.x - 16), 23)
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
	_fit(_balance, 223, 21)
	for i in _branch.size():
		var key: String = _branch[i]
		var rank: int = ranks.get(key, 0)
		var button := _nodes[i]
		var focused := i == _index
		var tint := Pixel.INK if focused else (MINT if rank > 0 else COOL)
		var active_color := "mint" if rank >= Talents.LIMITS[key] else "gold"
		Pixel.button(button, active_color if focused else "dark")
		button.get_node("Name").add_theme_color_override("font_color", Pixel.INK if focused else PALE)
		var art: TextureRect = button.get_node("Icon")
		art.texture = _sign(ICON_IDS.find(key), focused)
		art.size = art.texture.get_size() * 4
		art.position = (Vector2(button.size.x, 84) - art.size) * 0.5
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
	_value.add_theme_color_override("font_color", MINT if full else PALE)
	_fit(_value, WIDTH, 36)
	_detail.text = HINTS[id]
	var refocus := _buy.has_focus()
	_buy.disabled = full or points < cost
	_buy.mouse_default_cursor_shape = Control.CURSOR_ARROW if _buy.disabled else Control.CURSOR_POINTING_HAND
	var action := "Débloquer" if Talents.LIMITS[id] == 1 else "Améliorer"
	_buy.text = "%s   ·   %s" % [action, "1 pt" if cost == 1 else "%d pts" % cost]
	_notice.text = "Actif dès la prochaine course solo"
	_notice.add_theme_color_override("font_color", MINT if full else PALE)
	if full:
		_buy.text = "Rang maximum"
	elif points < cost:
		_notice.text = "Il te manque 1 point." if cost - points == 1 else "Il te manque %d points." % (cost - points)
	_fit(_notice, WIDTH, 22)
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
	_fit(_notice, WIDTH, 22)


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
	for border in [true, false]:
		var color := Pixel.INK if border else GOLD
		var thick := 8 if border else 3
		var offset := thick * 0.5
		draw_rect(Rect2(first - offset, 95 - offset, last - first + thick, thick), color)
		draw_rect(Rect2(mid - offset, 78, thick, 17 + offset), color)
		draw_rect(Rect2(mid - thick, 78 - thick, thick * 2, thick * 2), color)
		for i in _branch.size():
			var x := _nodes[i].get_rect().get_center().x
			draw_rect(Rect2(x - offset, 95 - offset, thick, 36), color)
		var unit := 4 if border else 3
		for i in 5:
			draw_rect(Rect2(selected - (5 - i) * unit, 267 + unit * i, (5 - i) * unit * 2, unit), color)


const SIGNS = [
	[
		"##....##.....",
		"###...###....",
		".###...###...",
		"..###...###..",
		"...###...###.",
		"..###...###..",
		".###...###...",
		"###...###....",
		"##....##....."
	],
	[
		"....#........",
		"...###.......",
		"..#w#w#..#...",
		".#wwwww####..",
		".#ywwwy#ww#..",
		"#yyywyyywwy#.",
		"#yyyyyyyyyy#.",
		"#yyyyyyyyyyy#",
		"#############"
	],
	[
		"....#....",
		"...#b#...",
		"..#bbb#..",
		"..#bbb#..",
		".#bwbbb#.",
		"#bwbbbbb#",
		"#bwbbbbb#",
		"#bbbbbbb#",
		".#bbbbb#.",
		"..#####.."
	],
	[
		"....#####....",
		"..###...##...",
		".##......##..",
		"##........##.",
		"##......#####",
		"##.......###.",
		".##.......#..",
		"..###........",
		"....#####...."
	],
	[
		"....#####....",
		"..###...###..",
		".##.......##.",
		"##......#####",
		"##.......###.",
		"##........#..",
		"##...#.......",
		".##..##......",
		"..######.....",
		"....###......",
		".....#......."
	],
	[
		"....#####....",
		"..##wwwww##..",
		".#ww#w#w#ww#.",
		".#wwwwww#ww#.",
		"#w#wwww#ww#w#",
		"#wwwww##wwww#",
		"#wwww###wwww#",
		"#wwwwwwwwwww#",
		"#############"
	],
	[
		".......####",
		".....##rrw#",
		"....#wwrrw#",
		"..##wwwwwr#",
		".#r#wwbww#.",
		"#rr#wwww#..",
		"###r#ww#r#.",
		"..#rr##rr#.",
		".y.###.##..",
		"y.y........",
		"yy........."
	],
	[
		"#########....",
		"#bbbbbbb#....",
		"#b#########..",
		"#b#rrrrrrr#..",
		"###r#########",
		"..#r#mmmmmmm#",
		"..###mmmmmmm#",
		"....#mmmmmmm#",
		"....#mmmmmmm#",
		"....#########"
	],
	[
		".........#...",
		".........##..",
		"############.",
		".........##..",
		".........#...",
		".............",
		"...#.........",
		"..##.........",
		".############",
		"..##.........",
		"...#........."
	],
	[
		".###########.",
		"#wwwwwwwwwww#",
		"#wwww##wwwww#",
		"#www###wwwww#",
		"#wwww##wwwww#",
		"#wwww##wwwww#",
		"#wwww##wwwww#",
		"#www####wwww#",
		"#wwwwwwwwwww#",
		".###########."
	]
]


func _sign(index: int, focused: bool) -> ImageTexture:
	var ink := Pixel.INK if focused else PALE
	var colors := {"#": ink, "w": PALE if focused else Pixel.PLUM, "m": MINT, "r": Pixel.RED,
		"b": Pixel.BLUE, "y": Color("d24444") if focused else Pixel.PLUM}
	if index == 1:
		colors.w = PALE
		colors.y = Pixel.BLUE
	var rows: Array = SIGNS[index]
	var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var dot: String = rows[y][x]
			if dot != ".":
				image.set_pixel(x, y, colors[dot])
	return ImageTexture.create_from_image(image)

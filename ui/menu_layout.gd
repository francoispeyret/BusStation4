extends Control
## Le rail latéral se déploie en deux colonnes au-dessus du garage en fenêtre haute.

const PORTRAIT_ASPECT := 1.15
const PORTRAIT_SCALE := 1.5
const BOARD_WIDTH := 386.0
const FOOTER_HEIGHT := 52.0

@onready var menu: Control = get_parent()
@onready var board: ColorRect = $Board
@onready var center: CenterContainer = $Board/Center
@onready var rail: GridContainer = $Board/Center/Rail
@onready var fleet: PanelContainer = $Fleet

var portrait := false

func _ready() -> void:
	menu.resized.connect(_arrange)
	visibility_changed.connect(_refresh_oversampling, CONNECT_DEFERRED)
	rail.minimum_size_changed.connect(_fit_board)
	fleet.minimum_size_changed.connect(_place_fleet)
	_arrange()

func _arrange() -> void:
	portrait = menu.size.aspect() < PORTRAIT_ASPECT
	var layout_scale := Vector2.ONE * (PORTRAIT_SCALE if portrait else 1.0)
	if scale != layout_scale:
		scale = layout_scale
		_refresh_oversampling()
	size = menu.size / scale
	var margin := 24.0 if portrait else 32.0
	var board_width := size.x if portrait else BOARD_WIDTH
	var header_end := 60.0 if portrait else 82.0
	$Board/Header.position = Vector2(margin, 15 if portrait else 39)
	$Board/HeaderLine.position = Vector2(margin, header_end - 1)
	$Board/HeaderLine.size = Vector2(board_width - 2.0 * margin, 1)
	center.offset_top = header_end
	rail.columns = 2 if portrait else 1
	rail.custom_minimum_size.x = board_width - 2.0 * margin
	$Board/Center/Rail/Commands/Actions/Space.visible = not portrait
	$Sound.position = Vector2(size.x - margin - $Sound.size.x, 8 if portrait else 22)
	$Footer/Keys.offset_left = margin
	$Footer/Keys.add_theme_constant_override("separation", 8 if portrait else 20)
	$Footer/Utilities.offset_right = -margin + 12
	_fit_board()
	_place_fleet()

func _refresh_oversampling() -> void:
	if not is_visible_in_tree():
		return
	# Godot 4.7 ne propage pas le changement d’échelle du parent au suréchantillonnage des enfants.
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED

func _fit_board() -> void:
	if portrait:
		board.size = Vector2(size.x, center.offset_top + rail.get_combined_minimum_size().y + 24)
		$Board/Edge.position = Vector2(0, board.size.y - 3)
		$Board/Edge.size = Vector2(board.size.x, 3)
	else:
		board.size = Vector2(BOARD_WIDTH, size.y - FOOTER_HEIGHT)
		$Board/Edge.position = Vector2(BOARD_WIDTH - 3, 0)
		$Board/Edge.size = Vector2(3, board.size.y)

func _place_fleet() -> void:
	fleet.reset_size()
	var left := (size.x - fleet.size.x) * 0.5 if portrait else size.x - fleet.size.x - 32
	fleet.position = Vector2(left, size.y - FOOTER_HEIGHT - 25 - fleet.size.y).round()


func show_gamepad_keys(active: bool, playstation: bool) -> void:
	var steer: Label = $Footer/Keys/Steer/Key1
	var second_steer: Label = $Footer/Keys/Steer/Key2
	var faster: Label = $Footer/Keys/Speed/Key1
	var slower: Label = $Footer/Keys/Speed/Key2
	var brake: Label = $Footer/Keys/Brake/Key1
	var pause: Label = $Footer/Keys/Pause/Key1
	steer.text = "LS" if active else ""
	steer.accessibility_name = "Stick gauche" if active else "Flèche gauche"
	second_steer.visible = not active
	var cap_width := second_steer.custom_minimum_size.x
	steer.custom_minimum_size.x = cap_width * 2.0 + $Footer/Keys/Steer.get_theme_constant("separation") if active else cap_width
	faster.text = ("R2" if playstation else "RT") if active else ""
	faster.accessibility_name = faster.text if active else "Flèche haut"
	slower.text = ("L2" if playstation else "LT") if active else ""
	slower.accessibility_name = slower.text if active else "Flèche bas"
	for key: Label in [steer, faster, slower]:
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if active else HORIZONTAL_ALIGNMENT_LEFT
		key.get_node("Arrow").visible = not active
	brake.text = ("□" if playstation else "X") if active else "B"
	brake.accessibility_name = ("Carré" if playstation else "X") if active else ""
	pause.text = "≡" if active else "P"
	pause.accessibility_name = ("Options" if playstation else "Menu") if active else ""

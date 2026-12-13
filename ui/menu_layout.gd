extends Control
## Le rail latéral se déploie en deux colonnes au-dessus du garage en fenêtre haute.

const Keyboard := preload("res://ui/keyboard_bindings.gd")
const PORTRAIT_ASPECT := 1.15
const PORTRAIT_MAX_SCALE := 1.5
const PORTRAIT_MIN_LAYOUT_HEIGHT := 756.0
const BOARD_WIDTH := 406.0
const FOOTER_HEIGHT := 52.0
const STACKED_FOOTER_HEIGHT := 88.0
const STICK_ICON := preload("res://ui/icons/controls/pad-stick.svg")
const XBOX_KEYS := [
	[STICK_ICON, "Stick gauche"],
	[preload("res://ui/icons/controls/xbox-rt.svg"), "RT"],
	[preload("res://ui/icons/controls/xbox-lt.svg"), "LT"],
	[preload("res://ui/icons/controls/xbox-x.svg"), "X"],
	[preload("res://ui/icons/controls/xbox-menu.svg"), "Menu"],
]
const PLAYSTATION_KEYS := [
	[STICK_ICON, "Stick gauche"],
	[preload("res://ui/icons/controls/ps-r2.svg"), "R2"],
	[preload("res://ui/icons/controls/ps-l2.svg"), "L2"],
	[preload("res://ui/icons/controls/ps-square.svg"), "Carré"],
	[preload("res://ui/icons/controls/ps-options.svg"), "Options"],
]

@onready var menu: Control = get_parent()
@onready var board: ColorRect = $Board
@onready var center: CenterContainer = $Board/Center
@onready var rail: GridContainer = $Board/Center/Rail
@onready var fleet: PanelContainer = $Fleet
@onready var panel: PanelContainer = $MenuPanel
@onready var _key_icons: Array[TextureRect] = [
	$Footer/Keys/Steer/Key1, $Footer/Keys/Speed/Key1, $Footer/Keys/Speed/Key2,
	$Footer/Keys/Brake/Key1, $Footer/Keys/Pause/Key1,
]
@onready var _keyboard_icons: Dictionary[StringName, TextureRect] = {
	&"drive_left_p2": $Footer/Keys/Steer/Key1, &"drive_right_p2": $Footer/Keys/Steer/Key2,
	&"speed_up_p2": $Footer/Keys/Speed/Key1, &"speed_down_p2": $Footer/Keys/Speed/Key2,
	&"brake": $Footer/Keys/Brake/Key1,
}

var portrait := false
var _footer_height := FOOTER_HEIGHT
var _desktop_keys: Array[Array] = []
var _custom_keys: Dictionary[StringName, Label] = {}

func _ready() -> void:
	for icon: TextureRect in _key_icons:
		_desktop_keys.append([icon.texture, icon.accessibility_name])
	for action in _keyboard_icons:
		var cap: Label = $Footer/Keys/Dodge/Key1.duplicate()
		_keyboard_icons[action].add_sibling(cap)
		_custom_keys[action] = cap
	show_gamepad_keys(false, false)
	menu.resized.connect(_arrange)
	$Footer/Keys.minimum_size_changed.connect(_arrange)
	$Footer/Utilities.minimum_size_changed.connect(_arrange)
	%CinematicButton.visibility_changed.connect(_arrange)
	visibility_changed.connect(_refresh_oversampling, CONNECT_DEFERRED)
	rail.minimum_size_changed.connect(_fit_board)
	fleet.minimum_size_changed.connect(_place_fleet)
	_arrange()

func _arrange() -> void:
	portrait = menu.size.aspect() < PORTRAIT_ASPECT
	var layout_scale := Vector2.ONE
	if portrait:
		layout_scale *= minf(PORTRAIT_MAX_SCALE, menu.size.y / PORTRAIT_MIN_LAYOUT_HEIGHT)
	if scale != layout_scale:
		scale = layout_scale
		_refresh_oversampling()
	size = menu.size / scale
	var margin := 24.0 if portrait else 36.0
	var board_width := size.x if portrait else BOARD_WIDTH
	var header_end := 62.0 if portrait else 88.0
	$Board/Header.position = Vector2(margin, 16 if portrait else 40)
	$Board/HeaderLine.position = Vector2(margin, header_end - 1)
	$Board/HeaderLine.size = Vector2(board_width - 2.0 * margin, 1)
	center.offset_top = header_end
	rail.columns = 2 if portrait else 1
	rail.custom_minimum_size.x = board_width - 2.0 * margin
	var actions := $Board/Center/Rail/Commands/Actions
	actions.get_node("Space").visible = not portrait
	actions.add_theme_constant_override("separation", 6 if portrait else 9)
	rail.add_theme_constant_override("v_separation", 12 if portrait else 16)
	$Sound.position = Vector2(size.x - margin - $Sound.size.x, 8 if portrait else 22)
	var footer_width: float = $Footer/Keys.get_combined_minimum_size().x + $Footer/Utilities.get_combined_minimum_size().x
	var stacked_footer := portrait or footer_width + 2.0 * margin > size.x
	_footer_height = STACKED_FOOTER_HEIGHT if stacked_footer else FOOTER_HEIGHT
	var keys_center := 22.0 if stacked_footer else _footer_height * 0.5
	$Footer.offset_top = -_footer_height
	$Footer/Keys.offset_top = keys_center - 12.0
	$Footer/Keys.offset_bottom = keys_center + 12.0
	$Footer/Keys.offset_left = margin
	$Footer/Keys.add_theme_constant_override("separation", 8 if portrait else 20)
	$Footer/Utilities.offset_top = 42.0 if stacked_footer else 0.0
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
		board.size = Vector2(size.x, center.offset_top + rail.get_combined_minimum_size().y + 26)
		$Board/Edge.position = Vector2(0, board.size.y - 3)
		$Board/Edge.size = Vector2(board.size.x, 3)
	else:
		board.size = Vector2(BOARD_WIDTH, size.y - _footer_height)
		$Board/Edge.position = Vector2(BOARD_WIDTH - 3, 0)
		$Board/Edge.size = Vector2(3, board.size.y)
	panel.position = Vector2(0, board.size.y) if portrait else Vector2(board.size.x, 0)
	panel.size = Vector2(size.x, size.y - _footer_height) - panel.position

func _place_fleet() -> void:
	fleet.reset_size()
	var left := (size.x - fleet.size.x) * 0.5 if portrait else size.x - fleet.size.x - 32
	fleet.position = Vector2(left, size.y - _footer_height - 25 - fleet.size.y).round()


func set_navigation_locked(locked: bool) -> void:
	for area: Control in [board, $Footer]:
		area.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if locked else MOUSE_BEHAVIOR_INHERITED
		area.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if locked else FOCUS_BEHAVIOR_INHERITED


func show_gamepad_keys(active: bool, playstation: bool) -> void:
	$Footer/Keys/Dodge/Key1.text = ("L1" if playstation else "LB") if active else Keyboard.names("dodge_left")[0]
	$Footer/Keys/Dodge/Key2.text = ("R1" if playstation else "RB") if active else Keyboard.names("dodge_right")[0]
	var keys: Array = _desktop_keys
	if active:
		keys = PLAYSTATION_KEYS if playstation else XBOX_KEYS
	for i in _key_icons.size():
		_key_icons[i].texture = keys[i][0]
		_key_icons[i].accessibility_name = keys[i][1]

	var steer := _key_icons[0]
	var second_steer: TextureRect = $Footer/Keys/Steer/Key2
	var cap_width := second_steer.custom_minimum_size.x
	var arrow_gap := second_steer.get_parent_control().get_theme_constant("separation")
	steer.custom_minimum_size.x = 2.0 * cap_width + arrow_gap if active else cap_width
	for action in _custom_keys:
		var cap := _custom_keys[action]
		var icon := _keyboard_icons[action]
		cap.text = Keyboard.names(action)[0]
		cap.visible = not active and cap.text != Keyboard.label(Keyboard.code(Keyboard.defaults(action)[0]))
		icon.visible = not cap.visible and (icon != second_steer or not active)

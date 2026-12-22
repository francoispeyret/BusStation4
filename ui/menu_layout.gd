extends Control
## Le rail latéral se déploie en deux colonnes au-dessus du garage en fenêtre haute.

const Keyboard := preload("res://ui/keyboard_bindings.gd")
const PORTRAIT_ASPECT := 1.15
const PORTRAIT_MAX_SCALE := 1.5
const PORTRAIT_MIN_LAYOUT_HEIGHT := 756.0
const BOARD_WIDTH := 406.0
const HOME_RATIO := 0.31
const INSET := 24.0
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
@onready var commands: VBoxContainer = $Board/Center/Rail/Commands
@onready var extra: VBoxContainer = $Board/Center/Rail/Commands/Extra
@onready var bottom: HBoxContainer = $Board/Bottom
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
var _home := false
var _results := true
var _footer_height := FOOTER_HEIGHT
var _desktop_keys: Array[Array] = []
var _custom_keys: Dictionary[StringName, Label] = {}

func _ready() -> void:
	# Réserver la place du chevron même quand un nom long est tronqué.
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style: StyleBox = %Sound.get_theme_stylebox(state).duplicate()
		style.content_margin_right = 35
		%ProfileMenu.add_theme_stylebox_override(state, style)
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
	visibility_changed.connect(_refresh_oversampling, CONNECT_DEFERRED)
	rail.minimum_size_changed.connect(_fit_board)
	fleet.minimum_size_changed.connect(_place_fleet)
	_arrange()

func show_screen(home: bool, results: bool) -> void:
	_home = home
	_results = results
	var paused := not home and not results
	for control: Control in [$Board/Header, $Board/HeaderLine, $Board/Edge, $Footer]:
		control.visible = results
	$Dimmer.visible = paused
	$Board/PauseCard.visible = paused
	board.color = Color.TRANSPARENT if paused else (Color("14262d") if results else Color("11262d"))
	bottom.visible = home
	%More.visible = not results
	%HelpKeys.visible = home
	%CommandsButton.visible = paused
	commands.get_node("Navigation").move_child(%Settings, 1 if paused else 2)
	%Title.add_theme_font_size_override("font_size", 29 if paused else 38)
	%Summary.add_theme_font_size_override("font_size", 18 if results else 15)
	%Primary.theme_type_variation = &"MenuPrimary" if results else &"ExpressPrimary"
	%Primary.icon = preload("res://ui/icons/depart.svg") if results else preload("res://ui/icons/express-play.svg")
	%Primary.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if results else HORIZONTAL_ALIGNMENT_LEFT
	%Primary.get_node("Arrow").visible = home
	%LoadRun.visible = home
	%CoopStart.visible = home
	for link: Button in [%Scores, %Settings]:
		link.theme_type_variation = &"MenuNav" if results else &"ExpressLink"
		link.get_node("Chevron").visible = results
	%Scores.icon = preload("res://ui/icons/podium.svg") if results else preload("res://ui/icons/express-trophy.svg")
	%Settings.icon = preload("res://ui/icons/settings.svg") if results else preload("res://ui/icons/express-settings.svg")
	_place_utility(%Benchmark, preload("res://ui/icons/express-gauge.svg"))
	_place_utility(%Credits, preload("res://ui/icons/express-info.svg"))
	_place_utility(%Quit, preload("res://ui/icons/express-power.svg"))
	set_more(false)
	_update_sound()
	_arrange()

func _place_utility(button: Button, icon: Texture2D) -> void:
	# Les résultats conservent leurs liens en pied de page.
	var at_bottom := _home and button == %Quit
	var target: Container = $Footer/Utilities if _results else (bottom if at_bottom else extra)
	if button.get_parent() != target:
		button.reparent(target, false)
	if at_bottom:
		bottom.move_child(button, 0)
	var link := _results or at_bottom
	button.theme_type_variation = &"MenuLink" if link else &"ExpressLink"
	button.custom_minimum_size.y = 40 if link else 46
	button.icon = null if _results else icon
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER if _results else HORIZONTAL_ALIGNMENT_LEFT

func set_more(opened: bool) -> void:
	commands.get_node("Actions").visible = not opened
	commands.get_node("Rule").visible = not opened and not _results
	commands.get_node("Navigation").visible = not opened
	extra.visible = opened

func set_sound(enabled: bool) -> void:
	%Sound.accessibility_name = "Son activé" if enabled else "Son coupé"
	_update_sound()

func _update_sound() -> void:
	%Sound.text = %Sound.accessibility_name if _results else ""
	%Sound.tooltip_text = "" if _results else %Sound.accessibility_name
	%Sound.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if _results else HORIZONTAL_ALIGNMENT_CENTER
	%Sound.size = Vector2(136, 43) if _results else Vector2(48, 48)

func _arrange() -> void:
	portrait = menu.size.aspect() < PORTRAIT_ASPECT
	var layout_scale := Vector2.ONE
	if portrait:
		layout_scale *= minf(PORTRAIT_MAX_SCALE, menu.size.y / PORTRAIT_MIN_LAYOUT_HEIGHT)
	if scale != layout_scale:
		scale = layout_scale
		_refresh_oversampling()
	size = menu.size / scale
	board.position = Vector2.ZERO
	rail.columns = 2 if portrait else 1
	commands.get_node("Actions/Space").visible = _results and not portrait
	commands.get_node("Actions").add_theme_constant_override("separation", 6 if portrait else 9)
	if not _results:
		_footer_height = 0.0
		var width := size.x * HOME_RATIO if _home else clampf(size.x * HOME_RATIO, 348, 412)
		board.size.x = size.x if portrait else roundf(width)
		rail.custom_minimum_size.x = board.size.x - 2 * INSET
		rail.add_theme_constant_override("v_separation", 42 if _home else 18)
		%HomeTitle.custom_minimum_size.y = minf(110, rail.custom_minimum_size.x * (0.12 if portrait else 0.27))
		center.anchor_bottom = 0.0
		center.offset_top = 27.0 if _home else INSET
		_fit_board()
		_place_fleet()
		return
	center.anchor_bottom = 1.0
	center.offset_bottom = 0
	var margin := 24.0 if portrait else 36.0
	var board_width := size.x if portrait else BOARD_WIDTH
	var header_end := 62.0 if portrait else 88.0
	$Board/Header.position = Vector2(margin, 16 if portrait else 40)
	$Board/HeaderLine.position = Vector2(margin, header_end - 1)
	$Board/HeaderLine.size = Vector2(board_width - 2.0 * margin, 1)
	center.offset_top = header_end
	rail.custom_minimum_size.x = board_width - 2.0 * margin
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
	if not _results:
		center.offset_bottom = center.offset_top + rail.get_combined_minimum_size().y
		board.size.y = size.y if _home and not portrait else center.offset_bottom + INSET
		if not _home and not portrait:
			board.position = Vector2(INSET, roundf((size.y - board.size.y) * 0.5))
		bottom.position = Vector2(INSET, board.size.y - 58)
		var width := rail.custom_minimum_size.x
		if portrait:
			width = (width - rail.get_theme_constant("h_separation")) * 0.5
		bottom.size = Vector2(width, 40)
		var corner := Vector2(size.x - INSET, (board.size.y if portrait else 0.0) + INSET)
		if _home and %ProfileMenu.icon != null:
			var profile: MenuButton = %ProfileMenu
			var font := profile.get_theme_font("font")
			var font_size := profile.get_theme_font_size("font_size")
			var width_used := font.get_string_size(profile.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			profile.size = Vector2(minf(248, ceilf(width_used) + 92), 48)
			profile.position = corner - Vector2(profile.size.x, 0)
			corner.x = profile.position.x - 12
		%Sound.position = corner - Vector2(%Sound.size.x, 0)
	elif portrait:
		board.size = Vector2(size.x, center.offset_top + rail.get_combined_minimum_size().y + 26)
		$Board/Edge.position = Vector2(0, board.size.y - 3)
		$Board/Edge.size = Vector2(board.size.x, 3)
	else:
		board.size = Vector2(BOARD_WIDTH, size.y - _footer_height)
		$Board/Edge.position = Vector2(BOARD_WIDTH - 3, 0)
		$Board/Edge.size = Vector2(3, board.size.y)
	panel.position = Vector2(0, board.size.y) if portrait else Vector2(board.size.x + 2 * board.position.x, 0)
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

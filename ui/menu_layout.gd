extends Control
## Le rail latéral se déploie en deux colonnes au-dessus du garage en fenêtre haute.

const PORTRAIT_ASPECT := 1.15
const PORTRAIT_MAX_SCALE := 1.5
const PORTRAIT_MIN_LAYOUT_HEIGHT := 756.0
const HOME_RATIO := 0.31
const INSET := 24.0

@onready var menu: Control = get_parent()
@onready var board: ColorRect = $Board
@onready var center: CenterContainer = $Board/Center
@onready var rail: GridContainer = $Board/Center/Rail
@onready var commands: VBoxContainer = $Board/Center/Rail/Commands
@onready var extra: VBoxContainer = $Board/Center/Rail/Commands/Extra
@onready var bottom: HBoxContainer = $Board/Bottom
@onready var fleet: PanelContainer = $Fleet
@onready var panel: PanelContainer = $MenuPanel

var portrait := false
var _home := false


func _ready() -> void:
	# Réserver la place du chevron même quand un nom long est tronqué.
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style: StyleBox = %Sound.get_theme_stylebox(state).duplicate()
		style.content_margin_right = 35
		%ProfileMenu.add_theme_stylebox_override(state, style)
	menu.resized.connect(_arrange)
	visibility_changed.connect(_refresh_oversampling, CONNECT_DEFERRED)
	rail.minimum_size_changed.connect(_fit_board)
	fleet.minimum_size_changed.connect(_place_fleet)
	_arrange()


func show_screen(home: bool) -> void:
	_home = home
	$Dimmer.visible = not home
	$Board/Card.visible = not home
	board.color = Color("11262d") if home else Color.TRANSPARENT
	bottom.visible = home
	%HelpKeys.visible = home
	%CommandsButton.visible = not home
	commands.get_node("Navigation").move_child(%Settings, 2 if home else 1)
	%Primary.get_node("Arrow").visible = home
	%LoadRun.visible = home
	%CoopStart.visible = home
	var target: Container = bottom if home else extra
	if %Quit.get_parent() != target:
		%Quit.reparent(target, false)
		if home:
			bottom.move_child(%Quit, 0)
	%Quit.theme_type_variation = &"MenuLink" if home else &"ExpressLink"
	%Quit.custom_minimum_size.y = 40 if home else 46
	set_more(false)
	_arrange()


func set_more(opened: bool) -> void:
	commands.get_node("Actions").visible = not opened
	commands.get_node("Rule").visible = not opened
	commands.get_node("Navigation").visible = not opened
	extra.visible = opened


func set_sound(enabled: bool) -> void:
	%Sound.accessibility_name = "Son activé" if enabled else "Son coupé"
	%Sound.tooltip_text = %Sound.accessibility_name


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
	commands.get_node("Actions").add_theme_constant_override("separation", 6 if portrait else 9)
	var width := size.x * HOME_RATIO if _home else clampf(size.x * HOME_RATIO, 348, 412)
	board.size.x = size.x if portrait else roundf(width)
	rail.custom_minimum_size.x = board.size.x - 2 * INSET
	rail.add_theme_constant_override("v_separation", 42 if _home else 18)
	%HomeTitle.custom_minimum_size.y = minf(110, rail.custom_minimum_size.x * (0.12 if portrait else 0.27))
	center.offset_top = 27.0 if _home else INSET
	_fit_board()
	_place_fleet()


func _refresh_oversampling() -> void:
	if not is_visible_in_tree():
		return
	# Godot 4.7 ne propage pas le changement d’échelle du parent au suréchantillonnage des enfants.
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED


func _fit_board() -> void:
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
	panel.position = Vector2(0, board.size.y) if portrait else Vector2(board.size.x + 2 * board.position.x, 0)
	panel.size = size - panel.position


func _place_fleet() -> void:
	fleet.reset_size()
	var left := (size.x - fleet.size.x) * 0.5 if portrait else size.x - fleet.size.x - 32
	fleet.position = Vector2(left, size.y - 25 - fleet.size.y).round()


func set_navigation_locked(locked: bool) -> void:
	board.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if locked else MOUSE_BEHAVIOR_INHERITED
	board.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if locked else FOCUS_BEHAVIOR_INHERITED

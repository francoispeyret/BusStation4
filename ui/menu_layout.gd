extends Control
## Repère des maquettes. Les pages et le bandeau partagent la même échelle,
## indépendamment du déplacement des caméras derrière eux.

const Pixel := preload("res://ui/pixel.gd")
const TeamCard := preload("res://ui/arcade/team_card.gd")
const TAB_X := [40, 180, 359, 558, 772, 951]
const TAB_W := [129, 168, 188, 203, 168, 62]
const FOLDER := [".#####.........", "#yyyyy########.", "#yyyyyyyyyyyyy#", "#yyyyyyyyyyyyy#",
	"#y#############", "#y#wwwwwwwwwww#", "#y#wwwwwwwwwww#", "##bbbbbbbbbbbb#",
	"##bbbbbbbbbbbb#", "##bbbbbbbbbbbb#", "#bbbbbbbbbbbb#.", "#bbbbbbbbbbbb#.", "#############.."]

@onready var menu := get_parent() as Control
@onready var board: Control = $Board
@onready var extra: Control = $Extra
@onready var fleet: Control = $Fleet
@onready var panel: PanelContainer = $MenuPanel
@onready var tabs: Array[Button] = [%PlayTab, %WorkshopButton, %HangarTab, %Scores, %Settings, %More]

var portrait := false
var location := 0
var travelling := false
var lobby := false
var more := false
var _active := 0
var _locked := false
var _play_icon: ImageTexture
var _result := false
var _score := Label.new()
var _team := Control.new()
var _marker := TextureRect.new()
var _wip := Label.new()
var _construction := Label.new()


func _ready() -> void:
	menu.resized.connect(refresh)
	_team.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_child(_team)
	board.add_child(_score)
	Pixel.label(_score, 48, 700, Pixel.GOLD, 8)
	_wip.text = "WORK IN PROGRESS"
	_construction.text = "Hangar en chantier"
	Pixel.label(_wip, 73, 700, Pixel.GOLD, 11)
	Pixel.label(_construction, 32, 600, Pixel.PAPER, 7)
	for label in [_wip, _construction]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(label)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	$MenuPanel/Content/Rule.hide()
	Pixel.label(%PanelTitle, 43, 700, Pixel.GOLD, 7)
	Pixel.button(%PanelBack)
	%PanelBack.custom_minimum_size = Vector2(158, 52)
	Pixel.button(%ProfileMenu, "cream", 23)
	Pixel.button(%Sound)
	Pixel.button(%Quit, "dark")
	Pixel.label(%HomeVersion, 21, 500, Pixel.PAPER, 5)
	Pixel.label(%CoachIndex, 18, 500, Color("80506b"))
	%Coach.clip_text = true
	Pixel.button(%Garage)
	Pixel.button(%Previous)
	Pixel.button(%Next)
	%Next.icon = _sprite(["#....","##...","###..","####.","#####","####.","###..","##...","#...."], 3)
	%Previous.icon = _sprite(["....#","...##","..###",".####","#####",".####","..###","...##","....#"], 3)
	var folder := _sprite(FOLDER, 3)
	for button: Button in [%LoadRun, %LoadCoopRun]:
		Pixel.button(button)
		button.icon = folder
	for button: Button in [%LoadRun, %LoadCoopRun, %Previous, %Next]:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for badge: Label in [%TalentBadge, %Wip]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Pixel.INK if badge == %Wip else Color("e9383b")
		bg.border_color = Pixel.INK
		bg.set_border_width_all(3)
		bg.set_corner_radius_all(4)
		badge.add_theme_stylebox_override("normal", bg)
		Pixel.label(badge, 19 if badge == %Wip else 21, 700, Pixel.GOLD if badge == %Wip else Pixel.WHITE)
	%TalentBadge.visibility_changed.connect(_style_tab.bind(1))
	%Wip.position = Vector2(125, 15)
	%Wip.size = Vector2(51, 27)
	%Sound.add_theme_color_override("icon_normal_color", Pixel.INK)
	%Sound.add_theme_color_override("icon_hover_color", Pixel.INK)
	%More.accessibility_name = "Plus"
	_marker.texture = _sprite(["#########",".#bbbbb#.","..#bbb#..","...#b#...","....#...."], 3)
	_marker.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_marker)
	Pixel.button(%SaveScore, "mint")
	%Initials.add_theme_font_size_override("font_size", 28)
	%Summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for button: Button in [%SaveRun, %BossDebugSelect, %GiantDebugSelect, %Home, %CommandsButton,
			%EndRun, %MoreBack, %CinematicButton, %HelpKeys, %Updates, %Benchmark, %Credits]:
		var kind := "gold" if button == %CinematicButton else "cream"
		Pixel.button(button, "coral" if button == %EndRun else kind, 26)
	refresh()


func _sprite(rows: Array, unit: int) -> ImageTexture:
	var image := Image.create_empty(rows[0].length() * unit, rows.size() * unit, false, Image.FORMAT_RGBA8)
	var palette := {"#": Pixel.INK, "w": Pixel.PAPER, "y": Color("d98736"), "b": Pixel.GOLD}
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key != ".":
				image.fill_rect(Rect2i(x * unit, y * unit, unit, unit), palette[key])
	return ImageTexture.create_from_image(image)


func show_screen() -> void:
	_result = false
	_score.hide()
	_team.hide()
	for card in _team.get_children():
		card.queue_free()
	location = 0
	more = false
	lobby = false
	travelling = false
	refresh()


func set_more(opened: bool) -> void:
	more = opened
	refresh()


func set_sound(enabled: bool) -> void:
	%Sound.accessibility_name = "Son activé" if enabled else "Son coupé"
	%Sound.tooltip_text = %Sound.accessibility_name


func set_navigation_locked(locked: bool) -> void:
	_locked = locked
	refresh()


func _place(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x, y).round()
	node.size = Vector2(width, height)


func refresh() -> void:
	if not is_node_ready() or minf(menu.size.x, menu.size.y) <= 0.0:
		return
	scale = Vector2.ONE * minf(menu.size.x / 1280.0, menu.size.y / 720.0)
	size = menu.size / scale
	portrait = size.aspect() < 1.15
	_wip.visible = location == 2 and not travelling
	_construction.visible = _wip.visible
	_place(_wip, 0, size.y * 0.5 - 90, size.x, 95)
	_place(_construction, 0, size.y * 0.5 + 6, size.x, 52)
	var home: bool = menu.home
	var page := panel.visible
	var extra_page := more and not page and not travelling
	var main := not page and not more and location == 0 and not travelling and not lobby
	board.visible = main or (home and extra_page)
	extra.visible = extra_page
	fleet.visible = home and main
	$Dimmer.visible = page or not home
	%ProfileMenu.visible = home and menu.signed_in
	%Sound.visible = home or not page
	%Quit.visible = (home and board.visible) or (not home and extra_page)
	%HomeVersion.visible = home and %Quit.visible
	%HomeTitle.visible = home and extra_page
	%Title.visible = not home
	%CommandsButton.visible = not home
	%Primary.visible = main
	%LoadRun.visible = home and main
	%LoadCoopRun.visible = home and main
	%Coop.visible = home and main
	%MoreBack.visible = not home
	%CinematicButton.visible = home
	%Updates.visible = home
	%More.text = "+" if home else "Plus"
	_marker.visible = home
	var inset := roundf((size.x - 1280.0) / 2.0)
	_active = location
	if more:
		_active = 5
	if page:
		if menu.panel_opener == %Settings:
			_active = 4
		elif menu.panel_opener == %Scores:
			_active = 3
	var subhead := not (home and _active in [3, 4])
	$MenuPanel/Content/Header.visible = subhead
	var top := 113 if home else 38
	_place(panel, inset + 54, top, 1172, size.y - top - 35)
	_place(%Sound, inset + 1042 if home else size.x - 108, 29, 60, 54)
	_place(%ProfileMenu, inset + 1113, 29, 127, 54)
	for button: Button in tabs + [%ProfileMenu, %Sound]:
		button.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if _locked else MOUSE_BEHAVIOR_INHERITED
		button.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if _locked else FOCUS_BEHAVIOR_INHERITED
	for i in tabs.size():
		var tab := tabs[i]
		tab.visible = home or (i >= 3 and main)
		if home:
			_style_tab(i)
			_place(tab, inset + TAB_X[i], 26, TAB_W[i], 61)
			if i == _active:
				_marker.position = tab.position + Vector2(tab.size.x * 0.5 - 13, 58)
		else:
			Pixel.button(tab, "cream", 24)
	if home:
		_home_actions(inset)
	else:
		_race_actions()


func _style_tab(index: int) -> void:
	var badge_space := 62 if index == 2 else 0
	if index == 1 and %TalentBadge.visible:
		badge_space = 44
	Pixel.button(tabs[index], "gold" if index == _active else "cream", 41 if index == 5 else 30, badge_space)


func _home_actions(inset: float) -> void:
	_place(board, inset, 0, 530, 568)
	_place(extra, inset + 50, 266, 397, 330)
	_place(%Summary, 552, 132, 640, 96)
	%Summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Pixel.label(%Summary, 29, 700, Pixel.PAPER, 7)
	if more:
		_place(%HomeTitle, 50, 128, 397, 99)
		for i in 5:
			_place([%CinematicButton, %HelpKeys, %Updates, %Benchmark, %Credits][i], 0, 65 * i, 397, 55)
	_place(%Quit, inset + 48, size.y - 96, 144, 51)
	_place(%HomeVersion, inset + 210, size.y - 86, 180, 34)
	for i in 2:
		var action: Button = [%Primary, %Coop][i]
		Pixel.button(action, "solo" if i == 0 else "coop", 42)
		action.icon = _arrow()
		action.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(action, 50, 262 + i * 107, 365, 90)
		_place([%LoadRun, %LoadCoopRun][i], 425, 262 + i * 107, 90, 90)
	_place(fleet, inset + 720, size.y - 113, 508, 70)
	_place(%Guidance, 0, 0, 158, 70)
	_place(%Previous, 169, 0, 54, 70)
	_place(%Garage, 230, 0, 217, 70)
	_place(%CoachIndex, 10, 4, 197, 24)
	_place(%Coach, 10, 23, 197, 38)
	_place(%Next, 454, 0, 54, 70)


func _arrow() -> ImageTexture:
	if not _play_icon:
		_play_icon = _sprite(["...##.....","...#w#....","...#ww#...","...#www#..","...#wwww#.",
			"...#wwwww#","...#wwww#.","...#www#..","...#ww#...","...#w#....","...##....."], 3)
	return _play_icon


func set_race_info(result: bool, points: String, session, distance: Callable) -> void:
	_result = result
	_score.visible = not points.is_empty()
	_score.text = points
	_team.visible = session != null
	if session:
		for i in 2:
			var card := TeamCard.new()
			var player = session.race.players[i]
			card.setup(i, player, distance.call(player.distance), i == session.local_players()[0], %ProfileMenu)
			card.position.y = 151 * i
			_team.add_child(card)


func _race_actions() -> void:
	_place(board, 54, 0, 570, 700)
	_place(extra, 54, 168, 365, 420)
	_team.position = Vector2(size.x - 472, 155 if _result else 197)
	%Primary.icon = null
	Pixel.button(%Primary, "gold", 28)
	Pixel.label(%Title, 56, 700, Pixel.PAPER, 8)
	_place(%Title, 0, 36, 740, 72)
	Pixel.label(%Summary, 25, 600, Pixel.PAPER, 5)
	%Summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place(%Summary, 0, 167 if _score.visible else 100, 670, 68)
	_place(_score, 0, 109, 650, 63)
	if more:
		_place(%Quit, 54, 464, 350, 54)
		var y := 30
		for b: Button in [%MoreBack, %HelpKeys, %Benchmark, %Credits]:
			if b.visible:
				_place(b, 0, y, 350, 54)
				y += 67
		return
	if _result:
		_results()
		return
	var y := 184
	for b: Button in [%Primary, %SaveRun, %CommandsButton, %Scores, %Settings, %More, %EndRun]:
		if b.visible:
			_place(b, 0 if b.get_parent() == board else 54, y, 357, 54)
			y += 64
	_place(%Home, size.x - 472, 524, 364, 54)


func _results() -> void:
	var y := 251 if _score.visible else 191
	if %Signing.visible:
		_place(%Signing, 0, y, 382, 54)
		y += 88
	for b: Button in [%Primary, %BossDebugSelect, %GiantDebugSelect, %Home]:
		if b.visible:
			_place(b, 0, y, 382, 54)
			y += 66
	for i in 4:
		var b: Button = [%CommandsButton, %Scores, %Settings, %More][i]
		Pixel.button(b, "cream", 23)
		_place(b, (0 if i == 0 else 54) + (i % 2) * 196, y + 8 + floori(i / 2.0) * 61, 186, 51)

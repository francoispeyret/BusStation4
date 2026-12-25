extends Control
## Repère des maquettes. Les pages et le bandeau partagent la même échelle,
## indépendamment du déplacement des caméras derrière eux.

const Pixel := preload("res://ui/pixel.gd")
const TeamCard := preload("res://ui/arcade/team_card.gd")
const TAB_W := [61, 152, 152, 200, 170, 61]
const MODE_ICONS := [preload("res://ui/icons/solo.svg"), preload("res://ui/icons/coop.svg")]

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
var _station := 0.0
var _approach := 0.0
var _active := 0
var _locked := false
var _result := false
var _score := Label.new()
var _team := Control.new()
var _construction := Label.new()


func _ready() -> void:
	menu.resized.connect(refresh)
	_team.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_child(_team)
	board.add_child(_score)
	Pixel.label(_score, 48, 700, Pixel.GOLD, 8)
	_construction.text = "Hangar en chantier"
	Pixel.label(_construction, 32, 600, Pixel.PAPER, 5)
	_construction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_construction.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_construction)
	var surface := Pixel.box("panel").duplicate() as StyleBoxFlat
	surface.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", surface)
	$MenuPanel/Content/Rule.hide()
	Pixel.label(%PanelTitle, 43, 700, Pixel.GOLD)
	Pixel.button(%PanelBack)
	%PanelBack.custom_minimum_size = Vector2(158, 52)
	Pixel.button(%ProfileMenu)
	Pixel.button(%Quit, "dark")
	Pixel.label(%HomeVersion, 21, 500, Pixel.PAPER, 5)
	Pixel.label(%CoachIndex, 18, 500, Color("80506b"))
	%Coach.clip_text = true
	Pixel.button(%Garage)
	Pixel.button(%Previous)
	Pixel.button(%Next)
	%Next.icon = preload("res://ui/icons/next.svg")
	%Previous.icon = preload("res://ui/icons/previous.svg")
	%WorkshopButton.icon = preload("res://ui/icons/wrench.svg")
	%HangarTab.icon = preload("res://ui/icons/hangar.svg")
	for tab: Button in [%WorkshopButton, %HangarTab, %Scores, %Settings]:
		tab.add_theme_constant_override("h_separation", 8)
	for button: Button in [%LoadRun, %LoadCoopRun]:
		Pixel.button(button)
		button.icon = preload("res://ui/icons/load-run.svg")
	for button: Button in [%LoadRun, %LoadCoopRun, %Previous, %Next]:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var badge_bg := StyleBoxFlat.new()
	badge_bg.bg_color = Color("e9383b")
	badge_bg.border_color = Pixel.INK
	badge_bg.set_border_width_all(1)
	badge_bg.set_corner_radius_all(16)
	%TalentBadge.add_theme_stylebox_override("normal", badge_bg)
	Pixel.label(%TalentBadge, 21, 700, Pixel.WHITE)
	%More.accessibility_name = "Plus"
	Pixel.button(%SaveScore, "mint")
	%Initials.add_theme_font_size_override("font_size", 28)
	%Summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for button: Button in [%SaveRun, %BossDebugSelect, %GiantDebugSelect, %Home, %CommandsButton,
			%EndRun, %MoreBack, %CinematicButton, %HelpKeys, %Updates, %Benchmark, %Credits]:
		var kind := "gold" if button == %CinematicButton else "cream"
		Pixel.button(button, "coral" if button == %EndRun else kind, 26)
	refresh()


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


func set_navigation_locked(locked: bool) -> void:
	_locked = locked
	refresh()


func _place(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x, y).round()
	node.size = Vector2(width, height)


func refresh() -> void:
	if not is_node_ready() or minf(menu.size.x, menu.size.y) <= 0.0:
		return
	scale = Vector2.ONE * Pixel.fit(menu.size)
	size = menu.size / scale
	portrait = size.aspect() < 1.15
	_construction.visible = location == 2 and not travelling
	_place(_construction, 0, size.y - 78, size.x, 52)
	var home: bool = menu.home
	var page := panel.visible
	var extra_page := more and not page and not travelling
	var main := not page and not more and location == 0 and not travelling and not lobby
	var driving_seat: bool = home and main and not %Next.disabled
	if not driving_seat:
		%Cockpit.release_layout(travelling)
	board.visible = main or (home and extra_page)
	extra.visible = extra_page
	fleet.visible = home and main
	$Dimmer.visible = page or not home
	%ProfileMenu.visible = home and not menu.profile.is_empty()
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
	%Scores.icon = preload("res://ui/icons/trophy.svg") if home else null
	%Settings.icon = preload("res://ui/icons/sliders.svg") if home else null
	var inset := roundf((size.x - 1280.0 / Pixel.UI_SCALE) / 2.0)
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
	var center := (size - Vector2(1280, 720)) * 0.5
	_place(panel, center.x + 54, center.y + top, 1172, 720 - top - 35)
	_place(%ProfileMenu, size.x - inset - 101, 26, 61, 61)
	for button: Button in tabs + [%ProfileMenu]:
		button.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if _locked else MOUSE_BEHAVIOR_INHERITED
		button.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if _locked else FOCUS_BEHAVIOR_INHERITED
	var tab_x := inset + 40
	for i in tabs.size():
		var tab := tabs[i]
		tab.visible = home or (i >= 3 and main)
		if home:
			Pixel.button(tab, "gold" if i == _active else "cream", 41 if i == 5 else 30, 13)
			_place(tab, tab_x, 26, TAB_W[i], 61)
			tab_x += TAB_W[i] + 11
		else:
			Pixel.button(tab, "cream", 24)
	if driving_seat or travelling:
		var fit: Vector2 = Vector2.ONE * %Cockpit.fit(menu.size)
		if travelling:
			%Cockpit.arrange(menu.size / fit, true, fit / scale)
			travel_frame(_station, _approach)
			return
		scale = fit
		size = menu.size / scale
		board.position = Vector2.ZERO
		board.size = size
		%Summary.hide()
		%Cockpit.arrange(size)
	elif home:
		_home_actions(inset)
	else:
		_race_actions()


func travel_frame(station: float, approach: float) -> void:
	_station = station
	_approach = approach
	%Cockpit.travel_frame(station, approach)
	# Le bandeau suit le bord du pare-soleil, sans doubler les touches de la cabine.
	var y := lerpf(-105, 26, smoothstep(.40, .73, approach))
	for tab: Button in tabs + [%ProfileMenu]:
		tab.position.y = y
		tab.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if y < 0 or _locked else FOCUS_BEHAVIOR_INHERITED


func _home_actions(inset: float) -> void:
	var vertical := (size.y - 720) * 0.5
	_place(board, inset, vertical, 530, 568)
	_place(extra, inset + 50, vertical + 266, 397, 330)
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
		Pixel.button(action, "solo" if i == 0 else "coop", 42, 22)
		action.icon = MODE_ICONS[i]
		action.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(action, 50, 262 + i * 107, 365, 90)
		_place([%LoadRun, %LoadCoopRun][i], 425, 262 + i * 107, 90, 90)
	_place(fleet, size.x - inset - 560, size.y - 113, 508, 70)
	_place(%Guidance, 0, 0, 158, 70)
	_place(%Previous, 169, 0, 54, 70)
	_place(%Garage, 230, 0, 217, 70)
	_place(%CoachIndex, 10, 4, 197, 24)
	_place(%Coach, 10, 23, 197, 38)
	_place(%Next, 454, 0, 54, 70)


func set_race_info(result: bool, points: String, session, distance: Callable) -> void:
	_result = result
	_score.visible = not points.is_empty()
	_score.text = points
	_team.visible = session != null
	if session:
		for i in 2:
			var card := TeamCard.new()
			var player = session.race.players[i]
			card.setup(i, player, distance.call(player.distance), menu.profile if i == session.local_players()[0] else {})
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

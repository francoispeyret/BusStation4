extends Control
## Repère des maquettes. Les pages et le bandeau partagent la même échelle,
## indépendamment du déplacement des caméras derrière eux.

const Pixel := preload("res://ui/pixel.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const Folder := preload("res://ui/cockpit/folder.gd")
const TeamCard := preload("res://ui/arcade/team_card.gd")
const TAB_W := [61, 152, 152, 200, 170, 61]
const MODE_ICONS := [preload("res://ui/icons/solo.svg"), preload("res://ui/icons/coop.svg")]

@onready var menu := get_parent() as Control
@onready var board: Control = $Board
@onready var extra: Control = $Extra
@onready var fleet: Control = $Fleet
@onready var panel: PanelContainer = $MenuPanel
@onready var tabs: Array[Button] = [%PlayTab, %WorkshopButton, %HangarTab, %Scores, %Settings, %More]

var previous_station := Button.new()
var next_station := Button.new()
var station_modal := false:
	set(value):
		station_modal = value
		_update_arrows()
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
var _folder := Folder.new()
var _score := Label.new()
var _team := Control.new()


func _ready() -> void:
	menu.resized.connect(refresh)
	for arrow in [previous_station, next_station]:
		add_child(arrow)
		Pixel.button(arrow, "dark")
		arrow.draw.connect(_draw_arrow.bind(arrow))
		arrow.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	next_station.accessibility_name = "Aller au hangar"
	next_station.focus_neighbor_left = next_station.get_path_to(previous_station)
	_team.mouse_filter = MOUSE_FILTER_IGNORE
	board.add_child(_team)
	board.add_child(_score)
	Pixel.label(_score, 48, 700, Pixel.GOLD, 8)
	_folder.name = "RaceFolder"
	add_child(_folder)
	move_child(_folder, panel.get_index())
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	Page.label(%PanelTitle, 43, 700)
	Page.button(%PanelBack)
	Page.button(%Benchmark, true)
	%Benchmark.icon = Page.mark(&"BenchmarkPanel")
	%Benchmark.add_theme_constant_override("icon_max_width", 32)
	%Benchmark.add_theme_constant_override("h_separation", 9)
	%PanelBack.icon = preload("res://ui/icons/previous.svg")
	%PanelBack.custom_minimum_size = Vector2(158, 52)
	%Benchmark.custom_minimum_size = Vector2(248, 52)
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
			%EndRun, %MoreBack, %CinematicButton, %HelpKeys, %Updates, %Credits]:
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


func _draw_arrow(arrow: Button) -> void:
	var direction := 1.0 if arrow == next_station else -1.0
	var center := arrow.size * .5
	var tail := center - Vector2(direction * 7, 0)
	var tip := center + Vector2(direction * 8, 0)
	var color := Pixel.PAPER if arrow.is_hovered() or arrow.has_focus() else Color("ffd16b")
	arrow.draw_polyline([tail + Vector2.UP * 16, tip, tail + Vector2.DOWN * 16], color, 5, true)


func _update_arrows() -> void:
	var overview := location > 0 and not travelling and not station_modal and not _locked
	previous_station.visible = overview
	next_station.visible = overview and location == 1
	previous_station.accessibility_name = "Revenir au cockpit" if location == 1 else "Aller au garage"
	previous_station.focus_neighbor_right = previous_station.get_path_to(next_station) if location == 1 else NodePath()
	_place(previous_station, 16, size.y * .5 - 40, 58, 80)
	_place(next_station, size.x - 74, size.y * .5 - 40, 58, 80)


func refresh() -> void:
	if not is_node_ready() or minf(menu.size.x, menu.size.y) <= 0.0:
		return
	scale = Vector2.ONE * Pixel.fit(menu.size)
	size = menu.size / scale
	portrait = size.aspect() < 1.15
	_update_arrows()
	var home: bool = menu.home
	var page := panel.visible or lobby
	%Benchmark.visible = not %Benchmark.disabled and menu.active_panel == %CabinetOptions.get_node("SettingsPanel")
	var extra_page := more and not page and not travelling
	var main := not page and not more and location == 0 and not travelling
	# La remise des clés conserve le cadrage extérieur jusqu’à la fin de la présentation.
	var driving_seat: bool = home and ((main and not %Next.disabled) or extra_page)
	if _folder.visible and (home or not page):
		_folder.present(null, home or %Road._stage.reduced_motion)
	if not driving_seat and (not page or not home):
		%Cockpit.release_layout(travelling)
	board.visible = main
	extra.visible = extra_page
	fleet.visible = home and (main or driving_seat)
	$Dimmer.visible = not home
	%ProfileMenu.visible = home and not page and not menu.profile.is_empty()
	var pause_actions: bool = menu.race_pause and main
	%HelpKeys.visible = extra_page or pause_actions
	%Quit.visible = driving_seat or (not home and extra_page) or pause_actions
	%HomeVersion.visible = driving_seat
	%HomeTitle.hide()
	%Title.visible = not home
	%CommandsButton.visible = not home and not menu.race_pause
	%Primary.visible = main
	%LoadRun.visible = home and main
	%LoadCoopRun.visible = home and main
	%Coop.visible = home and main
	%MoreBack.visible = extra_page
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
		for tab in tabs:
			tab.hide()
		panel.size = Vector2(1160, 514)
		if not home:
			# Pendant une pause ou au bilan, seule la feuille doit être rendue.
			panel.material = null
			_folder.arrange(size, false)
			_folder.present(panel, %Road._stage.reduced_motion)
			return
		scale = Vector2.ONE * %Cockpit.fit(menu.size)
		size = menu.size / scale
		var document: Control = owner.coop.menu if lobby else panel
		%Cockpit.arrange(size, more, false, Vector2.ONE, document)
		return
	if location > 0 or travelling:
		for tab in tabs:
			tab.hide()
		%ProfileMenu.hide()
		if travelling:
			var fit: Vector2 = Vector2.ONE * %Cockpit.fit(menu.size)
			%Cockpit.arrange(menu.size / fit, false, true, fit / scale)
			travel_frame(_station, _approach)
		return
	if home:
		for i in 2:
			var action: Button = [%Primary, %Coop][i]
			Pixel.button(action, "solo" if i == 0 else "coop", 42, 22)
			action.icon = MODE_ICONS[i]
			action.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place(%ProfileMenu, size.x - inset - 101, 26, 61, 61)
	for button: Button in tabs + [%ProfileMenu]:
		button.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if _locked else MOUSE_BEHAVIOR_INHERITED
		button.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED if _locked else FOCUS_BEHAVIOR_INHERITED
	var tab_x := inset + 40
	for i in tabs.size():
		var tab := tabs[i]
		if menu.race_pause:
			tab.visible = main and tab == %Settings
		else:
			tab.visible = (home and (tab != %More or not %Next.disabled)) or (not home and i >= 3 and main)
		if home:
			Pixel.button(tab, "gold" if i == _active else "cream", 41 if i == 5 else 30, 13)
			_place(tab, tab_x, 26, TAB_W[i], 61)
			tab_x += TAB_W[i] + 11
		else:
			Pixel.button(tab, "cream", 24)
	if driving_seat:
		var fit: Vector2 = Vector2.ONE * %Cockpit.fit(menu.size)
		scale = fit
		size = menu.size / scale
		board.position = Vector2.ZERO
		board.size = size
		extra.position = Vector2.ZERO
		extra.size = size
		for tab: Button in [%WorkshopButton, %HangarTab, %Settings, %More]:
			tab.visible = main
		%Summary.hide()
		%Cockpit.arrange(size, more)
	elif home:
		_home_actions(inset)
	else:
		_race_actions()


func travel_frame(station: float, approach: float) -> void:
	_station = station
	_approach = approach
	%Cockpit.travel_frame(station, approach)


func _home_actions(inset: float) -> void:
	var vertical := (size.y - 720) * 0.5
	_place(board, inset, vertical, 530, 568)
	_place(%Summary, 552, 132, 640, 96)
	%Summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Pixel.label(%Summary, 29, 700, Pixel.PAPER, 7)
	for i in 2:
		var action: Button = [%Primary, %Coop][i]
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
		_place(%MoreBack, 0, 30, 350, 54)
		_place(%HelpKeys, extra.position.x, extra.position.y + 97, 350, 54)
		_place(%Credits, 0, 164, 350, 54)
		_place(%Quit, 54, 399, 350, 54)
		return
	if _result:
		_results()
		return
	var y := 184
	var actions := [%Primary, %SaveRun, %Settings, %HelpKeys, %EndRun, %Quit] if menu.race_pause else [
		%Primary, %SaveRun, %CommandsButton, %Scores, %Settings, %More, %EndRun]
	for b: Button in actions:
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

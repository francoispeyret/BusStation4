extends Control
## Navigation du menu principal, des pages annexes et du focus à la manette.

signal leaving_credits
signal returning_to_road

const ExtraPages := preload("res://ui/arcade/extra_pages.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const DebugSelector := preload("res://ui/arcade/debug_selector.gd")
const CREDIT_FILES := ["cinematic-audio", "trailer-audio", "bus-engine", "shield-break", "taxi-boss-audio", "alien-boss-audio",
	"spider-boss-audio", "snowplow-boss-audio", "jackie-boss-audio", "surfer-boss-audio", "gwen-boss-audio",
	"michu-boss-audio", "ArchivoBlack-OFL", "Rubik-OFL", "Quicksand-OFL", "godot-cpp"]

var _pages := ExtraPages.new()
var active_panel: Control
var panel_opener: Button
var _settings_from: Button
var home := true
var race_pause := false
var profile := {}
var gamepad_ui: GamepadUI
var _can_sign: Callable

@onready var layout := $Layout


func setup(gamepad: GamepadUI, can_sign: Callable) -> void:
	gamepad_ui = gamepad
	_pages.setup(self)
	_can_sign = can_sign
	%HomeVersion.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	%UpdatePanel.navigation_changed.connect(_sync_panel_navigation)
	%Scores.pressed.connect(open_scores)
	%Settings.pressed.connect(_open_settings)
	%More.pressed.connect(set_more.bind(true))
	%MoreBack.pressed.connect(set_more.bind(false))
	%CommandsButton.pressed.connect(_open_commands.bind(%CommandsButton))
	%HelpKeys.pressed.connect(_open_guide)
	%SeeKeys.pressed.connect(_open_commands.bind(%SeeKeys))
	%Updates.pressed.connect(_open_updates)
	%PanelBack.pressed.connect(close_panel)
	%Credits.pressed.connect(show_credits)
	%Quit.pressed.connect(get_tree().quit)


func prepare(at_home: bool, title: String, summary: String, action: String, paused := false) -> void:
	home = at_home
	race_pause = paused
	set_panel(null)
	%Title.text = title
	%Summary.text = summary
	%Summary.visible = not summary.is_empty()
	%Primary.text = action
	%Signing.visible = _can_sign.call()
	layout.show_screen()
	if not home:
		%Primary.disabled = false
		%Primary.tooltip_text = ""


func hide_for_drive() -> void:
	home = false
	set_panel(null)
	hide()


func dismiss_panel() -> bool:
	set_panel(null)
	return active_panel == null


# Un panneau ouvert reçoit la suite de l’événement via Godot. L’arcade ne
# doit ni piloter le bus ni déclencher la pause derrière ce panneau.
func handle_input(event: InputEvent, selector: DebugSelector) -> bool:
	if %Cockpit.visor.is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		%Cockpit.fold()
		return true
	if %Signing.is_visible_in_tree() and gamepad_ui.handle_text(event, %Initials, %SaveScore, true):
		get_viewport().set_input_as_handled()
		return true
	if active_panel != null:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is TabBar and active_panel.is_ancestor_of(focus) and _move_tab(focus, event):
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel") and not gamepad_ui.is_option_open():
			get_viewport().set_input_as_handled()
			close_panel()
		elif active_panel == %LevelTestPanel and selector.handle_gamepad(event):
			get_viewport().set_input_as_handled()
		return true
	if layout.extra.is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_more(false)
		return true
	return false


# Le bandeau ne doit pas intercepter une direction destinée aux onglets internes.
func _move_tab(bar: TabBar, event: InputEvent) -> bool:
	var direction := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
	if direction == 0:
		return false
	var index := bar.current_tab + direction
	if index == bar.tab_count and bar == %CabinetOptions.get_node("%ScoreTabs"):
		%CabinetOptions.get_node("%Legacy").grab_focus()
		return true
	if index < 0 or index >= bar.tab_count:
		return false
	bar.current_tab = index
	bar.grab_focus()
	return true


func set_panel(panel: Control, title := "", opener: Button = null, entry: Control = null) -> void:
	# En LAN, le partenaire peut reprendre la course pendant la projection.
	if active_panel == %CreditsPanel and panel != %CreditsPanel:
		leaving_credits.emit()
	var leaving_update := active_panel == %UpdatePanel and panel != %UpdatePanel
	if leaving_update and not %UpdatePanel.can_leave():
		return
	if panel != null and home and (layout.lobby or layout.location != 0 or layout.travelling):
		returning_to_road.emit()
	if panel != null and opener in [%Scores, %Settings]:
		layout.more = false
	if active_panel != null and active_panel != panel:
		active_panel.hide()
	active_panel = panel
	panel_opener = opener
	if panel == %CabinetOptions.get_node("SettingsPanel"):
		_settings_from = opener
	elif panel != %BenchmarkPanel:
		_settings_from = null
	if leaving_update:
		%UpdatePanel.cancel()
	%MenuPanel.visible = panel != null
	for link: Button in [%Scores, %Settings, %Updates, %CommandsButton, %HelpKeys]:
		link.set_pressed_no_signal(link == opener)
	if panel != null:
		%PanelTitle.text = title
		%MenuPanel.get_node("Content/Header/PageIcon").texture = ExtraPages.mark(panel.name)
		panel.show()
	_sync_panel_navigation()
	update_focus_links()
	if panel != null:
		(entry if entry != null else %PanelBack).grab_focus()


func close_panel() -> void:
	if panel_opener == %Benchmark:
		# Le raccourci de l’aide et celui de la pause ouvrent les mêmes réglages.
		# Après un test lancé en course, le rapport revient aux réglages de la pause.
		set_panel(%CabinetOptions.get_node("SettingsPanel"), %Settings.text,
			_settings_from if _settings_from else %Settings, %Benchmark)
		return
	if panel_opener == %SeeKeys:
		_open_guide()
		return
	if panel_opener in [%BossDebug, %GiantDebug, %LevelTest]:
		var entry := panel_opener
		show_credits()
		entry.grab_focus()
		return
	var opener := panel_opener
	set_panel(null)
	if active_panel == null:
		if opener == %Scores and %Cockpit.visible:
			opener = %Cockpit.get_node("Ranking")
		if is_instance_valid(opener) and opener.is_visible_in_tree() and not opener.disabled:
			opener.grab_focus()
		else:
			focus_entry()


func _sync_panel_navigation() -> void:
	var updating := active_panel == %UpdatePanel
	var locked: bool = updating and not %UpdatePanel.can_leave()
	%PanelBack.disabled = locked
	%PanelBack.text = %UpdatePanel.back_label() if updating else "Retour"
	layout.set_navigation_locked(locked)
	if updating and not locked and get_viewport().gui_get_focus_owner() == null:
		%PanelBack.grab_focus()


func set_more(opened: bool) -> void:
	if race_pause and opened:
		return
	set_panel(null)
	if active_panel != null:
		return
	if home and (layout.lobby or layout.location != 0 or layout.travelling):
		returning_to_road.emit()
	%Signing.visible = not opened and _can_sign.call()
	layout.set_more(opened)
	update_focus_links()
	if opened:
		focus_entry()
	else:
		%More.grab_focus()


func _open_guide() -> void:
	set_panel(%Guide, %HelpKeys.text, %HelpKeys, %SeeKeys)


func _open_commands(opener: Button) -> void:
	var tabs: TabContainer = %CabinetOptions.get_node("%SettingsTabs")
	tabs.current_tab = %CabinetOptions.get_node("%Clavier").get_index()
	set_panel(%CabinetOptions.get_node("SettingsPanel"), %Settings.text, opener, tabs.get_tab_bar())


func _open_settings() -> void:
	var tabs: TabContainer = %CabinetOptions.get_node("%SettingsTabs")
	set_panel(%CabinetOptions.get_node("SettingsPanel"), %Settings.text, %Settings, tabs.get_tab_bar())


func open_scores(notice := "", opener: Button = null, resumed := false) -> void:
	%CabinetOptions.refresh_scores(notice, resumed)
	set_panel(%CabinetOptions.get_node("ScoresPanel"), "Classement", opener if opener != null else %Scores,
		%CabinetOptions.get_node("%ScoreTabs"))


func _open_updates() -> void:
	set_panel(%UpdatePanel, %Updates.text, %Updates, %UpdatePanel.entry_control())


func show_credits() -> void:
	%BossDebug.visible = home
	%GiantDebug.visible = home
	%LevelTest.visible = home
	if %CreditsText.text.is_empty():
		var sections := PackedStringArray()
		for file in CREDIT_FILES:
			sections.append(FileAccess.get_file_as_string("res://credits/%s.txt" % file))
		sections.append("Moteur Godot\n\n" + Engine.get_license_text())
		for component in Engine.get_copyright_info():
			sections.append(component.name)
			for part in component.parts:
				sections.append("\n".join(part.copyright) + "\n" + part.license)
		var licenses := Engine.get_license_info()
		for license_name in licenses:
			sections.append(license_name + "\n" + licenses[license_name])
		%CreditsText.text = "\n\n".join(sections)
	set_panel(%CreditsPanel, %Credits.text, %Credits)


func focus_entry() -> void:
	var first: Button = %CinematicButton if home else %MoreBack
	for button: Button in [first, %Primary, %HelpKeys, %Next, %CommandsButton, %Scores]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return


func update_focus_links() -> void:
	if active_panel:
		var bar: TabBar = %CabinetOptions.get_node("%SettingsTabs").get_tab_bar()
		var above: Button = %Benchmark if %Benchmark.visible else %PanelBack
		bar.focus_neighbor_top = bar.get_path_to(above)
		%Benchmark.focus_neighbor_bottom = %Benchmark.get_path_to(bar)
		%PanelBack.focus_neighbor_bottom = NodePath()
		if active_panel == %CreditsPanel:
			%PanelBack.focus_neighbor_bottom = %PanelBack.get_path_to(%TrailerButton)
		elif active_panel == %CabinetOptions.get_node("SettingsPanel"):
			%PanelBack.focus_neighbor_bottom = %PanelBack.get_path_to(bar)
		return
	if home and %Cockpit.visible and not layout.travelling:
		%Cockpit.focus_links()
		return
	var active := not gamepad_ui.confirm_glyph().is_empty()
	%Scores.focus_neighbor_bottom = %Scores.get_path_to(%Guidance) if home and %Fleet.visible and not %Guidance.disabled else NodePath()
	if home:
		%Primary.focus_neighbor_top = %Primary.get_path_to(%PlayTab)
		%PlayTab.focus_neighbor_bottom = %PlayTab.get_path_to(%Primary) if %Primary.visible and not %Primary.disabled else NodePath()
	else:
		%Primary.focus_neighbor_top = NodePath()
	var garage: Control = %Guidance if active and %Fleet.visible and not %Guidance.disabled else null
	var commands: Control = %Primary
	if layout.extra.visible:
		commands = %MoreBack
	elif %Primary.disabled:
		commands = %Coop if home else %CommandsButton
	for control: Control in [%Primary, %LoadRun, %Coop, %LoadCoopRun,
			%Home, %BossDebugSelect, %GiantDebugSelect, %CommandsButton, %EndRun,
			%MoreBack, %HelpKeys, %Updates, %CinematicButton, %Credits, %Quit]:
		control.focus_neighbor_right = control.get_path_to(garage) if garage else NodePath()
	if home and %Fleet.visible:
		if not %LoadRun.disabled:
			%Primary.focus_neighbor_right = %Primary.get_path_to(%LoadRun)
		if not %LoadCoopRun.disabled:
			%Coop.focus_neighbor_right = %Coop.get_path_to(%LoadCoopRun)
	%Guidance.focus_neighbor_left = %Guidance.get_path_to(commands) if garage else NodePath()
	%More.focus_neighbor_right = %More.get_path_to(%ProfileMenu) if %ProfileMenu.visible else NodePath()
	%ProfileMenu.focus_neighbor_left = %ProfileMenu.get_path_to(%More)
	%ProfileMenu.focus_neighbor_bottom = %ProfileMenu.get_path_to(%Next) if garage else NodePath()
	%Next.focus_neighbor_top = %Next.get_path_to(%ProfileMenu) if %ProfileMenu.visible else NodePath()
	var signing: bool = active and %Signing.visible
	%Primary.focus_neighbor_left = %Primary.get_path_to(%SaveScore) if signing else NodePath()
	%SaveScore.focus_neighbor_left = %SaveScore.get_path_to(%Initials) if signing else NodePath()
	%SaveScore.focus_neighbor_right = %SaveScore.get_path_to(%Primary) if signing else NodePath()
	%Initials.focus_neighbor_right = %Initials.get_path_to(%SaveScore) if signing else NodePath()

extends Node
## Les menus restent sonores pendant la pause. La notification suit la course.

const Player := preload("res://audio/effect_player.gd")
const Sounds := preload("res://audio/interface_sounds.gd")
const QuestNotice := preload("res://ui/quest_notice.gd")
const CoopMenu := preload("res://ui/coop_menu.gd")

const PRIORITY := {
	"ui_focus": 0, "ui_slider": 1, "ui_confirm": 2, "ui_tab": 3,
	"ui_toggle_on": 4, "ui_toggle_off": 4, "ui_back": 5, "ui_left": 6, "ui_right": 6,
	"ui_pause": 7, "ui_resume": 7,
}

var _controls := Player.new()
var _award := AudioStreamPlayer.new()
var _bank := Sounds.build()
var _pending := ""
var _last_input := -1
var _last_play := -1000
var _panel_open := false


func _ready() -> void:
	for player in [_controls, _award]:
		player.bus = &"SoundEffects"
		add_child(player)


func connect_notice(notice: QuestNotice) -> void:
	notice.appeared.connect(_announce)
	notice.visibility_changed.connect(func(): _award.stream_paused = not notice.is_visible_in_tree())
	notice.cleared.connect(_award.stop)


func _muted() -> bool:
	return AudioServer.is_bus_mute(0) or AudioServer.is_bus_mute(AudioServer.get_bus_index(_award.bus))


func _announce(talent: bool) -> void:
	if _muted():
		return
	_award.stream = _bank["quest_talent" if talent else "quest_bonus"]
	_award.play()


func _input(event: InputEvent) -> void:
	# Rester silencieux quand un écran place automatiquement le focus sur le premier bouton.
	if event is InputEventMouseMotion or event.is_action_pressed("ui_left", true) \
			or event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_up", true) \
			or event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_focus_next", true) \
			or event.is_action_pressed("ui_focus_prev", true):
		_last_input = Engine.get_process_frames()


# Suivre seulement les menus, y compris les panneaux construits à la demande.
func watch(node: Node) -> void:
	if not node is Control or node.child_entered_tree.is_connected(watch):
		return
	node.child_entered_tree.connect(watch)
	for child in node.get_children():
		watch(child)
	if node is CoopMenu:
		node.back_requested.connect(request.bind("ui_back"))
		node.coach_selected.connect(request.bind("ui_focus").unbind(2))
		node.coach_confirmed.connect(request.bind("ui_confirm").unbind(1))
		node.ready_changed.connect(func(_i: int, yes: bool): _toggle(yes))
		node.guidance_changed.connect(func(_i: int, yes: bool): _toggle(yes))
	if node is BaseButton or node is Slider or node is TabBar or node is LineEdit:
		node.focus_entered.connect(_focus.bind(node))
		node.mouse_entered.connect(_focus.bind(node))
	if node is BaseButton:
		node.pressed.connect(_press.bind(node))
		if node is OptionButton:
			node.item_selected.connect(request.bind("ui_confirm").unbind(1))
	elif node is TabContainer or node is TabBar:
		node.tab_changed.connect(_change.bind(node, "ui_tab").unbind(1))
	elif node is Slider:
		node.value_changed.connect(_change.bind(node, "ui_slider").unbind(1))
	elif node is LineEdit:
		node.text_submitted.connect(request.bind("ui_confirm").unbind(1))


func _focus(control: Control) -> void:
	if control is BaseButton and control.disabled:
		return
	if _last_input == Engine.get_process_frames() and control.is_visible_in_tree():
		request("ui_focus")


func _change(control: Control, cue: String) -> void:
	if control.is_visible_in_tree():
		request(cue)


func panel_changed(opened: bool) -> void:
	if _panel_open == opened:
		return
	_panel_open = opened
	request("ui_tab" if opened else "ui_back")


func _toggle(enabled: bool) -> void:
	request("ui_toggle_on" if enabled else "ui_toggle_off")


func _press(button: BaseButton) -> void:
	if button is CheckButton or button is CheckBox or button.name == &"Guidance":
		_toggle(button.button_pressed)
		return
	match button.name:
		&"Horn":
			return
		&"Previous":
			request("ui_left")
		&"Next":
			request("ui_right")
		&"PanelBack", &"MoreBack", &"Back", &"Cancel", &"Close", &"Home", &"CinematicExit", &"EndRun":
			request("ui_back")
		&"More", &"Scores", &"Settings", &"Credits", &"Objectives", &"Ranking", &"CommandsButton", \
				&"HelpKeys", &"SeeKeys", &"Garage", &"Local", &"World", &"Details", &"Updates":
			request("ui_tab")
		_:
			request("ui_confirm")


func request(cue: String) -> void:
	# Un clic peut déplacer le focus, changer d’onglet et fermer une page.
	# N’en jouer qu’une attaque, celle de l’action la plus précise.
	if _pending.is_empty():
		_flush.call_deferred()
	elif PRIORITY[_pending] >= PRIORITY[cue]:
		return
	_pending = cue


func _flush() -> void:
	var cue := _pending
	_pending = ""
	var now := Time.get_ticks_msec()
	if _muted() or (cue in ["ui_focus", "ui_slider"] and now - _last_play < 85):
		return
	_last_play = now
	if not _controls.playing:
		_controls.play()
	_controls.play_sample(_bank[cue])

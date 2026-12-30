extends Node
## Adapte le salon et les périphériques locaux à la session coop.
## Seuls les pilotes de cette machine fournissent des commandes au pas réseau.

signal home_requested
signal lobby_entered
signal pads_available(available: bool)

const CoopSession := preload("res://arcade/coop_session.gd")
const CoopMenu := preload("res://ui/coop_menu.gd")
const CoopInput := preload("res://ui/coop_driver_input.gd")
const Run := preload("res://arcade/run.gd")
const Store := preload("res://ui/cabinet_store.gd")

var session := CoopSession.new()
var menu: CoopMenu
var _in_catalogue := false
var drivers: Array[CoopInput] = []
var pads: Array[int] = [-1, -1]
var camera_run: Run


func _ready() -> void:
	add_child(session)
	Input.joy_connection_changed.connect(_on_pads_changed)
	session.lobby_changed.connect(_show_catalogue)
	session.session_lost.connect(_session_lost)
	session.race_continued.connect(release_controls)
	get_window().focus_exited.connect(session.set_focused.bind(false))
	get_window().focus_entered.connect(session.set_focused.bind(true))


func active() -> bool:
	return session.race != null


func ensure_menu() -> void:
	if menu != null:
		return
	menu = CoopMenu.new()
	menu.on_paper = true
	%Menu.layout.add_child(menu)
	menu.back_requested.connect(back)
	menu.mode_requested.connect(select_mode)
	menu.join_requested.connect(session.join)
	menu.coach_selected.connect(session.select_coach)
	menu.coach_confirmed.connect(session.confirm_coach)
	menu.guidance_changed.connect(session.set_guidance)
	menu.ready_changed.connect(session.set_ready)
	session.status_changed.connect(_status_changed)


func _status_changed(message: String) -> void:
	if session.mode == CoopSession.HOST and _in_catalogue and not session.lan.connected():
		menu.set_host(CoopSession.Lan.local_addresses(), session.lan.listening_port())
		menu.set_status("")
	else:
		menu.set_status(message)


func back() -> void:
	if session.mode.is_empty():
		home_requested.emit()
		return
	session.close()
	_in_catalogue = false
	menu.show_modes()


func close() -> void:
	session.close()
	menu.hide()
	_in_catalogue = false


func select_mode(mode: String) -> void:
	_in_catalogue = false
	session.cinematic = not %CabinetOptions.reduced_motion
	session.open(mode, unlocked_coaches(), %CabinetOptions.unlocked_powers, %CabinetOptions.talent_ranks)
	if mode == CoopSession.JOIN:
		menu.show_join()
	_assign_pads()
	update_pads()


func unlocked_coaches() -> Array[String]:
	var available: Array[String] = []
	for id: String in Store.COACHES:
		if %CabinetOptions.is_coach_unlocked(id):
			available.append(id)
	return available


func _show_catalogue() -> void:
	if active() or session.players.is_empty():
		return
	lobby_entered.emit()
	if not _in_catalogue:
		menu.show_catalogue(session.mode, session.local_players(), session.unlocked, session.players,
			_catalogue_pads(), "", %CabinetOptions.coach_styles)
		_in_catalogue = true
		# Le catalogue vient d’être créé. Ses contrôles héritent de l’encre de la feuille.
		%Menu.layout.refresh()
	else:
		menu.update_catalogue(session.unlocked, session.players)
	if session.mode == CoopSession.HOST and session.lan.connected():
		menu.set_host(PackedStringArray(), 0)


func _session_lost(message: String) -> void:
	lobby_entered.emit()
	_in_catalogue = false
	menu.show_join()
	menu.set_status(message)


func restore(restored: Dictionary) -> void:
	ensure_menu()
	_assign_pads()
	session.cinematic = not %CabinetOptions.reduced_motion
	session.restore_local(restored.mode, unlocked_coaches(), restored.coaches, restored.race)
	session.set_pads_available(-1 not in pads)


func _assign_pads() -> void:
	var present := Input.get_connected_joypads()
	for player in 2:
		if pads[player] not in present:
			pads[player] = -1
	for player in 2:
		if pads[player] >= 0:
			continue
		for device: int in present:
			if device not in pads:
				pads[player] = device
				break


func _catalogue_pads() -> Array:
	if session.mode == CoopSession.GAMEPADS:
		return pads.duplicate()
	if session.mode in [CoopSession.HOST, CoopSession.JOIN] and pads[0] >= 0:
		return [pads[0]]
	return []


func _on_pads_changed(_device: int, _connected: bool) -> void:
	if not session.mode.is_empty():
		_assign_pads()
		update_pads()


func update_pads() -> void:
	var available := pads[0] >= 0 and pads[1] >= 0
	session.set_pads_available(available)
	if _in_catalogue:
		menu.set_gamepads(_catalogue_pads())
	if session.mode == CoopSession.GAMEPADS:
		if active():
			for player in 2:
				drivers[player].gamepad = pads[player]
			if not available:
				session.request_action("pause")
			pads_available.emit(available)
		else:
			menu.set_status("" if available else "Connecte deux manettes pour lancer la course.")
	elif active() and session.mode in [CoopSession.HOST, CoopSession.JOIN]:
		drivers[session.local_players()[0]].gamepad = pads[0]


func prepare_drivers() -> void:
	menu.hide()
	_in_catalogue = false
	drivers = [CoopInput.new(), CoopInput.new()]
	for player: int in session.local_players():
		var driver := drivers[player]
		match session.mode:
			CoopSession.KEYBOARD:
				driver.keyboard_player = player
			CoopSession.GAMEPADS:
				driver.keyboard_player = -2
				driver.gamepad = pads[player]
			_:
				driver.gamepad = pads[0]


func clear_drivers() -> void:
	camera_run = null
	drivers.clear()


func owns_pad(device: int) -> bool:
	return drivers.any(func(driver: CoopInput): return driver.gamepad == device)


func continue_dialogue() -> void:
	for player: int in session.local_players():
		if session.race.players[player].phase == "boss_dialogue":
			session.request_action("dialogue", player)
			return


func release_controls() -> void:
	for driver in drivers:
		driver.reset()


func observe(event: InputEvent, driving: bool) -> void:
	for player: int in session.local_players():
		var state := session.race.players[player]
		drivers[player].observe(event, driving and state.accepts_controls())


func handle_shortcut(event: InputEvent, driving: bool) -> bool:
	if driving:
		for player: int in session.local_players():
			var driver := drivers[player]
			if event is InputEventKey and driver.keyboard_player == -2:
				continue
			if event is InputEventJoypadButton and driver.gamepad != event.device:
				continue
			var action := CoopSession.Shortcuts.command(event, session.race.players[player], driver.keyboard_player)
			if not action.is_empty():
				session.request_action(action, player)
				return true
	if driving and CoopInput.is_spell_event(event):
		return true
	if not event.is_action_pressed("toggle_pause", false, true):
		return false
	if event is InputEventKey and event.keycode == KEY_SPACE:
		return false
	if event is InputEventJoypadButton and not owns_pad(event.device):
		return true
	if driving:
		session.request_action("pause")
	elif not %Primary.disabled:
		session.request_action("resume")
	return true


func tick(delta: float, driving: bool) -> void:
	var input: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	var spell_presses := 0
	var dodges := Vector2i.ZERO
	if driving:
		for player: int in session.local_players():
			var state := session.race.players[player]
			var driver := drivers[player]
			input[player] = driver.sample(state.accepts_controls())
			dodges[player] = driver.consume_dodge_request()
			if driver.consume_spell_request():
				input[player].y = float(driver.spell_braking())
				spell_presses |= 1 << player
	session.tick(delta, input, spell_presses, dodges)


func sync_camera() -> void:
	var state: Run = session.race.camera_run()
	if state != camera_run:
		camera_run = state
		var partner := 1 - state.player_index
		%Road.set_coach(session.players[state.player_index].coach)
		%Road.set_partner(session.race.players[partner], session.players[partner].coach, session.local_players()[0])


func sound_run(state: Run) -> Run:
	if state.health <= 0.0 or state.finished:
		var partner := session.race.players[1 - state.player_index]
		if partner.health > 0.0 and not partner.finished:
			return partner
	return state

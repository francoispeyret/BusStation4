extends Window

@onready var _service: Node = $Service
var _opener: Control

func _ready() -> void:
	_service.changed.connect(_refresh)
	%Action.pressed.connect(_act)
	%Close.pressed.connect(_close)
	close_requested.connect(_close)
	window_input.connect(_on_window_input)

func initialize(directory: String) -> void:
	_service.initialize(directory)

func open_from(button: Control) -> void:
	_opener = button
	_refresh()
	popup_centered_clamped(Vector2i(530, 245), 0.91)
	if %Action.visible and _service.state != "available":
		%Action.grab_focus()
	else:
		%Close.grab_focus()

func _refresh() -> void:
	var state: String = _service.state
	%Version.text = "Version installée · %s" % ProjectSettings.get_setting("application/config/version")
	%Status.text = _service.message
	%InstallNotice.visible = state == "available"
	%Progress.visible = state == "downloading" and _service.progress >= 0.0
	if %Progress.visible:
		%Progress.value = _service.progress * 100.0
	var action_focused: bool = %Action.has_focus()
	%Action.visible = state in ["idle", "error", "current", "available"]
	match state:
		"available": %Action.text = "Installer et redémarrer"
		"error": %Action.text = "Réessayer"
		_: %Action.text = "Rechercher une mise à jour"
	%Close.text = "Annuler" if state in ["checking", "downloading"] else "Fermer"
	%Close.disabled = state in ["preparing", "restarting"]
	if visible and (action_focused or gui_get_focus_owner() == null) and not %Action.visible and not %Close.disabled:
		%Close.grab_focus()

func _act() -> void:
	if _service.state == "available":
		_service.install_update()
	elif _service.state in ["idle", "error", "current"]:
		_service.check_for_update()

func _close() -> void:
	if _service.state in ["preparing", "restarting"]:
		return
	if _service.state in ["checking", "downloading"]:
		_service.cancel()
	hide()
	if is_instance_valid(_opener) and _opener.is_visible_in_tree():
		_opener.grab_focus.call_deferred()

func _on_window_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		_close()

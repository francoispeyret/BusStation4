extends ScrollContainer

signal navigation_changed

@onready var _service: Node = $Service

func _ready() -> void:
	_service.changed.connect(_refresh)
	%Action.pressed.connect(_act)

func initialize(directory: String) -> void:
	_service.initialize(directory)
	_refresh()

func entry_control() -> Control:
	return %Action if %Action.visible and _service.state != "available" else null

func can_leave() -> bool:
	return _service.state not in ["preparing", "restarting"]

func back_label() -> String:
	return "Annuler" if _service.state in ["checking", "downloading"] else "Retour"

func cancel() -> void:
	if _service.state in ["checking", "downloading"]:
		_service.cancel()

func _refresh() -> void:
	var state: String = _service.state
	%Version.text = "Version installée · %s" % ProjectSettings.get_setting("application/config/version")
	%Status.text = _service.message
	%InstallNotice.visible = state == "available"
	%Progress.visible = state == "downloading" and _service.progress >= 0.0
	if %Progress.visible:
		%Progress.value = _service.progress * 100.0
	%Action.visible = state in ["idle", "error", "current", "available"]
	match state:
		"available": %Action.text = "Installer et redémarrer"
		"error": %Action.text = "Réessayer"
		_: %Action.text = "Rechercher une mise à jour"
	navigation_changed.emit()

func _act() -> void:
	if _service.state == "available":
		_service.install_update()
	elif _service.state in ["idle", "error", "current"]:
		_service.check_for_update()

extends ScrollContainer

signal navigation_changed

const Pixel := preload("res://ui/pixel.gd")

@onready var _service: Node = $Service

func _ready() -> void:
	Pixel.label(%Heading, 31, 600, Pixel.PAPER, 7)
	Pixel.label(%Number, 84, 700, Pixel.MINT, 11)
	Pixel.label(%Version, 24, 500, Pixel.PAPER, 6)
	Pixel.label(%Status, 24, 500, Pixel.PAPER, 6)
	Pixel.label(%InstallNotice, 24, 500, Pixel.PAPER, 6)
	Pixel.button(%Action, "gold", 26)
	%Progress.add_theme_stylebox_override("background", Pixel.box("dark"))
	%Progress.add_theme_stylebox_override("fill", Pixel.box("mint"))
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
	var version: String = ProjectSettings.get_setting("application/config/version")
	var available := state == "available"
	var loading := state == "downloading"
	%Version.text = "Version installée · " + version
	%Version.visible = available or loading
	%Heading.text = "Nouvelle version disponible" if available else "Version installée"
	%Number.text = _service.release_version if available else version
	if loading:
		%Heading.text = "Téléchargement de la version " + _service.release_version
		%Number.text = "%d %%" % roundi(_service.progress * 100.0) if _service.progress >= 0 else "…"
	# L’état « idle » peut aussi porter le résultat de la dernière installation.
	var generic: bool = state == "idle" and _service.message == "Recherche une nouvelle version du jeu sur GitHub."
	%Status.visible = not (generic or loading or (available and _service.message.begins_with("La version ")))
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

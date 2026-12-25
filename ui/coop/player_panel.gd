extends PanelContainer
## Fiche d’un pilote dans le salon, avec son aperçu, son guidage et sa validation.

signal picked(player: int)
signal activated(player: int)
signal guidance_changed(player: int, enabled: bool)

const Style := preload("res://ui/coop/menu_style.gd")
const GuidanceButton := preload("res://ui/guidance_button.gd")
const Preview := preload("res://view/coop_coach_preview.gd")

var _accent: Color
var _picker: Button
var _preview: Preview
var _guidance: GuidanceButton
var _coach: Label
var _controls: Label
var _action: Button


func _init(player: int) -> void:
	_accent = Style.PLAYER_COLORS[player]
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	add_child(columns)
	_preview = Preview.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_stretch_ratio = 0.9
	_preview.custom_minimum_size = Vector2(80, 102)
	columns.add_child(_preview)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 4)
	columns.add_child(text)
	_build_header(text, player)
	_coach = Style.label("", 19)
	_coach.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(_coach)
	_controls = Style.label("", 13, Style.MUTED)
	_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(_controls)
	_action = Button.new()
	_action.name = "ActionJ%d" % (player + 1)
	_action.focus_mode = Control.FOCUS_NONE
	_action.custom_minimum_size.y = 32
	_action.pressed.connect(activated.emit.bind(player))
	_action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	Style.tint_action(_action, _accent)
	text.add_child(_action)


func _build_header(text: VBoxContainer, player: int) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	text.add_child(header)
	_picker = Button.new()
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker.icon = preload("res://ui/icons/driver.svg")
	_picker.add_theme_color_override("icon_normal_color", _accent)
	_picker.add_theme_constant_override("h_separation", 6)
	_picker.text = "Joueur %d" % (player + 1)
	_picker.focus_mode = Control.FOCUS_NONE
	_picker.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_picker.tooltip_text = "Sélectionner un bus à la souris pour ce joueur"
	_picker.pressed.connect(picked.emit.bind(player))
	_picker.add_theme_font_size_override("font_size", 15)
	_picker.add_theme_color_override("font_color", _accent)
	_picker.add_theme_color_override("font_hover_color", _accent.lightened(0.2))
	_picker.add_theme_color_override("font_disabled_color", _accent.lerp(Style.MUTED, 0.55))
	_picker.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_picker.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_picker.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_picker.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	header.add_child(_picker)
	_guidance = GuidanceButton.new()
	_guidance.name = "GuidageJ%d" % (player + 1)
	_guidance.player = player
	_guidance.focus_mode = Control.FOCUS_NONE
	header.add_child(_guidance)


func _ready() -> void:
	_guidance.toggled.connect(func(enabled: bool): guidance_changed.emit(_guidance.player, enabled))


func toggle_guidance() -> void:
	_guidance.button_pressed = not _guidance.button_pressed


func show_driver(entry: Dictionary, spec: Dictionary, hint: String, local: bool, selected: bool) -> void:
	var outline := _accent if local and selected else Style.EDGE
	var player_style := Style.box(Style.PANEL, outline, 12)
	player_style.border_width_left = 3
	add_theme_stylebox_override("panel", player_style)
	_picker.disabled = not local
	_guidance.disabled = not local
	_guidance.sync(entry.get("guidance", false))
	_coach.text = spec.get("name", "Choisis un bus" if local else "Joueur distant")
	_coach.tooltip_text = spec.get("name", "")
	_preview.show_coach(spec, false)
	_controls.text = hint if local else _remote_status(entry)
	_action.visible = local


func show_action(entry: Dictionary, reserved: bool, enabled: bool) -> void:
	_action.disabled = not enabled
	if reserved:
		_action.text = "Bus réservé"
	elif entry.get("ready", false):
		_action.text = "Annuler prêt"
	else:
		_action.text = "Prêt" if entry.get("confirmed", false) else "Confirmer le bus"


func _remote_status(entry: Dictionary) -> String:
	if entry.get("ready", false):
		return "Prêt"
	return "Bus confirmé" if entry.get("confirmed", false) else "En attente de son choix"

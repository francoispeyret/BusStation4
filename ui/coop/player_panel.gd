extends Control
## Choix du bus, guidage et état de validation d’un pilote.

signal picked(player: int)
signal activated(player: int)
signal guidance_changed(player: int, enabled: bool)

const Style := preload("res://ui/coop/menu_style.gd")
const Pixel := preload("res://ui/pixel.gd")
const GuidanceButton := preload("res://ui/guidance_button.gd")
const Preview := preload("res://view/coop_coach_preview.gd")

var _player: int
var _driver := HBoxContainer.new()
var _picker := Button.new()
var _preview := Preview.new()
var _guidance := GuidanceButton.new()
var _coach := Style.label("", 29)
var _controls := Style.label("", 22, Pixel.PAPER, 500)
var _action := Button.new()
var _waiting: VBoxContainer
var _address: Label
var _port: Label
var _active := ColorRect.new()


func _init(player: int) -> void:
	_player = player
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_driver.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_driver)
	_driver.add_theme_constant_override("separation", 6)
	var slot := Control.new()
	slot.custom_minimum_size.x = 216
	_driver.add_child(slot)
	slot.add_child(_preview)
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.offset_left = -44
	_preview.offset_right = 44
	_preview.texture_filter = TEXTURE_FILTER_LINEAR
	slot.gui_input.connect(_pick_preview)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 5)
	_driver.add_child(text)
	_picker.focus_mode = Control.FOCUS_NONE
	_picker.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_picker.tooltip_text = "Sélectionner un bus à la souris pour ce joueur"
	_picker.pressed.connect(picked.emit.bind(player))
	_picker.clip_text = true
	_picker.add_theme_font_override("font", Pixel.font(700))
	_picker.add_theme_font_size_override("font_size", 28)
	_picker.add_theme_color_override("font_outline_color", Pixel.INK)
	_picker.add_theme_constant_override("outline_size", 7)
	for state in ["normal", "hover", "pressed", "disabled"]:
		_picker.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for key in ["font_color", "font_disabled_color", "font_hover_color", "font_pressed_color"]:
		_picker.add_theme_color_override(key, Style.PLAYER_COLORS[player])
	text.add_child(_picker)
	_coach.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(_coach)
	_controls.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(_controls)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	text.add_child(actions)
	_active.custom_minimum_size.x = 4
	_active.color = Style.PLAYER_COLORS[player]
	_active.mouse_filter = MOUSE_FILTER_IGNORE
	actions.add_child(_active)
	_guidance.name = "GuidageJ%d" % (player + 1)
	_guidance.player = player
	_guidance.focus_mode = Control.FOCUS_NONE
	_guidance.custom_minimum_size = Vector2(188, 46)
	_guidance.clip_text = true
	actions.add_child(_guidance)
	_action.name = "ActionJ%d" % (player + 1)
	_action.focus_mode = Control.FOCUS_NONE
	_action.pressed.connect(activated.emit.bind(player))
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Pixel.button(_action, "gold" if player == 0 else "mint", 23)
	actions.add_child(_action)
	if player == 1:
		_waiting = VBoxContainer.new()
		_address = Style.label("", 36, Pixel.PAPER, 700)
		_address.mouse_filter = MOUSE_FILTER_PASS
		_port = Style.label("", 22, Pixel.MUTED)
		_waiting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_waiting.offset_left = 64
		_waiting.add_theme_constant_override("separation", 10)
		add_child(_waiting)
		_waiting.add_child(Style.label("En attente du joueur 2", 31, Pixel.MINT))
		_waiting.add_child(Style.label("Adresse du salon", 24))
		_waiting.add_child(_address)
		_waiting.add_child(_port)
		_waiting.hide()


func _pick_preview(event: InputEvent) -> void:
	if not _picker.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(_player)


func _ready() -> void:
	_guidance.toggled.connect(func(enabled: bool): guidance_changed.emit(_player, enabled))


func toggle_guidance() -> void:
	_guidance.button_pressed = not _guidance.button_pressed


func set_host(ips: PackedStringArray, port: int) -> void:
	_driver.visible = port == 0
	_waiting.visible = port > 0
	_address.text = " / ".join(ips) if not ips.is_empty() else "Adresse IP de cet ordinateur"
	_address.tooltip_text = "\n".join(ips)
	_address.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_address.add_theme_font_size_override("font_size", 36 if _address.text.length() <= 16 else 22)
	_port.text = "Port %d" % port


func show_driver(entry: Dictionary, spec: Dictionary, hint: String, local: bool, selected: bool,
		driver: String, shortcuts: String) -> void:
	var prefix := "J%d" % (_player + 1)
	if not local:
		driver = "Hôte" if _player == 0 else "Invité"
	_picker.text = prefix + "   " + driver if not driver.is_empty() else "Joueur %d" % (_player + 1)
	_active.modulate.a = 1.0 if selected and local else 0.0
	_picker.add_theme_font_size_override("font_size", 22 if _picker.text.length() > 19 else 28)
	_picker.disabled = not local
	_guidance.disabled = not local
	_guidance.sync(entry.get("guidance", false))
	_guidance.text = "Guidage" + ("  " + shortcuts if local and not shortcuts.is_empty() else "")
	_guidance.add_theme_font_size_override("font_size", 18 if _guidance.text.length() >= 13 else 21)
	_coach.text = spec.get("name", "Choisis un bus" if local else "Joueur distant")
	_coach.tooltip_text = spec.get("name", "")
	_preview.show_coach(spec, false)
	_controls.text = hint if local else _remote_status(entry)
	_controls.tooltip_text = _controls.text
	_action.visible = local


func show_action(entry: Dictionary, reserved: bool, enabled: bool) -> void:
	_action.disabled = not enabled
	if reserved:
		_action.text = "Réservé"
	elif entry.get("ready", false):
		_action.text = "Annuler"
	else:
		_action.text = "Prêt" if entry.get("confirmed", false) else "Confirmer"


func _remote_status(entry: Dictionary) -> String:
	if entry.get("ready", false):
		return "Prêt"
	return "Bus confirmé" if entry.get("confirmed", false) else "En attente de son choix"

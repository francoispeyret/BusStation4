extends Button
## Un aperçu de bus avec les marqueurs des deux joueurs.

const Pixel := preload("res://ui/pixel.gd")
const Style := preload("res://ui/coop/menu_style.gd")
const Preview := preload("res://view/coop_coach_preview.gd")

var _locked := false
var spec: Dictionary
var _preview: Preview
var _label: Label
var _markers: Array[Label] = []


func _init(model: Dictionary) -> void:
	spec = model
	name = spec.id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	Pixel.button(self, "dark")
	tooltip_text = spec.name
	accessibility_name = spec.name
	var graphic := VBoxContainer.new()
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_theme_constant_override("separation", 3)
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	add_child(graphic)
	_preview = Preview.new()
	_preview.texture_filter = TEXTURE_FILTER_LINEAR
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graphic.add_child(_preview)
	var caption := HBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_child(caption)
	_label = Style.label(spec.name, 22, Pixel.PAPER, 600, 0)
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_child(_label)
	Pixel.button_label(self, _label)
	for player: int in 2:
		var marker := Style.label("J%d" % (player + 1), 21, Pixel.INK, 700, 0)
		marker.position = Vector2(15 + player * 35, 8)
		add_child(marker)
		_markers.append(marker)


func refresh(choices: Array[String], locked: bool, selectable: bool) -> void:
	var active := choices.find(spec.id)
	for player in 2:
		_markers[player].visible = choices[player] == spec.id
		_markers[player].position.x = 50 if player == 1 and active == 0 else 15
	var kind: String = ["gold", "mint"][active] if active >= 0 else "dark"
	var color := Pixel.MUTED if locked else Pixel.PAPER
	_label.add_theme_color_override("font_color", Pixel.INK if active >= 0 else color)
	_locked = locked
	_preview.show_coach(spec, false)
	_preview.modulate.a = 0.44 if locked else 1.0
	disabled = not selectable
	tooltip_text = "%s · indisponible" % spec.name if locked else spec.name
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, Pixel.box(kind, state))
	queue_redraw()


func _draw() -> void:
	if _locked:
		Style.draw_lock(self)

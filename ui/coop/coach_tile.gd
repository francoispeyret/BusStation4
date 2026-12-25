extends Button
## Un aperçu de bus avec les marqueurs des deux joueurs.

const Style := preload("res://ui/coop/menu_style.gd")
const Preview := preload("res://view/coop_coach_preview.gd")

var spec: Dictionary
var _preview: Preview
var _label: Label
var _markers: Array[Label] = []


func _init(model: Dictionary) -> void:
	spec = model
	name = spec.id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = 80
	tooltip_text = spec.name
	accessibility_name = spec.name
	var graphic := VBoxContainer.new()
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_theme_constant_override("separation", 3)
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	add_child(graphic)
	_preview = Preview.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graphic.add_child(_preview)
	var caption := HBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_child(caption)
	_label = Style.label(spec.name, 13)
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_child(_label)
	for player: int in 2:
		var marker := Style.label("J%d" % (player + 1), 11, Style.PLAYER_COLORS[player])
		caption.add_child(marker)
		_markers.append(marker)


func refresh(choices: Array[String], locked: bool, selectable: bool) -> void:
	var outline := Color.TRANSPARENT
	for player: int in 2:
		var selected: bool = choices[player] == spec.id
		_markers[player].visible = selected
		if selected:
			outline = outline.lerp(Style.PLAYER_COLORS[player], 0.5) if outline.a > 0 else Style.PLAYER_COLORS[player]
	if outline.a == 0:
		outline = Style.EDGE
	_preview.show_coach(spec, locked)
	_label.modulate = Style.MUTED if locked else Color.WHITE
	disabled = not selectable
	tooltip_text = "%s · indisponible" % spec.name if locked else spec.name
	add_theme_stylebox_override("normal", Style.box(Style.CELL_COLOR, outline))
	add_theme_stylebox_override("disabled", Style.box(Color("#283e48") if locked else Style.CELL_COLOR, outline))
	add_theme_stylebox_override("hover", Style.box(Color("#34515d"), outline))
	add_theme_stylebox_override("pressed", Style.box(Color("#3f606d"), outline))

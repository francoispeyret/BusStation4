extends Button
## Un aperçu de bus avec les marqueurs des deux joueurs.

const Pixel := preload("res://ui/pixel.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const Style := preload("res://ui/coop/menu_style.gd")
const Preview := preload("res://view/coop_coach_preview.gd")

var _locked := false
var _on_paper: bool
var spec: Dictionary
var _preview: Preview
var _style := Vector3i.ZERO
var _label: Label
var _markers: Array[Label] = []


func _init(model: Dictionary, on_paper := false) -> void:
	spec = model
	_on_paper = on_paper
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
		if on_paper:
			Page.label(marker, 17, 700)
			marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			marker.size = Vector2(32, 25)
			marker.add_theme_stylebox_override("normal", Page.box(Style.PAPER_MARKS[player], 7))
		marker.position = Vector2(15 + player * 35, 8)
		add_child(marker)
		_markers.append(marker)


func _ready() -> void:
	visibility_changed.connect(_show_preview)
	_show_preview()


func _show_preview() -> void:
	# La miniature conserve son rendu lors des changements de page.
	if is_visible_in_tree():
		_preview.show_coach(spec, false, _style)


func refresh(choices: Array[String], locked: bool, selectable: bool, style: Vector3i) -> void:
	if _style != style:
		_style = style
		_show_preview()
	var active := choices.find(spec.id)
	for player in 2:
		_markers[player].visible = choices[player] == spec.id
		_markers[player].position.x = 50 if player == 1 and active == 0 else 15
	var kind: String = ["gold", "mint"][active] if active >= 0 else "dark"
	var color := Pixel.MUTED if locked else Pixel.PAPER
	if _on_paper:
		_label.add_theme_color_override("font_color", Color(Page.INK, .72 if locked else 1.0))
		_label.add_theme_font_size_override("font_size", 19)
	else:
		_label.add_theme_color_override("font_color", Pixel.INK if active >= 0 else color)
	_locked = locked
	_preview.modulate.a = 0.44 if locked else 1.0
	disabled = not selectable
	tooltip_text = "%s · indisponible" % spec.name if locked else spec.name
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, Style.tile_style(active, state) if _on_paper else Pixel.box(kind, state))
	queue_redraw()


func _draw() -> void:
	if _locked:
		Style.draw_lock(self, _on_paper)

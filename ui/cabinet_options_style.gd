extends RefCounted
## Encre, onglets et commandes imprimés sur la feuille du pare-soleil.

const Pixel := preload("res://ui/pixel.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const ON := preload("res://ui/icons/guidance-on.svg")
const OFF := preload("res://ui/icons/guidance-off.svg")
const KNOB := preload("res://ui/icons/slider-knob.svg")
const INK := Page.INK
const TEAL := Page.TEAL
const GOLD := Page.GOLD
const PAPER := Page.CREAM
const MUTED := Color("75505a")
const COMPACT_WIDTH := 920
const SCORES_COMPACT_WIDTH := 980
static var _keycaps: Dictionary[Color, Dictionary] = {}


static func setup(root: Control) -> void:
	var settings: TabContainer = root.get_node("%SettingsTabs")
	settings.set_tab_title(3, "Commandes")
	settings.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fit_tabs := func():
		var slim := settings.size.x < COMPACT_WIDTH
		_tabs(settings, slim)
		_tabs(settings.get_tab_bar(), slim)
		for i in 3:
			var inset := settings.get_tab_control(i).get_node("Inset")
			inset.add_theme_constant_override("margin_left", 16 if slim else 64)
			inset.add_theme_constant_override("margin_right", 16 if slim else 64)
	settings.resized.connect(fit_tabs)
	fit_tabs.call()
	var grid: GridContainer = root.get_node("%Detail").get_parent()
	for control in grid.get_children():
		if control is Label:
			Page.label(control, 23, 700)
		else:
			Page.button(control, false, 21)
			control.custom_minimum_size = Vector2(230, 46)
			control.add_theme_constant_override("modulate_arrow", 1)
			control.add_theme_constant_override("arrow_margin", 14)
			control.alignment = HORIZONTAL_ALIGNMENT_CENTER
			var popup: PopupMenu = control.get_popup()
			popup.add_theme_font_override("font", Pixel.font())
			popup.add_theme_font_size_override("font_size", 21)
			popup.add_theme_color_override("font_color", INK)
			popup.add_theme_color_override("font_hover_color", INK)
			popup.add_theme_stylebox_override("panel", box(PAPER))
			popup.add_theme_stylebox_override("hover", box(GOLD))
	for id in ["ShowFps", "Fullscreen", "ReducedMotion", "ShareScores", "Legacy"]:
		var toggle: Button = root.get_node("%" + id)
		_toggle(toggle, 20 if id in ["ShareScores", "Legacy"] else 23)
		if id == "Legacy":
			toggle.layout_direction = Control.LAYOUT_DIRECTION_RTL
		else:
			toggle.add_theme_icon_override("checked", ON)
			toggle.add_theme_icon_override("unchecked", OFF)
			toggle.add_theme_icon_override("checked_disabled", ON)
			toggle.add_theme_icon_override("unchecked_disabled", OFF)
	Page.label(root.get_node("%ReducedMotion").get_parent().get_node("MotionHelp"), 21, 600, MUTED)
	Page.label(root.get_node("%SaveState"), 18)
	var volumes: GridContainer = root.get_node("%Volume").get_parent()
	for cell in volumes.get_children():
		if cell is HSlider:
			_slider(cell)
		elif cell.name.ends_with("Value"):
			Page.label(cell, 23, 700, TEAL)
		else:
			Page.label(cell, 23, 700)
	var scores: VBoxContainer = root.get_node("ScoresPanel")
	var fit := func():
		var slim := scores.size.x < SCORES_COMPACT_WIDTH
		_tabs(root.get_node("%ScoreTabs"), slim)
		_tabs(root.get_node("%ResumeTabs"), slim)
		var metrics: TabBar = root.get_node("%MetricTabs")
		_tabs(metrics, slim)
		if metrics.tab_count == 4:
			metrics.set_tab_title(3, "Chrono" if slim else "Chrono des 8 boss")
		scores.add_theme_constant_override("separation", 6 if slim else 10)
		root.get_node("%ScoreVersion").visible = not slim
		root.get_node("%ScoreIntro").visible = not slim
		root.get_node("%ScoreTabs").clip_tabs = slim
		root.get_node("%ScoreTabs").size_flags_horizontal = Control.SIZE_EXPAND_FILL if slim else Control.SIZE_FILL
	scores.resized.connect(fit)
	fit.call()
	Page.label(root.get_node("%ScoreIntro"), 19)
	Page.label(root.get_node("%ScoreVersion"), 19, 700, TEAL)
	Page.label(root.get_node("%ScoreMessage"), 25, 700)
	Page.label(root.get_node("%SharingStatus"), 18, 600, MUTED)
	Page.button(root.get_node("%RefreshWorld"), false, 20)


static func box(fill: Color, radius := 10) -> StyleBoxFlat:
	var style := Page.box(fill, radius)
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.border_color = Color(INK, .24)
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


static func focus(radius := 10) -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_expand_margin_all(2)
	ring.set_corner_radius_all(radius + 2)
	ring.set_border_width_all(3)
	ring.border_color = INK
	return ring


static func keycap(control: Button, fill: Color) -> void:
	# Les affectations partagent leurs styles à chaque modification.
	if not _keycaps.has(fill):
		var pressed := box(fill.darkened(.1))
		_keycaps[fill] = {
			"normal": box(fill), "hover": box(fill.darkened(.08) if fill == TEAL else fill.lerp(GOLD, .38)),
			"pressed": pressed, "hover_pressed": pressed, "focus": focus(),
		}
	control.add_theme_font_override("font", Pixel.button_font(control))
	control.add_theme_font_size_override("font_size", 18)
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ink := PAPER if fill == TEAL else INK
	control.add_theme_color_override("font_color", ink)
	for state in _keycaps[fill]:
		control.add_theme_stylebox_override(state, _keycaps[fill][state])
		if state != "normal":
			control.add_theme_color_override("font_" + state + "_color", ink)


static func _tabs(bar: Control, slim: bool) -> void:
	bar.add_theme_font_override("font", Pixel.font(700))
	bar.add_theme_font_size_override("font_size", 16 if slim else 22)
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_stylebox_override("tab_focus", focus(12))
	for state in ["selected", "unselected", "hovered"]:
		var selected: bool = state == "selected"
		var style := box(TEAL if selected else GOLD if state == "hovered" else Color("ffe0ac"), 12)
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		style.content_margin_left = 5 if slim else 20
		style.content_margin_right = 5 if slim else 20
		bar.add_theme_stylebox_override("tab_" + state, style)
		bar.add_theme_color_override("font_" + state + "_color", PAPER if selected else INK)


static func _toggle(toggle: Button, size: int) -> void:
	toggle.add_theme_font_override("font", Pixel.button_font(toggle))
	toggle.add_theme_font_size_override("font_size", size)
	toggle.add_theme_stylebox_override("focus", focus())
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggle.add_theme_color_override("font_disabled_color", MUTED)
	for key in ["font_color", "font_pressed_color", "button_checked_color", "button_unchecked_color"]:
		toggle.add_theme_color_override(key, Color.WHITE if key.begins_with("button") else INK)
	for key in ["font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(key, TEAL)


static func _slider(slider: HSlider) -> void:
	slider.custom_minimum_size.x = 185
	slider.add_theme_icon_override("grabber", KNOB)
	slider.add_theme_icon_override("grabber_highlight", KNOB)
	slider.add_theme_stylebox_override("focus", focus())
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("d7ac71") if state == "slider" else TEAL
		track.set_corner_radius_all(7)
		track.content_margin_top = 7
		track.content_margin_bottom = 7
		slider.add_theme_stylebox_override(state, track)

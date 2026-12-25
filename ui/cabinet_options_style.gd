extends RefCounted
## Habillage commun des réglages et des classements. Les onglets restent natifs.

const Pixel := preload("res://ui/pixel.gd")
const ON := preload("res://ui/icons/guidance-on.svg")
const OFF := preload("res://ui/icons/guidance-off.svg")
const KNOB := preload("res://ui/icons/slider-knob.svg")


static func setup(root: Control) -> void:
	var settings: TabContainer = root.get_node("%SettingsTabs")
	settings.set_tab_title(3, "Commandes")
	settings.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for bar in [settings, settings.get_tab_bar(), root.get_node("%ScoreTabs"), root.get_node("%MetricTabs")]:
		_tabs(bar)
	for i in 3:
		var inset := settings.get_tab_control(i).get_node("Inset")
		inset.add_theme_constant_override("margin_top", 43)
		inset.add_theme_constant_override("margin_left", 64)
		inset.add_theme_constant_override("margin_right", 64)
		inset.get_node("Options").add_theme_constant_override("separation", 27)
	var grid: GridContainer = root.get_node("%Detail").get_parent()
	grid.add_theme_constant_override("v_separation", 27)
	for control in grid.get_children():
		if control is Label:
			Pixel.label(control, 26)
		else:
			Pixel.button(control, "cream", 24)
			control.custom_minimum_size = Vector2(230, 46)
			control.add_theme_constant_override("modulate_arrow", 1)
			control.add_theme_constant_override("arrow_margin", 14)
			control.alignment = HORIZONTAL_ALIGNMENT_CENTER
			control.get_popup().add_theme_font_override("font", Pixel.font())
			control.get_popup().add_theme_font_size_override("font_size", Pixel.font_size(24))
	for id in ["ShowFps", "Fullscreen", "SoundEnabled", "ReducedMotion", "ShareScores", "Legacy"]:
		var toggle: Button = root.get_node("%" + id)
		_toggle(toggle, 23 if id in ["ShareScores", "Legacy"] else 26)
		if id == "Legacy":
			toggle.layout_direction = Control.LAYOUT_DIRECTION_RTL
		else:
			toggle.add_theme_icon_override("checked", ON)
			toggle.add_theme_icon_override("unchecked", OFF)
			toggle.add_theme_icon_override("checked_disabled", ON)
			toggle.add_theme_icon_override("unchecked_disabled", OFF)
	Pixel.label(root.get_node("%ReducedMotion").get_parent().get_node("MotionHelp"), 23, 500, Pixel.MUTED)
	var volumes: GridContainer = root.get_node("%Volume").get_parent()
	volumes.add_theme_constant_override("v_separation", 31)
	for cell in volumes.get_children():
		if cell is HSlider:
			_slider(cell)
		elif cell.name.ends_with("Value"):
			Pixel.label(cell, 26, 700, Pixel.MINT)
		else:
			Pixel.label(cell, 26)
	var scores: VBoxContainer = root.get_node("ScoresPanel")
	var fit := func():
		var slim := scores.size.x < 850
		scores.add_theme_constant_override("separation", 6 if slim else 16)
		root.get_node("%ScoreVersion").visible = not slim
		root.get_node("%ScoreIntro").visible = not slim
		root.get_node("%ScoreTabs").clip_tabs = slim
		root.get_node("%ScoreTabs").size_flags_horizontal = Control.SIZE_EXPAND_FILL if slim else Control.SIZE_FILL
	scores.resized.connect(fit)
	fit.call()
	Pixel.label(root.get_node("%ScoreIntro"), 23, 500)
	Pixel.label(root.get_node("%ScoreVersion"), 23, 500, Pixel.MUTED)
	Pixel.label(root.get_node("%ScoreMessage"), 29)
	Pixel.label(root.get_node("%SharingStatus"), 21, 500)
	Pixel.button(root.get_node("%RefreshWorld"), "cream", 23)


static func _tabs(bar: Control) -> void:
	bar.add_theme_font_override("font", Pixel.font(600))
	bar.add_theme_font_size_override("font_size", Pixel.font_size(24))
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_stylebox_override("tab_focus", Pixel.box("focus"))
	for state in ["selected", "unselected", "hovered"]:
		var selected: bool = state == "selected"
		var style := Pixel.box("gold" if selected else "dark", "hover" if state == "hovered" else "normal").duplicate() as StyleBox
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		style.content_margin_left = 20
		style.content_margin_right = 20
		bar.add_theme_stylebox_override("tab_" + state, style)
		bar.add_theme_color_override("font_" + state + "_color", Pixel.INK if selected else Pixel.PAPER)


static func _toggle(toggle: Button, font_size: int) -> void:
	toggle.add_theme_font_override("font", Pixel.button_font(toggle))
	toggle.add_theme_font_size_override("font_size", Pixel.font_size(font_size))
	toggle.add_theme_stylebox_override("focus", Pixel.box("focus"))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggle.add_theme_color_override("font_disabled_color", Pixel.MUTED)
	for key in ["font_color", "font_pressed_color", "button_checked_color", "button_unchecked_color"]:
		toggle.add_theme_color_override(key, Color.WHITE if key.begins_with("button") else Pixel.PAPER)
	for key in ["font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(key, Pixel.GOLD)


static func _slider(slider: HSlider) -> void:
	slider.custom_minimum_size.x = 185
	slider.add_theme_icon_override("grabber", KNOB)
	slider.add_theme_icon_override("grabber_highlight", KNOB)
	slider.add_theme_stylebox_override("focus", Pixel.box("focus"))
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Pixel.FILL.dark if state == "slider" else Pixel.MINT
		track.set_corner_radius_all(5)
		track.content_margin_top = 5
		track.content_margin_bottom = 5
		slider.add_theme_stylebox_override(state, track)

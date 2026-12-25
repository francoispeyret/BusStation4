extends RefCounted
## Habillage commun des réglages et des classements. Les onglets restent natifs.

const Pixel := preload("res://ui/pixel.gd")


static func setup(root: Control) -> void:
	var settings: TabContainer = root.get_node("%SettingsTabs")
	settings.set_tab_title(3, "Commandes")
	settings.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for bar in [settings, settings.get_tab_bar(), root.get_node("%ScoreTabs"), root.get_node("%MetricTabs")]:
		_tabs(bar)
	for i in 3:
		var inset := settings.get_tab_control(i).get_node("Inset")
		inset.add_theme_constant_override("margin_top", 43)
		inset.get_node("Options").add_theme_constant_override("separation", 27)
	var grid: GridContainer = root.get_node("%Detail").get_parent()
	grid.add_theme_constant_override("v_separation", 27)
	for control in grid.get_children():
		if control is Label:
			Pixel.label(control, 26, 600, Pixel.PAPER, 7)
		else:
			Pixel.button(control, "cream", 24)
			control.custom_minimum_size = Vector2(158, 46)
			control.alignment = HORIZONTAL_ALIGNMENT_CENTER
			control.get_popup().add_theme_font_override("font", Pixel.font())
			control.get_popup().add_theme_font_size_override("font_size", 23)
	var on := _switch(true)
	var off := _switch(false)
	for id in ["ShowFps", "Fullscreen", "SoundEnabled", "ReducedMotion", "ShareScores", "Legacy"]:
		var toggle: Button = root.get_node("%" + id)
		_toggle(toggle, 23 if id in ["ShareScores", "Legacy"] else 26)
		if id == "Legacy":
			toggle.layout_direction = Control.LAYOUT_DIRECTION_RTL
		else:
			toggle.add_theme_icon_override("checked", on)
			toggle.add_theme_icon_override("unchecked", off)
			toggle.add_theme_icon_override("checked_disabled", on)
			toggle.add_theme_icon_override("unchecked_disabled", off)
	Pixel.label(root.get_node("%ReducedMotion").get_parent().get_node("MotionHelp"), 23, 500, Pixel.PAPER, 7)
	var volumes: GridContainer = root.get_node("%Volume").get_parent()
	volumes.add_theme_constant_override("v_separation", 31)
	for cell in volumes.get_children():
		if cell is HSlider:
			_slider(cell)
		elif cell.name.ends_with("Value"):
			Pixel.label(cell, 26, 700, Pixel.MINT, 7)
		else:
			Pixel.label(cell, 26, 600, Pixel.PAPER, 7)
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
	Pixel.label(root.get_node("%ScoreIntro"), 23, 500, Pixel.PAPER, 6)
	Pixel.label(root.get_node("%ScoreVersion"), 23, 500, Pixel.MUTED, 6)
	Pixel.label(root.get_node("%ScoreMessage"), 29, 600, Pixel.PAPER, 8)
	Pixel.label(root.get_node("%SharingStatus"), 21, 500, Pixel.PAPER, 6)
	Pixel.button(root.get_node("%RefreshWorld"), "cream", 23)


static func _tabs(bar: Control) -> void:
	bar.add_theme_font_override("font", Pixel.font(600))
	bar.add_theme_font_size_override("font_size", 24)
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_stylebox_override("tab_focus", Pixel.box("focus"))
	for state in ["selected", "unselected", "hovered"]:
		var selected: bool = state == "selected"
		var style := Pixel.box("gold" if selected else "dark", "hover" if state == "hovered" else "normal").duplicate() as StyleBox
		style.content_margin_top = 7
		style.content_margin_bottom = 11
		style.content_margin_left = 24
		style.content_margin_right = 24
		bar.add_theme_stylebox_override("tab_" + state, style)
		bar.add_theme_color_override("font_" + state + "_color", Pixel.INK if selected else Pixel.PAPER)


static func _toggle(toggle: Button, font_size: int) -> void:
	toggle.add_theme_font_override("font", Pixel.font(600))
	toggle.add_theme_font_size_override("font_size", font_size)
	toggle.add_theme_constant_override("outline_size", 7)
	toggle.add_theme_color_override("font_outline_color", Pixel.INK)
	toggle.add_theme_stylebox_override("focus", Pixel.box("focus"))
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for key in ["font_color", "font_pressed_color", "font_disabled_color", "button_checked_color", "button_unchecked_color"]:
		toggle.add_theme_color_override(key, Color.WHITE if key.begins_with("button") else Pixel.PAPER)
	for key in ["font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(key, Pixel.GOLD)


static func _switch(on: bool) -> ImageTexture:
	var img := Image.create_empty(84, 40, false, Image.FORMAT_RGBA8)
	var rail := Pixel.MINT if on else Color("715873")
	img.fill_rect(Rect2i(6, 0, 72, 40), Pixel.INK)
	img.fill_rect(Rect2i(0, 6, 84, 28), Pixel.INK)
	img.fill_rect(Rect2i(8, 4, 68, 32), rail)
	img.fill_rect(Rect2i(4, 8, 76, 24), rail)
	var x := 46 if on else 6
	img.fill_rect(Rect2i(x, 4, 32, 32), Pixel.INK)
	img.fill_rect(Rect2i(x + 3, 7, 26, 26), Pixel.PAPER)
	img.fill_rect(Rect2i(x + 3, 29, 26, 4), Color("e4b892"))
	return ImageTexture.create_from_image(img)


static func _slider(slider: HSlider) -> void:
	var knob := Image.create_empty(20, 35, false, Image.FORMAT_RGBA8)
	knob.fill(Pixel.INK)
	knob.fill_rect(Rect2i(3, 3, 14, 28), Pixel.PAPER)
	knob.fill_rect(Rect2i(9, 10, 2, 14), Color("d4a675"))
	var grip := ImageTexture.create_from_image(knob)
	slider.custom_minimum_size.x = 185
	slider.add_theme_icon_override("grabber", grip)
	slider.add_theme_icon_override("grabber_highlight", grip)
	slider.add_theme_stylebox_override("focus", Pixel.box("focus"))
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Pixel.PLUM if state == "slider" else Pixel.MINT
		track.border_color = Pixel.INK
		track.set_border_width_all(3)
		track.content_margin_top = 10
		track.content_margin_bottom = 10
		slider.add_theme_stylebox_override(state, track)

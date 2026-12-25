extends PanelContainer

signal hour_changed(hour: float)

const Pixel := preload("res://ui/pixel.gd")

var _dragging := false


func _ready() -> void:
	add_theme_stylebox_override("panel", Pixel.box("panel"))
	$Layout/Header/Caption.text = "Heure du jeu"
	Pixel.label($Layout/Header/Caption, 26, 600)
	Pixel.label(%HourReadout, 27, 700, Pixel.GOLD)
	var slider: HSlider = %HourSlider
	for key in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("765778") if key == "slider" else Pixel.MINT
		track.set_corner_radius_all(5)
		track.content_margin_top = 4
		track.content_margin_bottom = 5
		slider.add_theme_stylebox_override(key, track)
	slider.add_theme_icon_override("grabber", preload("res://ui/icons/slider-knob.svg"))
	slider.add_theme_icon_override("grabber_highlight", preload("res://ui/icons/slider-knob.svg"))
	get_parent().resized.connect(_fit)
	_fit()
	slider.value_changed.connect(_on_hour_changed)
	slider.drag_started.connect(func() -> void: _dragging = true)
	slider.drag_ended.connect(_end_drag.unbind(1))
	visibility_changed.connect(_end_drag)
	get_window().focus_exited.connect(_end_drag)


func _fit() -> void:
	var area := get_parent_area_size()
	var ratio := minf(area.x / 1280.0, area.y / 720.0)
	set_anchors_preset(PRESET_TOP_LEFT)
	scale = Vector2.ONE * ratio
	grow_horizontal = GROW_DIRECTION_END
	size = Vector2(372, 110)
	position = Vector2(32, 32) * ratio


func set_hour(hour: float) -> void:
	if _dragging:
		return
	var slider: HSlider = %HourSlider
	if is_zero_approx(hour) and slider.value == slider.max_value:
		return
	slider.set_value_no_signal(hour)
	_update_readout(slider.value)


func _on_hour_changed(hour: float) -> void:
	_update_readout(hour)
	hour_changed.emit(hour)


func _end_drag() -> void:
	_dragging = false


func _update_readout(hour: float) -> void:
	var minutes := roundi(hour * 60.0)
	%HourReadout.text = "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]

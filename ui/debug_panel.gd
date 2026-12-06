extends PanelContainer

signal hour_changed(hour: float)

var _dragging := false


func _ready() -> void:
	var slider: HSlider = %HourSlider
	slider.value_changed.connect(_on_hour_changed)
	slider.drag_started.connect(func() -> void: _dragging = true)
	slider.drag_ended.connect(_end_drag.unbind(1))
	visibility_changed.connect(_end_drag)
	get_window().focus_exited.connect(_end_drag)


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

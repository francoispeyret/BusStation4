extends Node

signal preferences_changed

const Store := preload("res://ui/cabinet_store.gd")

var _store: Store
var _road: Node
var _last_focus: Control
var feedback: String:
	get: return _store.feedback
var reduced_motion: bool:
	get: return _store.values.reduced_motion
var sound_enabled: bool:
	get: return _store.values.sound
var show_fps: bool:
	get: return _store.values.show_fps


func setup(road: Node, directory := "user://") -> void:
	_road = road
	_store = Store.new(directory)
	for item in ["Bas", "Moyen", "Haut", "Extrême"]:
		%Detail.add_item(item)
	for fps in Store.FPS:
		%FPS.add_item("%d FPS" % fps if fps else "Illimitée")
	for scale in Store.SCALES:
		%Scale.add_item("%d×" % scale)
	%Detail.item_selected.connect(func(i: int): _change("detail", Store.DETAILS[i]))
	%FPS.item_selected.connect(func(i: int): _change("targetFps", Store.FPS[i]))
	%ShowFps.toggled.connect(func(enabled: bool): _change("show_fps", enabled))
	%Scale.item_selected.connect(func(i: int): _change("resolutionScale", Store.SCALES[i]))
	%SoundEnabled.toggled.connect(func(enabled: bool): _change("sound", enabled))
	%Fullscreen.toggled.connect(func(full: bool): _change("fullscreen", full))
	%ReducedMotion.toggled.connect(func(enabled: bool): _change("reduced_motion", enabled))
	%Volume.value_changed.connect(_on_volume_changed)
	$Settings.visibility_changed.connect(_restore_focus.bind($Settings))
	$Scores.visibility_changed.connect(_restore_focus.bind($Scores))
	var headers := ["Rang", "Nom", "Score", "Distance"]
	for i in headers.size():
		%Ranking.set_column_title(i, headers[i])
		%Ranking.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		%Ranking.set_column_expand_ratio(i, 1 if i < 2 else 2)
	_apply_graphics()
	_apply_sound()
	_apply_window()
	_sync_controls()


func _change(key: String, value: Variant) -> void:
	if _store.values[key] == value:
		return
	%SaveState.visible = not _store.set_value(key, value)
	match key:
		"detail", "resolutionScale", "targetFps": _apply_graphics()
		"fullscreen": _apply_window()
		"sound", "volume": _apply_sound()
	_sync_controls()
	preferences_changed.emit()


func _sync_controls() -> void:
	var v := _store.values
	%Detail.select(Store.DETAILS.find(v.detail))
	%FPS.select(Store.FPS.find(v.targetFps))
	%ShowFps.set_pressed_no_signal(v.show_fps)
	%Scale.select(Store.SCALES.find(v.resolutionScale))
	%ReducedMotion.set_pressed_no_signal(v.reduced_motion)
	%Fullscreen.set_pressed_no_signal(v.fullscreen)
	%SoundEnabled.set_pressed_no_signal(v.sound)
	var percent: int = v.volume if v.sound else 0
	%Volume.set_value_no_signal(percent)
	%VolumeLabel.text = "Volume · %d %%" % percent


func _apply_graphics() -> void:
	var detail := Store.DETAILS.find(_store.values.detail)
	Engine.max_fps = _store.values.targetFps
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = _store.values.resolutionScale
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][detail]
	if _road:
		_road.set_detail(detail)


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Choisir le mode après lecture des préférences évite deux transitions simultanées sur macOS.
	var window := get_tree().root
	var is_full := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if is_full != _store.values.fullscreen:
		window.mode = Window.MODE_FULLSCREEN if _store.values.fullscreen else Window.MODE_WINDOWED


func _apply_sound() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(_store.values.volume / 100.0))
	AudioServer.set_bus_mute(0, not sound_enabled)


func _on_volume_changed(value: float) -> void:
	if value == 0:
		_change("sound", false)
	else:
		_change("volume", roundi(value))
		_change("sound", true)


func toggle_sound() -> void:
	_change("sound", not sound_enabled)


func graphics_settings() -> Dictionary:
	var v := _store.values
	return {"detail": v.detail, "resolutionScale": v.resolutionScale, "targetFps": v.targetFps}


func get_coach() -> String:
	return _store.values.coach


func set_coach(id: String) -> void:
	if is_coach_unlocked(id):
		_change("coach", id)


func is_coach_unlocked(id: String) -> bool:
	return _store.is_coach_unlocked(id)


func unlock_coach(id: String) -> bool:
	return _store.unlock_coach(id)


func is_coach_reveal_pending(id: String) -> bool:
	return _store.is_coach_reveal_pending(id)


func acknowledge_coach_reveal(id: String) -> void:
	_store.acknowledge_coach_reveal(id)


func open_settings() -> void:
	_last_focus = get_viewport().gui_get_focus_owner()
	_sync_controls()
	%SettingsHeading.open(Vector2i(550, 540))
	%Detail.grab_focus()


func open_scores(notice := "") -> void:
	$Scores/Content/Intro.text = notice if not notice.is_empty() else "Les 10 meilleurs scores de cet appareil."
	_last_focus = get_viewport().gui_get_focus_owner()
	var scores := _store.top_scores()
	%Ranking.clear()
	%Ranking.visible = not scores.is_empty()
	%EmptyScores.visible = scores.is_empty()
	var root: TreeItem = %Ranking.create_item()
	for i in scores.size():
		var row: Dictionary = scores[i]
		var item: TreeItem = %Ranking.create_item(root)
		item.set_text(0, "%02d" % (i + 1))
		item.set_text(1, row.name)
		item.set_text(2, "%d pts" % row.score)
		item.set_text(3, "%d m" % row.distance)
		if i == 0:
			for column in %Ranking.columns:
				item.set_custom_color(column, %Ranking.get_theme_color("font_color", "DialogSection"))
	%ScoresHeading.open(Vector2i(600, 294 if scores.is_empty() else 490))
	$Scores.get_ok_button().grab_focus()


func _restore_focus(dialog: Window) -> void:
	if not dialog.visible and is_instance_valid(_last_focus) and _last_focus.is_visible_in_tree():
		_last_focus.grab_focus.call_deferred()


func is_dialog_open() -> bool:
	return $Settings.visible or $Scores.visible


func save_score(initials: String, score: int, distance: float) -> bool:
	return _store.add_score(initials, score, distance)

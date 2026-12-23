extends Control

signal preferences_changed
signal talent_points_changed
signal world_requested
signal sharing_changed(enabled: bool)

const Store := preload("res://ui/cabinet_store.gd")
const Models := preload("res://view/arcade_meshes.res")
const WORLD_LIMIT := 100
const WORLD_UNAVAILABLE := "Classement mondial indisponible sur cette version."
const AUTO_MSAA_SAMPLES := {"low": 0, "medium": 4, "high": 4, "extreme": 8}
const MSAA_MODES := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}

var _store: Store
var _road: Node
var _world_configured := false
var _coach_names := {}
var talent_points: int:
	get: return _store.values.talent_points
	set(value):
		if value < 0 or value == _store.values.talent_points:
			return
		%SaveState.visible = not _store.set_value("talent_points", value)
		talent_points_changed.emit()
var talent_ranks: Dictionary:
	get: return _store.values.talent_ranks.duplicate()
var talent_refund: int:
	get: return _store.talent_refund()
var completed_quests: Dictionary:
	get: return _store.completed_quests.duplicate()
var unlocked_powers: Array[String]:
	get: return _store.unlocked_powers.duplicate()
var feedback: String:
	get: return _store.feedback
var reduced_motion: bool:
	get: return _store.values.reduced_motion
var sound_enabled: bool:
	get: return _store.values.sound
var show_fps: bool:
	get: return _store.values.show_fps
var share_scores: bool:
	get: return _store.values.share_scores


func setup(road: Node, directory := "user://", store: Store = null) -> void:
	_road = road
	_store = store if store != null else Store.new(directory)
	%Clavier.setup(_store.values.keyboard)
	%Clavier.changed.connect(func(changes: Dictionary): _change("keyboard", changes))
	for item in ["Bas", "Moyen", "Haut", "Extrême"]:
		%Detail.add_item(item)
	for fps in Store.FPS:
		%FPS.add_item("%d FPS" % fps if fps else "Illimitée")
	for scale in Store.SCALES:
		%Scale.add_item("%d×" % scale)
	for item in ["Auto", "Inactif", "2×", "4×", "8×"]:
		%MSAA.add_item(item)
	%Detail.item_selected.connect(func(i: int): _change("detail", Store.DETAILS[i]))
	%FPS.item_selected.connect(func(i: int): _change("targetFps", Store.FPS[i]))
	%ShowFps.toggled.connect(func(enabled: bool): _change("show_fps", enabled))
	%Scale.item_selected.connect(func(i: int): _change("resolutionScale", Store.SCALES[i]))
	%MSAA.item_selected.connect(func(i: int): _change("msaa", Store.MSAA[i]))
	%SoundEnabled.toggled.connect(func(enabled: bool): _change("sound", enabled))
	%Fullscreen.toggled.connect(func(full: bool): _change("fullscreen", full))
	%ReducedMotion.toggled.connect(func(enabled: bool): _change("reduced_motion", enabled))
	%Volume.value_changed.connect(_on_volume_changed)
	%BossMusicVolume.value_changed.connect(func(value: float): _change("boss_music_volume", roundi(value)))
	%EffectsVolume.value_changed.connect(func(value: float): _change("effects_volume", roundi(value)))
	for model: Dictionary in Models.get_meta("fleet"):
		_coach_names[model.id] = model.name
	_setup_ranking(%Ranking)
	_setup_ranking(%WorldRanking)
	%ScoreTabs.tab_changed.connect(_on_score_tab_changed)
	%RefreshWorld.pressed.connect(_request_world)
	%ShareScores.toggled.connect(_on_sharing_toggled)
	_apply_graphics()
	_apply_sound()
	if not store:
		_apply_window()
	_sync_controls()


func switch_profile(store: Store) -> void:
	_store = store
	%SaveState.hide()
	%Ranking.clear()
	setup_world(_world_configured, share_scores)
	talent_points_changed.emit()


func _change(key: String, value: Variant) -> void:
	if _store.values[key] == value:
		return
	%SaveState.visible = not _store.set_value(key, value)
	match key:
		"detail", "resolutionScale", "targetFps": _apply_graphics()
		"msaa": _apply_msaa()
		"fullscreen": _apply_window()
		"sound", "volume", "boss_music_volume", "effects_volume": _apply_sound()
	_sync_controls()
	preferences_changed.emit()


func _sync_controls() -> void:
	var v := _store.values
	%Detail.select(Store.DETAILS.find(v.detail))
	%FPS.select(Store.FPS.find(v.targetFps))
	%ShowFps.set_pressed_no_signal(v.show_fps)
	%Scale.select(Store.SCALES.find(v.resolutionScale))
	%MSAA.select(Store.MSAA.find(v.msaa))
	%ReducedMotion.set_pressed_no_signal(v.reduced_motion)
	%Fullscreen.set_pressed_no_signal(v.fullscreen)
	%SoundEnabled.set_pressed_no_signal(v.sound)
	_sync_volume(%Volume, %VolumeLabel, "Volume général", v.volume if v.sound else 0)
	_sync_volume(%BossMusicVolume, %BossMusicVolumeLabel, "Musique", v.boss_music_volume)
	_sync_volume(%EffectsVolume, %EffectsVolumeLabel, "Effets sonores", v.effects_volume)


func _sync_volume(slider: HSlider, label: Label, title: String, percent: int) -> void:
	slider.set_value_no_signal(percent)
	label.text = "%s · %d %%" % [title, percent]


func _apply_graphics() -> void:
	var detail := Store.DETAILS.find(_store.values.detail)
	Engine.max_fps = _store.values.targetFps
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = _store.values.resolutionScale
	_apply_msaa()
	if _road:
		_road.set_detail(detail)


func _msaa_samples() -> int:
	var v := _store.values
	return AUTO_MSAA_SAMPLES[v.detail] if v.msaa == Store.MSAA_AUTO else v.msaa


func _apply_msaa() -> void:
	get_viewport().msaa_3d = MSAA_MODES[_msaa_samples()]


func _apply_window() -> void:
	apply_window_mode(get_tree().root, _store.values.fullscreen)


static func apply_window_mode(window: Window, fullscreen: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Choisir le mode après lecture des préférences évite deux transitions simultanées sur macOS.
	var is_full := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if is_full != fullscreen:
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func _apply_sound() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(_store.values.volume / 100.0))
	AudioServer.set_bus_mute(0, not sound_enabled)
	_apply_category_volume(&"BossMusic", _store.values.boss_music_volume)
	_apply_category_volume(&"SoundEffects", _store.values.effects_volume)


func _apply_category_volume(bus_name: StringName, percent: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxi(percent, 1) / 100.0))
	AudioServer.set_bus_mute(bus, percent == 0)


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
	return {"detail": v.detail, "resolutionScale": v.resolutionScale, "targetFps": v.targetFps,
		"msaa": v.msaa, "msaaSamples": _msaa_samples()}


func complete_quest(id: String) -> int:
	var before := talent_points
	var award := _store.complete_quest(id)
	if before != talent_points:
		talent_points_changed.emit()
	return award


func buy_talent(id: String) -> bool:
	var before := talent_points
	var bought := _store.buy_talent(id)
	if bought or before != talent_points:
		talent_points_changed.emit()
	return bought


func reset_talents() -> bool:
	var before := talent_points
	var reset := _store.reset_talents()
	if reset or before != talent_points:
		talent_points_changed.emit()
	return reset


func get_coach() -> String:
	return _store.values.coach


func set_coach(id: String) -> void:
	if is_coach_unlocked(id):
		_change("coach", id)


func is_coach_unlocked(id: String) -> bool:
	return _store.is_coach_unlocked(id)


func unlock_coach(id: String) -> bool:
	return _store.unlock_coach(id)


func unlock_powers(kinds: Array[String]) -> void:
	if not _store.unlock_powers(kinds):
		%SaveState.show()


func is_coach_reveal_pending(id: String) -> bool:
	return _store.is_coach_reveal_pending(id)


func acknowledge_coach_reveal(id: String) -> void:
	_store.acknowledge_coach_reveal(id)


func _setup_ranking(table: Tree) -> void:
	var headers := ["Rang", "Nom", "Score", "Distance", "Bus"]
	var ratios := [1, 1, 2, 2, 3]
	for i in table.columns:
		table.set_column_title(i, headers[i])
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		table.set_column_expand_ratio(i, ratios[i])


func _fill_ranking(table: Tree, scores: Array) -> void:
	table.clear()
	table.visible = not scores.is_empty()
	var root := table.create_item()
	for i in scores.size():
		var row: Dictionary = scores[i]
		var item := table.create_item(root)
		item.set_text(0, "%02d" % (i + 1))
		item.set_text(1, row.name)
		item.set_text(2, "%d pts" % row.score)
		item.set_text(3, "%d m" % row.distance)
		if table == %WorldRanking:
			item.set_text(4, _coach_names.get(row.get("coach", ""), "—"))
		if i == 0:
			for column in table.columns:
				item.set_custom_color(column, table.get_theme_color("font_color", "MenuSection"))


func refresh_scores(notice := "") -> void:
	%ScoreTabs.current_tab = 0
	%LocalIntro.text = notice if not notice.is_empty() else "Les 10 meilleurs scores de ce profil."
	var scores := _store.top_scores()
	%EmptyScores.visible = scores.is_empty()
	_fill_ranking(%Ranking, scores)


func setup_world(configured: bool, enabled: bool) -> void:
	_world_configured = configured
	%ShareScores.disabled = not configured
	%ShareScores.set_pressed_no_signal(configured and enabled)
	%RefreshWorld.disabled = not configured
	if not configured:
		show_world_scores([])


func world_player_id() -> String:
	return _store.world_player_id()


func _on_score_tab_changed(tab: int) -> void:
	if tab == 1:
		_request_world()


func _request_world() -> void:
	if %RefreshWorld.disabled:
		return
	%RefreshWorld.disabled = true
	%WorldRanking.hide()
	%WorldMessage.text = "Chargement du classement mondial…"
	%WorldMessage.show()
	world_requested.emit()


func show_world_scores(rows: Array, error := "") -> void:
	%RefreshWorld.disabled = not _world_configured
	if not _world_configured:
		error = WORLD_UNAVAILABLE
	var scores := rows.slice(0, WORLD_LIMIT) if error.is_empty() else []
	_fill_ranking(%WorldRanking, scores)
	%WorldMessage.text = error if not error.is_empty() else "Aucun score solo publié pour le moment."
	%WorldMessage.visible = scores.is_empty()


func _on_sharing_toggled(enabled: bool) -> void:
	if not _world_configured:
		return
	var saved := _store.set_value("share_scores", enabled)
	sharing_changed.emit(enabled)
	if not saved:
		show_sharing_status("Le choix de partage ne sera conservé que pour cette session.")


func show_sharing_status(message: String) -> void:
	%SharingStatus.text = message
	%SharingStatus.visible = not message.is_empty()


func save_score(initials: String, score: int, distance: float) -> bool:
	return _store.add_score(initials, score, distance)

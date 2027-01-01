extends Control

signal preferences_changed
signal talent_points_changed
signal world_requested(metric: String, legacy: bool, resumed: bool)
signal sharing_changed(enabled: bool)

const Rules := preload("res://arcade/run/rules.gd")
const Style := preload("res://ui/cabinet_options_style.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const WORLD_LIMIT := 100
const WORLD_UNAVAILABLE := "Classement mondial indisponible sur cette version."
const AUTO_MSAA_SAMPLES := {"low": 0, "medium": 4, "high": 4, "extreme": 8}
const MSAA_MODES := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}

var _store: Store
var _road: Node
var _world_configured := false
var _profiles: Profiles
var _pending_metric := ""
var _pending_legacy := false
var _pending_resumed := false
var _resumed: bool:
	get: return %ResumeTabs.current_tab == 1
var _metric: String:
	get: return Store.METRICS[%MetricTabs.current_tab]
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
var seen_giant_count: int:
	get: return _store.seen_giants.size()
var quest_bests: Dictionary:
	get: return _store.quest_bests.duplicate()
var unlocked_powers: Array[String]:
	get: return _store.unlocked_powers.duplicate()
var feedback: String:
	get: return _store.feedback
var reduced_motion: bool:
	get: return _store.values.reduced_motion
var guidance_enabled: bool:
	get: return _store.values.guidance
	set(enabled): _change("guidance", enabled)
var sound_enabled: bool:
	get: return _store.values.sound
var show_fps: bool:
	get: return _store.values.show_fps
var share_scores: bool:
	get: return _store.values.share_scores
var coach_styles: Dictionary:
	get: return _store.coach_styles.duplicate()


func setup(road: Node, directory := "user://", store: Store = null) -> void:
	_road = road
	_profiles = Profiles.new(directory)
	_store = store if store != null else Store.new(directory)
	_credit_previous_progress()
	_apply_coach_styles({})
	Style.setup(self)
	%Clavier.setup(_store.values.keyboard)
	%Clavier.changed.connect(func(changes: Dictionary): _change("keyboard", changes))
	for item in ["Bas", "Moyen", "Haut", "Extrême"]:
		%Detail.add_item(item)
	for fps in Store.FPS:
		%FPS.add_item("%d FPS" % fps if fps else "Illimitée")
	%Scale.item_count = Store.SCALES.size()
	get_viewport().size_changed.connect(_refresh_scales)
	_refresh_scales()
	for item in ["Auto", "Inactif", "2×", "4×", "8×"]:
		%MSAA.add_item(item)
	%Detail.item_selected.connect(func(i: int): _change("detail", Store.DETAILS[i]))
	%FPS.item_selected.connect(func(i: int): _change("targetFps", Store.FPS[i]))
	%ShowFps.toggled.connect(func(enabled: bool): _change("show_fps", enabled))
	%Scale.item_selected.connect(func(i: int): _change("resolutionScale", Store.SCALES[i]))
	%MSAA.item_selected.connect(func(i: int): _change("msaa", Store.MSAA[i]))
	%Fullscreen.toggled.connect(func(full: bool): _change("fullscreen", full))
	%ReducedMotion.toggled.connect(func(enabled: bool): _change("reduced_motion", enabled))
	%Volume.value_changed.connect(_on_volume_changed)
	%BossMusicVolume.value_changed.connect(func(value: float): _change("boss_music_volume", roundi(value)))
	%EffectsVolume.value_changed.connect(func(value: float): _change("effects_volume", roundi(value)))
	%MetricTabs.focus_neighbor_top = %MetricTabs.get_path_to(%ScoreTabs)
	%ScoreTabs.focus_neighbor_bottom = %ScoreTabs.get_path_to(%MetricTabs)
	%ScoreTabs.focus_neighbor_right = %ScoreTabs.get_path_to(%Legacy)
	%Legacy.focus_neighbor_bottom = %Legacy.get_path_to(%ResumeTabs)
	%ResumeTabs.focus_neighbor_top = %ResumeTabs.get_path_to(%Legacy)
	%MetricTabs.focus_neighbor_right = %MetricTabs.get_path_to(%ResumeTabs)
	%ResumeTabs.focus_neighbor_left = %ResumeTabs.get_path_to(%MetricTabs)
	%ScoreTabs.add_tab("Local")
	%ScoreTabs.add_tab("Mondial solo")
	%ResumeTabs.add_tab("Sans reprise")
	%ResumeTabs.add_tab("Avec reprise")
	%ResumeTabs.set_tab_tooltip(0, "Courses terminées sans charger de checkpoint. Les pauses sont autorisées.")
	%ResumeTabs.set_tab_tooltip(1, "Courses reprises au moins une fois depuis un checkpoint.")
	for title in ["Score", "Distance", "Difficulté", "Chrono des 8 boss"]:
		%MetricTabs.add_tab(title)
	%MetricTabs.set_tab_tooltip(2, "Difficulté maximale atteinte pendant la course.")
	%MetricTabs.set_tab_tooltip(3, "Temps pour vaincre les huit boss, Michu compris, dans une même course.")
	%ScoreTabs.tab_changed.connect(_refresh_ranking.unbind(1))
	%ResumeTabs.tab_changed.connect(_refresh_ranking.unbind(1))
	%MetricTabs.tab_changed.connect(_refresh_ranking.unbind(1))
	%Legacy.toggled.connect(_refresh_ranking.unbind(1))
	%RefreshWorld.pressed.connect(_request_world)
	%ShareScores.toggled.connect(_on_sharing_toggled)
	_apply_graphics()
	_apply_sound()
	if not store:
		_apply_window()
	_sync_controls()


func switch_profile(store: Store) -> void:
	var previous := coach_styles
	_store = store
	_credit_previous_progress()
	_apply_coach_styles(previous)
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
	_sync_volume(%Volume, %VolumeLabel, "Volume général", v.volume if v.sound else 0)
	_sync_volume(%BossMusicVolume, %BossMusicVolumeLabel, "Musique", v.boss_music_volume)
	_sync_volume(%EffectsVolume, %EffectsVolumeLabel, "Effets sonores", v.effects_volume)


func _sync_volume(slider: HSlider, label: Label, title: String, percent: int) -> void:
	slider.set_value_no_signal(percent)
	label.text = title
	slider.get_parent().get_node(slider.name + "Value").text = "%d %%" % percent


func _refresh_scales() -> void:
	# La taille logique de l’interface peut différer du nombre de pixels de la fenêtre.
	var pixels := Vector2(get_viewport().size)
	for i in Store.SCALES.size():
		var factor: float = Store.SCALES[i]
		var rendered := Vector2i(pixels * factor)
		var label := "%d %% · %d×%d" % [roundi(factor * 100), rendered.x, rendered.y]
		%Scale.set_item_text(i, "100 % (native)" if factor == 1.0 else label)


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


func graphics_settings() -> Dictionary:
	var v := _store.values
	return {"detail": v.detail, "resolutionScale": v.resolutionScale, "targetFps": v.targetFps,
		"msaa": v.msaa, "msaaSamples": _msaa_samples(), "reducedMotion": v.reduced_motion}


# Comme au Hangar, la fusée et les autres pouvoirs sans verrou sont disponibles d’office.
func power_collections() -> Dictionary:
	var progress := {}
	for id in Store.Career.COLLECTIONS:
		var kinds: Array = Rules.AIRSTYLE_REWARDS[Store.Career.COLLECTIONS[id]]
		var count := 0
		for kind in kinds:
			if not Rules.PowerUnlocks.known(kind) or kind in _store.unlocked_powers:
				count += 1
		progress[id] = Vector2i(count, kinds.size())
	return progress


func _credit_previous_progress() -> void:
	# Les anciens profils ont parfois conservé la réussite sans le record chiffré.
	var best: int = _store.quest_bests.get("distance", 0)
	for mark in Store.Career.TARGETS.distance:
		if _store.completed_quests.has(Store.Career.key("distance", mark)):
			best = maxi(best, mark)
	for mark in [2000, 5000]:
		var id := Store.Career.key("distance", mark)
		if best >= mark and not _store.completed_quests.has(id):
			_store.complete_quest(id)
	var collections := power_collections()
	for id in collections:
		if collections[id].x == collections[id].y and not _store.completed_quests.has(id):
			_store.complete_quest(id)


func load_progress(quests: Store.Career) -> void:
	quests.merge_progress(_store.seen_giants, _store.quest_bests)


func progress_changed(quests: Store.Career) -> bool:
	for family in Store.Career.CUMULATIVE:
		if quests.counts[family] > _store.quest_bests.get(family, 0):
			return true
	return quests.seen_giants.size() > seen_giant_count


func save_progress(quests: Store.Career) -> bool:
	return _store.save_progress(quests)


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


func coach_style(id: String) -> Vector3i:
	return _store.coach_styles.get(id, Vector3i.ZERO)


func set_coach_style(id: String, style: Vector3i) -> void:
	if style == coach_style(id):
		return
	var previous := coach_styles
	%SaveState.visible = not _store.set_coach_style(id, style)
	_apply_coach_styles(previous)


func _apply_coach_styles(previous: Dictionary) -> void:
	if _road and previous != _store.coach_styles:
		_road.set_coach_styles(coach_styles)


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


func refresh_scores(notice := "", resumed := false) -> void:
	for tabs: TabBar in [%ScoreTabs, %MetricTabs, %ResumeTabs]:
		tabs.set_block_signals(true)
		tabs.current_tab = 1 if tabs == %ResumeTabs and resumed else 0
		tabs.set_block_signals(false)
	%Legacy.set_pressed_no_signal(false)
	_refresh_ranking()
	if not notice.is_empty():
		%ScoreIntro.text = notice


func _refresh_ranking() -> void:
	var world: bool = %ScoreTabs.current_tab == 1
	var legacy: bool = %Legacy.button_pressed
	%ScoreVersion.text = "Legacy" if legacy else ("Version live" if world else "v" + Store.game_version())
	%RefreshWorld.visible = world
	%Ranking.accessibility_name = "Classement mondial solo" if world else "Classement local"
	%Ranking.accessibility_name += " avec reprise" if _resumed else " sans reprise"
	%ScoreIntro.text = "Top 100 mondial en solo" if world else "Les 10 meilleurs scores de chaque profil"
	if world:
		_request_world()
	else:
		var rows := _profiles.local_scores(_store, _metric, legacy, _resumed)
		_display_scores(rows, "Reprends une course depuis un checkpoint et signe ton résultat pour figurer ici."
			if _resumed else "Termine une course sans charger de checkpoint et signe ton résultat pour figurer ici.")


func _display_scores(rows: Array, empty_message: String) -> void:
	%Ranking.display(rows, _metric, %Legacy.button_pressed)
	%ScoreMessage.visible = rows.is_empty()
	%ScoreMessage.text = empty_message
	if rows.is_empty() and _metric == "speedrun":
		%ScoreMessage.text = "Aucun chrono. Bats les huit boss, Michu compris, dans une même course."


func setup_world(configured: bool, enabled: bool) -> void:
	_world_configured = configured
	%ShareScores.disabled = not configured
	%ShareScores.set_pressed_no_signal(configured and enabled)
	%RefreshWorld.disabled = not configured


func world_player_id() -> String:
	return _store.world_player_id()


func refresh_visible_world() -> void:
	if %ScoreTabs.is_visible_in_tree() and %ScoreTabs.current_tab == 1:
		_request_world(true)


func _request_world(force := false) -> void:
	%Ranking.hide()
	%ScoreMessage.show()
	if not _world_configured:
		%ScoreMessage.text = WORLD_UNAVAILABLE
		return
	%ScoreMessage.text = "Chargement du classement mondial…"
	%RefreshWorld.disabled = true
	if not force and _pending_metric == _metric and _pending_legacy == %Legacy.button_pressed \
			and _pending_resumed == _resumed:
		return
	_pending_metric = _metric
	_pending_legacy = %Legacy.button_pressed
	_pending_resumed = _resumed
	world_requested.emit(_pending_metric, _pending_legacy, _pending_resumed)


func show_world_scores(rows: Array, error := "", version := "") -> void:
	_pending_metric = ""
	%RefreshWorld.disabled = not _world_configured
	if %ScoreTabs.current_tab != 1:
		return
	if not error.is_empty():
		%Ranking.hide()
		%ScoreMessage.text = error
		%ScoreMessage.show()
	else:
		if not %Legacy.button_pressed and not version.is_empty():
			%ScoreVersion.text = "v" + version
		_display_scores(rows.slice(0, WORLD_LIMIT), "Aucun résultat publié pour le moment.")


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


func local_scores() -> Array:
	return _profiles.local_scores(_store, "score", false)


func record_quest_bests(counts: Dictionary) -> void:
	_store.record_quest_bests(counts)


func save_score(initials: String, score: int, distance: float, difficulty := 0, speedrun_ms := 0,
		coach := "", resumed := false) -> bool:
	return _store.add_score(initials, score, distance, difficulty, speedrun_ms, coach, resumed)

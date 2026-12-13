extends Control

signal preferences_changed

const Store := preload("res://ui/cabinet_store.gd")

var _store: Store
var _road: Node
var _startup_renderer: String
var _can_restart := false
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
	_startup_renderer = _store.renderer
	%Renderer.add_item("Standard")
	%Renderer.add_item("Ultra")
	%Renderer.item_selected.connect(_select_renderer)
	%RestartGame.pressed.connect(_restart_game)
	_sync_renderer()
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
	%BossMusicVolume.value_changed.connect(func(value: float): _change("boss_music_volume", roundi(value)))
	%EffectsVolume.value_changed.connect(func(value: float): _change("effects_volume", roundi(value)))
	var headers := ["Rang", "Nom", "Score", "Distance"]
	for i in headers.size():
		%Ranking.set_column_title(i, headers[i])
		%Ranking.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		%Ranking.set_column_expand_ratio(i, 1 if i < 2 else 2)
	_apply_graphics()
	_apply_sound()
	_apply_window()
	_sync_controls()


func prepare_settings(at_home: bool) -> void:
	# La relance ne doit interrompre ni une course en pause ni un benchmark.
	_can_restart = at_home and OS.has_feature("template") and OS.has_feature("pc") and DisplayServer.get_name() != "headless"
	_sync_renderer()


func _select_renderer(index: int) -> void:
	var saved := _store.set_renderer(Store.RENDERERS[index])
	_sync_renderer()
	if not saved:
		%RendererHint.text = "Impossible d’enregistrer le mode de rendu. Le choix précédent est conservé."


func _sync_renderer() -> void:
	var active := RenderingServer.get_current_rendering_method()
	var changed := _store.renderer != _startup_renderer
	%Renderer.select(Store.RENDERERS.find(_store.renderer))
	%RestartGame.visible = _can_restart and changed and _store.renderer != active
	if _store.renderer == active:
		%RendererHint.text = "Ultra (Forward+) ajoute des reflets, des halos et un éclairage indirect. Carte graphique performante conseillée."
	elif changed:
		%RendererHint.text = "Le mode %s s’appliquera au prochain démarrage." % %Renderer.text
	elif active == "gl_compatibility":
		%RendererHint.text = "Standard actif. Ultra est indisponible ou désactivé au lancement."
	elif active == "forward_plus":
		%RendererHint.text = "Ultra actif. Le lancement en Forward+ a priorité sur ce réglage."
	else:
		%RendererHint.text = "Le moteur de rendu a été imposé au lancement."


func _restart_game() -> void:
	if not %RestartGame.is_visible_in_tree():
		return
	var args := OS.get_cmdline_args()
	if not OS.get_cmdline_user_args().is_empty():
		args.append("--")
		args.append_array(OS.get_cmdline_user_args())
	OS.set_restart_on_exit(true, args)
	get_tree().quit()


func _change(key: String, value: Variant) -> void:
	if _store.values[key] == value:
		return
	%SaveState.visible = not _store.set_value(key, value)
	match key:
		"detail", "resolutionScale", "targetFps": _apply_graphics()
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
	%ReducedMotion.set_pressed_no_signal(v.reduced_motion)
	%Fullscreen.set_pressed_no_signal(v.fullscreen)
	%SoundEnabled.set_pressed_no_signal(v.sound)
	_sync_volume(%Volume, %VolumeLabel, "Volume général", v.volume if v.sound else 0)
	_sync_volume(%BossMusicVolume, %BossMusicVolumeLabel, "Musique des boss", v.boss_music_volume)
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
		"renderingMethod": RenderingServer.get_current_rendering_method()}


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


func refresh_scores(notice := "") -> void:
	$ScoresPanel/Intro.text = notice if not notice.is_empty() else "Les 10 meilleurs scores de cet appareil."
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
				item.set_custom_color(column, %Ranking.get_theme_color("font_color", "MenuSection"))


func save_score(initials: String, score: int, distance: float) -> bool:
	return _store.add_score(initials, score, distance)

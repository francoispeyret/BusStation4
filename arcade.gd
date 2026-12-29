extends Node
## Coordonne les changements d’écran et les boucles de jeu. Les contrôleurs
## de ui/arcade/ traduisent ces transitions pour chaque partie de la scène.

const Run := preload("res://arcade/run.gd")
const RunStore := preload("res://ui/run_store.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const WorldScores := preload("res://online/world_scores.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const CoopInput := preload("res://ui/coop_driver_input.gd")
const InterfaceAudio := preload("res://ui/arcade/interface_audio.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const UltraIntro := preload("res://view/ultra/intro.gd")
const Showcase := preload("res://ui/arcade/showcase.gd")
const RaceScores := preload("res://ui/arcade/race_scores.gd")
const Pixel := preload("res://ui/pixel.gd")
const HangarMenu := preload("res://ui/hangar/hangar_menu.gd")
const StationTravel := preload("res://ui/arcade/station_travel.gd")
const Workshop := preload("res://ui/workshop.tscn")
const Bench := preload("res://arcade/benchmark.gd")
const Audio := preload("res://audio/arcade_audio.gd")
const Menu := preload("res://ui/arcade/menu.gd")
const RaceHUD := preload("res://ui/arcade/race_hud.gd")
const CoopController := preload("res://ui/arcade/coop.gd")
const GarageController := preload("res://ui/arcade/garage.gd")
const DebugSelector := preload("res://ui/arcade/debug_selector.gd")
const RaceSaves := preload("res://ui/arcade/race_saves.gd")
const RunEvents := preload("res://ui/arcade/run_events.gd")
const BenchmarkPanel := preload("res://ui/arcade/benchmark_panel.gd")

# Repères publics de la scène, également utilisés dans les tests d’intégration.
const MESSAGES := RunEvents.Captions.MESSAGES
const AIRSTYLE_EFFECTS := RunEvents.Captions.AIRSTYLE_EFFECTS
const SpellShortcuts := RaceHUD.SpellShortcuts
const Biomes := RaceHUD.Biomes

enum Screen {
	HOME, DRIVING, PAUSED, RESULTS, BENCHMARK, BENCH_PAUSED,
	COOP_MENU, CINEMATIC, SAVING, WORKSHOP, PROFILES, HANGAR
}

var run := Run.new()
var screen := Screen.HOME
var storage_dir := "user://"
var startup_store: Store
var profiles: Profiles
var active_slot := -1
var gamepad_ui := GamepadUI.new()
var benchmark_origin := Screen.HOME
var saved: bool:
	get: return scores != null and scores.saved
var cinematic_run: Run:
	get: return showcase.cinematic_run if showcase != null else null
var bench_audio: Audio:
	get: return _bench.audio if _bench != null else null
var last_report: Dictionary:
	get: return _bench.last_report if _bench != null else {}

var _ultra: UltraIntro
var _ultra_slot := 0
var _world := WorldScores.new()
var _race_coach := ""
var _level_test_laps := -1
var _workshop: Control
var _travel: StationTravel
var _hangar_menu: HangarMenu
var _career_ui := CareerUI.new()
var _interface_audio := InterfaceAudio.new()

@onready var menu: Menu = %Menu
@onready var showcase: Showcase = $Showcase
@onready var scores: RaceScores = $RaceScores
@onready var hud: RaceHUD = %HUD
@onready var garage: GarageController = $GarageController
@onready var coop: CoopController = $CoopController
@onready var _selector: DebugSelector = $DebugSelector
@onready var _saves: RaceSaves = $RaceSaves
@onready var _events: RunEvents = $RunEvents
@onready var _bench: BenchmarkPanel = %BenchmarkPanel
@onready var menu_layout := menu.layout
@onready var fleet: Array = garage.fleet
@onready var benchmark: Bench = _bench.benchmark


#region Initialisation et signaux
func _enter_tree() -> void:
	Pixel.install(preload("res://ui/menu_theme.tres"))
	Pixel.install(preload("res://ui/arcade_theme.tres"))


func _ready() -> void:
	get_window().min_size = Vector2i(660, 384)
	get_window().focus_exited.connect(_on_focus_lost)
	_connect_run()
	%DebugPanel.hour_changed.connect(_set_debug_hour)
	_setup_profile()
	_setup_actions()
	_setup_coop()
	# L’entrée directe dans cette scène (éditeur, tests) garde son initialisation immédiate.
	if not startup_store:
		_create_stations()
		if profiles:
			open_profiles()
		else:
			_open_garage()
		%Road.prepare_assets()
		hud.prepare_previews()


func _setup_profile() -> void:
	var store := startup_store
	if profiles:
		if not store:
			store = Store.new("", storage_dir)
		%ProfilePicker.selected.connect(_select_profile)
		%ProfileMenu.get_popup().id_pressed.connect(_sign_out)
		%Cockpit.profile_requested.connect(_sign_out.bind(0))
	%CabinetOptions.setup(%Road, storage_dir, store)
	Pixel.ButtonWeight.reduced_motion = %CabinetOptions.reduced_motion
	scores.setup(_world)
	_career_ui.setup(%CabinetOptions, %Menu, %HUD)
	%UpdatePanel.initialize(storage_dir)
	%CabinetOptions.preferences_changed.connect(_preferences_changed)


func _setup_actions() -> void:
	menu.setup(gamepad_ui, _can_sign_score)
	showcase.trailer_closed.connect(_restore_road_after_trailer)
	hud.gamepad_ui = gamepad_ui
	garage.setup(gamepad_ui)
	garage.preview_changed.connect(func(): garage.refresh(run))
	_bench.storage_dir = storage_dir
	_selector.level_requested.connect(_start_level_test)
	_selector.boss_requested.connect(_start_boss_debug)
	_selector.giant_requested.connect(_start_giant_debug)
	%Primary.pressed.connect(_on_primary)
	%LoadRun.pressed.connect(_open_run_saves)
	%LoadCoopRun.pressed.connect(_open_run_saves.bind(RunStore.Mode.COOP))
	%RunSaves.load_requested.connect(_load_run)
	%SaveRun.pressed.connect(_save_run)
	%Coop.pressed.connect(_open_coop)
	%CinematicButton.pressed.connect(_start_cinematic)
	%CinematicExit.pressed.connect(_leave_cinematic)
	%BossDialogue.voice_tick.connect(_play_boss_dialogue_voice)
	%BossDialogue.confirmed.connect(_continue_boss_dialogue)
	%EndRun.pressed.connect(_request_finish)
	%Home.pressed.connect(_home)
	%WorkshopButton.pressed.connect(_open_workshop)
	%PlayTab.pressed.connect(_visit.bind(0))
	%HangarTab.pressed.connect(_visit.bind(2))
	menu.returning_to_road.connect(_return_to_road)
	%BenchStart.pressed.connect(_start_benchmark)
	%SaveScore.pressed.connect(_save_score)
	%Initials.text_submitted.connect(func(_text): _save_score())
	add_child(gamepad_ui)
	gamepad_ui.mode_changed.connect(_on_input_mode_changed)
	gamepad_ui.text_editing_changed.connect(_on_text_editing_changed)
	gamepad_ui.watch_options(%CabinetOptions)
	add_child(_interface_audio)
	_interface_audio.watch(menu)
	_interface_audio.watch(%ProfilePicker)
	_interface_audio.connect_notice(_career_ui.notice)


func _setup_coop() -> void:
	coop.home_requested.connect(_home)
	coop.lobby_entered.connect(_enter_lobby)
	coop.pads_available.connect(_on_pads_available)
	coop.session.race_started.connect(_begin_coop_race)
	coop.session.race_advanced.connect(_render_coop_race)
	coop.session.race_paused.connect(_show_coop_pause)
	coop.session.race_finished.connect(_show_coop_results)
	coop.session.ultra_started.connect(_begin_ultra)
	coop.session.ultra_ended.connect(_clear_ultra)


func prepare_startup(progress: Callable) -> void:
	await %Road.prepare_assets(get_tree())
	progress.call(0.40)
	_create_stations()
	await _travel.prepare_opening()
	await %Cockpit.prepare_opening()
	await menu_layout._folder.prepare_opening()
	progress.call(0.45)
	await get_tree().process_frame
	# Chauffer le rendu sans afficher les récompenses d’un joueur avant son choix.
	garage.reset_road(run)
	%Road.set_coach(Store.DEFAULTS.coach)
	%Road.set_reduced_motion(%CabinetOptions.reduced_motion)
	await %Road.prepare_opening(run)
	progress.call(0.50)
	await get_tree().process_frame
	await hud.prepare_previews(progress)
	startup_store = null


#endregion

#region Profils, garage et atelier
func _switch_profile(slot: int, store: Store) -> void:
	garage.switch_profile()
	active_slot = slot
	menu.profile = profiles.get_profile(slot) if slot >= 0 else {}
	_race_coach = ""
	%CabinetOptions.switch_profile(store)
	_reset_run_ui()


func open_profiles() -> void:
	screen = Screen.PROFILES
	menu.hide()
	hud.hide()
	%DebugPanel.hide()
	%Road.hide()
	if active_slot >= 0:
		_switch_profile(-1, Store.new("", storage_dir))
	%ProfilePicker.open(profiles)


func _sign_out(_id: int) -> void:
	if menu.home and menu.dismiss_panel():
		_return_to_road()
		open_profiles()


func _select_profile(slot: int) -> void:
	var store := profiles.open_store(slot)
	if not store:
		open_profiles()
		%ProfilePicker.show_error()
		return
	_switch_profile(slot, store)
	%ProfilePicker.configure_menu(%ProfileMenu, menu.profile)
	%Cockpit.set_avatar(menu.profile.avatar)
	%ProfilePicker.hide()
	%Road.show()
	_open_garage()


func _open_garage() -> void:
	_home()
	if OS.has_feature("level_test") or "--level-test" in OS.get_cmdline_user_args():
		_selector.open_level_test()


func _home() -> void:
	scores.leave_run()
	var returning := screen != Screen.HOME
	if coop.menu != null and returning:
		_close_coop()
	screen = Screen.HOME
	_level_test_laps = -1
	_apply_preferences()
	garage.prepare(run, returning)
	_show_menu(%HomeTitle.accessibility_name, "", GarageController.HOME_ACTION)


func _apply_preferences() -> void:
	coop.session.ultra_enabled = not %CabinetOptions.reduced_motion
	Pixel.ButtonWeight.reduced_motion = %CabinetOptions.reduced_motion
	%FpsCounter.visible = %CabinetOptions.show_fps
	%Notice.reduced_motion = %CabinetOptions.reduced_motion
	%Road.set_reduced_motion(%CabinetOptions.reduced_motion)
	if %CabinetOptions.reduced_motion:
		%RadarFlash.clear()


func _preferences_changed() -> void:
	_apply_preferences()
	if screen in [Screen.BENCHMARK, Screen.BENCH_PAUSED]:
		benchmark.record_settings(%CabinetOptions.graphics_settings())
		return
	if screen == Screen.HOME:
		garage.refresh(run)
	elif screen in [Screen.WORKSHOP, Screen.HANGAR]:
		_workshop.reduced_motion = %CabinetOptions.reduced_motion
		_travel.refresh_motion()
	elif screen != Screen.CINEMATIC and not coop.active() and not _race_coach.is_empty():
		%Road.set_coach(_race_coach)


func _open_workshop() -> void:
	_visit(1)


func _create_stations() -> void:
	_workshop = Workshop.instantiate()
	_workshop.profile = %CabinetOptions
	_workshop.exit_arrow = menu_layout.previous_station
	_workshop.panel_toggled.connect(func(opened: bool): menu_layout.station_modal = opened)
	menu_layout.previous_station.pressed.connect(func(): _visit(menu_layout.location - 1))
	menu_layout.next_station.pressed.connect(_visit.bind(2))
	_workshop.reduced_motion = %CabinetOptions.reduced_motion
	_workshop.closed.connect(_close_workshop)
	_workshop.process_mode = PROCESS_MODE_DISABLED
	_workshop.hide()
	$UI/Screen.add_child(_workshop)
	$UI/Screen.move_child(_workshop, menu.get_index())
	_travel = StationTravel.new()
	$UI/Screen.add_child(_travel)
	$UI/Screen.move_child(_travel, menu.get_index())
	_travel.setup(%Road, _workshop, %Road._stage.camera)
	%BenchmarkStations.setup(_travel.building, _workshop)
	_travel.framed.connect(menu_layout.travel_frame)
	_travel.arrived.connect(_arrived)
	_hangar_menu = HangarMenu.new()
	_travel.add_child(_hangar_menu)
	_hangar_menu.setup(_travel.building, garage, %CabinetOptions)
	_interface_audio.watch(_workshop)
	_interface_audio.watch(_hangar_menu)
	_workshop.panel_toggled.connect(_interface_audio.panel_changed)
	_hangar_menu.panel_toggled.connect(_interface_audio.panel_changed)
	_hangar_menu.panel_toggled.connect(func(opened: bool): menu_layout.station_modal = opened)
	for action in [_hangar_menu.actions[0], _hangar_menu.actions[2], _hangar_menu.powers]:
		action.focus_neighbor_left = action.get_path_to(menu_layout.previous_station)
	_hangar_menu.closed.connect(_visit.bind(0))


func _close_workshop() -> void:
	_visit(0)


func _visit(index: int) -> void:
	var started_at := Time.get_ticks_usec()
	if not menu.home or (garage.revealing and index != 0) or not menu.dismiss_panel():
		return
	if screen == Screen.COOP_MENU:
		_home()
	%DebugPanel.hide()
	menu_layout.more = false
	if index == 2:
		_hangar_menu.prepare()
	elif screen == Screen.HANGAR:
		_hangar_menu.leave()
		garage.refresh(run)
	if menu_layout.location != index:
		_interface_audio.request("ui_left" if index < menu_layout.location else "ui_right")
	menu_layout.location = index
	screen = [Screen.HOME, Screen.WORKSHOP, Screen.HANGAR][index]
	if index == 0 and not _travel.moving and _travel.destination == 0:
		_arrived(index)
		return
	_workshop.reduced_motion = %CabinetOptions.reduced_motion
	menu_layout.travelling = true
	menu_layout.refresh()
	_travel.go(index, %CabinetOptions.reduced_motion, started_at)


func _arrived(index: int) -> void:
	menu_layout.travelling = false
	menu_layout.refresh()
	menu.update_focus_links()
	if index == 0:
		menu.focus_entry()
	elif index == 2:
		_hangar_menu.arrive()
	else:
		menu_layout.previous_station.grab_focus()


func _return_to_road() -> void:
	if screen == Screen.COOP_MENU:
		_home()
	screen = Screen.HOME
	menu_layout.location = 0
	if _travel.moving or _travel.destination != 0:
		_travel.go(0, true)



#endregion

#region Départ, reprise et boucles de jeu
func _on_primary() -> void:
	if screen == Screen.SAVING:
		return
	if coop.active():
		if not %Primary.disabled:
			coop.session.request_action("reselect" if screen == Screen.RESULTS else "resume")
		return
	if screen == Screen.BENCH_PAUSED or (screen == Screen.PAUSED and run.phase != "stopping"):
		_interface_audio.request("ui_resume")
	match screen:
		Screen.BENCH_PAUSED:
			_bench.suspend(false)
			screen = Screen.BENCHMARK
			_show_drive()
		Screen.PAUSED:
			%Audio.set_suspended(false)
			_enter_drive()
		Screen.HOME:
			if not garage.revealing and %CabinetOptions.is_coach_unlocked(garage.preview_coach):
				_race_coach = garage.preview_coach
				_start_solo()
		Screen.RESULTS:
			_replay()


func _replay() -> void:
	if run.debug_boss_lap > 0:
		_start_boss_debug(run.debug_boss_lap)
	elif not run.debug_giant_id.is_empty():
		_start_giant_debug(run.debug_giant_id)
	elif _level_test_laps >= 0:
		_start_level_test(_level_test_laps)
	else:
		_start_solo()


func _start_solo() -> void:
	%Road.set_coach(_race_coach)
	run.start(randi(), not %CabinetOptions.reduced_motion, 0.0, Run.LIGHT_NOON_SECONDS,
		%CabinetOptions.talent_ranks, %CabinetOptions.completed_quests, %CabinetOptions.unlocked_powers)
	if %CabinetOptions.reduced_motion:
		run.cinematics.resume_driving()
	_reset_run_ui()
	if _career_active():
		scores.begin_solo(run, _race_coach)
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	%Audio.start_run(run.speed)
	_enter_drive()


func _connect_run() -> void:
	run.event_happened.connect(_on_event)
	run.radar_speeding.connect(_on_radar_speeding)


func _reset_run_ui() -> void:
	scores.reset()
	_career_ui.reset(run.quests if _career_active() else null)
	_events.reset()


func _enter_drive() -> void:
	screen = Screen.DRIVING
	_show_drive()
	_render_drive_road(run)
	_refresh_hud(run, 0.0)


func _show_drive() -> void:
	menu.hide_for_drive()
	hud.open(screen == Screen.DRIVING)
	%DriverControls.set_driving(not coop.active() and screen == Screen.DRIVING and run.accepts_controls())


func _physics_process(delta: float) -> void:
	if screen == Screen.CINEMATIC:
		showcase.advance(delta)
		return
	if _ultra:
		if coop.active() and coop.session.mode == CoopSession.JOIN:
			_ultra.advance(delta)
			coop.tick(delta, false)
		elif _ultra.advance(delta):
			_clear_ultra()
			if coop.active():
				coop.session.finish_ultra()
			else:
				run.release_spell(_ultra_slot)
		return
	if screen == Screen.DRIVING and %Road.advance_warp(delta):
		return
	if coop.active():
		coop.tick(delta, screen == Screen.DRIVING)
	elif (screen in [Screen.HOME, Screen.COOP_MENU] or menu_layout.travelling) and %Road.visible:
		garage.advance(run, delta)
	elif screen == Screen.DRIVING:
		_advance_solo(delta)


func _preview_ultra(index: int, brake := false) -> bool:
	if %CabinetOptions.reduced_motion:
		return false
	var kind := run.spells.pending_ultra(index, brake)
	if kind.is_empty():
		return false
	_ultra_slot = index
	_begin_ultra([kind])
	return true


func _begin_ultra(kinds: Array[String]) -> void:
	if _ultra:
		return
	%DriverControls.set_driving(false, true)
	%Audio.set_suspended(true)
	_ultra = UltraIntro.new()
	%UI/Screen.add_child(_ultra)
	_ultra.start(kinds, %CabinetOptions.reduced_motion)


func _clear_ultra() -> void:
	if not _ultra:
		return
	_ultra.hide()
	_ultra.queue_free()
	_ultra = null
	%Audio.set_suspended(false)
	%DriverControls.set_driving(not coop.active() and screen == Screen.DRIVING and run.accepts_controls(), true)


func _advance_solo(delta: float) -> void:
	if %DriverControls.consume_spell_request():
		var brake: bool = %DriverControls.spell_braking()
		if _preview_ultra(0, brake):
			return
		run.request_power(brake)
	run.request_dodge(%DriverControls.consume_dodge_request())
	run.step(delta, %DriverControls.steering(), %DriverControls.braking(),
		%DriverControls.depth_input(), %DriverControls.consume_stop_request())
	%DriverControls.set_driving(run.accepts_controls())
	_render_drive_road(run)
	%Audio.update_run(run, run.braking, delta)
	%Notice.advance(delta)
	if _career_active():
		_career_ui.advance(run, delta, hud.notice_margin())
	_refresh_hud(run, delta)
	if run.finished:
		%Audio.finish_run()
		_results()


func _process(delta: float) -> void:
	if screen in [Screen.PAUSED, Screen.RESULTS] and _career_active():
		_update_career_card()
	if %DebugPanel.visible:
		var state := _debug_lighting_run()
		if state == null:
			%DebugPanel.hide()
		else:
			%DebugPanel.set_hour(state.lighting_hour())
	if screen != Screen.BENCHMARK:
		return
	_bench.advance(delta)
	_refresh_hud(benchmark.run, delta)
	if _bench.completed():
		_leave_benchmark()
		_bench.open()


#endregion

#region Pause, résultats et signature
func _pause(manual := true) -> void:
	if coop.active():
		coop.session.request_action("pause")
		return
	if manual and screen in [Screen.DRIVING, Screen.BENCHMARK]:
		_interface_audio.request("ui_pause")
	if screen == Screen.BENCHMARK:
		screen = Screen.BENCH_PAUSED
		_bench.suspend(true)
		_show_menu("En pause", _bench.label(), "Reprendre")
	elif screen == Screen.DRIVING:
		screen = Screen.PAUSED
		_clear_ultra()
		run.release_controls()
		%Audio.set_suspended(true)
		_show_solo_pause()


func _distance(meters: float) -> String:
	return ("%.2f km" % (meters / 1000.0)).replace(".", ",") if meters >= 1000 else "%d m" % floori(meters)


func _show_solo_pause() -> void:
	var summary := "%s · %s · %s pts" % [garage.coach_name(_race_coach), _distance(run.distance), CareerUI.format_stat(run.score)]
	_show_menu("En pause", summary, "Reprendre")


func _request_finish() -> void:
	if not %EndRun.visible:
		return
	if screen == Screen.PAUSED and coop.active():
		coop.session.request_action("end")
	elif screen == Screen.BENCH_PAUSED:
		_leave_benchmark()
	elif screen == Screen.PAUSED:
		run.end_run()
		_on_primary()


func _results() -> void:
	screen = Screen.RESULTS
	if run.finished and not _is_test_run(run):
		%CabinetOptions.unlock_powers(run.powers.earned(run.difficulty_percent))
	if run.debug_boss_lap > 0:
		var encounter := run.defeated_boss if run.defeated_boss != null else run.boss
		var title := "Défaite"
		if run.defeated_boss != null:
			title = "Victoire"
		elif run.health > 0.0:
			title = "Combat interrompu"
		_show_menu(title, encounter.title, "Rejouer")
		return
	var summary := "%s · Difficulté %d %%" % [_distance(run.distance), run.difficulty_percent]
	_show_menu("Fin du Level Test" if _level_test_laps >= 0 else "Fin de course", summary, "Rejouer")


func _show_menu(title: String, summary: String, action: String) -> void:
	menu.prepare(screen == Screen.HOME, title, summary, action, screen == Screen.PAUSED)
	var result := screen == Screen.RESULTS
	var points := CareerUI.format_stat(run.score) + " pts" if result and not coop.active() and run.debug_boss_lap <= 0 else ""
	menu_layout.set_race_info(result, points, coop.session if coop.active() else null, _distance)
	hud.hide()
	_events.clear_radar()
	%BossDialogue.hide()
	%DriverControls.set_driving(false)
	%SaveRun.visible = _can_save_run()
	var debug_boss := not coop.active() and run.debug_boss_lap > 0
	%BossDebugSelect.visible = screen == Screen.RESULTS and debug_boss
	%GiantDebugSelect.visible = screen == Screen.RESULTS and not coop.active() and not run.debug_giant_id.is_empty()
	%Home.visible = screen == Screen.RESULTS
	%EndRun.visible = screen == Screen.BENCH_PAUSED or (screen == Screen.PAUSED and run.can_end_run())
	if screen == Screen.PAUSED and coop.active():
		%EndRun.visible = coop.session.race.players.any(func(player: Run): return player.can_end_run())
	if screen == Screen.BENCH_PAUSED:
		%EndRun.text = "Arrêter le test"
	else:
		%EndRun.text = "Arrêter le combat" if debug_boss else "Terminer la course"
	%Benchmark.disabled = screen == Screen.BENCH_PAUSED or coop.active()
	_career_ui.card.hide()
	if screen in [Screen.PAUSED, Screen.RESULTS] and _career_active():
		_career_ui.prepare_card(run, screen == Screen.RESULTS)
		_update_career_card()
	menu.show()
	menu_layout.refresh()
	if screen == Screen.HOME:
		garage.update_action()
	if not garage.revealing or not gamepad_ui.confirm_glyph().is_empty():
		menu.focus_entry()
	menu.update_focus_links()


func _on_text_editing_changed(editing: bool) -> void:
	var hint := "↑↓ Lettre · ←→ Position · %s Valider" % gamepad_ui.confirm_glyph()
	if screen == Screen.PROFILES:
		%ProfilePicker.show_edit_hint(hint if editing else "")
	elif screen == Screen.RESULTS:
		scores.show_edit_hint(hint if editing else "")


func _career_active() -> bool:
	return run.career and not coop.active() and not _is_test_run(run)


func _update_career_card() -> void:
	_career_ui.card.visible = menu.active_panel == null and not menu_layout.extra.visible
	if _career_ui.card.visible:
		_career_ui.card.arrange(menu_layout)


func _is_test_run(state: Run) -> bool:
	return _level_test_laps >= 0 or state.debug_boss_lap > 0 or not state.debug_giant_id.is_empty()


func _can_sign_score() -> bool:
	return screen == Screen.RESULTS and not saved and not _is_test_run(run) \
		and (not coop.active() or not scores.pending_players.is_empty())


func _save_score() -> void:
	if _can_sign_score() and not menu_layout.extra.visible:
		scores.sign(run, coop.session if coop.active() else null, _career_active(), _race_coach)


#endregion

#region Enregistrement et chargement
func _run_store() -> RunStore:
	return RunStore.new(profiles.directory(active_slot) if profiles else storage_dir)


func _open_run_saves(mode := RunStore.Mode.SOLO) -> void:
	if screen != Screen.HOME or garage.revealing:
		return
	_saves.open_list(_run_store(), mode, garage.coach_name)


func _can_save_run() -> bool:
	return screen == Screen.PAUSED and (coop.session.can_save() if coop.active() else not run.finished)


func _save_run() -> void:
	if not _can_save_run():
		return
	menu.set_panel(null)
	# La pause a déjà libéré les commandes et suspendu le son. Ce mode bloque
	# aussi les raccourcis et les autres actions du menu jusqu'au renommage.
	screen = Screen.SAVING
	await _saves.save(_run_store(), run, _race_coach, _level_test_laps, coop.session if coop.active() else null)
	screen = Screen.PAUSED


func _load_run(id: String) -> void:
	if screen != Screen.HOME or menu.active_panel != %RunSaves:
		return
	var restored := _saves.read(_run_store(), id)
	if restored.is_empty():
		return
	# Ne remplacer la course qu'après validation complète. Une nouvelle instance
	# invalide aussi les tronçons et le trafic de la vue du garage.
	if restored.has("race"):
		_restore_coop(restored)
		return
	run = restored.run
	_connect_run()
	_race_coach = restored.coach
	_level_test_laps = restored.level_test_laps
	if _career_active():
		run.quests.begin(%CabinetOptions.completed_quests, run.score)
		run.quests.record_distance(floori(run.distance))
		run.quests.record_figures(maxi(run.airstyle_count, run.airstyle_figures))
	_reset_run_ui()
	var presentation: Dictionary = restored.presentation
	%Combo.restore(run.combo_hundredths, run.time, %CabinetOptions.reduced_motion, presentation.get("combo"))
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	%Road.set_coach(_race_coach)
	_saves.restore_presentation(run, presentation)
	screen = Screen.PAUSED
	_show_solo_pause()


#endregion

#region Commandes et dialogues
func _on_focus_lost() -> void:
	if screen in [Screen.DRIVING, Screen.BENCHMARK]:
		_pause(false)


func _input(event: InputEvent) -> void:
	if _ultra:
		# Continuer à suivre les touches maintenues et leurs relâchements,
		# sans enregistrer de nouvelle impulsion pendant le film.
		if coop.active():
			coop.observe(event, false)
		if not (coop.active() and event is InputEventJoypadButton and not coop.owns_pad(event.device)):
			_handle_pause_input(event)
		get_viewport().set_input_as_handled()
		return
	if showcase.trailer:
		showcase.handle_trailer_input(event)
		get_viewport().set_input_as_handled()
		return
	if screen == Screen.SAVING:
		get_viewport().set_input_as_handled()
		return
	if screen == Screen.CINEMATIC:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_leave_cinematic()
		return
	if screen == Screen.PROFILES:
		if %ProfilePicker.handle_input(event, gamepad_ui):
			if event.is_action_pressed("ui_cancel"):
				_interface_audio.request("ui_back")
			get_viewport().set_input_as_handled()
		return
	if screen == Screen.HANGAR or menu_layout.travelling:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if screen == Screen.HANGAR and not menu_layout.travelling:
				_hangar_menu.go_back()
			else:
				_visit(0)
		return
	if screen in [Screen.COOP_MENU, Screen.WORKSHOP]:
		return
	if menu.handle_input(event, _selector):
		if event.is_action_pressed("ui_cancel"):
			_interface_audio.request("ui_back")
		return
	if event.is_action_pressed("toggle_debug_panel", false, true):
		_toggle_debug_panel()
		return
	if _handle_driver_input(event):
		get_viewport().set_input_as_handled()
		return
	_handle_pause_input(event)


func _handle_driver_input(event: InputEvent) -> bool:
	if coop.active():
		if screen not in [Screen.DRIVING, Screen.PAUSED]:
			return false
		coop.observe(event, screen == Screen.DRIVING)
		return _handle_boss_dialogue_input(event, coop.camera_run) \
			or coop.handle_shortcut(event, screen == Screen.DRIVING)
	if screen != Screen.DRIVING:
		return false
	if _handle_boss_dialogue_input(event, run) or hud.shortcuts.handle_input(event, run, _preview_ultra):
		return true
	if CoopInput.is_spell_event(event):
		%DriverControls.request_spell()
		return true
	return false


func _handle_pause_input(event: InputEvent) -> void:
	var pause_requested := event.is_action_pressed("toggle_pause")
	if screen == Screen.DRIVING and event is InputEventKey and event.keycode == KEY_SPACE:
		pause_requested = false
	var gamepad_back := event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")
	if not (pause_requested or gamepad_back):
		return
	if screen in [Screen.DRIVING, Screen.BENCHMARK]:
		if not pause_requested:
			return
		_pause()
	elif screen in [Screen.PAUSED, Screen.BENCH_PAUSED]:
		if event is InputEventKey and event.keycode == KEY_SPACE:
			return
		_on_primary()
	elif screen == Screen.RESULTS and gamepad_back:
		_home()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_input_mode_changed() -> void:
	var active := not gamepad_ui.confirm_glyph().is_empty()
	garage.update_badge()
	%CabinetOptions/%Clavier.show_gamepad_keys(active, gamepad_ui.playstation_active())
	menu.update_focus_links()
	var focus := get_viewport().gui_get_focus_owner()
	if active and screen == Screen.CINEMATIC:
		%CinematicExit.grab_focus()
	elif active and screen != Screen.SAVING and menu.visible and menu.active_panel == null \
			and (focus == null or (focus is BaseButton and focus.disabled)):
		menu.focus_entry()


func _toggle_debug_panel() -> void:
	var state := _debug_lighting_run()
	if state != null:
		if %DebugPanel.visible:
			%DebugPanel.hide()
		else:
			%DebugPanel.set_hour(state.lighting_hour())
			%DebugPanel.show()
		get_viewport().set_input_as_handled()


func _debug_lighting_run() -> Run:
	if menu.active_panel != null or screen not in [Screen.HOME, Screen.DRIVING, Screen.PAUSED]:
		return null
	return coop.session.race.camera_run() if coop.active() else run


func _set_debug_hour(hour: float) -> void:
	var state := _debug_lighting_run()
	if state == null:
		return
	state.set_lighting_hour(hour)
	%Road.render_run(state, screen == Screen.HOME)
	if screen == Screen.DRIVING:
		_refresh_hud(state, 0.0)


func _handle_boss_dialogue_input(event: InputEvent, state: Run) -> bool:
	if screen != Screen.DRIVING or state.phase != "boss_dialogue":
		return false
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if event is InputEventJoypadButton and coop.active() and not coop.owns_pad(event.device):
		return true
	if event.is_pressed() and not event.is_echo():
		%BossDialogue.request_continue()
	return true


func _play_boss_dialogue_voice() -> void:
	var state := coop.camera_run if coop.active() else run
	if state != null and state.boss != null:
		%Audio.effect("boss_dialogue_voice", state.boss.id)


func _continue_boss_dialogue() -> void:
	if coop.active():
		coop.continue_dialogue()
		return
	if screen != Screen.DRIVING or run.phase != "boss_dialogue":
		return
	run.continue_boss_dialogue()
	%DriverControls.set_driving(run.accepts_controls())
	_refresh_hud(run, 0.0)


#endregion

#region Présentation de la course
func _on_event(kind: String, points: int) -> void:
	_present_event(run, kind, points)


func _on_radar_speeding(lane: float, absolute_z: float) -> void:
	if screen == Screen.DRIVING:
		_events.radar_speeding(lane, absolute_z)


func _render_drive_road(state: Run) -> void:
	%Road.render_run(state, false, true)
	_events.after_render(state)


func _refresh_hud(state: Run, dt: float) -> void:
	hud.refresh(state, dt, screen == Screen.DRIVING, coop.session if coop.active() else null,
		_career_ui if _career_active() else null, _bench.label() if screen == Screen.BENCHMARK else "")


func _on_coop_event(kind: String, points: int, player: int) -> void:
	var state := coop.session.race.players[player]
	if not _events.accept_coop_event(kind):
		return
	var partner := coop.session.race.players[1 - player]
	var stop_engine_on_crash := partner.health <= 0.0 or partner.finished
	_present_event(state, kind, points, _events.coop_prefix(kind, player), stop_engine_on_crash)


func _present_event(state: Run, kind: String, points: int, player_prefix := "", stop_engine_on_crash := true) -> void:
	var unlocked := PackedStringArray()
	if kind == "boss_defeated" and not _is_test_run(state):
		%CabinetOptions.unlock_powers(state.powers.earned())
		if coop.active() and coop.session.mode != CoopSession.JOIN:
			coop.session.unlocked_powers = %CabinetOptions.unlocked_powers
		if state.boss:
			unlocked = garage.unlock_coaches(state.boss.id)
	_events.present(state, kind, points, player_prefix, stop_engine_on_crash, unlocked)


#endregion

#region Salon et transitions de la coop
func _open_coop() -> void:
	if screen != Screen.HOME or not menu.dismiss_panel():
		return
	garage.cancel_reveal()
	coop.ensure_menu()
	_enter_lobby()
	coop.menu.show_modes()


func _enter_lobby() -> void:
	if screen == Screen.COOP_MENU:
		return
	_clear_coop_presentation()
	screen = Screen.COOP_MENU
	%Road.show()
	garage.prepare(run, false)
	menu.prepare(true, "", "", GarageController.HOME_ACTION)
	menu_layout.lobby = true
	menu_layout.refresh()
	menu.update_focus_links()
	menu.show()
	hud.hide()


func _close_coop() -> void:
	_clear_coop_presentation()
	coop.close()
	%Road.show()


func _begin_coop_race() -> void:
	screen = Screen.DRIVING
	_prepare_coop_race()
	%Audio.start_run(coop.session.race.camera_run().speed)
	_show_drive()
	_render_coop_race(0.0)


func _restore_coop(restored: Dictionary) -> void:
	coop.restore(restored)
	_prepare_coop_race()
	coop.sync_camera()
	_saves.restore_presentation(coop.camera_run, restored.presentation, coop.sound_run(coop.camera_run))
	hud.show_drivers(coop.session, 0.0, false, true)
	_show_coop_pause(true)


func _prepare_coop_race() -> void:
	coop.session.ultra_enabled = not %CabinetOptions.reduced_motion
	_reset_run_ui()
	menu.hide()
	coop.prepare_drivers()
	for state: Run in coop.session.race.players:
		state.event_happened.connect(_on_coop_event.bind(state.player_index))
		state.radar_speeding.connect(_on_radar_speeding)
	%Road.show()


func _render_coop_race(delta: float) -> void:
	coop.sync_camera()
	var state := coop.camera_run
	_render_drive_road(state)
	var sound_state := coop.sound_run(state)
	%Audio.update_run(sound_state, sound_state.braking, delta)
	%Notice.advance(delta)
	_refresh_hud(state, delta)
	_events.finish_coop_frame()


func _on_pads_available(available: bool) -> void:
	%Primary.disabled = not available
	if screen != Screen.PAUSED:
		return
	%Home.visible = not available
	menu_layout.refresh()
	%Summary.text = _coop_summary() if available else "Reconnecte les deux manettes pour reprendre."
	if menu.active_panel == null and not menu_layout.extra.visible:
		menu.focus_entry()
	menu.update_focus_links()


func _coop_summary() -> String:
	var name_mode: String = {CoopSession.KEYBOARD: "Clavier partagé", CoopSession.GAMEPADS: "Deux manettes"}.get(
		coop.session.mode, "Réseau local")
	return name_mode + " · " + _distance(coop.session.race.camera_run().distance)


func _show_coop_pause(paused: bool) -> void:
	_clear_ultra()
	if get_window().has_focus():
		_interface_audio.request("ui_pause" if paused else "ui_resume")
	coop.release_controls()
	%Audio.set_suspended(paused)
	if paused:
		screen = Screen.PAUSED
		_show_menu("Coop en pause", _coop_summary(), "Reprendre")
		if coop.session.mode == CoopSession.GAMEPADS and -1 in coop.pads:
			_on_pads_available(false)
	else:
		screen = Screen.DRIVING
		_show_drive()
		_render_coop_race(0.0)


func _show_coop_results() -> void:
	screen = Screen.RESULTS
	%Audio.finish_run()
	var state := coop.session.race.camera_run()
	%CabinetOptions.unlock_powers(state.powers.earned(state.difficulty_percent))
	scores.prepare_coop(coop.session)
	if coop.session.mode != CoopSession.JOIN:
		coop.session.unlocked = coop.unlocked_coaches()
		coop.session.talent_ranks = %CabinetOptions.talent_ranks
		coop.session.unlocked_powers = %CabinetOptions.unlocked_powers
	var summary := "%s · Difficulté %d %%" % [_distance(state.distance), state.difficulty_percent]
	_show_menu("Fin de course en coop", summary, "Rejouer en coop")


func _clear_coop_presentation() -> void:
	_clear_ultra()
	showcase.end_trailer()
	if coop.camera_run != null:
		%Audio.finish_run()
		%Road.clear_partner()
		_events.clear_radar()
		hud.clear_coop()
	_events.finish_coop_frame()
	coop.clear_drivers()


#endregion

#region Cinématiques, benchmark et parcours de test
func _start_cinematic() -> void:
	if screen != Screen.HOME or %CinematicButton.disabled or not menu.dismiss_panel():
		return
	screen = Screen.CINEMATIC
	showcase.start_cinematic(garage.preview_coach, not gamepad_ui.confirm_glyph().is_empty())


func _leave_cinematic() -> void:
	if screen != Screen.CINEMATIC:
		return
	showcase.end_cinematic()
	_home()
	menu.set_more(true)
	if not %CinematicButton.disabled:
		%CinematicButton.grab_focus()


func _restore_road_after_trailer() -> void:
	if %BenchmarkStations.visible:
		%Road.hide()
		return
	# Les paramètres de lumière et de chaussée sont globaux aux deux mondes.
	var state := benchmark.run if screen == Screen.BENCH_PAUSED else run
	%Road.render_run(coop.camera_run if coop.camera_run else state, screen == Screen.HOME)


func _start_benchmark() -> void:
	_career_ui.notice.hide()
	benchmark_origin = screen
	garage.cancel_reveal()
	_bench.start()
	screen = Screen.BENCHMARK
	%Road.set_coach("alpin")
	_show_drive()
	%Road.render_run(benchmark.run)
	_refresh_hud(benchmark.run, 0)


func _leave_benchmark() -> void:
	_bench.stop()
	screen = benchmark_origin
	if screen == Screen.HOME:
		_home()
		return
	%Road.set_coach(_race_coach)
	%Road.render_run(run)
	if screen == Screen.RESULTS:
		_results()
	else:
		_show_solo_pause()


func _start_level_test(completed_laps: int) -> void:
	_level_test_laps = completed_laps
	_prepare_test_run()
	run.start_level_test(completed_laps, randi())
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	_enter_drive()


func _start_giant_debug(giant_id: String) -> void:
	if screen not in [Screen.HOME, Screen.RESULTS] or not run.start_giant_debug(giant_id, randi()):
		return
	_level_test_laps = -1
	_prepare_test_run()
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	_enter_drive()


func _start_boss_debug(boss_lap: int) -> void:
	if screen not in [Screen.HOME, Screen.RESULTS] or not Run.debug_bosses().has(boss_lap):
		return
	_level_test_laps = -1
	_prepare_test_run()
	run.start_boss_debug(boss_lap, randi())
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	_enter_drive()


func _prepare_test_run() -> void:
	if screen == Screen.HOME:
		_race_coach = %CabinetOptions.get_coach()
		garage.cancel_reveal()
	%Road.set_coach(_race_coach)
	_reset_run_ui()
	# Le départ de l’Alien déclenche sa musique pendant l’initialisation de la course.
	%Audio.start_run(Run.INITIAL_TARGET_SPEED)
#endregion

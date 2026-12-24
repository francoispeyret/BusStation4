extends Node

const Run = preload("res://arcade/run.gd")
const RunStore := preload("res://ui/run_store.gd")
const Bench = preload("res://arcade/benchmark.gd")
const Biomes = preload("res://view/biomes/terrain.gd")
const Models = preload("res://view/arcade_meshes.res")
const Audio = preload("res://audio/arcade_audio.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const WorldScores := preload("res://online/world_scores.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const CoopMenu := preload("res://ui/coop_menu.gd")
const CoopInput := preload("res://ui/coop_driver_input.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const SpellShortcuts := preload("res://ui/spell_shortcuts.gd")
const AirstyleMeter := preload("res://ui/airstyle_meter.gd")
const Trailer := preload("res://view/trailer.gd")
const Workshop := preload("res://ui/workshop.tscn")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const SOUND_ON := preload("res://ui/icons/sound-on.svg")
const SOUND_OFF := preload("res://ui/icons/sound-off.svg")
enum Screen { HOME, DRIVING, PAUSED, RESULTS, BENCHMARK, BENCH_PAUSED, COOP_MENU, CINEMATIC, SAVING, WORKSHOP, PROFILES }

const HOME_ACTION := "Jouer en solo"
const LEVEL_TEST_TITLE := "Level Test"
const SPIN_NAMES := {
	Vector3.FORWARD: "Tonneau à droite", Vector3.BACK: "Tonneau à gauche",
	Vector3.LEFT: "Salto avant", Vector3.RIGHT: "Salto arrière",
	Vector3.DOWN: "360° à droite", Vector3.UP: "360° à gauche",
}
const COACH_REWARDS := {
	Store.TAXI_REWARD_COACH: {
		"boss": "nyc_taxi", "opponent": "le taxi", "unlock_label": "L’Impériale débloquée",
	},
	Store.ALIEN_LEGACY_REWARD_COACH: {
		"boss": "alien", "opponent": "l’Alien", "unlock_label": "Le Belvédère débloqué",
	},
	Store.ALIEN_REWARD_COACH: {
		"boss": "alien", "opponent": "l’Alien", "unlock_label": "Le Tramway des Lilas débloqué",
	},
	Store.SPIDER_REWARD_COACH: {
		"boss": "mechanical_spider", "opponent": "l’Araignée mécanique", "unlock_label": "Le Bivouac débloqué",
	},
}
const MESSAGES := {
	"cone": "Cône renversé", "barrier": "Barrière · −¼ cœur",
	"pothole": "Nid-de-poule · −¼ cœur", "oil": "Flaque d’eau",
	"oil_spill": "Flaque d’huile",
	"boost": "Turbo", "repair": "Réparation", "jump": "Saut de tremplin",
	"rocket": "Fusée en réserve",
	"spell_rocket": "Fusée · Protection 400 m + 2 s, sauf contre les bus et camions",
	"car_hit": "Accrochage · −½ cœur", "bus_hit": "Choc avec un bus · −1 cœur",
	"truck_hit": "Choc avec un camion · −1 cœur",
	"bus_crash": "Choc frontal !", "stop_arrived": "À quai · Pleine santé",
	"coach_revived": "Retour en course · Pleine santé",
	"ticket": "Ticket de ligne", "shield": "Bouclier activé", "shield_used": "Bouclier brisé · Choc absorbé",
	"radar_clear": "Radar · Vitesse respectée", "speeding": "Radar · Excès de vitesse",
	"rockfall": "Éboulis · −½ cœur",
	"road_hazard_hit": "Obstacle percuté",
	"hypnosis": "Hypnose · Commandes inversées", "stop_sign": "STOP · Arrêt en 2 s",
	"spring": "Ressort prêt", "spring_jump": "Saut avec ressort !",
	"super_spring": "SUPER ressort · 3 sauts renforcés",
	"super_shield": "SUPER shield · 3 chocs protégés",
	"shield_block": "Bouclier doré · Choc absorbé",
	"cancel_hypnosis": "Hypnose dissipée", "cancel_shock_absorber": "Amortisseur désactivé",
	"cancel_spring": "Ressort désactivé", "cancel_shield": "Bouclier désactivé",
	"warp": "Warp · 100 m en avant !",
	"jump_stored": "Saut en réserve", "double_jump": "Double saut en réserve",
	"spell_jump": "Saut libre !", "spell_double_jump": "Double saut · Rappuie en vol !",
	"double_jump_again": "Deuxième impulsion !",
	"magnet": "Aimant en réserve", "super_magnet": "SUPER aimant en réserve",
	"spell_magnet": "Aimant · Bonus aspirés pendant %d s" % roundi(Run.MAGNET_SECONDS),
	"spell_super_magnet": "SUPER aimant · Voie dégagée pendant %d s" % roundi(Run.MAGNET_SECONDS),
	"shock_absorber": "Amortisseur activé",
	"snowflake": "Flocon en réserve",
	"alien": "OVNI en réserve", "balloon": "Ballon en réserve",
	"spell_snowflake": "Chasse-neige · 2 voies sur %d m" % roundi(Run.SNOWPLOW_METRES),
	"spell_alien": "👽 Soucoupe en approche", "spell_balloon": "Ballon · Le bus s’envole",
	"ghost": "Fantôme activé", "bumper": "Bouclier bonus · Pare-choc +1 cœur",
	"bumper_used": "Pare-choc détruit",
	"boss_player_hit": "Hot-dog · −¼ cœur",
	"spider_laser_hit": "Laser · −¼ cœur",
	"spider_blast_hit": "Décharge laser · −½ cœur",
	"snowplow_bank_hit": "Tas de neige · −¼ cœur",
	"surfer_ball_player_hit": "Ballon · −¼ cœur",
	"surfer_ball": "Ballon de plage en réserve",
	"spell_surfer_ball": "Ballon renvoyé",
	"gwen_eagle": "Aigle en réserve",
	"gwen_saw": "Scie circulaire en réserve",
	"spell_gwen_eagle": "Aigle lancé · Tête chercheuse",
	"spell_gwen_saw": "Scie circulaire lancée",
	"bike": "Vélo en réserve", "super_bike": "SUPER vélo en réserve",
	"spell_bike": "Vélo · Impact à %d m sur 2 voies" % roundi(Run.AttackSpell.BIKE_METRES),
	"spell_super_bike": "SUPER vélo · Percée de %d m" % roundi(Run.AttackSpell.SUPER_BIKE_METRES),
	"super_saw": "SUPER scie en réserve", "spell_super_saw": "Deux scies en ricochet !",
	"super_eagle": "SUPER aigle en réserve", "spell_super_eagle": "SUPER aigle · Jusqu’à 3 cibles",
	"mega_eagle": "MÉGA aigle en réserve", "spell_mega_eagle": "MÉGA aigle · Jusqu’à 5 cibles",
	"spell_ultra_eagle": "ULTRA aigle · 3 chasseurs, 15 cibles",
	"spell_ultra_ram": "ULTRA moutmout · Charge en zigzag !",
	"spell_ultra_moth": "ULTRA sphynx · Trafic hypnotisé",
	"spell_ultra_butterfly": "ULTRA papillon · Les obstacles fondent !",
	"spell_ultra_turtle": "ULTRA tortue · Invincibilité et soins",
	"spell_ultra_cat": "ULTRA chat · Rafale de balles !",
	"spell_ultra_rabbit": "ULTRA lapin · Sauts illimités !",
	"spell_ultra_fennec": "ULTRA fennec · Tempête de sable",
	"spell_ultra_whale": "ULTRA baleine · Vague de 150 m",
	"spell_giga_eagle": "GIGA aigle · Pluie de foudre !",
	"gwen_saw_hit": "Scie circulaire · −½ cœur",
	"gwen_saw_blocked": "Le bras a dévié la scie",
	"michu_jet_hit": "Jet d’eau · −¼ cœur",
	"michu_blast_hit": "Explosion · −½ cœur",
	"michu_stop_hit": "Panneau STOP · −¼ cœur",
	"michu_baton_hit": "Matraque · −¼ cœur",
	"michu_at_limit": "Ralentis pour passer sous la limite",
	"boss_defeated": "Boss vaincu !",
}
const BONUS_NAMES := {"shock_absorber": "Amortisseur", "ghost": "Fantôme"}
const AIRSTYLE_EFFECTS := {
	"spring": "Ressort", "super_spring": "SUPER ressort", "warp": "Warp",
	"shield": "Bouclier", "super_shield": "SUPER bouclier", "bumper": "Pare-choc",
}
const AIRSTYLE_RARITIES := {"C": "Commun", "U": "Peu commun", "R": "Rare", "EPIC": "Épique"}
const DAMAGE_EVENTS := ["barrier", "pothole", "rockfall", "car_hit", "bus_hit", "truck_hit",
	"boss_player_hit", "spider_laser_hit", "spider_blast_hit", "snowplow_bank_hit", "surfer_ball_player_hit",
	"gwen_saw_hit", "road_hazard_hit",
	"michu_jet_hit", "michu_blast_hit", "michu_stop_hit", "michu_baton_hit"]
const HEART_LOSS := ["", "−¼ cœur", "−½ cœur", "−¾ cœur", "−1 cœur"]
const CREDIT_FILES := ["cinematic-audio", "trailer-audio", "bus-engine", "shield-break", "taxi-boss-audio", "alien-boss-audio",
	"spider-boss-audio", "snowplow-boss-audio", "jackie-boss-audio", "surfer-boss-audio", "gwen-boss-audio",
	"michu-boss-audio", "ArchivoBlack-OFL", "Rubik-OFL"]

var run := Run.new()
var cinematic_run: Run
var screen := Screen.HOME
var storage_dir := "user://"
var startup_store: Store
var profiles: Profiles
var active_slot := -1
var _world := WorldScores.new()
var fleet: Array = Models.get_meta("fleet")
var saved := false
var benchmark := Bench.new()
var gamepad_ui := GamepadUI.new()
var benchmark_origin := Screen.HOME
var bench_audio: Audio
var last_report := {}
var _fps_refresh_in := 0.0
var _preview_coach := ""
var _race_coach := ""
var _level_test_laps := -1
var _garage_reveal := false
var _workshop: Control
var _trailer: Trailer
var _career_ui := CareerUI.new()
var _spell_shortcuts := SpellShortcuts.new()
var _airstyle := AirstyleMeter.new()
var _active_panel: Control
var _panel_opener: Button
var _score_summary := ""
var _pending_radar := Vector2.INF

var _coop: CoopSession
var _coop_menu: CoopMenu
var _coop_in_catalogue := false
var _coop_drivers: Array[CoopInput] = []
var _coop_pads: Array[int] = [-1, -1]
var _coop_score_queue: Array[int] = []
var _coop_camera_run: Run
var _coop_event_frame := {}

@onready var menu_layout := $UI/Screen/Menu/Layout

func _connect_run() -> void:
	run.event_happened.connect(_on_event)
	run.radar_speeding.connect(_on_radar_speeding)


func _ready() -> void:
	%HUD.add_child(_spell_shortcuts)
	%PickupPopup.appeared.connect($Audio.play_pickup)
	%PickupPopup.revealed.connect(%Notice.push_notice)
	%Status.add_child(_airstyle)
	%Status.move_child(_airstyle, 0)
	get_window().min_size = Vector2i(660, 384)
	%HomeVersion.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	get_window().focus_exited.connect(_on_focus_lost)
	Input.joy_connection_changed.connect(_coop_pads_changed)
	_connect_run()
	%DebugPanel.hour_changed.connect(_set_debug_hour)
	var store := startup_store
	if profiles:
		if not store:
			store = Store.new("", storage_dir)
		%ProfilePicker.selected.connect(_select_profile)
		%ProfileMenu.get_popup().id_pressed.connect(_sign_out)
	%CabinetOptions.setup($Road, storage_dir, store)
	add_child(_world)
	%CabinetOptions.setup_world(not _world.endpoint.is_empty(), %CabinetOptions.share_scores)
	%CabinetOptions.world_requested.connect(_world.fetch)
	%CabinetOptions.sharing_changed.connect(_world.set_sharing)
	_world.scores_received.connect(%CabinetOptions.show_world_scores)
	_world.sharing_status.connect(%CabinetOptions.show_sharing_status)
	_world.record_updated.connect(%CabinetOptions.refresh_visible_world)
	_career_ui.setup(%CabinetOptions, %Menu, %HUD)
	%UpdatePanel.initialize(storage_dir)
	%UpdatePanel.navigation_changed.connect(_sync_panel_navigation)
	%CabinetOptions.preferences_changed.connect(_preferences_changed)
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
	%Previous.pressed.connect(_select_coach.bind(-1))
	%Next.pressed.connect(_select_coach.bind(1))
	%Guidance.toggled.connect(func(enabled: bool): %CabinetOptions.guidance_enabled = enabled)
	%Garage.pressed.connect(_open_fleet)
	%WorkshopButton.pressed.connect(_open_workshop)
	%CabinetOptions.talent_points_changed.connect(_update_talent_badge)
	_update_talent_badge()
	%HomeFleet.chosen.connect(_choose_coach)
	%Sound.pressed.connect(%CabinetOptions.toggle_sound)
	%Scores.pressed.connect(_open_scores)
	%Settings.pressed.connect(_open_settings)
	%More.pressed.connect(_set_more.bind(true))
	%MoreBack.pressed.connect(_set_more.bind(false))
	%CommandsButton.pressed.connect(_open_commands.bind(%CommandsButton))
	%HelpKeys.pressed.connect(_open_guide)
	%SeeKeys.pressed.connect(_open_commands.bind(%SeeKeys))
	%Updates.pressed.connect(_open_updates)
	%PanelBack.pressed.connect(_close_panel)
	%Benchmark.pressed.connect(_open_benchmark)
	%BenchStart.pressed.connect(_start_benchmark)
	%BenchSave.pressed.connect(_save_report)
	%SaveScore.pressed.connect(_save_score)
	%Initials.text_submitted.connect(func(_text): _save_score())
	%Credits.pressed.connect(_show_credits)
	%TrailerButton.pressed.connect(_start_trailer)
	%BossDebug.pressed.connect(_open_boss_debug.bind(%BossDebug))
	%BossDebugSelect.pressed.connect(_open_boss_debug.bind(%BossDebugSelect))
	%GiantDebug.pressed.connect(_open_giant_debug.bind(%GiantDebug))
	%GiantDebugSelect.pressed.connect(_open_giant_debug.bind(%GiantDebugSelect))
	%LevelTest.pressed.connect(_open_level_test.bind(%LevelTest))
	%CompletedLaps.max_value = Run.MAX_LEVEL_TEST_LAPS
	%CompletedLaps.value_changed.connect(_refresh_level_test_preview)
	%CompletedLaps.get_line_edit().text_submitted.connect(func(_text): _launch_level_test())
	%LevelTestStart.pressed.connect(_launch_level_test)
	add_child(gamepad_ui)
	gamepad_ui.mode_changed.connect(_on_input_mode_changed)
	gamepad_ui.text_editing_changed.connect(_on_text_editing_changed)
	gamepad_ui.watch_options(%CabinetOptions)
	%Quit.pressed.connect(get_tree().quit)
	# L’entrée directe dans cette scène (éditeur, tests) garde son initialisation immédiate.
	if not startup_store:
		if profiles:
			open_profiles()
		else:
			_open_garage()
		$Road.prepare_assets()
		_prepare_previews()


func prepare_startup(progress: Callable) -> void:
	await $Road.prepare_assets(get_tree())
	progress.call(0.40)
	await $Audio.finish_synthesis()
	progress.call(0.45)
	await get_tree().process_frame
	# Chauffer le rendu sans afficher les récompenses d’un joueur avant son choix.
	_reset_garage_road()
	$Road.set_coach(Store.DEFAULTS.coach)
	$Road.render_run(run, true)
	progress.call(0.50)
	await get_tree().process_frame
	await _prepare_previews(progress)
	startup_store = null


func _cancel_garage_reveal() -> void:
	if _garage_reveal:
		$Road.cancel_coach_unlock()
		_garage_reveal = false


func _switch_profile(slot: int, store: Store) -> void:
	_cancel_garage_reveal()
	active_slot = slot
	_preview_coach = ""
	_race_coach = ""
	%CabinetOptions.switch_profile(store)
	_reset_run_ui()


func open_profiles() -> void:
	screen = Screen.PROFILES
	%Menu.hide()
	%HUD.hide()
	%DebugPanel.hide()
	$Road.hide()
	if active_slot >= 0:
		_switch_profile(-1, Store.new("", storage_dir))
	%ProfilePicker.open(profiles)


func _sign_out(_id: int) -> void:
	if screen == Screen.HOME and _active_panel == null:
		open_profiles()


func _select_profile(slot: int) -> void:
	var store := profiles.open_store(slot)
	if not store:
		open_profiles()
		%ProfilePicker.show_error()
		return
	_switch_profile(slot, store)
	%ProfilePicker.configure_menu(%ProfileMenu, slot)
	%ProfilePicker.hide()
	$Road.show()
	_open_garage()


func _run_store() -> RunStore:
	return RunStore.new(profiles.directory(active_slot) if profiles else storage_dir)


func _open_garage() -> void:
	_home()
	if OS.has_feature("level_test") or "--level-test" in OS.get_cmdline_user_args():
		_open_level_test()


func _prepare_previews(progress := Callable()) -> void:
	var start_preview: SubViewport = $Road.prepare_start_materials()
	if start_preview:
		%Combo.add_trail_preview(start_preview)
		%Speed.add_fire_preview(start_preview)
		var flash := ColorRect.new()
		flash.material = %RadarFlash.material
		flash.size = start_preview.size
		start_preview.add_child(flash)
		await $Road.draw_previews(start_preview, progress)


func _preferences_changed() -> void:
	%FpsCounter.visible = %CabinetOptions.show_fps
	%Notice.reduced_motion = %CabinetOptions.reduced_motion
	%Sound.icon = SOUND_ON if %CabinetOptions.sound_enabled else SOUND_OFF
	menu_layout.set_sound(%CabinetOptions.sound_enabled)
	$Road.set_reduced_motion(%CabinetOptions.reduced_motion)
	if %CabinetOptions.reduced_motion:
		%RadarFlash.clear()
	if screen in [Screen.BENCHMARK, Screen.BENCH_PAUSED]:
		benchmark.record_settings(%CabinetOptions.graphics_settings())
		return
	if screen == Screen.HOME:
		_refresh_garage()
	elif screen == Screen.WORKSHOP:
		_workshop.reduced_motion = %CabinetOptions.reduced_motion
	elif screen != Screen.CINEMATIC and not _coop_active() and not _race_coach.is_empty():
		$Road.set_coach(_race_coach)

func _refresh_garage() -> void:
	run.guidance_enabled = %CabinetOptions.guidance_enabled
	%Guidance.sync(run.guidance_enabled)
	var locked: bool = _garage_reveal or not %CabinetOptions.is_coach_unlocked(_preview_coach)
	$Road.set_coach(_preview_coach, locked)
	var index := _coach_index(_preview_coach)
	%Coach.text = fleet[index].name
	%Garage.accessibility_name = "Bus, %s. Voir tous les bus" % %Coach.text
	%CoachIndex.text = "%02d / %d" % [index + 1, fleet.size()]
	_update_garage_action()
	$Road.render_run(run, true)

func _coach_index(id: String) -> int:
	return fleet.find_custom(func(spec: Dictionary): return spec.id == id)

func _update_talent_badge() -> void:
	var talent_points: int = %CabinetOptions.talent_points
	var badge: Label = %TalentBadge
	badge.visible = talent_points > 0
	badge.text = str(talent_points)
	# Laisser l’angle libre pour la touche de validation à la manette.
	badge.offset_right = 10.0 if gamepad_ui.confirm_glyph().is_empty() else -22.0
	badge.offset_left = badge.offset_right - badge.get_combined_minimum_size().x
	var description := "Garage"
	if talent_points > 0:
		description += ", 1 point de talent disponible" if talent_points == 1 \
			else ", %d points de talent disponibles" % talent_points
	%WorkshopButton.accessibility_name = description

func _open_workshop() -> void:
	if screen != Screen.HOME or _garage_reveal:
		return
	_set_panel(null)
	if _active_panel != null:
		return
	screen = Screen.WORKSHOP
	%Menu.hide()
	%DebugPanel.hide()
	$Road.hide()
	_workshop = Workshop.instantiate()
	_workshop.profile = %CabinetOptions
	_workshop.reduced_motion = %CabinetOptions.reduced_motion
	_workshop.closed.connect(_close_workshop)
	$UI/Screen.add_child(_workshop)

func _close_workshop() -> void:
	if screen != Screen.WORKSHOP:
		return
	_workshop.hide()
	_workshop.queue_free()
	_workshop = null
	screen = Screen.HOME
	$Road.show()
	%Menu.show()
	%WorkshopButton.grab_focus()

func _open_fleet() -> void:
	var current := _coach_index(%CabinetOptions.get_coach())
	var entry: Button = %HomeFleet.prepare(fleet, current, _coach_index(_preview_coach),
		%CabinetOptions.is_coach_unlocked, _lock_reason)
	_set_panel(%HomeFleet, "Choix du bus", %Garage, entry)

func _choose_coach(index: int) -> void:
	if not %CabinetOptions.is_coach_unlocked(fleet[index].id):
		return
	_close_panel()
	_preview(index)

func _select_coach(offset: int) -> void:
	_preview(posmod(_coach_index(_preview_coach) + offset, fleet.size()))

func _preview(index: int) -> void:
	if screen != Screen.HOME or _garage_reveal:
		return
	_preview_coach = fleet[index].id
	if %CabinetOptions.is_coach_unlocked(_preview_coach) and _preview_coach != %CabinetOptions.get_coach():
		%CabinetOptions.set_coach(_preview_coach)
	else:
		_refresh_garage()

func _lock_reason(id: String) -> String:
	var reward: Dictionary = COACH_REWARDS.get(id, {})
	return "Choisis un bus débloqué pour prendre le volant." if reward.is_empty() \
		else "Vaincs %s pour débloquer ce bus." % reward.opponent

func _update_garage_action() -> void:
	var primary: Button = %Primary
	var locked: bool = not %CabinetOptions.is_coach_unlocked(_preview_coach)
	var reason := ""
	if _garage_reveal:
		reason = "%s est à toi !" % %Coach.text
	elif locked:
		reason = _lock_reason(_preview_coach)
	var had_focus := primary.has_focus()
	primary.disabled = locked or _garage_reveal
	primary.get_node("Arrow").visible = not primary.disabled
	primary.text = "Bus verrouillé" if locked else HOME_ACTION
	primary.tooltip_text = reason if locked else ""
	%LoadRun.disabled = _garage_reveal
	%LoadCoopRun.disabled = _garage_reveal
	%Guidance.disabled = _garage_reveal
	%Previous.disabled = _garage_reveal
	%Garage.disabled = _garage_reveal
	%WorkshopButton.disabled = _garage_reveal
	%Next.disabled = _garage_reveal
	%CinematicButton.disabled = locked or _garage_reveal
	%CinematicButton.tooltip_text = reason if locked else "Observer le trajet du bus sélectionné"
	if %CinematicButton.disabled and %CinematicButton.has_focus():
		_focus_menu_entry()
	%Summary.text = reason
	%Summary.visible = not reason.is_empty()
	if locked and had_focus:
		%Next.grab_focus()
	_update_gamepad_focus_links()

func _next_coach_reveal() -> String:
	for coach: String in COACH_REWARDS:
		if %CabinetOptions.is_coach_reveal_pending(coach):
			return coach
	return ""

func _home() -> void:
	_world.reset_run()
	if _coop != null and screen != Screen.HOME:
		_close_coop()
	var next_reveal := "" if _garage_reveal else _next_coach_reveal()
	if not next_reveal.is_empty():
		_garage_reveal = true
		_preview_coach = next_reveal
	elif not _garage_reveal and (screen != Screen.HOME or _preview_coach.is_empty()):
		_preview_coach = %CabinetOptions.get_coach()
	screen = Screen.HOME
	_level_test_laps = -1
	_reset_garage_road()
	_preferences_changed()
	if not next_reveal.is_empty():
		$Road.start_coach_unlock(_preview_coach)
	_show_menu(%HomeTitle.accessibility_name, "", HOME_ACTION)

func _reset_garage_road() -> void:
	run.start(27, false, 0.0, 0.0)
	run.objects.clear()
	run.speed = 54

func _finish_garage_reveal() -> void:
	var options := %CabinetOptions
	options.acknowledge_coach_reveal(_preview_coach)
	var next_reveal := _next_coach_reveal()
	if not next_reveal.is_empty():
		_preview_coach = next_reveal
		_refresh_garage()
		$Road.start_coach_unlock(_preview_coach)
		return
	_garage_reveal = false
	if options.get_coach() == _preview_coach:
		_refresh_garage()
	else:
		options.set_coach(_preview_coach)
	if get_viewport().gui_get_focus_owner() == null:
		_focus_menu_entry()

func _on_primary() -> void:
	if screen == Screen.SAVING:
		return
	if _coop_active():
		if %Primary.disabled:
			return
		_coop.request_action("reselect" if screen == Screen.RESULTS else "resume")
		return
	if screen == Screen.BENCH_PAUSED:
		bench_audio.set_suspended(false)
		benchmark.pause()
		screen = Screen.BENCHMARK
		_show_drive()
		return
	if screen == Screen.PAUSED:
		$Audio.set_suspended(false)
	elif screen == Screen.RESULTS and run.debug_boss_lap > 0:
		_start_boss_debug(run.debug_boss_lap)
		return
	elif screen == Screen.RESULTS and not run.debug_giant_id.is_empty():
		_start_giant_debug(run.debug_giant_id)
		return
	elif screen == Screen.RESULTS and _level_test_laps >= 0:
		_start_level_test(_level_test_laps)
		return
	elif screen in [Screen.HOME, Screen.RESULTS]:
		if screen == Screen.HOME:
			if _garage_reveal or not %CabinetOptions.is_coach_unlocked(_preview_coach):
				return
			_race_coach = _preview_coach
		$Road.set_coach(_race_coach)
		run.start(randi(), not %CabinetOptions.reduced_motion, 0.0, Run.LIGHT_NOON_SECONDS,
			%CabinetOptions.talent_ranks, %CabinetOptions.completed_quests, %CabinetOptions.unlocked_powers)
		_reset_run_ui()
		if _can_share_world_score():
			_world.begin_run(%CabinetOptions.world_player_id(), _race_coach)
		%Life.update_lives(run.health, 0.0, false, run.bumper_health)
		$Audio.start_run(run.speed)
	else:
		return
	_enter_drive()

func _start_cinematic() -> void:
	if screen != Screen.HOME or %CinematicButton.disabled:
		return
	_set_panel(null)
	if _active_panel != null:
		return
	cinematic_run = Run.new()
	cinematic_run.start_scenic(randi())
	cinematic_run.event_happened.connect(_on_cinematic_event)
	screen = Screen.CINEMATIC
	%CinematicButton.hide()
	%Menu.hide()
	%HUD.hide()
	%DebugPanel.hide()
	%DriverControls.set_driving(false)
	%CinematicExit.show()
	if not gamepad_ui.confirm_glyph().is_empty():
		%CinematicExit.grab_focus()
	$Road.set_coach(_preview_coach)
	$Road.render_run(cinematic_run)
	$Audio.start_cinematic(cinematic_run.speed)

func _on_cinematic_event(kind: String, _points: int) -> void:
	if kind == "stop_arrived":
		$Audio.cinematic_stop()

func _leave_cinematic() -> void:
	if screen != Screen.CINEMATIC:
		return
	$Audio.stop_cinematic()
	%CinematicExit.hide()
	cinematic_run = null
	_home()
	_set_more(true)
	if not %CinematicButton.disabled:
		%CinematicButton.grab_focus()

func _reset_run_ui() -> void:
	_world.reset_run()
	_career_ui.reset()
	saved = false
	%Initials.clear()
	%Notice.reset_notices()
	%PickupPopup.clear()
	%ScoreGains.clear()

func _enter_drive() -> void:
	screen = Screen.DRIVING
	_show_drive()
	_render_drive_road(run)
	_refresh_hud(run, 0.0)

func _show_drive() -> void:
	_fps_refresh_in = 0.0
	_set_panel(null)
	%Menu.hide()
	%HUD.show()
	%ScoreGains.visible = screen == Screen.DRIVING
	%DriverControls.set_driving(not _coop_active() and screen == Screen.DRIVING and run.accepts_controls())

func _pause() -> void:
	if _coop_active():
		_coop.request_action("pause")
		return
	if screen == Screen.BENCHMARK:
		screen = Screen.BENCH_PAUSED
		benchmark.pause()
		bench_audio.set_suspended(true)
		_show_menu("En pause", _benchmark_label(), "Reprendre")
	elif screen == Screen.DRIVING:
		screen = Screen.PAUSED
		run.release_controls()
		$Audio.set_suspended(true)
		_show_solo_pause()

func _show_solo_pause() -> void:
	var summary := "%s · %d m · Tour %d" % [fleet[_coach_index(_race_coach)].name, floori(run.distance), run.lap]
	_show_menu("En pause", summary, "Reprendre")

func _open_run_saves(mode := RunStore.Mode.SOLO) -> void:
	if screen != Screen.HOME or _garage_reveal:
		return
	var coop := mode == RunStore.Mode.COOP
	var entries := _run_store().list_runs(mode)
	for entry in entries:
		for player in entry.get("players", [entry]):
			player.coach = fleet[_coach_index(player.coach)].name
	var first: Button = %RunSaves.prepare(entries, coop)
	_set_panel(%RunSaves, "Sauvegardes coop" if coop else "Sauvegardes solo",
		%LoadCoopRun if coop else %LoadRun, first)


func _can_save_run() -> bool:
	return screen == Screen.PAUSED and (_coop.can_save() if _coop_active() else not run.finished)


func _save_run() -> void:
	if not _can_save_run():
		return
	_set_panel(null)
	# La pause a déjà libéré les commandes et suspendu le son. Ce mode bloque
	# aussi les raccourcis et les autres actions du menu jusqu'au renommage.
	screen = Screen.SAVING
	%Menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%DebugPanel.hide()
	%Summary.text = "Sauvegarde en cours…"
	var state := _coop.race.camera_run() if _coop_active() else run
	var presentation := {
		"notices": %Notice.snapshot(%PickupPopup.pending_notices()), "music": $Audio.boss_music_position(),
		"orders": $Audio.orders_position(), "motion": $Road._stage.motion_snapshot(),
		"dialogue": %BossDialogue.snapshot() if state.phase == "boss_dialogue" else {},
	}
	if _coop_active():
		presentation.partner_motion = $Road._partner_stage.motion_snapshot()
	else:
		presentation.combo = %Combo.snapshot()
	var headless := DisplayServer.get_name() == "headless"
	var preview: Image
	if headless:
		await get_tree().process_frame
	else:
		preview = await _capture_run()
		await RenderingServer.frame_post_draw
	var written := false
	if headless or preview != null:
		var store := _run_store()
		written = store.save_coop(_coop, preview, presentation) if _coop_active() else \
			store.save(run, _race_coach, _level_test_laps, preview, presentation)
	screen = Screen.PAUSED
	%Menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Summary.text = "Course sauvegardée." if written else "Sauvegarde impossible. Vérifie l’espace disponible."
	if _coop_active() and %Primary.disabled:
		%Summary.text += "\nReconnecte les deux manettes pour reprendre."
	%SaveRun.grab_focus()


func _capture_run() -> Image:
	# La route reste figée. Retirer la carte de pause pour cette seule image.
	%Menu.hide()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	%Menu.show()
	if image == null or image.is_empty():
		return null
	var ratio := Vector2(RunStore.MAX_PREVIEW) / Vector2(image.get_size())
	var size := Vector2(image.get_size()) * minf(ratio.x, ratio.y)
	image.resize(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)), Image.INTERPOLATE_LANCZOS)
	return image


func _load_run(id: String) -> void:
	if screen != Screen.HOME or _active_panel != %RunSaves:
		return
	var mode := RunStore.Mode.COOP if _panel_opener == %LoadCoopRun else RunStore.Mode.SOLO
	var restored := _run_store().restore(id, mode)
	if restored.is_empty():
		%RunSaves.show_error("Impossible de charger cette course. La sauvegarde est absente, endommagée ou incompatible.")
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
	_reset_run_ui()
	var presentation: Dictionary = restored.presentation
	%Combo.restore(run.combo_hundredths, run.time, %CabinetOptions.reduced_motion, presentation.get("combo"))
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	$Road.set_coach(_race_coach)
	_restore_presentation(run, presentation)
	screen = Screen.PAUSED
	_show_solo_pause()


func _restore_presentation(state: Run, presentation: Dictionary) -> void:
	%Notice.restore(presentation.get("notices"))
	if state.phase == "boss_dialogue":
		%BossDialogue.restore(state.boss, presentation.get("dialogue"), %CabinetOptions.reduced_motion)
	$Road._stage.restore_motion(state, presentation.get("motion"))
	if _coop_active():
		$Road._partner_stage.restore_motion(state.teammate(), presentation.get("partner_motion"))
	$Road.render_run(state)
	$Audio.restore_run(_coop_sound_run(state) if _coop_active() else state,
		presentation.get("music"), presentation.get("orders"))


func _on_focus_lost() -> void:
	if screen in [Screen.DRIVING, Screen.BENCHMARK]:
		_pause()

func _input(event: InputEvent) -> void:
	if _trailer:
		if event.is_action_pressed("ui_cancel") or (event is InputEventScreenTouch and event.pressed) \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_leave_trailer()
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
			get_viewport().set_input_as_handled()
		return
	if screen in [Screen.COOP_MENU, Screen.WORKSHOP]:
		return
	if %Signing.is_visible_in_tree() and gamepad_ui.handle_text(event, %Initials, %SaveScore, true):
		get_viewport().set_input_as_handled()
		return
	if _active_panel != null:
		if event.is_action_pressed("ui_cancel") and not gamepad_ui.is_option_open():
			get_viewport().set_input_as_handled()
			_close_panel()
		elif _active_panel == %LevelTestPanel and _handle_level_test_gamepad(event):
			get_viewport().set_input_as_handled()
		return
	if %MoreBack.is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_set_more(false)
		return
	if event.is_action_pressed("toggle_debug_panel", false, true):
		var state := _debug_lighting_run()
		if state != null:
			if %DebugPanel.visible:
				%DebugPanel.hide()
			else:
				%DebugPanel.set_hour(state.lighting_hour())
				%DebugPanel.show()
			get_viewport().set_input_as_handled()
		return
	if _coop_active():
		if _handle_coop_input(event):
			get_viewport().set_input_as_handled()
			return
	elif _handle_boss_dialogue_input(event, run):
		get_viewport().set_input_as_handled()
		return
	elif screen == Screen.DRIVING and _spell_shortcuts.handle_input(event, run):
		get_viewport().set_input_as_handled()
		return
	elif screen == Screen.DRIVING and CoopInput.is_spell_event(event):
		%DriverControls.request_spell()
		get_viewport().set_input_as_handled()
		return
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

func _debug_lighting_run() -> Run:
	if _active_panel != null or screen not in [Screen.HOME, Screen.DRIVING, Screen.PAUSED]:
		return null
	return _coop.race.camera_run() if _coop_active() else run

func _set_debug_hour(hour: float) -> void:
	var state := _debug_lighting_run()
	if state == null:
		return
	state.set_lighting_hour(hour)
	$Road.render_run(state, screen == Screen.HOME)
	if screen == Screen.DRIVING:
		_refresh_hud(state, 0.0)

func _handle_boss_dialogue_input(event: InputEvent, state: Run) -> bool:
	if screen != Screen.DRIVING or state.phase != "boss_dialogue":
		return false
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return false
	if event is InputEventJoypadButton and _coop_active() \
			and not _coop_drivers.any(func(driver): return driver.gamepad == event.device):
		return true
	if event.is_pressed() and not event.is_echo():
		%BossDialogue.request_continue()
	return true

func _play_boss_dialogue_voice() -> void:
	var state := _coop_camera_run if _coop_active() else run
	if state != null and state.boss != null:
		$Audio.effect("boss_dialogue_voice", state.boss.id)

func _continue_boss_dialogue() -> void:
	if _coop_active():
		for player: int in _coop.local_players():
			if _coop.race.players[player].phase == "boss_dialogue":
				_coop.request_action("dialogue", player)
				break
		return
	if screen != Screen.DRIVING or run.phase != "boss_dialogue":
		return
	run.continue_boss_dialogue()
	%DriverControls.set_driving(run.accepts_controls())
	_refresh_hud(run, 0.0)

func _physics_process(delta: float) -> void:
	if screen == Screen.CINEMATIC:
		cinematic_run.step(delta, 0.0, false)
		$Road.render_run(cinematic_run)
		$Audio.update_run(cinematic_run, cinematic_run.braking, delta)
		return
	if _coop_active():
		var input: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
		var spell_presses := 0
		var dodges := Vector2i.ZERO
		if screen == Screen.DRIVING:
			for player: int in _coop.local_players():
				var state := _coop.race.players[player]
				var driver := _coop_drivers[player]
				input[player] = driver.sample(state.accepts_controls())
				dodges[player] = driver.consume_dodge_request()
				if driver.consume_spell_request():
					spell_presses |= 1 << player
		_coop.tick(delta, input, spell_presses, dodges)
		return
	if screen == Screen.HOME and _active_panel == null:
		if _garage_reveal and $Road.advance_coach_unlock(delta):
			_finish_garage_reveal()
		var moving: bool = not %CabinetOptions.reduced_motion
		if moving:
			run.time += delta
			run.road_z += 15.0 * delta / sqrt(1.0 + pow(Run.road_slope(run.road_z), 2))
			run.world_heading = atan(Run.road_slope(run.road_z))
			var progress := Run.Road.progress_at(run.road_z)
			run.lap = 1 + floori(progress)
			run.lap_progress = fmod(progress, 1.0)
		if moving or _garage_reveal:
			$Road.render_run(run, true)
	if screen != Screen.DRIVING:
		return
	if %DriverControls.consume_spell_request():
		run.request_power(%DriverControls.braking())
	run.request_dodge(%DriverControls.consume_dodge_request())
	run.step(delta, %DriverControls.steering(), %DriverControls.braking(),
		%DriverControls.depth_input(), %DriverControls.consume_stop_request())
	%DriverControls.set_driving(run.accepts_controls())
	_render_drive_road(run)
	$Audio.update_run(run, run.braking, delta)
	%Notice.advance(delta)
	if _career_active():
		var bottom := 56.0 if %FpsCounter.visible else 22.0
		if %DriverControls/Buttons.visible:
			bottom = 155.0
		_career_ui.advance(run, delta, bottom)
	_refresh_hud(run, delta)
	if run.finished:
		$Audio.finish_run()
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
	benchmark.frame(Time.get_ticks_usec())
	$Road.render_run(benchmark.run)
	bench_audio.update_run(benchmark.run, false, delta)
	_refresh_hud(benchmark.run, delta)
	if benchmark.elapsed >= Bench.DURATION:
		last_report = benchmark.report()
		_leave_benchmark()
		_open_benchmark()

func _request_finish() -> void:
	if not %EndRun.visible:
		return
	if screen == Screen.PAUSED and _coop_active():
		_coop.request_action("end")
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
	var summary := "%s points · %s m\nTour %d · Difficulté %d %%" % [
		CareerUI.format_stat(run.score), CareerUI.format_stat(floori(run.distance)), run.lap, run.difficulty_percent]
	_show_menu("Fin du Level Test" if _level_test_laps >= 0 else "Fin de course", summary, "Rejouer")

func _show_menu(title: String, summary: String, action: String) -> void:
	_set_panel(null)
	%HUD.hide()
	%RadarFlash.clear()
	_pending_radar = Vector2.INF
	%BossDialogue.hide()
	%DriverControls.set_driving(false)
	%HomeTitle.visible = screen == Screen.HOME
	%HomeVersion.visible = screen == Screen.HOME
	%Title.visible = screen != Screen.HOME
	%Title.text = title
	%Summary.text = summary
	%Summary.visible = not summary.is_empty()
	%Primary.text = action
	%Updates.visible = screen == Screen.HOME
	%WorkshopButton.visible = screen == Screen.HOME
	%SaveRun.visible = _can_save_run()
	var debug_boss := not _coop_active() and run.debug_boss_lap > 0
	%Signing.visible = _can_sign_score()
	%BossDebugSelect.visible = screen == Screen.RESULTS and debug_boss
	%GiantDebugSelect.visible = screen == Screen.RESULTS and not _coop_active() and not run.debug_giant_id.is_empty()
	%Home.visible = screen == Screen.RESULTS
	%EndRun.visible = screen == Screen.BENCH_PAUSED or (screen == Screen.PAUSED and run.can_end_run())
	if screen == Screen.PAUSED and _coop_active():
		%EndRun.visible = _coop.race.players.any(func(player: Run): return player.can_end_run())
	if screen == Screen.BENCH_PAUSED:
		%EndRun.text = "Arrêter le test"
	else:
		%EndRun.text = "Arrêter le combat" if debug_boss else "Terminer la course"
	%Benchmark.visible = screen != Screen.BENCH_PAUSED and not _coop_active()
	menu_layout.show_screen(screen == Screen.HOME)
	_career_ui.card.hide()
	if screen in [Screen.PAUSED, Screen.RESULTS] and _career_active():
		_career_ui.prepare_card(run, screen == Screen.RESULTS)
		_update_career_card()
	%Menu.show()
	if screen == Screen.HOME:
		_update_garage_action()
	else:
		%Primary.disabled = false
		%Primary.tooltip_text = ""
	if not _garage_reveal or not gamepad_ui.confirm_glyph().is_empty():
		_focus_menu_entry()
	_update_gamepad_focus_links()


func _on_input_mode_changed() -> void:
	var active := not gamepad_ui.confirm_glyph().is_empty()
	_update_talent_badge()
	%CabinetOptions/%Clavier.show_gamepad_keys(active, gamepad_ui.playstation_active())
	_update_gamepad_focus_links()
	var focus := get_viewport().gui_get_focus_owner()
	if active and screen == Screen.CINEMATIC:
		%CinematicExit.grab_focus()
	elif active and screen != Screen.SAVING and %Menu.visible and _active_panel == null \
			and (focus == null or (focus is BaseButton and focus.disabled)):
		_focus_menu_entry()


func _focus_menu_entry() -> void:
	for button: Button in [%MoreBack, %Primary, %Next, %CommandsButton, %Scores]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return


func _update_gamepad_focus_links() -> void:
	var active := not gamepad_ui.confirm_glyph().is_empty()
	var garage: Control = %Guidance if active and %Fleet.visible and not %Guidance.disabled else null
	var right: Control = %PanelBack if active and _active_panel != null else garage
	var commands: Control = %Primary
	if menu_layout.extra.visible:
		commands = %MoreBack
	elif %Primary.disabled:
		commands = %Coop if screen == Screen.HOME else %CommandsButton
	for control: Control in [%Primary, %LoadRun, %Coop, %LoadCoopRun, %SaveRun, %WorkshopButton,
			%Home, %BossDebugSelect, %GiantDebugSelect, %Scores, %Settings, %More, %CommandsButton, %EndRun,
			%MoreBack, %HelpKeys, %Updates, %CinematicButton, %Credits, %Benchmark, %Quit]:
		control.focus_neighbor_right = control.get_path_to(right) if right else NodePath()
	if screen == Screen.HOME and not %LoadRun.disabled:
		%Primary.focus_neighbor_right = %Primary.get_path_to(%LoadRun)
		%Coop.focus_neighbor_right = %Coop.get_path_to(%LoadCoopRun)
	%Guidance.focus_neighbor_left = %Guidance.get_path_to(commands) if garage else NodePath()
	%Sound.focus_neighbor_left = %Sound.get_path_to(commands) if garage else NodePath()
	%Sound.focus_neighbor_bottom = %Sound.get_path_to(garage) if garage else NodePath()
	%Sound.focus_neighbor_right = %Sound.get_path_to(%ProfileMenu) if %ProfileMenu.visible else NodePath()
	%ProfileMenu.focus_neighbor_left = %ProfileMenu.get_path_to(%Sound)
	%ProfileMenu.focus_neighbor_bottom = %ProfileMenu.get_path_to(%Next) if garage else NodePath()
	%Next.focus_neighbor_top = %Next.get_path_to(%ProfileMenu) if %ProfileMenu.visible else NodePath()
	var signing: bool = active and %Signing.visible
	%Primary.focus_neighbor_left = %Primary.get_path_to(%SaveScore) if signing else NodePath()
	%SaveScore.focus_neighbor_left = %SaveScore.get_path_to(%Initials) if signing else NodePath()
	%SaveScore.focus_neighbor_right = %SaveScore.get_path_to(%Primary) if signing else NodePath()
	%Initials.focus_neighbor_right = %Initials.get_path_to(%SaveScore) if signing else NodePath()


func _on_text_editing_changed(editing: bool) -> void:
	var hint := "↑↓ Lettre · ←→ Position · %s Valider" % gamepad_ui.confirm_glyph()
	if screen == Screen.PROFILES:
		%ProfilePicker.show_edit_hint(hint if editing else "")
	elif editing:
		_score_summary = %Summary.text
		%Summary.text = hint
	elif screen == Screen.RESULTS:
		%Summary.text = _score_summary

func _career_active() -> bool:
	return run.career and not _coop_active() and not _is_test_run(run)


func _update_career_card() -> void:
	_career_ui.card.visible = _active_panel == null and not menu_layout.extra.visible
	if _career_ui.card.visible:
		_career_ui.card.arrange(menu_layout)


func _is_test_run(state: Run) -> bool:
	return _level_test_laps >= 0 or state.debug_boss_lap > 0 or not state.debug_giant_id.is_empty()

func _can_sign_score() -> bool:
	return screen == Screen.RESULTS and not saved and not _is_test_run(run) \
		and (not _coop_active() or not _coop_score_queue.is_empty())


func _guidance_blocks_world_score() -> bool:
	if _coop_active():
		return _coop.race.players.all(func(player: Run): return player.guidance_enabled)
	return run.guidance_enabled


func _can_share_world_score() -> bool:
	return not _guidance_blocks_world_score() and _career_active() \
		and %CabinetOptions.share_scores and not _world.endpoint.is_empty()


func _save_score() -> void:
	if not _can_sign_score() or menu_layout.extra.visible:
		return
	var score_run := run
	if _coop_active():
		score_run = _coop.race.players[_coop_score_queue[0]]
	saved = %CabinetOptions.save_score(%Initials.text, score_run.score, score_run.distance,
		score_run.peak_difficulty, score_run.speedrun_ms)
	if saved and _coop_active():
		_coop_score_queue.pop_front()
		if not _coop_score_queue.is_empty():
			saved = false
			_prompt_coop_signature()
			%Initials.grab_focus()
			return
	if saved:
		%Signing.hide()
		_open_scores(%CabinetOptions.feedback, %Primary)
		if _guidance_blocks_world_score():
			%CabinetOptions.show_sharing_status("Guidage activé. Cette course reste au classement local.")
		elif run.finished and _can_share_world_score():
			_world.submit(%Initials.text, run.score, run.distance, run.time, run.peak_difficulty, run.speedrun_ms)
	else:
		%Initials.grab_focus()
		%Summary.text = "%d points · %s" % [score_run.score, %CabinetOptions.feedback]

func _set_panel(panel: Control, title := "", opener: Button = null, entry: Control = null) -> void:
	# En LAN, le partenaire peut reprendre la course pendant la projection.
	if _trailer and panel != %CreditsPanel:
		_leave_trailer()
	var leaving_update := _active_panel == %UpdatePanel and panel != %UpdatePanel
	if leaving_update and not %UpdatePanel.can_leave():
		return
	if _active_panel != null and _active_panel != panel:
		_active_panel.hide()
	_active_panel = panel
	_panel_opener = opener
	if leaving_update:
		%UpdatePanel.cancel()
	%MenuPanel.visible = panel != null
	%Fleet.visible = panel == null and screen == Screen.HOME
	%CinematicButton.visible = screen == Screen.HOME
	%Sound.visible = panel == null
	%ProfileMenu.visible = active_slot >= 0 and screen == Screen.HOME and panel == null
	for link: Button in [%LoadRun, %LoadCoopRun, %Scores, %Settings, %Updates, %CommandsButton, %HelpKeys]:
		link.set_pressed_no_signal(link == opener)
	if panel != null:
		%PanelTitle.text = title
		panel.show()
	_sync_panel_navigation()
	_update_gamepad_focus_links()
	if panel != null:
		(entry if entry != null else %PanelBack).grab_focus()

func _close_panel() -> void:
	if _panel_opener == %SeeKeys:
		_open_guide()
		return
	if _panel_opener in [%BossDebug, %GiantDebug, %LevelTest]:
		var entry := _panel_opener
		_show_credits()
		entry.grab_focus()
		return
	var opener := _panel_opener
	_set_panel(null)
	if _active_panel == null:
		if is_instance_valid(opener) and opener.is_visible_in_tree() and not opener.disabled:
			opener.grab_focus()
		else:
			_focus_menu_entry()

func _sync_panel_navigation() -> void:
	var updating := _active_panel == %UpdatePanel
	var locked: bool = updating and not %UpdatePanel.can_leave()
	%PanelBack.disabled = locked
	%PanelBack.text = %UpdatePanel.back_label() if updating else "Retour"
	menu_layout.set_navigation_locked(locked)
	if updating and not locked and get_viewport().gui_get_focus_owner() == null:
		%PanelBack.grab_focus()

func _set_more(opened: bool) -> void:
	_set_panel(null)
	if _active_panel != null:
		return
	menu_layout.set_more(opened)
	%Signing.visible = not opened and _can_sign_score()
	_update_gamepad_focus_links()
	if opened:
		_focus_menu_entry()
	else:
		%More.grab_focus()

func _open_guide() -> void:
	_set_panel(%Guide, %HelpKeys.text, %HelpKeys, %SeeKeys)

func _open_commands(opener: Button) -> void:
	var tabs: TabContainer = %CabinetOptions.get_node("%SettingsTabs")
	tabs.current_tab = %CabinetOptions.get_node("%Clavier").get_index()
	_set_panel(%CabinetOptions.get_node("SettingsPanel"), %Settings.text, opener, tabs.get_tab_bar())

func _open_settings() -> void:
	var tabs: TabContainer = %CabinetOptions.get_node("%SettingsTabs")
	_set_panel(%CabinetOptions.get_node("SettingsPanel"), %Settings.text, %Settings, tabs.get_tab_bar())

func _open_scores(notice := "", opener: Button = null) -> void:
	%CabinetOptions.refresh_scores(notice)
	_set_panel(%CabinetOptions.get_node("ScoresPanel"), "Classement", opener if opener != null else %Scores,
		%CabinetOptions.get_node("%ScoreTabs"))

func _open_updates() -> void:
	_set_panel(%UpdatePanel, %Updates.text, %Updates, %UpdatePanel.entry_control())

func _on_event(kind: String, points: int) -> void:
	_present_event(run, kind, points)


func _on_radar_speeding(lane: float, absolute_z: float) -> void:
	var radar := Vector2(lane, absolute_z)
	if screen == Screen.DRIVING and radar != _pending_radar:
		_pending_radar = radar
		$Audio.effect("speeding")


func _render_drive_road(state: Run) -> void:
	$Road.render_run(state)
	%ScoreGains.render_run(state, $Road, %CabinetOptions.reduced_motion)
	if _pending_radar == Vector2.INF:
		return
	if not %CabinetOptions.reduced_motion:
		%RadarFlash.play_at($Road.radar_flash_origin(state, _pending_radar.x, _pending_radar.y))
	_pending_radar = Vector2.INF


func _on_coop_event(kind: String, points: int, player: int) -> void:
	var state := _coop.race.players[player]
	var shared_boss := kind.begins_with("boss_") and kind != "boss_player_hit"
	if shared_boss:
		if _coop_event_frame.has(kind):
			return
		_coop_event_frame[kind] = true
	var partner := _coop.race.players[1 - player]
	var stop_engine_on_crash := partner.health <= 0.0 or partner.finished
	var shared := shared_boss or kind.begins_with("toll_") or kind == "michu_announced"
	_present_event(state, kind, points, "" if shared else "J%d · " % (state.player_index + 1), stop_engine_on_crash)


func _present_event(state: Run, kind: String, points: int, player_prefix := "", stop_engine_on_crash := true) -> void:
	if points > 0:
		%ScoreGains.add_gain(state, points)
	if kind == "dodge":
		return
	if kind == "spin":
		$Audio.play_spin(state.airstyle_count)
		return
	if kind == "airstyle":
		var reward := state.airstyle_reward
		var title: String = SpellShortcuts.TITLES.get(reward, AIRSTYLE_EFFECTS.get(reward, reward))
		var message := "AIRSTYLE ×%d · %s · %s" % [state.airstyle_figures, title, AIRSTYLE_RARITIES[state.airstyle_rarity]]
		if state.airstyle_pending.has(reward):
			message += " · En attente"
		if not %PickupPopup.enqueue(reward, state.airstyle_rarity, player_prefix + message):
			var cue := "airstyle_" + state.airstyle_rarity
			%Notice.push_notice(player_prefix + message, cue)
			$Audio.effect(cue)
		return
	var boss_id := state.boss.id if state.boss != null else ""
	# « jump » désigne un tremplin, « jump_stored » le sort ramassé.
	var pickup := "jump" if kind == "jump_stored" else kind
	var illustrated: bool = kind != "jump" and %PickupPopup.enqueue(pickup)
	if not illustrated and kind != "speeding":
		$Audio.effect(kind, boss_id, stop_engine_on_crash)
	var caption: String = MESSAGES.get(kind, "")
	if kind in Run.EPIC_SPELLS:
		caption = SpellShortcuts.TITLES[kind] + " en réserve"
	elif kind == "bus_crash":
		%Notice.reset_notices()
		%PickupPopup.clear()
	elif kind == "spell_surfer_ball" and not state.boss is Run.Surfer:
		caption = "Ballon lancé · 3 rebonds"
	elif kind == "boss_surfer_ball_unlocked":
		caption = "Ballon de plage débloqué · Tour 61"
	elif kind == "boss_defeated" and not _is_test_run(state):
		%CabinetOptions.unlock_powers(state.powers.earned())
		if _coop_active() and _coop.mode != CoopSession.JOIN:
			_coop.unlocked_powers = %CabinetOptions.unlocked_powers
		for coach: String in COACH_REWARDS:
			var reward: Dictionary = COACH_REWARDS[coach]
			if reward.boss == boss_id and %CabinetOptions.unlock_coach(coach):
				caption += " · " + reward.unlock_label
	elif kind == "car_hit" and (state.rocket_remaining > 0.0 or state.rocket_grace > 0.0):
		caption = "Accrochage · Cœurs protégés"
	elif kind in DAMAGE_EVENTS and state.last_damage_to_bumper > 0.0:
		caption = caption.get_slice(" · ", 0) + " · Pare-choc touché"
		var damage := roundi(state.last_damage_to_hearts * 4.0)
		if damage > 0:
			caption += " · " + HEART_LOSS[damage]
	elif kind == "road_hazard_hit":
		caption += " · " + HEART_LOSS[roundi(state.last_damage_to_hearts * 4.0)]
	elif kind == "michu_announced":
		caption = "%d infractions · Contrôle au tour %d" % [Run.MICHU_INFRACTIONS, state.michu_lap]
	elif kind == "lap":
		caption = "Tour %d · %s · %s" % [state.lap, Biomes.NAMES[state.biome], state.period]
	elif kind in ["toll_easy", "toll_hard"]:
		caption = "Péage · Difficulté à %d %%" % state.difficulty_percent
	elif kind == "stop_departed":
		var passengers := state.passengers.aboard.size()
		caption = "1 voyageur à bord" if passengers == 1 else "%d voyageurs à bord" % passengers
	elif kind == "jump" and state.can_spin:
		caption = "Grand saut !"
	if caption.is_empty():
		return
	if points != 0:
		caption += " · %s%d pts" % ["+" if points > 0 else "−", absi(points)]
	%Notice.push_notice(player_prefix + caption, kind)

func _refresh_hud(state, dt: float) -> void:
	if %FpsCounter.visible:
		_fps_refresh_in -= dt
		if _fps_refresh_in <= 0.0:
			%FpsCounter.text = "%d FPS" % roundi(Engine.get_frames_per_second())
			_fps_refresh_in = 1.0
	var coop := _coop_active()
	_spell_shortcuts.refresh(state if screen == Screen.DRIVING and not coop else null)
	%Score.get_parent().visible = not coop
	%Status.visible = not coop
	if not coop and screen != Screen.BENCHMARK:
		_airstyle.refresh(state, %CabinetOptions.reduced_motion)
	else:
		_airstyle.hide()
	%CoopHUD.visible = coop
	%Score.text = CareerUI.format_stat(state.score)
	%Distance.text = CareerUI.format_stat(floori(state.distance))
	%Tour.text = "TOUR %02d" % state.lap
	%Difficulty.visible = screen != Screen.BENCHMARK
	%Difficulty.text = "Difficulté %d %%" % state.difficulty_percent
	%Combo.visible = screen != Screen.BENCHMARK and not coop
	# Un benchmark lancé en pause ne doit pas réinitialiser les animations de la course.
	if %Combo.visible:
		%Combo.set_multiplier(state.combo_hundredths, state.time, %CabinetOptions.reduced_motion)
		%Life.update_lives(state.health, dt, not %CabinetOptions.reduced_motion, state.bumper_health)
	var alien_transport: bool = state.alien_transport_active()
	var in_saucer: bool = state.alien_ride.get("phase", "") == "carry"
	var dial_limit: int = roundi(Run.AlienRide.MAX_SPEED_KMH) if in_saucer else %Speed.MAX_KMH
	%Speed.set_speed(state.speed, state.shared_rocket_active(), dt, %CabinetOptions.reduced_motion,
		state.target_speed if screen == Screen.DRIVING and not alien_transport else -1.0, dial_limit)
	%Life.get_parent().visible = screen != Screen.BENCHMARK
	var period: String = "Nuit" if $Road._stage.daylight.aurora > 0.5 else state.period
	%Route.text = _benchmark_label() if screen == Screen.BENCHMARK else "%s · %s" % [Biomes.NAMES[state.biome], period]
	%BossPanel.show_encounter(state.boss if screen == Screen.DRIVING and state.phase == "driving" else null)
	if screen == Screen.DRIVING:
		%BossDialogue.show_encounter(state.boss if state.phase == "boss_dialogue" else null, %CabinetOptions.reduced_motion)
		%BossDialogue.advance(dt)
	else:
		%BossDialogue.hide()
	if coop:
		for player: Run in _coop.race.players:
			%CoopHUD.show_driver(player.player_index, player, CareerUI.format_stat(player.score),
				_driver_status(player), dt, %CabinetOptions.reduced_motion)
	var status := _driver_status(state)
	if screen == Screen.DRIVING and _career_active() and state.phase == "driving" and not alien_transport \
			and state.spin_axis == Vector3.ZERO and not state.can_spin:
		var hint := _career_ui.giant_hint(state, not gamepad_ui.confirm_glyph().is_empty(), gamepad_ui.playstation_active())
		if not hint.is_empty():
			status = hint
	%Effect.text = status
	%Effect.visible = not status.is_empty() and not (screen == Screen.DRIVING and %Notice.visible and %Notice.text == status)
	if screen == Screen.DRIVING:
		var strip: Control = %CoopHUD/Players if coop else %Status
		%PickupPopup.advance(dt, %CabinetOptions.reduced_motion, strip.get_combined_minimum_size().y - strip.offset_bottom)
	else:
		%PickupPopup.hide()
	%NoticePanel.visible = screen == Screen.DRIVING and %Notice.visible


func _driver_status(state: Run) -> String:
	if state.spin_axis != Vector3.ZERO:
		# Afficher le gain avec la figure, sans encombrer la file de notifications.
		var gain := " · +%d pts" % state.spin_points if state.spin_points else ""
		return SPIN_NAMES[state.spin_axis] + gain
	if _coop_active():
		if state.phase == "respawning":
			return "Retour en cours…"
		if state.health <= 0.0:
			var partner := _coop.race.players[1 - state.player_index]
			return "Retour au prochain quai desservi" if partner.health > 0.0 else ""
	if state.can_double_jump():
		return "Double saut · Rappuie sur le pouvoir"
	if state.can_rabbit_jump():
		return "Lapin · Pouvoir pour ressauter · %d s" % ceili(state.epic.duration - state.epic.age)
	if state.can_spin:
		return "← → Tonneau · ↑ ↓ Salto · Drift 360°"
	var alien_transport := state.alien_transport_active()
	var status := ""
	if screen == Screen.DRIVING and state.phase == "driving" and not alien_transport \
			and state.hypnosis_distance_remaining > 0.0:
		status = "Hypnose · %d m · Frein + pouvoir pour annuler" % ceili(state.hypnosis_distance_remaining)
	elif screen == Screen.DRIVING and state.phase == "driving" and state.toll_choice_available():
		status = "Péage · Gauche −10 % · Droite +10 %"
	elif screen == Screen.DRIVING and state.can_request_stop():
		var side := "gauche" if state.stop_side(state.road_lap()) < 0 else "droite"
		var slow := Keyboard.names("speed_down")[0]
		var down := Keyboard.names("speed_down_p2")[0]
		var brake := Keyboard.names("brake")[0]
		var prompt := "%s, %s ou %s" % [slow, down, brake]
		if _coop_active():
			match _coop.mode:
				CoopSession.KEYBOARD:
					prompt = "%s ou %s" % [slow, brake] if state.player_index == 0 else "%s ou %s" % [down, Keyboard.names("brake_p2")[0]]
				CoopSession.GAMEPADS: prompt = "LT / L2 ou X / □"
				_: prompt = "%s, %s, %s ou LT / L2" % [slow, down, brake]
		elif not gamepad_ui.confirm_glyph().is_empty():
			prompt = "L2 ou □" if gamepad_ui.playstation_active() else "LT ou X"
		status = "Arrêt à %s · %s" % [side, prompt]
	elif state.phase == "pulling_in":
		status = "Arrêt demandé · Manœuvre automatique"
	elif state.phase == "boarding":
		var riders: Run.Passengers = state.passengers
		if riders.alighted < riders.leaving.size():
			status = "Descente · %d / %d" % [floori(riders.alighted), riders.leaving.size()]
		else:
			status = "Embarquement · %d / %d" % [floori(riders.boarded), riders.entering.size()]
	elif state.phase == "pulling_out":
		status = "Redémarrage automatique"
	elif alien_transport:
		status = "👽 Transport jusqu’au prochain tour"
	elif not state.epic.is_empty():
		status = "%s · %d s" % [SpellShortcuts.TITLES[state.epic.kind], ceili(state.epic.duration - state.epic.age)]
	elif not state.active_bonus.is_empty():
		status = "%s · %d m" % [BONUS_NAMES[state.active_bonus], ceili(state.bonus_remaining)]
		if state.rocket_remaining > 0.0:
			status = "Fusée · %d m · %s" % [ceili(state.rocket_remaining), status]
	elif state.rocket_remaining > 0:
		status = "Fusée · %d m" % ceili(state.rocket_remaining)
	elif state.rocket_grace > 0:
		status = "Protection fusée · Sauf contre les bus"
	elif state.slip > 0:
		status = "Glissade"
	elif state.boost > 0:
		status = "Turbo"
	elif state.flat:
		status = "Pneu crevé"
	elif state.shoulder_contact > 0:
		status = "Accotement"
	elif state.shield_active and state.phase == "driving":
		status = "Bouclier actif"
		if state.super_shield_charges > 0:
			status = "Bouclier doré ×%d" % state.super_shield_charges
	if screen == Screen.DRIVING and state.phase == "driving" and state.spring_ready and not alien_transport:
		var spring: String = "SUPER ressort ×%d" % state.super_spring_charges if state.super_spring_charges else MESSAGES.spring
		status = spring if status.is_empty() else "%s · %s" % [status, spring]
	return status

func _benchmark_label() -> String:
	return "%s · %d:%02d / 2:00%s" % [Biomes.NAMES[benchmark.run.biome], floori(benchmark.elapsed / 60),
		floori(benchmark.elapsed) % 60, " · Fusée de nuit" if benchmark.stage == 3 else ""]

func _open_benchmark() -> void:
	%BenchSave.visible = not last_report.is_empty()
	%BenchInfo.text = "Six paysages en deux minutes, dont une traversée de la ville en fusée de nuit."
	if not last_report.is_empty():
		var m: Dictionary = last_report.summary
		%BenchInfo.text = "%.1f images/s en moyenne · 95ᵉ percentile %.1f ms · %d images." % [m.averageFps, m.p95FrameMs, m.frames]
	_set_panel(%BenchmarkPanel, "Performances", %Benchmark, %BenchStart)

func _start_benchmark() -> void:
	_career_ui.notice.hide()
	benchmark_origin = screen
	_cancel_garage_reveal()
	benchmark.start(%CabinetOptions.graphics_settings(), get_viewport().get_visible_rect().size)
	bench_audio = Audio.new()
	add_child(bench_audio)
	bench_audio.start_run(180)
	bench_audio.cue.stop()
	screen = Screen.BENCHMARK
	$Road.set_coach("alpin")
	_show_drive()
	$Road.render_run(benchmark.run)
	_refresh_hud(benchmark.run, 0)

func _leave_benchmark() -> void:
	bench_audio.queue_free()
	screen = benchmark_origin
	if screen == Screen.HOME:
		_home()
		return
	$Road.set_coach(_race_coach)
	if screen == Screen.RESULTS:
		$Road.render_run(run)
		_results()
	else:
		$Road.render_run(run)
		_show_solo_pause()

func _save_report() -> void:
	var path := storage_dir.path_join("benchmark-%s.json" % last_report.startedAtUTC.replace(":", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		%BenchInfo.text = "Écriture impossible · " + error_string(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(last_report, "  "))
	file.close()
	%BenchInfo.text = "Rapport enregistré dans " + ProjectSettings.globalize_path(path)

func _start_trailer() -> void:
	if _trailer or _active_panel != %CreditsPanel:
		return
	%Menu.hide()
	$Road.hide()
	_trailer = Trailer.new()
	$UI/Screen.add_child(_trailer)
	_trailer.finished.connect(_leave_trailer)
	_trailer.start($Road._detail, %CabinetOptions.reduced_motion)


func _leave_trailer() -> void:
	if not _trailer:
		return
	_trailer.player.stop()
	_trailer.hide()
	_trailer.queue_free()
	_trailer = null
	$Road.show()
	# Les paramètres de lumière et de chaussée sont globaux aux deux mondes.
	var state := benchmark.run if screen == Screen.BENCH_PAUSED else run
	$Road.render_run(_coop_camera_run if _coop_camera_run else state, screen == Screen.HOME)
	%Menu.show()
	%TrailerButton.grab_focus()


func _show_credits() -> void:
	%BossDebug.visible = screen == Screen.HOME
	%GiantDebug.visible = screen == Screen.HOME
	%LevelTest.visible = screen == Screen.HOME
	if %CreditsText.text.is_empty():
		var sections := PackedStringArray()
		for file in CREDIT_FILES:
			sections.append(FileAccess.get_file_as_string("res://credits/%s.txt" % file))
		sections.append("Moteur Godot\n\n" + Engine.get_license_text())
		for component in Engine.get_copyright_info():
			sections.append(component.name)
			for part in component.parts:
				sections.append("\n".join(part.copyright) + "\n" + part.license)
		var licenses := Engine.get_license_info()
		for license_name in licenses:
			sections.append(license_name + "\n" + licenses[license_name])
		%CreditsText.text = "\n\n".join(sections)
	_set_panel(%CreditsPanel, %Credits.text, %Credits)

func _open_level_test(opener: Button = null) -> void:
	_set_panel(%LevelTestPanel, LEVEL_TEST_TITLE, opener, %CompletedLaps.get_line_edit())

func _refresh_level_test_preview(completed: float) -> void:
	%LevelTestPreview.text = "Départ au tour %d" % (int(completed) + 1)

func _handle_level_test_gamepad(event: InputEvent) -> bool:
	var field: SpinBox = %CompletedLaps
	if not field.get_line_edit().has_focus() or not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	if event.is_action_pressed("ui_accept"):
		_launch_level_test()
		return true
	for action: StringName in [&"ui_left", &"ui_right"]:
		if event.is_action_pressed(action):
			if event is InputEventJoypadButton or Input.is_action_just_pressed_by_event(action, event):
				field.apply()
				field.value += -1 if action == &"ui_left" else 1
				field.get_line_edit().text = str(int(field.value))
			return true
	return false

func _launch_level_test() -> void:
	if _active_panel != %LevelTestPanel or screen != Screen.HOME:
		return
	%CompletedLaps.apply()
	_start_level_test(int(%CompletedLaps.value))

func _start_level_test(completed_laps: int) -> void:
	_level_test_laps = completed_laps
	_prepare_test_run()
	run.start_level_test(completed_laps, randi())
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	_enter_drive()

func _add_debug_entry(list: VBoxContainer, title: String, launch: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48.0
	button.theme_type_variation = &"ExpressLink"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(launch)
	list.add_child(button)

func _open_giant_debug(opener: Button) -> void:
	var list: VBoxContainer = %GiantDebugList
	if list.get_child_count() == 0:
		for giant: Dictionary in Run.Giants.ALL:
			var title := "%s · %s" % [giant.title, Biomes.NAMES[giant.biome]]
			_add_debug_entry(list, title, _start_giant_debug.bind(giant.id))
	var first := list.get_child(0) as Button if list.get_child_count() > 0 else null
	_set_panel(%GiantDebugPanel, "Géants de la ligne", opener, first)

func _start_giant_debug(giant_id: String) -> void:
	if screen not in [Screen.HOME, Screen.RESULTS] or not run.start_giant_debug(giant_id, randi()):
		return
	_level_test_laps = -1
	_prepare_test_run()
	%Life.update_lives(run.health, 0.0, false, run.bumper_health)
	_enter_drive()

func _open_boss_debug(opener: Button) -> void:
	var list: VBoxContainer = %BossDebugList
	if list.get_child_count() == 0:
		var catalog := Run.debug_bosses()
		for boss_lap: int in catalog:
			var encounter: Run.BossEncounter = catalog[boss_lap].new()
			_add_debug_entry(list, encounter.title, _start_boss_debug.bind(boss_lap))
	var first := list.get_child(0) as Button if list.get_child_count() > 0 else null
	_set_panel(%BossDebugPanel, "Combats de boss", opener, first)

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
		_cancel_garage_reveal()
	$Road.set_coach(_race_coach)
	_reset_run_ui()
	# Le départ de l’Alien déclenche sa musique pendant l’initialisation de la course.
	$Audio.start_run(Run.INITIAL_TARGET_SPEED)


func _coop_active() -> bool:
	return _coop != null and _coop.race != null


func _open_coop() -> void:
	if screen != Screen.HOME:
		return
	_set_panel(null)
	if _active_panel != null:
		return
	_cancel_garage_reveal()
	_ensure_coop()
	screen = Screen.COOP_MENU
	%Menu.hide()
	$Road.hide()
	_coop_menu.show_modes()


func _ensure_coop() -> void:
	if _coop == null:
		_coop = CoopSession.new()
		add_child(_coop)
		_coop.lobby_changed.connect(_show_coop_catalogue)
		_coop.status_changed.connect(_set_coop_status)
		_coop.race_started.connect(_begin_coop_race)
		_coop.race_advanced.connect(_render_coop_race)
		_coop.race_paused.connect(_show_coop_pause)
		_coop.race_finished.connect(_show_coop_results)
		_coop.session_lost.connect(_coop_session_lost)
		_coop_menu = CoopMenu.new()
		$UI.add_child(_coop_menu)
		_coop_menu.back_requested.connect(_back_from_coop)
		_coop_menu.mode_requested.connect(_select_coop_mode)
		_coop_menu.join_requested.connect(_coop.join)
		_coop_menu.coach_selected.connect(_coop.select_coach)
		_coop_menu.coach_confirmed.connect(_coop.confirm_coach)
		_coop_menu.guidance_changed.connect(_coop.set_guidance)
		_coop_menu.ready_changed.connect(_coop.set_ready)


func _back_from_coop() -> void:
	if _coop.mode.is_empty():
		_home()
		return
	_coop.close()
	_coop_in_catalogue = false
	_coop_menu.show_modes()


func _close_coop() -> void:
	_clear_coop_presentation()
	_coop.close()
	_coop_menu.hide()
	_coop_in_catalogue = false
	_coop_score_queue.clear()
	%Initials.placeholder_text = "ABC"
	%Initials.accessibility_name = "Tes trois initiales"
	$Road.show()


func _select_coop_mode(mode: String) -> void:
	_coop_in_catalogue = false
	_coop.cinematic = not %CabinetOptions.reduced_motion
	_coop.open(mode, _unlocked_coaches(), %CabinetOptions.unlocked_powers)
	if mode == CoopSession.JOIN:
		_coop_menu.show_join()
	_assign_coop_pads()
	_update_coop_pads()


func _unlocked_coaches() -> Array[String]:
	var available: Array[String] = []
	for id: String in Store.COACHES:
		if %CabinetOptions.is_coach_unlocked(id):
			available.append(id)
	return available


func _show_coop_catalogue() -> void:
	if _coop_active() or _coop.players.is_empty():
		return
	_clear_coop_presentation()
	screen = Screen.COOP_MENU
	$Road.hide()
	%Menu.hide()
	if not _coop_in_catalogue:
		_coop_menu.show_catalogue(_coop.mode, _coop.local_players(), _coop.unlocked, _coop.players, _catalogue_pads())
		_coop_in_catalogue = true
	else:
		_coop_menu.update_catalogue(_coop.unlocked, _coop.players)


func _set_coop_status(message: String) -> void:
	_coop_menu.set_status(message)


func _coop_session_lost(message: String) -> void:
	_clear_coop_presentation()
	screen = Screen.COOP_MENU
	$Road.hide()
	%Menu.hide()
	_coop_in_catalogue = false
	_coop_menu.show_join()
	_set_coop_status(message)


func _assign_coop_pads() -> void:
	var present := Input.get_connected_joypads()
	for player in 2:
		if _coop_pads[player] not in present:
			_coop_pads[player] = -1
	for player in 2:
		if _coop_pads[player] >= 0:
			continue
		for device: int in present:
			if device not in _coop_pads:
				_coop_pads[player] = device
				break


func _catalogue_pads() -> Array:
	if _coop.mode == CoopSession.GAMEPADS:
		return _coop_pads.duplicate()
	if _coop.mode in [CoopSession.HOST, CoopSession.JOIN] and _coop_pads[0] >= 0:
		return [_coop_pads[0]]
	return []


func _coop_pads_changed(_device: int, _connected: bool) -> void:
	if _coop != null and not _coop.mode.is_empty():
		_assign_coop_pads()
		_update_coop_pads()


func _update_coop_pads() -> void:
	var available := _coop_pads[0] >= 0 and _coop_pads[1] >= 0
	_coop.set_pads_available(available)
	if _coop_in_catalogue:
		_coop_menu.set_gamepads(_catalogue_pads())
	if _coop.mode == CoopSession.GAMEPADS:
		if _coop_active():
			for player in 2:
				_coop_drivers[player].gamepad = _coop_pads[player]
			if not available:
				_coop.request_action("pause")
			%Primary.disabled = not available
			if screen == Screen.PAUSED:
				_sync_coop_pause(available)
		else:
			_set_coop_status("" if available else "Connecte deux manettes pour lancer la course.")
	elif _coop_active() and _coop.mode in [CoopSession.HOST, CoopSession.JOIN]:
		_coop_drivers[_coop.local_players()[0]].gamepad = _coop_pads[0]


func _begin_coop_race() -> void:
	screen = Screen.DRIVING
	_prepare_coop_race()
	$Audio.start_run(_coop.race.camera_run().speed)
	_show_drive()
	_render_coop_race(0.0)


func _restore_coop(restored: Dictionary) -> void:
	_ensure_coop()
	_assign_coop_pads()
	_coop.cinematic = not %CabinetOptions.reduced_motion
	_coop.restore_local(restored.mode, _unlocked_coaches(), restored.coaches, restored.race)
	_coop.set_pads_available(-1 not in _coop_pads)
	_prepare_coop_race()
	_sync_coop_camera()
	_restore_presentation(_coop_camera_run, restored.presentation)
	for player in _coop.race.players:
		%CoopHUD.show_driver(player.player_index, player, CareerUI.format_stat(player.score),
			_driver_status(player), 0.0, true)
	_show_coop_pause(true)


func _prepare_coop_race() -> void:
	_reset_run_ui()
	%Menu.hide()
	_coop_menu.hide()
	_coop_in_catalogue = false
	_coop_drivers = [CoopInput.new(), CoopInput.new()]
	for player: int in _coop.local_players():
		var driver := _coop_drivers[player]
		match _coop.mode:
			CoopSession.KEYBOARD:
				driver.keyboard_player = player
			CoopSession.GAMEPADS:
				driver.keyboard_player = -2
				driver.gamepad = _coop_pads[player]
			_:
				driver.gamepad = _coop_pads[0]
	for state: Run in _coop.race.players:
		state.event_happened.connect(_on_coop_event.bind(state.player_index))
		state.radar_speeding.connect(_on_radar_speeding)
	$Road.show()


func _sync_coop_camera() -> void:
	var state: Run = _coop.race.camera_run()
	if state != _coop_camera_run:
		_coop_camera_run = state
		var partner := 1 - state.player_index
		$Road.set_coach(_coop.players[state.player_index].coach)
		$Road.set_partner(_coop.race.players[partner], _coop.players[partner].coach)


func _coop_sound_run(state: Run) -> Run:
	if state.health <= 0.0 or state.finished:
		var partner := _coop.race.players[1 - state.player_index]
		if partner.health > 0.0 and not partner.finished:
			return partner
	return state


func _render_coop_race(delta: float) -> void:
	_sync_coop_camera()
	var state := _coop_camera_run
	_render_drive_road(state)
	var sound_state := _coop_sound_run(state)
	$Audio.update_run(sound_state, sound_state.braking, delta)
	%Notice.advance(delta)
	_refresh_hud(state, delta)
	_coop_event_frame.clear()


func _sync_coop_pause(available: bool) -> void:
	%Primary.disabled = not available
	%Home.visible = not available
	%Summary.text = _coop_summary() if available else "Reconnecte les deux manettes pour reprendre."
	if _active_panel == null and not menu_layout.extra.visible:
		_focus_menu_entry()
	_update_gamepad_focus_links()

func _show_coop_pause(paused: bool) -> void:
	for driver in _coop_drivers:
		driver.reset()
	$Audio.set_suspended(paused)
	if paused:
		screen = Screen.PAUSED
		_show_menu("Coop en pause", _coop_summary(), "Reprendre")
		if _coop.mode == CoopSession.GAMEPADS and -1 in _coop_pads:
			_sync_coop_pause(false)
	else:
		screen = Screen.DRIVING
		_show_drive()
		_render_coop_race(0.0)


func _show_coop_results() -> void:
	screen = Screen.RESULTS
	$Audio.finish_run()
	var state := _coop.race.camera_run()
	%CabinetOptions.unlock_powers(state.powers.earned(state.difficulty_percent))
	_coop_score_queue.assign(_coop.local_players())
	if _coop.mode != CoopSession.JOIN:
		_coop.unlocked = _unlocked_coaches()
		_coop.unlocked_powers = %CabinetOptions.unlocked_powers
	var summary := _coop_summary() + "\nTour %d · Difficulté %d %%" % [state.lap, state.difficulty_percent]
	_show_menu("Fin de course", summary, "Rejouer en coop")
	_prompt_coop_signature()


func _prompt_coop_signature() -> void:
	%Initials.clear()
	%Initials.placeholder_text = "J%d" % (_coop_score_queue[0] + 1)
	%Initials.accessibility_name = "Initiales du joueur %d" % (_coop_score_queue[0] + 1)


func _coop_summary() -> String:
	var p1 := _coop.race.players[0]
	var p2 := _coop.race.players[1]
	return "J1 · %s points · %s m\nJ2 · %s points · %s m" % [
		CareerUI.format_stat(p1.score), CareerUI.format_stat(floori(p1.distance)),
		CareerUI.format_stat(p2.score), CareerUI.format_stat(floori(p2.distance))]


func _clear_coop_presentation() -> void:
	_leave_trailer()
	if _coop_camera_run != null:
		$Audio.finish_run()
		$Road.clear_partner()
		%RadarFlash.clear()
		_pending_radar = Vector2.INF
		%HUD.hide()
		%CoopHUD.hide()
		%Status.show()
		%Score.get_parent().show()
		_coop_camera_run = null
	_coop_event_frame.clear()
	_coop_drivers.clear()


func _handle_coop_input(event: InputEvent) -> bool:
	if screen != Screen.DRIVING and screen != Screen.PAUSED:
		return false
	for player: int in _coop.local_players():
		var state := _coop.race.players[player]
		_coop_drivers[player].observe(event, screen == Screen.DRIVING and state.accepts_controls())
	if _handle_boss_dialogue_input(event, _coop_camera_run):
		return true
	if screen == Screen.DRIVING and CoopInput.is_spell_event(event):
		return true
	if not event.is_action_pressed("toggle_pause", false, true):
		return false
	if event is InputEventKey and event.keycode == KEY_SPACE:
		return false
	if event is InputEventJoypadButton and not _coop_drivers.any(func(driver): return driver.gamepad == event.device):
		return true
	if screen == Screen.DRIVING:
		_coop.request_action("pause")
	elif not %Primary.disabled:
		_coop.request_action("resume")
	return true

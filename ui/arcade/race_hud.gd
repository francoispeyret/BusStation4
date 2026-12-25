extends Control
## Affiche le même état de course en solo, en coop et pendant le test de performances.

const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const SpellShortcuts := preload("res://ui/spell_shortcuts.gd")
const AirstyleMeter := preload("res://ui/airstyle_meter.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const Status := preload("res://ui/arcade/driver_status.gd")

var shortcuts := SpellShortcuts.new()
var airstyle := AirstyleMeter.new()
var gamepad_ui: GamepadUI
var _fps_refresh_in := 0.0


func _ready() -> void:
	add_child(shortcuts)
	%Status.add_child(airstyle)
	%Status.move_child(airstyle, 0)


func prepare_previews(progress := Callable()) -> void:
	var start_preview: SubViewport = await %Road.prepare_start_materials(get_tree() if progress.is_valid() else null)
	if start_preview:
		%ScoreGains.add_start_previews(start_preview)
		%Combo.add_trail_preview(start_preview)
		%Speed.add_fire_preview(start_preview)
		var flash := ColorRect.new()
		flash.material = %RadarFlash.material
		flash.size = start_preview.size
		start_preview.add_child(flash)
		await %Road.draw_previews(start_preview, progress)


func notice_margin() -> float:
	if %DriverControls/Buttons.visible:
		return 155.0
	return 56.0 if %FpsCounter.visible else 22.0


func clear_coop() -> void:
	hide()
	%CoopHUD.hide()
	%Status.show()
	%Score.get_parent().show()


func open(driving: bool) -> void:
	_fps_refresh_in = 0.0
	show()
	%ScoreGains.visible = driving


func refresh(state: Run, dt: float, driving: bool, session: CoopSession, career: CareerUI, benchmark_label: String) -> void:
	var coop := session != null
	var benchmarking := not benchmark_label.is_empty()
	_update_fps(dt)
	shortcuts.refresh(state if driving and not coop else null)
	_update_stats(state, dt, coop, benchmarking)
	_update_speed(state, dt, driving)
	_update_route(state, benchmark_label)
	_update_boss(state, dt, driving)
	if coop:
		show_drivers(session, dt, driving, %CabinetOptions.reduced_motion)
	var status := Status.describe(state, driving, session.mode if coop else "", gamepad_ui)
	if driving and career and state.phase == "driving" and not state.alien_transport_active() \
			and state.spin_axis == Vector3.ZERO and not state.can_spin:
		var hint := career.giant_hint(state, not gamepad_ui.confirm_glyph().is_empty(), gamepad_ui.playstation_active())
		if not hint.is_empty():
			status = hint
	_update_notices(status, dt, driving, coop)


func show_drivers(session: CoopSession, dt: float, driving: bool, reduced: bool) -> void:
	for player: Run in session.race.players:
		%CoopHUD.show_driver(player.player_index, player, CareerUI.format_stat(player.score),
			Status.describe(player, driving, session.mode, gamepad_ui), dt, reduced)


func _update_stats(state: Run, dt: float, coop: bool, benchmarking: bool) -> void:
	%Score.get_parent().visible = not coop
	%Status.visible = not coop
	if not coop and not benchmarking:
		airstyle.refresh(state, %CabinetOptions.reduced_motion)
	else:
		airstyle.hide()
	%CoopHUD.visible = coop
	%Score.text = CareerUI.format_stat(state.score)
	%Distance.text = CareerUI.format_stat(floori(state.distance))
	%Tour.text = "TOUR %02d" % state.lap
	%Difficulty.visible = not benchmarking
	%Difficulty.text = "Difficulté %d %%" % state.difficulty_percent
	%Combo.visible = not benchmarking and not coop
	# Un benchmark lancé en pause ne doit pas réinitialiser les animations de la course.
	if %Combo.visible:
		%Combo.set_multiplier(state.combo_hundredths, state.time, %CabinetOptions.reduced_motion)
		%Life.update_lives(state.health, dt, not %CabinetOptions.reduced_motion, state.bumper_health)
	%Life.get_parent().visible = not benchmarking


func _update_fps(dt: float) -> void:
	if %FpsCounter.visible:
		_fps_refresh_in -= dt
		if _fps_refresh_in <= 0.0:
			%FpsCounter.text = "%d FPS" % roundi(Engine.get_frames_per_second())
			_fps_refresh_in = 1.0


func _update_speed(state: Run, dt: float, driving: bool) -> void:
	var alien_transport: bool = state.alien_transport_active()
	var in_saucer: bool = state.alien_ride.get("phase", "") == "carry"
	var dial_limit: int = roundi(Run.AlienRide.MAX_SPEED_KMH) if in_saucer else %Speed.MAX_KMH
	%Speed.set_speed(state.speed, state.shared_rocket_active(), dt, %CabinetOptions.reduced_motion,
		state.target_speed if driving and not alien_transport else -1.0, dial_limit)


func _update_route(state: Run, benchmark_label: String) -> void:
	var period: String = "Nuit" if %Road._stage.daylight.aurora > 0.5 else state.period
	%Route.text = benchmark_label if not benchmark_label.is_empty() else "%s · %s" % [Biomes.NAMES[state.biome], period]


func _update_boss(state: Run, dt: float, driving: bool) -> void:
	%BossPanel.show_encounter(state.boss if driving and state.phase == "driving" else null)
	if driving:
		%BossDialogue.show_encounter(state.boss if state.phase == "boss_dialogue" else null, %CabinetOptions.reduced_motion)
		%BossDialogue.advance(dt)
	else:
		%BossDialogue.hide()


func _update_notices(status: String, dt: float, driving: bool, coop: bool) -> void:
	%Effect.text = status
	%Effect.visible = not status.is_empty() and not (driving and %Notice.visible and %Notice.text == status)
	if driving:
		var strip: Control = %CoopHUD/Players if coop else %Status
		%PickupPopup.advance(dt, %CabinetOptions.reduced_motion, strip.get_combined_minimum_size().y - strip.offset_bottom)
	else:
		%PickupPopup.hide()
	%NoticePanel.visible = driving and %Notice.visible

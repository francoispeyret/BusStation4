extends Control
## Affiche le même état de course en solo, en coop et pendant le test de performances.

const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Pixel := preload("res://ui/pixel.gd")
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
	%Status.add_child(airstyle)
	Pixel.label(%FpsCounter, 18, 600, Pixel.PAPER, 5)
	Pixel.label(%Notice, 46, 600, Pixel.PAPER, 9)
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var ratio := maxf(0.01, minf(size.x / 2560.0, size.y / 1440.0))
	%Readings.size = size / ratio
	%Readings.scale = Vector2.ONE * ratio


func prepare_previews(progress := Callable()) -> void:
	var start_preview: SubViewport = await %Road.prepare_start_materials(get_tree() if progress.is_valid() else null)
	if start_preview:
		%ScoreGains.add_start_previews(start_preview)
		%Speed.add_fire_preview(start_preview)
		var flash := ColorRect.new()
		flash.material = %RadarFlash.material
		flash.size = start_preview.size
		start_preview.add_child(flash)
		await %Road.draw_previews(start_preview, progress)


func notice_margin() -> float:
	return 140.0 if %BossPanel.visible else (100.0 if airstyle.visible else 0.0)


func clear_coop() -> void:
	hide()
	%CoopHUD.hide()
	%Status.show()


func open(driving: bool) -> void:
	_fps_refresh_in = 0.0
	show()
	%ScoreGains.visible = driving


func refresh(state: Run, dt: float, driving: bool, session: CoopSession, _career: CareerUI, benchmark_label: String) -> void:
	var coop := session != null
	var benchmarking := not benchmark_label.is_empty()
	_update_fps(dt, benchmarking)
	var dialogue: bool = state.phase == "boss_dialogue" and driving
	_update_speed(state, dt, driving)
	_update_boss(state, dt, driving)
	%BossPanel.position.x = (%Readings.size.x - %BossPanel.size.x) * 0.5 if coop else 64.0
	%Readings.refresh(CareerUI.format_stat(state.score), state.distance, coop, benchmark_label)
	%Readings.self_modulate.a = 0.0 if dialogue else 1.0
	%Status.visible = not (coop or benchmarking or dialogue)
	%Combo.visible = %Status.visible
	%CoopHUD.visible = coop and not dialogue
	var reduced: bool = %CabinetOptions.reduced_motion
	if coop:
		show_drivers(session, dt, driving, reduced)
	elif %Status.visible:
		airstyle.refresh(state, reduced)
		airstyle.position = Vector2(64, 308 if %BossPanel.visible else 50)
		%Combo.set_multiplier(state.combo_hundredths, state.time, reduced)
		%Life.update_lives(state.health, dt, not reduced, state.bumper_health)
		var status := Status.describe(state, driving, "", gamepad_ui)
		%Effect.refresh(state, status, "", gamepad_ui, %Road)
		%Effect.visible = not status.is_empty() and not (%Notice.visible and %Notice.text == status)
	if driving and not dialogue:
		%PickupPopup.advance(dt, reduced, 135.0 * %Readings.scale.x * 2)
	else:
		%PickupPopup.hide()
	var reward: bool = %PickupPopup.visible and %PickupPopup._title.visible and %Notice.text.contains("AIRSTYLE")
	%Notice.self_modulate.a = 1.0 if driving and not dialogue and not reward else 0.0
	if %Notice.visible:
		%Notice.offset_top = 330.0 if coop and %BossPanel.visible else 50.0
		%Notice.offset_bottom = %Notice.offset_top + %Notice.get_combined_minimum_size().y


func show_drivers(session: CoopSession, dt: float, driving: bool, reduced: bool) -> void:
	for player: Run in session.race.players:
		var status := Status.describe(player, driving, session.mode, gamepad_ui)
		%CoopHUD.show_driver(player.player_index, player, CareerUI.format_stat(player.score), status, dt, reduced)
		%CoopHUD.show_stop(player, status, session.mode, gamepad_ui, %Road)


func _update_fps(dt: float, benchmarking: bool) -> void:
	%FpsCounter.self_modulate.a = 0.0 if benchmarking else 1.0
	if %FpsCounter.visible or benchmarking:
		_fps_refresh_in -= dt
		if _fps_refresh_in <= 0.0:
			%FpsCounter.text = "%d FPS" % roundi(Engine.get_frames_per_second())
			_fps_refresh_in = 1.0
			%Readings.fps = %FpsCounter.text
			if benchmarking:
				%Readings.queue_redraw()


func _update_speed(state: Run, dt: float, driving: bool) -> void:
	var alien_transport: bool = state.alien_transport_active()
	var in_saucer: bool = state.alien_ride.get("phase", "") == "carry"
	%Speed.visible = in_saucer and driving
	%Speed.position = Vector2(size.x - 180, size.y - 210)
	var dial_limit: int = roundi(Run.AlienRide.MAX_SPEED_KMH) if in_saucer else %Speed.MAX_KMH
	%Speed.set_speed(state.speed, state.shared_rocket_active(), dt, %CabinetOptions.reduced_motion,
		state.target_speed if driving and not alien_transport else -1.0, dial_limit)


func _update_boss(state: Run, dt: float, driving: bool) -> void:
	%BossPanel.show_encounter(state.boss if driving and state.phase == "driving" else null)
	if driving:
		%BossDialogue.show_encounter(state.boss if state.phase == "boss_dialogue" else null, %CabinetOptions.reduced_motion)
		%BossDialogue.advance(dt)
	else:
		%BossDialogue.hide()

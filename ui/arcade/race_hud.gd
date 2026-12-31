extends Control
## Affiche le même état de course en solo, en coop et pendant le test de performances.

const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Pixel := preload("res://ui/pixel.gd")
const SpellShortcuts := preload("res://ui/spell_shortcuts.gd")
const AirstyleMeter := preload("res://ui/airstyle_meter.gd")
const PickupPopup := preload("res://ui/pickup_popup.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const Status := preload("res://ui/arcade/driver_status.gd")

var shortcuts := SpellShortcuts.new()
var airstyle := AirstyleMeter.new()
var gamepad_ui: GamepadUI
var _fps_refresh_in := 0.0

@onready var pickups: Array[PickupPopup] = [%PickupPopup, %PartnerPickupPopup]


func _ready() -> void:
	for popup in pickups:
		popup.appeared.connect(%Audio.play_pickup)
		popup.revealed.connect(%Notice.push_notice)
	%Status.add_child(airstyle)
	Pixel.label(%FpsCounter, 18, 600, Pixel.PAPER, 5)
	%FpsCounter.scale = Vector2.ONE * Pixel.UI_SCALE
	%FpsCounter.pivot_offset = %FpsCounter.size
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var ratio := maxf(0.01, Pixel.fit(size, Vector2(2560, 1440)))
	%Readings.size = size / ratio
	%Readings.scale = Vector2.ONE * ratio


func prepare_previews(progress := Callable()) -> void:
	var start_preview = await %Road.prepare_start_materials(get_tree() if progress.is_valid() else null)
	if start_preview:
		%ScoreGains.add_start_previews(start_preview)
		# Inclure les effets de canevas des menus et des événements rares.
		for shader: Shader in [%RadarFlash.material.shader, preload("res://ui/combo_trail.gdshader"),
				preload("res://ui/airstyle_reveal.gdshader"), preload("res://ui/hangar/vignette.gdshader"),
				preload("res://ui/cockpit/ink.gdshader"), preload("res://ui/workshop.gdshader"),
				preload("res://ui/hangar/leaf.gdshader"), preload("res://view/trailer_finish.gdshader")]:
			var sample := ColorRect.new()
			sample.material = ShaderMaterial.new()
			sample.material.shader = shader
			sample.size = Vector2(8, 8)
			start_preview.add_child(sample)
		await start_preview.draw(progress)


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
	_update_fps(dt, benchmarking, coop)
	var dialogue: bool = state.phase == "boss_dialogue" and driving
	_update_boss(state, dt, driving)
	%BossPanel.position.x = (%Readings.size.x - %BossPanel.size.x) * 0.5 if coop else 64.0
	%BossPanel.position.y = 126.0 if coop else 46.0
	var solo := driving and not coop
	var points: int = %ScoreGains.displayed_score(state) if solo else state.score
	var pulse: float = %ScoreGains.score_pulse(state) if solo else 0.0
	%Readings.refresh(CareerUI.format_stat(points), state, coop, benchmark_label, pulse)
	%Readings.self_modulate.a = 0.0 if dialogue else 1.0
	%Status.visible = not (coop or benchmarking or dialogue)
	%Combo.visible = %Status.visible
	%Speed.visible = not (benchmarking or dialogue)
	if %Speed.visible:
		%Speed.position.x = (%Readings.size.x - %Speed.size.x) * 0.5 if coop else 70.0
		%Speed.refresh(state.speed)
	%CoopHUD.visible = coop and not dialogue
	var reduced: bool = %CabinetOptions.reduced_motion
	if coop:
		show_drivers(session, dt, driving, reduced)
	elif %Status.visible:
		airstyle.refresh(state, reduced)
		airstyle.position = Vector2(64, 308 if %BossPanel.visible else 50)
		%Combo.set_multiplier(state.combo_hundredths, state.time, reduced)
		%Life.refresh(state, dt, not reduced)
		var status := Status.describe(state, driving, "", gamepad_ui)
		%Effect.refresh(state, status, "", gamepad_ui, %Road)
		%Effect.visible = not status.is_empty() and status != "Turbo" and not (%Notice.visible and %Notice.text == status)
	var reward := false
	for popup in pickups:
		if driving and not dialogue:
			popup.solo = not coop and not popup.right_side
			popup.advance(dt, reduced, popup.solo and state.boost > 0.0)
			reward = reward or popup.shows_notice(%Notice.text)
		else:
			popup.hide()
	%Notice.self_modulate.a = 1.0 if driving and not dialogue and not reward else 0.0
	if %Notice.visible:
		%Notice.offset_top = 390.0 if coop and %BossPanel.visible else 128.0
		%Notice.offset_bottom = %Notice.offset_top + %Notice.get_combined_minimum_size().y


func show_drivers(session: CoopSession, dt: float, driving: bool, reduced: bool) -> void:
	for player: Run in session.race.players:
		var status := Status.describe(player, driving, session.mode, gamepad_ui)
		var points: int = %ScoreGains.displayed_score(player) if driving else player.score
		var pulse: float = %ScoreGains.score_pulse(player) if driving else 0.0
		%CoopHUD.show_driver(player.player_index, player, CareerUI.format_stat(points), status, dt, reduced, pulse)
		%CoopHUD.show_stop(player, status, session.mode, gamepad_ui, %Road)


func _update_fps(dt: float, benchmarking: bool, coop: bool) -> void:
	%FpsCounter.self_modulate.a = 0.0 if benchmarking else 1.0
	if %FpsCounter.visible or benchmarking:
		%FpsCounter.position.y = size.y - 45 if coop else 14.0
		_fps_refresh_in -= dt
		if _fps_refresh_in <= 0.0:
			%FpsCounter.text = "%d FPS" % roundi(Engine.get_frames_per_second())
			_fps_refresh_in = 1.0
			%Readings.fps = %FpsCounter.text
			if benchmarking:
				%Readings.queue_redraw()


func _update_boss(state: Run, dt: float, driving: bool) -> void:
	%BossPanel.show_encounter(state.boss if driving and state.phase == "driving" else null)
	if driving:
		%BossDialogue.show_encounter(state.boss if state.phase == "boss_dialogue" else null, %CabinetOptions.reduced_motion)
		%BossDialogue.advance(dt)
	else:
		%BossDialogue.hide()

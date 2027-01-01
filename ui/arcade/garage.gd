extends Node
## Aperçu, choix et révélation des bus du profil. La sélection jouable peut
## différer du bus affiché si le joueur parcourt les modèles verrouillés.

signal preview_changed

const Run := preload("res://arcade/run.gd")
const Models := preload("res://view/arcade_meshes.res")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Pixel := preload("res://ui/pixel.gd")
const HOME_ACTION := "Jouer en solo"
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

var fleet: Array = Models.get_meta("fleet")
var preview_coach := ""
var revealing := false
var _gamepad: GamepadUI
var _solo_lap := 0
var _coop_lap := 0


func setup(gamepad: GamepadUI) -> void:
	_gamepad = gamepad
	%Previous.pressed.connect(_select_coach.bind(-1))
	%Next.pressed.connect(_select_coach.bind(1))
	%Guidance.toggled.connect(func(enabled: bool): %CabinetOptions.guidance_enabled = enabled)
	%Garage.pressed.connect(_open_fleet)
	%CabinetOptions.talent_points_changed.connect(update_badge)
	update_badge()
	%HomeFleet.chosen.connect(_choose_coach)


func switch_profile() -> void:
	cancel_reveal()
	preview_coach = ""
	set_checkpoints(0, 0)


func set_checkpoints(solo_lap: int, coop_lap: int) -> void:
	_solo_lap = solo_lap
	_coop_lap = coop_lap
	_update_checkpoints()


func _update_checkpoints() -> void:
	# La remise des clés désactive les deux reprises sans effacer les tours du profil.
	_checkpoint_button(%LoadRun, "solo", _solo_lap)
	_checkpoint_button(%LoadCoopRun, "coop locale", _coop_lap)


func _checkpoint_button(button: Button, mode: String, lap: int) -> void:
	button.disabled = revealing or lap <= 0
	button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Reprendre en %s · Tour %d" % [mode, lap] if lap > 0 else "Aucune course à reprendre en %s" % mode
	button.accessibility_name = button.tooltip_text


func coach_name(id: String) -> String:
	return fleet[_coach_index(id)].name


func unlock_coaches(boss_id: String) -> PackedStringArray:
	var unlocked := PackedStringArray()
	for coach: String in COACH_REWARDS:
		var reward: Dictionary = COACH_REWARDS[coach]
		if reward.boss == boss_id and %CabinetOptions.unlock_coach(coach):
			unlocked.append(reward.unlock_label)
	return unlocked


func prepare(state: Run, returning: bool) -> void:
	reset_road(state)
	var next_reveal := "" if revealing else _next_coach_reveal()
	if not next_reveal.is_empty():
		revealing = true
		preview_coach = next_reveal
	elif not revealing and (returning or preview_coach.is_empty()):
		preview_coach = %CabinetOptions.get_coach()
	refresh(state)
	if not next_reveal.is_empty():
		%Road.start_coach_unlock(preview_coach)


func reset_road(state: Run) -> void:
	# Commencer en matinée, avec des ombres encore longues sur la chaussée.
	state.start(27, false, 0.0, 30.0)
	state.objects.clear()
	state.traffic.clear()
	state.speed = 54


func advance(state: Run, delta: float) -> void:
	if revealing and %Road.advance_coach_unlock(delta):
		_finish_garage_reveal()
	var moving: bool = not %CabinetOptions.reduced_motion
	if moving:
		state.time += delta
		state.road_z += 15.0 * delta / sqrt(1.0 + pow(Run.road_slope(state.road_z), 2))
		state.world_heading = atan(Run.road_slope(state.road_z))
		var progress := Run.Road.progress_at(state.road_z)
		state.lap = 1 + floori(progress)
		state.lap_progress = fmod(progress, 1.0)
	if moving or revealing:
		%Road.render_run(state, true)


func refresh(state: Run) -> void:
	state.guidance_enabled = %CabinetOptions.guidance_enabled
	%Guidance.sync(state.guidance_enabled)
	var locked: bool = revealing or not %CabinetOptions.is_coach_unlocked(preview_coach)
	# À l’accueil, seule la remise des clés quitte le poste de conduite.
	%Road.set_coach(preview_coach, locked, not revealing)
	var index := _coach_index(preview_coach)
	if not revealing:
		%Cockpit.set_coach(fleet[index], locked)
	%Coach.text = fleet[index].name
	var px := Pixel.font_size(30)
	while px > 15 and Pixel.font(700).get_string_size(%Coach.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 196:
		px -= 1
	Pixel.button_label(%Garage, %Coach)
	%Coach.add_theme_color_override("font_color", Pixel.INK)
	%Coach.add_theme_font_size_override("font_size", px)
	Pixel.button(%Garage, "gold" if revealing else "cream")
	%Garage.accessibility_name = "Bus, %s. Voir tous les bus" % %Coach.text
	%CoachIndex.text = "%02d / %d" % [index + 1, fleet.size()]
	update_action()
	%Road.render_run(state, true)


func _coach_index(id: String) -> int:
	return fleet.find_custom(func(spec: Dictionary): return spec.id == id)


func update_badge() -> void:
	var talent_points: int = %CabinetOptions.talent_points
	var badge: Label = %TalentBadge
	badge.visible = talent_points > 0
	badge.text = str(talent_points)
	var description := "Garage"
	if talent_points > 0:
		description += ", 1 point de talent disponible" if talent_points == 1 \
			else ", %d points de talent disponibles" % talent_points
	%WorkshopButton.accessibility_name = description
	%Cockpit.queue_redraw()


func _open_fleet() -> void:
	var current := _coach_index(%CabinetOptions.get_coach())
	var entry: Button = %HomeFleet.prepare(fleet, current, _coach_index(preview_coach),
		%CabinetOptions.is_coach_unlocked, lock_reason, %CabinetOptions.coach_styles)
	%Menu.set_panel(%HomeFleet, "Choix du bus", %Garage, entry)


func _choose_coach(index: int) -> void:
	if not %CabinetOptions.is_coach_unlocked(fleet[index].id):
		return
	%Menu.close_panel()
	_preview(index)


func _select_coach(offset: int) -> void:
	_preview(posmod(_coach_index(preview_coach) + offset, fleet.size()))


func _preview(index: int) -> void:
	if not %Menu.home or not %Menu.visible or revealing:
		return
	preview_coach = fleet[index].id
	if %CabinetOptions.is_coach_unlocked(preview_coach) and preview_coach != %CabinetOptions.get_coach():
		%CabinetOptions.set_coach(preview_coach)
	else:
		preview_changed.emit()


func lock_reason(id: String) -> String:
	var reward: Dictionary = COACH_REWARDS.get(id, {})
	return "Choisis un bus débloqué pour prendre le volant." if reward.is_empty() \
		else "Vaincs %s pour débloquer ce bus." % reward.opponent


func update_action() -> void:
	var primary: Button = %Primary
	var locked: bool = not %CabinetOptions.is_coach_unlocked(preview_coach)
	var reason := ""
	if revealing:
		reason = "%s est à toi !" % %Coach.text
	elif locked:
		reason = lock_reason(preview_coach)
	var had_focus := primary.has_focus()
	primary.disabled = locked or revealing
	%HangarTab.disabled = revealing
	primary.text = "Bus verrouillé" if locked else HOME_ACTION
	primary.tooltip_text = reason if locked else ""
	_update_checkpoints()
	for button: BaseButton in [%Guidance, %Previous, %Garage, %WorkshopButton, %Next]:
		button.disabled = revealing
	%CinematicButton.disabled = locked or revealing
	%CinematicButton.tooltip_text = reason if locked else "Observer le trajet du bus sélectionné"
	if %CinematicButton.disabled and %CinematicButton.has_focus():
		%Menu.focus_entry()
	%Summary.text = reason
	%Summary.visible = not reason.is_empty()
	if locked and had_focus:
		%Next.grab_focus()
	%Menu.layout.refresh()
	%Menu.update_focus_links()


func _next_coach_reveal() -> String:
	for coach: String in COACH_REWARDS:
		if %CabinetOptions.is_coach_reveal_pending(coach):
			return coach
	return ""


func cancel_reveal() -> void:
	if revealing:
		%Road.cancel_coach_unlock()
		revealing = false


func _finish_garage_reveal() -> void:
	var options := %CabinetOptions
	options.acknowledge_coach_reveal(preview_coach)
	var next_reveal := _next_coach_reveal()
	if not next_reveal.is_empty():
		preview_coach = next_reveal
		preview_changed.emit()
		%Road.start_coach_unlock(preview_coach)
		return
	revealing = false
	if options.get_coach() == preview_coach:
		preview_changed.emit()
	else:
		options.set_coach(preview_coach)
	if get_viewport().gui_get_focus_owner() == null:
		%Menu.focus_entry()

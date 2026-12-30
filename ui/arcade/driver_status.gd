extends RefCounted
## Priorité des indications d’un pilote, y compris les raccourcis propres à chaque mode.

const Run := preload("res://arcade/run.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const SpellShortcuts := preload("res://ui/spell_shortcuts.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const Captions := preload("res://ui/arcade/event_captions.gd")
const SPIN_NAMES := {
	Vector3.FORWARD: "Tonneau à droite", Vector3.BACK: "Tonneau à gauche",
	Vector3.LEFT: "Salto avant", Vector3.RIGHT: "Salto arrière",
	Vector3.DOWN: "360° à droite", Vector3.UP: "360° à gauche",
}
const BONUS_NAMES := {"shock_absorber": "Amortisseur", "ghost": "Fantôme"}


static func describe(state: Run, driving: bool, mode: String, gamepad: GamepadUI) -> String:
	if state.spin_axis != Vector3.ZERO:
		# Afficher le gain avec la figure, sans encombrer la file de notifications.
		var gain := " · +%d pts" % state.spin_points if state.spin_points else ""
		return SPIN_NAMES[state.spin_axis] + gain
	if not mode.is_empty():
		if state.phase == "respawning":
			return "Retour en cours…"
		if state.health <= 0.0:
			var partner: Run = state.teammate()
			return "Retour au prochain quai desservi" if partner.health > 0.0 else ""
	if state.can_rabbit_jump():
		var rabbit := state.epics.ultra_rabbit
		var command := "Pouvoir" if state.spell_queue.is_empty() else "Frein + pouvoir"
		return "Lapin · %s pour ressauter · %d s" % [command, ceili(rabbit.duration - rabbit.age)]
	if state.can_double_jump():
		return "Double saut · Rappuie sur le pouvoir"
	if state.can_spin:
		return "← → Tonneau · ↑ ↓ Salto · Drift 360°"
	var alien_transport := state.alien_transport_active()
	var status := _driving_hint(state, driving, mode, gamepad)
	if driving and state.phase == "driving" and state.spring_ready and not alien_transport:
		var spring: String = "SUPER ressort ×%d" % state.super_spring_charges if state.super_spring_charges else Captions.MESSAGES.spring
		status = spring if status.is_empty() else "%s · %s" % [status, spring]
	return status


static func _driving_hint(state: Run, driving: bool, mode: String, gamepad: GamepadUI) -> String:
	var alien_transport := state.alien_transport_active()
	var status := ""
	if driving and state.phase == "driving" and not alien_transport \
			and state.hypnosis_distance_remaining > 0.0:
		status = "Hypnose · %d m · Frein + pouvoir pour annuler" % ceili(state.hypnosis_distance_remaining)
	elif driving and state.route.toll_choice_available():
		if state.endless:
			var level := state.difficulty_percent
			status = "Péage · Gauche %d %% · Droite %d %%" % [maxi(10, level - Run.Toll.CHOICE_STEP),
				mini(100, level + Run.Toll.CHOICE_STEP)]
		else:
			status = "Péage · À droite pour viser les 100 %"
	elif driving and state.can_request_stop():
		var side := "gauche" if state.stop_side(state.road_lap()) < 0 else "droite"
		status = "Arrêt à %s · %s" % [side, _stop_prompt(state.player_index, mode, gamepad)]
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
	else:
		status = _active_effect(state)
	return status


static func stop_key(player: int, mode: String, gamepad: GamepadUI) -> String:
	if mode == CoopSession.KEYBOARD:
		return Keyboard.names("speed_down" if player == 0 else "speed_down_p2")[0]
	if mode == CoopSession.GAMEPADS or (gamepad and not gamepad.confirm_glyph().is_empty()):
		return "L2" if gamepad and gamepad.playstation_active() else "LT"
	return Keyboard.names("speed_down_p2")[0]


static func _stop_prompt(player: int, mode: String, gamepad: GamepadUI) -> String:
	var slow := Keyboard.names("speed_down")[0]
	var down := Keyboard.names("speed_down_p2")[0]
	var brake := Keyboard.names("brake")[0]
	match mode:
		CoopSession.KEYBOARD:
			if player == 0:
				return "%s ou %s" % [slow, brake]
			return "%s ou %s" % [down, Keyboard.names("brake_p2")[0]]
		CoopSession.GAMEPADS:
			return "LT / L2 ou X / □"
		CoopSession.HOST, CoopSession.JOIN:
			return "%s, %s, %s ou LT / L2" % [slow, down, brake]
	if gamepad and not gamepad.confirm_glyph().is_empty():
		return "L2 ou □" if gamepad.playstation_active() else "LT ou X"
	return "%s, %s ou %s" % [slow, down, brake]


static func _active_effect(state: Run) -> String:
	var status := ""
	if not state.epic.is_empty():
		status = "%s · %d s" % [SpellShortcuts.TITLES[state.epic.kind], ceili(state.epic.duration - state.epic.age)]
	elif not state.active_bonus.is_empty():
		status = "%s · %d m" % [BONUS_NAMES[state.active_bonus], ceili(state.bonus_remaining)]
		if state.rocket_remaining > 0.0:
			status = "Fusée · %d m · %s" % [ceili(state.rocket_remaining), status]
	elif state.rocket_remaining > 0:
		status = "Fusée · %d m" % ceili(state.rocket_remaining)
	elif state.cinematic_protection > 0.0 and state.phase == "driving":
		status = "Protection · %d m" % ceili(state.cinematic_protection)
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
	return status

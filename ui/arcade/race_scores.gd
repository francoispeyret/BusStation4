extends Node
## La démo conserve les scores de chaque pilote sur cet appareil.

const Run := preload("res://arcade/run.gd")
const CoopSession := preload("res://arcade/coop_session.gd")

var saved := false
var pending_players: Array[int] = []
var _summary := ""


func reset() -> void:
	saved = false
	%Initials.clear()


func leave_run() -> void:
	pending_players.clear()
	%Initials.placeholder_text = "ABC"
	%Initials.accessibility_name = "Tes trois initiales"


func prepare_coop(session: CoopSession) -> void:
	pending_players.assign(session.local_players())
	_prompt_coop_signature()


func _prompt_coop_signature() -> void:
	var player := pending_players[0] + 1
	%Initials.clear()
	%Initials.placeholder_text = "J%d" % player
	%Initials.accessibility_name = "Initiales du joueur %d" % player


func show_edit_hint(hint: String) -> void:
	if hint.is_empty():
		%Summary.text = _summary
	else:
		_summary = %Summary.text
		%Summary.text = hint


func sign(run: Run, session: CoopSession, solo_coach := "") -> void:
	var driver := session.race.players[pending_players[0]] if session else run
	var coach: String = session.players[pending_players[0]].coach if session else solo_coach
	if not %CabinetOptions.save_score(%Initials.text, driver.score, driver.distance,
			driver.peak_difficulty, driver.speedrun_ms, coach):
		%Initials.grab_focus()
		%Summary.text = "%d points · %s" % [driver.score, %CabinetOptions.feedback]
		return
	if session:
		pending_players.pop_front()
		if not pending_players.is_empty():
			_prompt_coop_signature()
			%Initials.grab_focus()
			return
	saved = true
	%Signing.hide()
	%Menu.open_scores(%CabinetOptions.feedback, %Primary)

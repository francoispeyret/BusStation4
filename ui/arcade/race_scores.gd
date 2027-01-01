extends Node
## Un score local par pilote. Seule une course solo éligible peut obtenir
## un ticket au départ puis être publiée après la signature.

const Run := preload("res://arcade/run.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const WorldScores := preload("res://online/world_scores.gd")

var saved := false
var resumed := false
var pending_players: Array[int] = []
var _world: WorldScores
var _summary := ""


func setup(world: WorldScores) -> void:
	_world = world
	add_child(_world)
	%CabinetOptions.setup_world(not _world.endpoint.is_empty(), %CabinetOptions.share_scores)
	%CabinetOptions.world_requested.connect(_world.fetch)
	%CabinetOptions.sharing_changed.connect(_world.set_sharing)
	_world.scores_received.connect(%CabinetOptions.show_world_scores)
	_world.sharing_status.connect(%CabinetOptions.show_sharing_status)
	_world.record_updated.connect(%CabinetOptions.refresh_visible_world)


func reset() -> void:
	_world.reset_run()
	saved = false
	resumed = false
	%Initials.clear()


func leave_run() -> void:
	_world.reset_run()
	pending_players.clear()
	%Initials.placeholder_text = "ABC"
	%Initials.accessibility_name = "Tes trois initiales"


func begin_solo(run: Run, coach: String, checkpoint := "") -> void:
	# Une reprise locale ne doit jamais demander de ticket de nouveau départ.
	if _can_share(run) and (not resumed or not checkpoint.is_empty()):
		_world.begin_run(%CabinetOptions.world_player_id(), coach, checkpoint)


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


func guidance_blocks(run: Run, session: CoopSession) -> bool:
	if session:
		return session.race.players.all(func(player: Run): return player.guidance_enabled)
	return run.guidance_enabled


func _can_share(run: Run) -> bool:
	return not run.guidance_enabled and %CabinetOptions.share_scores and not _world.endpoint.is_empty()


func sign(run: Run, session: CoopSession, career: bool, solo_coach := "") -> void:
	var driver := session.race.players[pending_players[0]] if session else run
	var coach: String = session.players[pending_players[0]].coach if session else solo_coach
	if not %CabinetOptions.save_score(%Initials.text, driver.score, driver.distance,
			driver.peak_difficulty, driver.speedrun_ms, coach, resumed):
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
	%Menu.open_scores(%CabinetOptions.feedback, %Primary, resumed)
	if guidance_blocks(run, session):
		%CabinetOptions.show_sharing_status("Guidage activé. Cette course reste au classement local.")
	elif career and run.finished and _can_share(run):
		_world.submit(%Initials.text, run.score, run.distance, run.time, run.peak_difficulty, run.speedrun_ms)

extends Node
## Réunit la simulation et les éléments de présentation à conserver dans une sauvegarde.

const Run := preload("res://arcade/run.gd")
const RunStore := preload("res://ui/run_store.gd")
const CoopSession := preload("res://arcade/coop_session.gd")

var slots := {}
var pending := false


func observe(state: Run, kind: String) -> void:
	# La coop annonce les événements des deux joueurs. Attendre la fin du pas
	# complet pour que les deux bus soient sortis de la scène de victoire.
	if state != state.world_driver():
		return
	if kind == "boss_outro_finished":
		pending = true
	elif kind == "lap" and state.lap > Run.GWEN_BOSS_LAP and state.lap % Run.BOSS_INTERVAL == 0:
		# Après Gwen, ne pas demander au joueur de provoquer Michu pour sauvegarder.
		pending = state.encounters.planned_for_lap(state.lap) == null


func save(store: RunStore, run: Run, coach: String, session: CoopSession, checkpoint: String) -> bool:
	var state := session.race.camera_run() if session else run
	var presentation := _snapshot(state, session != null)
	if session:
		return store.save_coop(session, presentation)
	return store.save(state, coach, presentation, checkpoint)


func _snapshot(state: Run, coop: bool) -> Dictionary:
	var notices: Array[Dictionary] = []
	for popup in %HUD.pickups:
		notices.append_array(popup.pending_notices())
	var presentation := {
		"notices": %Notice.snapshot(notices), "music": %Audio.boss_music_position(),
		"orders": %Audio.orders_position(), "motion": %Road._stage.motion_snapshot(),
	}
	if coop:
		presentation.partner_motion = %Road._partner_stage.motion_snapshot()
	else:
		presentation.combo = %Combo.snapshot()
	return presentation


func restore_presentation(state: Run, presentation: Dictionary, sound_state: Run = null) -> void:
	%Notice.restore(presentation.get("notices"))
	if state.phase == "boss_dialogue":
		%BossDialogue.restore(state.boss, presentation.get("dialogue"), %CabinetOptions.reduced_motion)
	%Road._stage.restore_motion(state, presentation.get("motion"))
	if sound_state != null:
		%Road._partner_stage.restore_motion(state.teammate(), presentation.get("partner_motion"))
	%Road.render_run(state)
	%Audio.restore_run(sound_state if sound_state != null else state,
		presentation.get("music"), presentation.get("orders"))

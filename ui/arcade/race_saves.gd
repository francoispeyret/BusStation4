extends Node
## Réunit la simulation et les éléments de présentation à conserver dans une sauvegarde.

const Run := preload("res://arcade/run.gd")
const RunStore := preload("res://ui/run_store.gd")
const CoopSession := preload("res://arcade/coop_session.gd")


func open_list(store: RunStore, mode: RunStore.Mode, coach_name: Callable) -> void:
	var coop := mode == RunStore.Mode.COOP
	var entries := store.list_runs(mode)
	for entry in entries:
		for player in entry.get("players", [entry]):
			player.coach = coach_name.call(player.coach)
	var first: Button = %RunSaves.prepare(entries, coop)
	%Menu.set_panel(%RunSaves, "Sauvegardes coop" if coop else "Sauvegardes solo",
		%LoadCoopRun if coop else %LoadRun, first)


func read(store: RunStore, id: String) -> Dictionary:
	var mode := RunStore.Mode.COOP if %Menu.panel_opener == %LoadCoopRun else RunStore.Mode.SOLO
	var restored := store.restore(id, mode)
	if restored.is_empty():
		%RunSaves.show_error("Impossible de charger cette course. La sauvegarde est absente, endommagée ou incompatible.")
	return restored


func save(store: RunStore, run: Run, coach: String, level_laps: int, session: CoopSession) -> void:
	%Menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%DebugPanel.hide()
	%Summary.text = "Sauvegarde en cours…"
	var state := session.race.camera_run() if session else run
	var presentation := _snapshot(state, session != null)
	var headless := DisplayServer.get_name() == "headless"
	var preview: Image
	if headless:
		await get_tree().process_frame
	else:
		preview = await _capture_run()
		await RenderingServer.frame_post_draw
	var written := false
	if headless or preview != null:
		written = store.save_coop(session, preview, presentation) if session != null else \
			store.save(run, coach, level_laps, preview, presentation)
	%Menu.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Summary.text = "Course sauvegardée." if written else "Sauvegarde impossible. Vérifie l’espace disponible."
	if session != null and %Primary.disabled:
		%Summary.text += "\nReconnecte les deux manettes pour reprendre."
	%SaveRun.grab_focus()


func _snapshot(state: Run, coop: bool) -> Dictionary:
	var pending: Array[Dictionary] = []
	for popup in %HUD.pickups:
		pending.append_array(popup.pending_notices())
	var presentation := {
		"notices": %Notice.snapshot(pending), "music": %Audio.boss_music_position(),
		"orders": %Audio.orders_position(), "motion": %Road._stage.motion_snapshot(),
		"dialogue": %BossDialogue.snapshot() if state.phase == "boss_dialogue" else {},
	}
	if coop:
		presentation.partner_motion = %Road._partner_stage.motion_snapshot()
	else:
		presentation.combo = %Combo.snapshot()
	return presentation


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

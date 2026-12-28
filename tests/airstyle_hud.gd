extends SceneTree
## Avec une fenêtre, ajouter -- /chemin/de/captures pour voir le compteur et la réception.

const Arcade := preload("res://arcade.tscn")
const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Session := preload("res://arcade/coop_session.gd")
const Store := preload("res://ui/cabinet_store.gd")
const FRAME := 1.0 / 60.0
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _capture(file: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(file + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture de " + file)


func _test() -> void:
	var temp := DirAccess.create_temp("bs4-airstyle")
	Store.new(temp.get_current_dir()).set_value("fullscreen", false)
	var game := Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	root.focus_exited.disconnect(game._on_focus_lost)
	game.set_physics_process(false)
	var run: Run = game.run
	var meter: Control = game.hud.airstyle
	var notice := game.get_node("%Notice")
	var audio_node := game.get_node("Audio")
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	audio_node.start_run(run.speed, false)
	game._enter_drive()
	_check(not meter.visible, "Le compteur reste caché sur la route")
	run.spring_ready = true
	run.jumps.take_off()
	notice.reset_notices()
	for i in 4:
		run.request_dodge(1)
		for frame in 29:
			run.world_heading = atan(Run.road_slope(run.road_z))
			run.step(FRAME, 0.0, false)
		game._refresh_hud(run, FRAME)
		_check(meter.visible and meter._label.text == "AIRSTYLE ×%d" % (i + 1), "Chaque figure terminée est comptée")
	var pulse: Vector2 = meter._label.scale
	meter.refresh(run, false)
	_check(pulse.x > 1.0 and pulse == meter._label.scale, "L’impulsion est figée en pause")
	meter.refresh(run, true)
	_check(meter._label.scale == Vector2.ONE and not notice.visible, "Aucune pulsation ni annonce avant la réception")
	game._render_drive_road(run)
	await _capture("airstyle-vol")
	for frame in 600:
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(FRAME, 0.0, false)
		if run.jump_height == 0.0:
			break
	game._render_drive_road(run)
	for frame in 14:
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(FRAME, 0.0, false)
	notice.advance(14 * FRAME)
	game._render_drive_road(run)
	game._refresh_hud(run, 14 * FRAME)
	_check(not meter.visible and not notice.visible, "Le nom du gain reste caché pendant la fumée")
	await _capture("airstyle-fumee")
	game._refresh_hud(run, 1.44 - 14 * FRAME)
	_check(not notice.visible, "Le nom du gain reste caché jusqu’à la levée du voile")
	game._refresh_hud(run, 0.02)
	notice.advance(0.10)
	game._refresh_hud(run, 0.10)
	_check(not meter.visible and notice._queue.size() == 1 and notice.text.begins_with("AIRSTYLE ×4"),
		"La réception remplace le compteur par une seule récompense")
	await _capture("airstyle-reception")
	for ranks in [{"airstyle_ultra": 1}, {"airstyle_small": 1}, {"airstyle_big": 1}, {"airstyle_small": 1, "airstyle_big": 1}]:
		var career := Run.new()
		career.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, ranks)
		career.spring_ready = true
		career.jumps.take_off()
		for count in [2, 3, 4, 5, 6, 8]:
			career.airstyle_count = count
			meter.refresh(career, true)
			var rank := int(count >= (2 if ranks.has("airstyle_small") else 3)) \
				+ int(count >= (3 if ranks.has("airstyle_big") else 4)) + int(count >= (5 if ranks.has("airstyle_ultra") else 6)) + int(count >= 8)
			_check(meter.visible and meter._accent == meter.PALETTE[rank],
				"Couleur du meilleur palier de carrière à %d figures" % count)
	meter.refresh(run, true)
	for rarity in Run.AIRSTYLE_REWARDS:
		var cue: String = "airstyle_" + rarity
		_check(cue in notice.COLORS and cue in audio_node._samples and audio_node._samples[cue].get_length() > 0.4,
			"Teinte et son de la rareté " + rarity)
		for kind in Run.AIRSTYLE_REWARDS[rarity]:
			_check(kind in game.SpellShortcuts.TITLES or kind in game.AIRSTYLE_EFFECTS, "Nom français du pouvoir " + kind)
	var race := Coop.new()
	race.start(42)
	game.coop.ensure_menu()
	var session: Session = game.coop.session
	session.restore_local(Session.KEYBOARD, game.coop.unlocked_coaches(), ["alpin", "lagon"], race)
	game._begin_coop_race()
	var hud := game.get_node("%CoopHUD")
	for player in race.players:
		player.spring_ready = true
		player.jumps.take_off()
	for tick in 125:
		var spins := Vector2i.ZERO
		if tick % 30 == 0 and tick < 120:
			spins = Vector2i(-1 if tick < 90 else 0, 1)
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO], 0, spins)
		notice.advance(FRAME)
	game._render_coop_race(FRAME)
	await process_frame
	_check(not meter.is_visible_in_tree() and hud._airstyle[0]._label.text == "AIRSTYLE ×3"
			and hud._airstyle[1]._label.text == "AIRSTYLE ×4"
			and not hud._airstyle[0].get_global_rect().intersects(hud._airstyle[1].get_global_rect()),
		"Chaque pilote conserve son compteur")
	await _capture("airstyle-coop")
	var second := race.players[1]
	second.airstyle_reward = "super_magnet"
	second.airstyle_rarity = "R"
	second.airstyle_pending.append(second.airstyle_reward)
	second.airstyle_figures = 5
	notice.reset_notices()
	second.scoring.record("airstyle")
	_check(not notice.visible, "J2 ne voit pas le nom avant la révélation")
	game._render_coop_race(1.60)
	_check(notice.text == "J2 · AIRSTYLE ×5 · Super aimant · Rare · En attente", "Annonce du pilote et de la file pleine")
	_check(notice.self_modulate.a == 0.0, "Le bandeau ne répète pas la légende de J2")
	audio_node.finish_run()
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not _failed:
		print("Compteurs AIRSTYLE, animations réduites, son et notifications de récompense vérifiés.")
	quit(1 if _failed else 0)

extends SceneTree
## Avec une fenêtre, ajouter -- <dossier> pour conserver les captures du HUD.

const Arcade := preload("res://arcade.tscn")
const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Session := preload("res://arcade/coop_session.gd")
const Store := preload("res://ui/cabinet_store.gd")
const PickupPopup := preload("res://ui/pickup_popup.gd")
const FRAME := 1.0 / 60.0
const RESOLUTIONS := [Vector2i(660, 384), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 720),
	Vector2i(2560, 1440), Vector2i(3840, 720), Vector2i(3840, 2160)]
var _failed := false
var _cues: Array[String] = []


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture de " + label)
	await process_frame


func _check_size(popup: PickupPopup, coop := false) -> void:
	var rect := root.get_stretch_transform() * popup.get_global_rect()
	var ratio := 0.8 * minf(root.size.x / 1280.0, root.size.y / 720.0)
	var margin := root.size.x - rect.end.x
	var side := 32.0 if coop else 73.0
	var bottom := 112.0 if coop else 141.0
	_check(absf(margin - side * ratio) < 1.0 and absf(root.size.y - rect.end.y - bottom * ratio) < 1.0,
		"Icône à droite, au-dessus du score en solo en %s" % root.size)
	var expected := minf(root.size.x / 8.0, root.size.y * 0.45) if coop else 150.0 * ratio
	_check(absf(rect.size.x - expected) < 0.5 and is_equal_approx(rect.size.x, rect.size.y),
		"Icône en %s · %s px, carré de %.2f px attendu" % [root.size, rect.size, expected])


func _check_reward_position(popup: PickupPopup, right := false, solo := false) -> void:
	var area := root.get_visible_rect()
	var ratio := PickupPopup.Pixel.fit(area.size)
	var rect := popup.get_global_rect()
	var margin := area.end.x - rect.end.x if right else rect.position.x
	var top := popup._figures.get_global_rect()
	var bottom := popup._title.get_global_rect()
	_check(absf(margin - 72.0 * ratio) < 1.0 and area.encloses(top) and area.encloses(bottom)
		and top.end.y <= rect.position.y and rect.end.y <= bottom.position.y
		and absf(area.end.y - bottom.end.y - (141.0 if solo else 112.0) * ratio) < 1.0,
		"Récompense et légendes au-dessus du compteur, sans chevauchement en %s" % root.size)


func _check_reveal(game, run: Run, popup: PickupPopup, unlocked: Array[String]) -> void:
	game._reset_run_ui()
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, null, {}, unlocked)
	game._enter_drive()
	_cues.clear()
	run.jumps.grant_airstyle(6)
	_check(run.airstyle_reward in Run.ULTRA_SPELLS, "Six figures au rejeu donnent un ULTRA de la démo")
	popup.enqueue("ticket")
	var effect := popup._reveal
	game._refresh_hud(run, 0.32)
	var resting := popup.position
	_check(effect.visible and not effect._burst.visible and resting.y < root.get_visible_rect().end.y
		and popup.get_global_rect().position.x > root.get_visible_rect().get_center().x,
		"La fumée précède l’éclat à droite, sans couvrir le bus")
	await _capture("airstyle-fumee")
	game._refresh_hud(run, 0.54)
	_check(effect._burst.visible and effect._burst.scale.x < 1.0 and not effect._burst.position.is_zero_approx(),
		"L’éclat tremble avant la fin de son expansion")
	game._refresh_hud(run, 0.04)
	_check(effect._burst.scale.is_equal_approx(Vector2.ONE), "Éclat à sa taille finale à 0,9 s")
	game._refresh_hud(run, 0.19)
	_check(not effect._burst.position.is_zero_approx() and effect.paint.get_shader_parameter("zoom") == 0.0,
		"Le pouvoir reste caché pendant les 0,2 s de tremblement")
	await _capture("airstyle-eclat")
	game._refresh_hud(run, 0.21)
	var zoom: float = effect.paint.get_shader_parameter("zoom")
	_check(effect._burst.position.is_zero_approx() and zoom > 0.0 and zoom < 1.0
		and effect.paint.get_shader_parameter("reveal") == 0.0 and not popup._title.visible,
		"Expansion de la silhouette noire avant l’annonce du pouvoir")
	await _capture("airstyle-silhouette")
	game._pause()
	game._physics_process(1.0)
	game._on_primary()
	_check(effect.paint.get_shader_parameter("zoom") == zoom and popup.position.is_equal_approx(resting),
		"La révélation reste en place pendant la pause")
	game._refresh_hud(run, 0.50)
	var glint: float = effect.paint.get_shader_parameter("glint")
	_check(effect.paint.get_shader_parameter("reveal") == 1.0 and glint > 0.0 and glint < 1.0,
		"Le reflet traverse le pouvoir dévoilé")
	await _capture("airstyle-reflet")
	game.get_node("%Notice").advance(0.30)
	game._refresh_hud(run, 0.30)
	_check(is_equal_approx(effect.paint.get_shader_parameter("glint"), 1.0), "Fin du reflet à 2,1 s")
	game._refresh_hud(run, 0.39)
	_check(popup.position.is_equal_approx(resting) and popup.modulate.a == 1.0 and _cues == ["airstyle_EPIC"],
		"Les 0,4 s de pose sont conservées même avec un ticket en attente")
	_check_reward_position(popup, true, true)
	await _capture("airstyle-pose")
	game._refresh_hud(run, 0.01)
	_check(not effect.visible and popup.material == null and popup.texture == PickupPopup.ICONS.ticket
		and _cues == ["airstyle_EPIC", "ticket"], "À 2,5 s le ticket retrouve le glissé ordinaire")


func _test() -> void:
	var temp := DirAccess.create_temp("bs4-pickup")
	Store.new(temp.get_current_dir()).set_value("fullscreen", false)
	var game := Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	root.focus_exited.disconnect(game._on_focus_lost)
	game.set_physics_process(false)
	var run: Run = game.run
	var popup: PickupPopup = game.get_node("%PickupPopup")
	var scored_cues: Array[bool] = []
	popup.appeared.connect(func(cue: String, scored: bool):
		_cues.append(cue)
		scored_cues.append(scored))
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	game.get_node("Audio").start_run(run.speed, false)
	game._enter_drive()
	for kind: String in Run.LOOT_WEIGHTS:
		run.spell_queue.clear()
		var previous := run.score
		run.contacts.encounter({"type": kind})
		_check(scored_cues.back() == (run.score > previous), "Seuls les gains remplacent le bip de " + kind)
		_check(popup.texture != null and popup.texture == PickupPopup.ICONS.get(kind), "Illustration de " + kind)
		popup.clear()
	_check(_cues.size() == Run.LOOT_WEIGHTS.size(), "Un seul signal par collecte, même à zéro point")
	run.jumps.grant_airstyle(6)
	game._refresh_hud(run, 0.5)
	_check(popup.texture == PickupPopup.ICONS.rocket and popup._reveal._accent == PickupPopup.Reveal.COLORS.R
		and _cues.back() == "airstyle_R", "Éclat rare quand les ULTRA sont verrouillés")
	popup.clear()
	for rarity: String in Run.AIRSTYLE_REWARDS:
		for kind: String in Run.AIRSTYLE_REWARDS[rarity]:
			_cues.clear()
			run.airstyle_rarity = rarity
			run.airstyle_figures = 6 if rarity == "EPIC" else 4
			run.airstyle_reward = kind
			run.scoring.record("airstyle")
			game._refresh_hud(run, 0.5)
			_check(popup.texture != null and popup.texture == PickupPopup.ICONS.get(kind)
				and popup._reveal.visible and popup._reveal._accent == PickupPopup.Reveal.COLORS[rarity]
				and _cues == ["airstyle_" + rarity], "Illustration, éclat et jingle de " + kind)
			popup.clear()
	var powers := Run.PowerUnlocks.new()
	for boss: String in Run.Career.BOSSES:
		powers.defeat(boss)
	var unlocked := powers.earned(100)
	await _check_reveal(game, run, popup, unlocked)
	game._reset_run_ui()
	_cues.clear()
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run.spawns.add_object(0.0, 0.1, "jump")
	run.step(FRAME, 0.0, false)
	game._render_drive_road(run)
	game._refresh_hud(run, 0.0)
	_check(popup.texture == PickupPopup.ICONS.jump and popup.position.x >= root.get_visible_rect().end.x - 0.01,
		"Le saut ramassé arrive entièrement depuis la droite")
	var y := popup.position.y
	game._refresh_hud(run, 0.025)
	_check(popup.position.x < root.get_visible_rect().end.x and popup.get_global_rect().end.x > root.get_visible_rect().end.x
		and is_equal_approx(popup.position.y, y),
		"L’icône franchit le bord droit horizontalement")
	await _capture("saut-entree")
	game._refresh_hud(run, 0.135)
	var peak := popup.position.x
	game._refresh_hud(run, 0.36)
	_check(peak < popup.position.x and is_equal_approx(popup.position.y, y), "Léger rebond horizontal à l’arrivée")
	_check_size(popup)
	if DisplayServer.get_name() != "headless":
		root.borderless = true
		root.position = Vector2i.ZERO
	for resolution in RESOLUTIONS:
		root.size = resolution
		await process_frame
		await process_frame
		game._refresh_hud(run, 0.0)
		_check(root.size == resolution, "Résolution de test " + str(resolution))
		_check_size(popup)
		_check(popup.get_global_rect().end.y <= game.get_node("%Combo").global_position.y, "Combo dégagé")
		await _capture("saut-%dx%d" % [resolution.x, resolution.y])
	root.size = Vector2i(1280, 720)
	await process_frame
	game._refresh_hud(run, 0.0)
	var resting := popup.position
	game._pause()
	game._physics_process(1.0)
	game._on_primary()
	_check(popup.position.is_equal_approx(resting) and _cues == ["jump"], "Reprise sans déplacement ni second son")
	game._refresh_hud(run, 0.40)
	_check(popup.position.x > resting.x and is_equal_approx(popup.position.y, resting.y)
		and popup.modulate.a > 0.0 and popup.modulate.a < 1.0, "La sortie en fondu repart vers la droite")
	game._refresh_hud(run, 0.2)
	run.store_spell("bike")
	run.store_spell("rocket")
	run.contacts.encounter({"type": "magnet"})
	run.release_spell()
	run.scoring.record("jump")
	_check(not popup.visible and popup.texture == null and _cues.size() == 1, "Ni refus, ni activation, ni tremplin")
	run.objects.clear()
	run.spawns.add_object(1.0, 3.0, "ticket")
	run.spawns.add_object(-1.0, 4.0, "bumper")
	run.magnet.attract("magnet")
	_check(popup.texture == PickupPopup.ICONS.ticket and _cues.back() == "ticket", "Premier bonus de l’aimant")
	game._refresh_hud(run, 0.5)
	_check(popup.texture == PickupPopup.ICONS.bumper and _cues == ["jump", "ticket", "bumper"] and scored_cues.back(),
		"Les bonus de l’aimant s’enchaînent sans se superposer")
	_check(popup.position.x >= root.get_visible_rect().end.x - 0.01, "Chaque ramassage entre depuis la droite")
	popup.advance(0.02, true)
	_check_size(popup)
	resting = popup.position
	popup.advance(0.9, true)
	_check(resting.is_equal_approx(popup.position) and popup.modulate.a < 1.0,
		"Les animations réduites conservent le fondu sans déplacement")
	popup.clear()
	run.boost = 2.0
	game._refresh_hud(run, 0.0)
	_check(popup.visible and popup.texture == PickupPopup.ICONS.boost, "Le turbo reste au-dessus du score")
	popup.enqueue("ticket")
	game._refresh_hud(run, 0.3)
	_check(popup.texture == PickupPopup.ICONS.ticket, "Un ramassage passe devant le turbo")
	game._refresh_hud(run, 0.8)
	_check(popup.texture == PickupPopup.ICONS.boost, "Le turbo revient tant qu’il est actif")
	run.boost = 0.0
	game._refresh_hud(run, 0.0)
	_check(not popup.visible, "L’icône disparaît à la fin du turbo")
	game.coop.ensure_menu()
	var race := Coop.new()
	race.start(42, false, unlocked)
	var session: Session = game.coop.session
	session.restore_local(Session.KEYBOARD, game.coop.unlocked_coaches(), ["alpin", "lagon"], race)
	game._begin_coop_race()
	_cues.clear()
	var partner: PickupPopup = game.get_node("%PartnerPickupPopup")
	partner.appeared.connect(func(cue: String, _scored: bool): _cues.append(cue))
	var player := race.players[1]
	player.contacts.encounter({"type": "snowflake"})
	race.players[0].jumps.grant_airstyle(4)
	game._render_coop_race(0.0)
	_check(partner.texture == PickupPopup.ICONS.snowflake and partner.position.x >= root.get_visible_rect().end.x - 0.01,
		"Le ramassage de J2 entre depuis la droite")
	game._render_coop_race(0.35)
	_check_size(partner, true)
	_check(popup.texture == PickupPopup.ICONS[race.players[0].airstyle_reward] and popup._reveal.visible
		and _cues == ["snowflake", "airstyle_" + race.players[0].airstyle_rarity],
		"Les gains des deux pilotes apparaissent ensemble, chacun avec son signal")
	await _capture("coop-flocon")
	popup.advance(0.1, true)
	resting = popup.position
	popup.advance(0.4, true)
	_check(resting.is_equal_approx(popup.position) and popup.visible and not popup._reveal.visible
		and popup.material == null, "Image fixe avec les animations réduites")
	partner.advance(0.57, false)
	_check(partner.position.x > root.get_visible_rect().end.x - partner.size.x and partner.modulate.a < 1.0,
		"La sortie de J2 repart vers la droite")
	game._reset_run_ui()
	race.players[0].jumps.grant_airstyle(6)
	player.jumps.grant_airstyle(8)
	for frame in 149:
		game._refresh_hud(race.players[0], FRAME)
	_check(race.players[0].airstyle_reward in Run.ULTRA_SPELLS and player.airstyle_reward in Run.ULTRA_SPELLS
		and popup.texture == PickupPopup.ICONS[race.players[0].airstyle_reward] and partner.texture == PickupPopup.ICONS[player.airstyle_reward]
		and popup._figures.text.begins_with("J1 · ") and partner._figures.text.begins_with("J2 · "),
		"Les deux récompenses restent affichées pendant les 149 premières images")
	for resolution in RESOLUTIONS:
		root.size = resolution
		await process_frame
		await process_frame
		game._render_coop_race(0.0)
		_check_reward_position(popup)
		_check_reward_position(partner, true)
		_check(popup.position.y == partner.position.y and not popup.get_global_rect().intersects(partner.get_global_rect()),
			"Récompenses symétriques en %s" % root.size)
		if resolution == Vector2i(1280, 720):
			await _capture("coop-airstyle")
	game._render_coop_race(FRAME)
	_check(not popup.visible and not partner.visible and popup.pending_notices().is_empty() and partner.pending_notices().is_empty(),
		"Fin des deux révélations au pas 150, soit 2,5 s à 60 Hz")
	player.jumps.grant_airstyle(4)
	game._render_coop_race(0.3)
	game._reset_run_ui()
	_check(not partner.visible and partner.texture == null and partner.pending_notices().is_empty(),
		"Aucune icône ni annonce à la course suivante")
	game.get_node("Audio").finish_run()
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not _failed:
		print("Ramassages et révélations AIRSTYLE vérifiés, y compris durée, pause, coop, son et animations réduites.")
	quit(1 if _failed else 0)

extends SceneTree
## Avec une fenêtre, ajouter -- <dossier> pour conserver les captures du HUD.

const Arcade := preload("res://arcade.tscn")
const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Session := preload("res://arcade/coop_session.gd")
const Store := preload("res://ui/cabinet_store.gd")
const PickupPopup := preload("res://ui/pickup_popup.gd")
const FRAME := 1.0 / 60.0
var _failed := false
var _sounds: Array[String] = []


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


func _check_size(popup: PickupPopup) -> void:
	var rect := root.get_stretch_transform() * popup.get_global_rect()
	var width := float(root.size.x)
	_check(absf(rect.get_center().x - width / 2.0) < 1.0, "Centrage en %s" % root.size)
	var expected := minf(minf(width / 6.0, root.size.y / 3.0), 400.0)
	_check(absf(rect.size.x - expected) < 0.5 and is_equal_approx(rect.size.x, rect.size.y),
		"Largeur en %s · %.2f px" % [root.size, rect.size.x])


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
	popup.appeared.connect(func(cue: String): _sounds.append(cue))
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	game.get_node("Audio").start_run(run.speed, false)
	game._enter_drive()
	for kind: String in Run.LOOT_WEIGHTS.keys() + ["hypnosis"]:
		run.spell_queue.clear()
		run._encounter({"type": kind})
		_check(popup.texture != null and popup.texture == PickupPopup.ICONS.get(kind), "Illustration de " + kind)
		popup.clear()
	_check(_sounds.size() == Run.LOOT_WEIGHTS.size() + 1, "Un seul son par collecte, même à zéro point")
	for kind: String in Run.EPIC_SPELLS:
		_sounds.clear()
		run.airstyle_rarity = "EPIC"
		run.airstyle_figures = 8 if kind == Run.EpicSpell.GIGA else 6
		run.airstyle_reward = kind
		run._event("airstyle")
		_check(popup.texture != null and popup.texture == PickupPopup.ICONS.get(kind)
			and _sounds == ["airstyle_EPIC"], "Illustration et jingle épique de " + kind)
		popup.clear()
	game._reset_run_ui()
	_sounds.clear()
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run._add_object(0.0, 0.1, "jump")
	run.step(FRAME, 0.0, false)
	game._render_drive_road(run)
	game._refresh_hud(run, 0.0)
	_check(popup.texture == PickupPopup.ICONS.jump and popup.position.y >= root.get_visible_rect().end.y,
		"Le saut ramassé arrive entièrement sous l’écran")
	game._refresh_hud(run, 0.26)
	var peak := popup.position.y
	game._refresh_hud(run, 0.11)
	var rebound := popup.position.y
	game._refresh_hud(run, 0.15)
	_check(peak < popup.position.y and rebound > popup.position.y, "Dépassement puis rebond amorti")
	_check_size(popup)
	if DisplayServer.get_name() != "headless":
		root.borderless = true
		root.position = Vector2i.ZERO
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 720),
			Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		root.size = resolution
		await process_frame
		await process_frame
		game._refresh_hud(run, 0.0)
		_check(root.size == resolution, "Résolution de test " + str(resolution))
		_check_size(popup)
		_check(popup.get_global_rect().end.y <= game.get_node("%Life").global_position.y, "Cœurs dégagés")
		await _capture("saut-%dx%d" % [resolution.x, resolution.y])
	root.size = Vector2i(1280, 720)
	await process_frame
	game._refresh_hud(run, 0.0)
	var resting := popup.position
	game._pause()
	game._physics_process(1.0)
	game._on_primary()
	_check(popup.position.is_equal_approx(resting) and _sounds == ["jump"], "Reprise sans déplacement ni second son")
	game._refresh_hud(run, 0.6)
	run.store_spell("bike")
	run.store_spell("rocket")
	run._encounter({"type": "magnet"})
	run.release_spell()
	run._event("jump")
	_check(not popup.visible and popup.texture == null and _sounds.size() == 1, "Ni refus, ni activation, ni tremplin")
	run.objects.clear()
	run._add_object(1.0, 3.0, "ticket")
	run._add_object(-1.0, 4.0, "bumper")
	run._attract_items("magnet")
	_check(popup.texture == PickupPopup.ICONS.ticket and _sounds.back() == "ticket", "Premier bonus de l’aimant")
	game._refresh_hud(run, 0.5)
	_check(popup.texture == PickupPopup.ICONS.bumper and _sounds == ["jump", "ticket", "bumper"],
		"Les bonus de l’aimant s’enchaînent sans se superposer")
	game._ensure_coop()
	var race := Coop.new()
	race.start(42)
	var session: Session = game._coop
	session.restore_local(Session.KEYBOARD, game._unlocked_coaches(), ["alpin", "lagon"], race)
	game._begin_coop_race()
	_sounds.clear()
	var player := race.players[1]
	player._encounter({"type": "mega_eagle"})
	race.players[0]._grant_airstyle(4)
	game._render_coop_race(0.15)
	_check(popup.texture == PickupPopup.ICONS.mega_eagle and _sounds == ["mega_eagle"], "J2 avant la récompense de J1")
	await _capture("coop-aigle")
	game._render_coop_race(0.35)
	_check(popup.texture == PickupPopup.ICONS[race.players[0].airstyle_reward]
		and _sounds == ["mega_eagle", "airstyle_" + race.players[0].airstyle_rarity], "Son de rareté à l’apparition")
	popup.advance(0.1, true, 92.0)
	resting = popup.position
	popup.advance(0.4, true, 92.0)
	_check(resting.is_equal_approx(popup.position) and popup.visible, "Image fixe avec les animations réduites")
	game._reset_run_ui()
	_check(not popup.visible and popup.texture == null, "Aucune icône à la course suivante")
	game.get_node("Audio").finish_run()
	game.queue_free()
	await create_timer(0.35).timeout
	if not _failed:
		print("Ramassages, rebond, dimensions, pause, coop, son et animations réduites vérifiés.")
	quit(1 if _failed else 0)

extends SceneTree
## Même partie avant et après le choix de l’hôte, y compris si l’invité a des trames en retard.

const Session := preload("res://arcade/coop_session.gd")
const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const STEP := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, label: String) -> bool:
	if not condition:
		failed = true
		push_error(label)
	return condition


func _test() -> void:
	_local(Session.KEYBOARD)
	_local(Session.GAMEPADS)
	for choice in ["continue", "results", "disconnect", "delayed"]:
		await _lan(choice)
		if failed:
			break
	if not failed:
		print("Finale coop · poursuite, bilan, rattrapage LAN, commandes, perte de focus et déconnexion")
	quit(1 if failed else 0)


func _session(events: Array) -> Session:
	var session := Session.new()
	root.add_child(session)
	session.cinematic = false
	session.finale_reached.connect(func(): events.append("choice"))
	session.race_continued.connect(func(): events.append("driving"))
	session.race_finished.connect(func(): events.append("results"))
	session.session_lost.connect(func(_reason): events.append("lost"))
	return session


func _ready_player(session: Session, player: int) -> void:
	session.confirm_coach(player)
	session.set_ready(player, true)


# Les deux machines rejoignent la même fin de combat. Les dernières trames,
# la décision et la reprise passent ensuite par la vraie boucle réseau.
func _approach_finale(session: Session) -> bool:
	var race := session.race
	var driver := race.camera_run()
	driver.spawns.clear_objects()
	driver.traffic.clear()
	driver.spawns._next_road_item_z = INF
	driver._traffic._next_spawn = INF
	driver.powers.defeat("nyc_taxi")
	driver.powers.defeat("snowplow")
	driver.route._difficulty_percent += Run.Toll.CHOICE_STEP
	for player in race.players:
		player.road_z = Run.Road.z_for_lap(Run.ALIEN_BOSS_LAP) - 0.1
		player.world_heading = atan(Run.road_slope(player.road_z))
	for tick in 300:
		race.step(0.1, NEUTRAL)
		if driver.phase == "boss_dialogue":
			race.continue_boss_dialogue()
			for hit in driver.boss.health:
				driver.boss._take_hit(driver, 0.0)
		if driver.phase == "boss_outro" and driver._phase_time >= driver.boss.outro_seconds - 0.2:
			return true
	return _check(false, "La scène de victoire de l’Alien est accessible aux deux bus")


func _local(mode: String) -> void:
	var events := []
	var local := _session(events)
	local.open(mode, ["alpin", "lagon"])
	local.set_pads_available(mode == Session.GAMEPADS)
	for player in 2:
		_ready_player(local, player)
	if not _check(not local.choose_finale(true), "Pas de poursuite avant l’arrivée") or not _approach_finale(local):
		return
	for frame in 20:
		local.tick(STEP, NEUTRAL)
	var race := local.race
	var first := race.players[0]
	var points := first.score
	var distance := first.distance
	_check(local.finished and local.finale_pending and events == ["choice"], "Le bilan attend le choix local")
	if mode == Session.GAMEPADS:
		local.set_pads_available(false)
	else:
		local.set_focused(false)
	_check(local.choose_finale(true) and not local.choose_finale(false), "Choix local unique")
	_check(local.race == race and race.players[0] == first and first.score == points and first.distance == distance
		and first.endless and local.can_save() and local.paused, "La même partie attend le retour du focus ou de la manette")
	local.set_focused(true)
	local.set_pads_available(mode == Session.GAMEPADS)
	local.request_action("resume")
	for frame in 60:
		local.tick(STEP, NEUTRAL)
	_check(first.distance > distance, "La reprise locale rend la conduite")
	local.request_action("pause")
	local.request_action("end")
	for frame in 310:
		local.tick(STEP, NEUTRAL)
	_check(local.finished and not local.finale_pending and events == ["choice", "driving", "results"],
		"Un seul bilan après la prolongation")
	local.close()
	local.queue_free()


func _lan(choice: String) -> void:
	var host_events := []
	var guest_events := []
	var host := _session(host_events)
	var guest := _session(guest_events)
	# Le salon de ce test utilise un port libre même si coop_lan tourne en parallèle.
	host.open(Session.KEYBOARD, ["alpin", "lagon"])
	host.mode = Session.HOST
	guest.open(Session.JOIN, [])
	if not _check(host.lan.host(0) == OK and guest.lan.join("127.0.0.1", host.lan.listening_port()) == OK,
			"Salon de finale sur boucle locale"):
		return
	if not await _until(func(): return guest.players.size() == 2, "Catalogue de l’hôte"):
		return
	_ready_player(host, 0)
	_ready_player(guest, 1)
	if not await _until(func(): return guest.race != null and host.race != null, "Départ des deux bus"):
		return
	for peer in [host, guest]:
		if not _approach_finale(peer):
			return
	var initial := host.race
	for frame in 20:
		host.tick(STEP, NEUTRAL.duplicate())
	if not _check(host.finale_pending and host_events == ["choice"], "L’hôte atteint le choix"):
		return
	if choice == "delayed":
		# L’hôte poursuit avant que l’invité ait reçu la dernière image du combat.
		_check(host.choose_finale(true), "Reprise immédiate de l’hôte")
		guest.tick(STEP, [Vector4.ZERO, Vector4(1, 0, 0, 0)], 2, Vector2i(0, 1))
	else:
		if not await _until(func(): return guest.finale_pending, "L’invité attend l’hôte", guest):
			return
		_check(guest_events == ["choice"] and not guest.choose_finale(true), "J2 ne décide pas pour l’hôte")
		if choice == "disconnect":
			host.close()
			await _until(func(): return guest.race == null, "Sortie de l’invité si l’hôte quitte")
			_check(guest_events == ["choice", "lost"] and not guest.finale_pending, "Attente annulée")
		else:
			guest.lan.send({"type": "action", "action": "results", "endless": false})
			guest.set_focused(false)
			if not await _until(func(): return not host._remote_focused, "J2 en arrière-plan"):
				return
			_check(host.finale_pending and host.choose_finale(choice == "continue"), "Décision réservée à l’hôte")
	if choice == "results":
		await _until(func(): return not guest.finale_pending, "Bilan transmis au client", guest)
		_check(host.finished and guest.finished and guest_events == ["choice", "results"]
			and host_events == guest_events, "Bilan sans redémarrage")
		guest.request_action("reselect")
		await _until(func(): return host.race == null and guest.race == null, "Retour aux deux catalogues", guest)
	elif choice != "disconnect":
		if not await _until(func(): return guest_events.size() == 2, "Reprise reçue", guest):
			return
		_check(initial == host.race and guest_events == ["choice", "driving"] and host_events == guest_events
			and not host.finished and not guest.finished, "Même session sur les deux postes")
		if choice == "continue":
			if not await _until(func(): return guest.paused and host.paused, "Pause commune si J2 a quitté la fenêtre", guest):
				return
			guest.set_focused(true)
			guest.request_action("resume")
			if not await _until(func(): return not host.paused and not guest.paused, "Reprise par J2", guest):
				return
		for frame in 60:
			host.tick(STEP, NEUTRAL.duplicate())
		host.request_action("pause")
		await _until(func(): return guest.paused, "Pause après la reprise", guest)
		_check(host.race.players[1].spell_queue == ["ultra_ram"] and not host.race.players[1].dodging
			and Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
			"Simulation identique, commandes antérieures au choix écartées")
	host.close()
	guest.close()
	host.queue_free()
	guest.queue_free()


func _until(condition: Callable, label: String, guest: Session = null) -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		if guest:
			guest.tick(STEP, NEUTRAL)
		await process_frame
	return _check(condition.call(), label)

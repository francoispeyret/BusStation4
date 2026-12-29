extends SceneTree

const Lan := preload("res://arcade/coop_lan.gd")
const Session := preload("res://arcade/coop_session.gd")
const Run := preload("res://arcade/run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const SpiderView := preload("res://view/spider_view.gd")
const STEP := 1.0 / 60.0

var _host_messages: Array[Dictionary] = []
var _guest_messages: Array[Dictionary] = []
var _host_disconnects := 0
var _extra_disconnects := 0


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var host := Lan.new()
	var guest := Lan.new()
	var extra := Lan.new()
	root.add_child(host)
	root.add_child(guest)
	root.add_child(extra)
	host.message_received.connect(_host_messages.append)
	guest.message_received.connect(_guest_messages.append)
	host.peer_lost.connect(func(_reason: String) -> void: _host_disconnects += 1)
	extra.peer_lost.connect(func(_reason: String) -> void: _extra_disconnects += 1)
	if not _check(host.host(0) == OK, "écoute sur un port libre"):
		return
	var port := host.listening_port()
	if not _check(port > 0 and guest.join(" 127.0.0.1 ", port) == OK, "connexion à l’hôte"):
		return
	if not _check(await _until(func() -> bool: return host.connected() and guest.connected()), "échange des versions"):
		return
	if not _check(extra.join("127.0.0.1", port) == OK, "tentative d’un troisième joueur"):
		return
	if not _check(await _until(func() -> bool: return _extra_disconnects == 1), "refus du troisième joueur"):
		return
	if not _check(host.connected() and guest.connected(), "les deux joueurs conservent leur connexion"):
		return

	var payload := "Équipage ".repeat(900)
	for i in range(24):
		if not _check(host.send({"type": "frame", "sequence": i, "packet": payload}), "envoi d’une trame"):
			return
	if not _check(guest.send({"type": "input", "axes": [-1.0, 0.125], "brake": true}), "commandes invité vers hôte"):
		return
	if not _check(await _until(func() -> bool: return _guest_messages.size() == 24 and _host_messages.size() == 1),
			"réception bidirectionnelle"):
		return
	for i in range(_guest_messages.size()):
		if not _check(_guest_messages[i]["sequence"] == i and _guest_messages[i]["packet"] == payload,
				"trames complètes et ordonnées"):
			return
	if not _check(_host_messages[0]["axes"] == [-1.0, 0.125] and _host_messages[0]["brake"], "commandes décodées"):
		return
	guest.close()
	if not _check(await _until(func() -> bool: return _host_disconnects == 1), "déconnexion signalée à l’hôte"):
		return
	if not _check(not host.connected() and host.listening_port() == port, "hôte de nouveau disponible"):
		return
	if not _check(guest.join("127.0.0.1", port) == OK, "reconnexion possible"):
		return
	if not _check(await _until(func() -> bool: return host.connected() and guest.connected()), "nouvelle partie connectée"):
		return
	host.close()
	guest.close()
	if await _test_session():
		print("Coop LAN vérifiée avec le guidage, les sorts épiques, le warp, AIRSTYLE, les boss, la pause, le rejeu et la reconnexion.")
		quit()


func _test_session() -> bool:
	var host := Session.new()
	var guest := Session.new()
	root.add_child(host)
	root.add_child(guest)
	host.cinematic = false
	var garage: Array[String] = ["alpin", "lagon", "ecolier", "nocturne", "imperiale"]
	var powers: Array[String] = ["snowflake", "ultra_ram"]
	var ranks := {"capacity": 2, "dodge": 5, "swap": 1, "direct": 1, "speed": 1}
	host.open(Session.HOST, garage, powers, ranks)
	guest.open(Session.JOIN, [], ["super_magnet"])
	guest.join("127.0.0.1")
	if not _check(await _until(func(): return guest.players.size() == 2), "réception du catalogue hôte"):
		return false
	if not _check(guest.unlocked == garage, "l’invité utilise les déblocages de l’hôte"):
		return false
	if not _check(not guest.players[0].guidance and not guest.players[1].guidance,
			"les deux pilotes commencent en conduite manuelle"):
		return false
	host.confirm_coach(0)
	host.set_ready(0, true)
	host.set_guidance(0, true)
	guest.set_guidance(1, true)
	if not _check(await _until(func(): return guest.players[0].guidance and guest.players[1].guidance),
			"chaque pilote peut activer le guidage, même après s’être déclaré prêt"):
		return false
	guest.set_guidance(1, false)
	guest.lan.send({"type": "guidance", "enabled": "oui"})
	guest.select_coach(1, "alpin")
	guest.select_coach(1, "belvedere")
	guest.confirm_coach(1)
	if not _check(await _until(func(): return guest.players[1].confirmed), "confirmation du choix invité"):
		return false
	if not _check(guest.players[1].coach == "lagon" and host.race == null,
			"le doublon, le bus verrouillé et le départ anticipé sont refusés"):
		return false
	host.set_guidance(1, true)
	if not _check(host.players == guest.players and host.players[0].ready and not host.players[1].guidance,
			"seul J2 peut modifier son guidage et les valeurs non booléennes sont ignorées"):
		return false
	guest.set_ready(1, true)
	if not _check(await _until(func(): return host.race != null and guest.race != null), "départ commun"):
		return false
	host.set_guidance(0, false)
	for peer: Session in [host, guest]:
		for pilot in peer.race.players:
			if not _check(pilot.cinematic_protection == 50.0, "Protection commune de départ sans cinématique"):
				return false
			if not _check(pilot.talent_ranks == ranks and not pilot.career, "Talents de l’hôte sans objectifs solo"):
				return false
		if not _check(peer.players[0].guidance and peer.race.players[0].guidance_enabled
				and not peer.race.players[1].guidance_enabled,
				"les deux postes conservent le guidage de J1 seul et le choix est figé au départ"):
			return false
	if not _check(guest.race.camera_run().powers.inherited == powers
			and Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
			"les premiers objets utilisent les pouvoirs de l’hôte sur les deux postes"):
		return false
	var contacts: Array[Array] = [[], []]
	for peer_index in 2:
		var peer := host if peer_index == 0 else guest
		var events := contacts[peer_index]
		peer.race.players[0].event_happened.connect(func(kind: String, _points: int) -> void:
			if kind.begins_with("coop_bus_"):
				events.append(kind))
	var neutral: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	for peer: Session in [host, guest]:
		peer.race.players[1].store_spell("magnet")
		peer.race.players[1].store_spell("jump")
	guest.request_action("swap", 1)
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.race.players[1].spell_queue == ["jump", "magnet"]), "Permutation LAN de J2"):
		return false
	for peer: Session in [host, guest]:
		peer.race.players[1].spells.clear()
	var controls: Array[Vector4] = [Vector4.ZERO, Vector4(-0.8, 0.0, -0.5, 1.0)]
	var advance: Array[Vector4] = [Vector4.ZERO, Vector4(0.0, 0.0, 0.6, 0.0)]
	for frame in 130:
		var input := controls if frame < 60 else advance if frame < 112 else neutral
		guest.tick(STEP, input)
		host.tick(STEP, neutral.duplicate())
		await process_frame
	guest.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return host.paused and guest.paused), "pause demandée par l’invité"):
		return false
	for player in 2:
		var a := host.race.players[player]
		var b := guest.race.players[player]
		if not _check(a.course_seed == b.course_seed and a.road_z == b.road_z and a.lane_x == b.lane_x
				and a.depth_offset == b.depth_offset and a.world_heading == b.world_heading
				and a.speed == b.speed and a.score == b.score and a.health == b.health,
				"état du joueur %d divergent : %s / %s" % [player + 1,
					[a.course_seed, a.road_z, a.lane_x, a.depth_offset, a.world_heading, a.speed, a.score, a.health],
					[b.course_seed, b.road_z, b.lane_x, b.depth_offset, b.world_heading, b.speed, b.score, b.health]]):
			return false
	if not _check(host.race.players[1].steer < 0.0 or host.race.players[1].lane_x < 0.0,
			"le braquage invité dirige le second bus"):
		return false
	if not _check(host.race.players[0].target_speed < 70.0
			and host.race.players[0].speed == host.race.players[1].speed, "la consigne invitée agit sur les deux bus"):
		return false
	var first := host.race.players[0]
	var second := host.race.players[1]
	if not _check(not contacts[0].is_empty() and contacts[0] == contacts[1]
			and first.health == 3.0 and second.health == 3.0,
			"les deux postes rejouent le contact de l’invité avec le bus hôte sans dégâts"):
		return false
	if not _check(first.depth_offset == 0.0 and second.depth_offset > 1.0 and second.road_z > first.road_z
			and is_equal_approx(first.course_z(), second.course_z()), "le placement invité conserve l’avancement commun"):
		return false
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		var collector := peer.race.players[1]
		collector.lane_x = collector.road_half_width / collector.LANE_WIDTH + 0.25
		collector.world_heading = atan(collector.road_slope(collector.road_z))
		collector.motion.update_wheel_contact()
		driver.speed = driver.target_speed
		driver._objects.clear()
		driver.spawns.add_object(collector.lane_x, collector.road_z - driver.road_z + 1.0, "snowflake")
		driver.spawns.add_object(2.0, 40.0, "cone")
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not host.paused and not guest.paused), "reprise partagée"):
		return false
	for frame in 12:
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return second.time == guest.race.players[1].time), "rattrapage des trames après le ramassage du flocon"):
		return false
	if not _check(second.spell_queue == ["snowflake"] and second.snowplow.is_empty()
			and guest.race.players[1].spell_queue == second.spell_queue and first.spell_queue.is_empty(),
			"le flocon est mis en réserve sur les deux postes et seulement pour J2"):
		return false
	guest.tick(STEP, neutral, 2)
	for frame in 36:
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return host.paused and guest.paused), "pause après le flocon"):
		return false
	if not _check(first.shoulder_contact == 0.0 and second.shoulder_contact > 0.0
			and is_equal_approx(first.speed, 0.70 * first.target_speed) and first.speed == second.speed
			and first.speed == guest.race.players[0].speed and second.speed == guest.race.players[1].speed,
			"le pneu invité sur l’accotement réduit de 30 % la vitesse commune sur les deux postes"):
		return false
	var sweep := host.race.players[1].snowplow
	if not _check(not sweep.is_empty() and not sweep.objects.is_empty() and sweep.objects[0].type == "cone"
			and sweep == guest.race.players[1].snowplow and host.race.players[0].snowplow.is_empty(),
			"le flocon de l’invité dégage les mêmes objets dans les deux simulations"):
		return false
	if not await _test_alien_ride(host, guest, neutral):
		return false
	if not await _test_tricks(host, guest, neutral):
		return false
	if not await _test_dodge(host, guest, neutral):
		return false
	if not await _test_magnet_jump(host, guest, neutral):
		return false
	if not await _test_spider_discharge(host, guest, neutral):
		return false
	if not await _test_michu_radar(host, guest, neutral):
		return false
	if not await _test_surfer_ball(host, guest, neutral):
		return false
	if not await _test_airstyle(host, guest, neutral):
		return false
	if not await _test_spell_burst(host, guest, neutral):
		return false
	if not await _test_epic(host, guest, neutral):
		return false
	host.request_action("end")
	for frame in 310:
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return host.finished and guest.finished), "les deux clients atteignent les résultats"):
		return false
	guest.request_action("reselect")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return host.race == null and guest.race == null), "rejouer rouvre les deux catalogues"):
		return false
	if not _check(not host.players[0].ready and not guest.players[1].ready, "les joueurs doivent se déclarer prêts à nouveau"):
		return false
	if not _check(host.players == guest.players and guest.players[0].guidance and not guest.players[1].guidance,
			"rejouer conserve le choix de guidage de chaque pilote"):
		return false
	guest.close()
	if not _check(await _until(func(): return not host.lan.connected()), "le salon reste disponible après le départ de l’invité"):
		return false
	host.close()
	host.queue_free()
	guest.queue_free()
	return true


func _test_alien_ride(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	var marker := Run.Road.z_for_lap(2)
	var pickups: Array[Array] = [[], []]
	for peer_index in 2:
		var peer := host if peer_index == 0 else guest
		var driver := peer.race.camera_run()
		var events := pickups[peer_index]
		for index in 2:
			var player := peer.race.players[index]
			player.depth_offset = 7.0 * index
			player.road_z = player._road_z_at_course(marker - 185.0)
			player.lane_x = -1.0 if index == 0 else 1.0
			player.world_heading = atan(Run.road_slope(player.road_z))
			player.snowplow.clear()
			player.spells.clear()
			player.motion.update_wheel_contact()
			player.event_happened.connect(func(kind: String, _points: int):
				if kind == "alien":
					events.append(index))
		driver._objects.clear()
		driver.traffic.clear()
		driver._traffic._next_spawn = INF
		driver.spawns._next_road_item_z = marker + 240.0
		var collector := peer.race.players[1]
		if not _check(driver.spawns.add_object(collector.lane_x, collector.road_z - driver.road_z + 1.0, "alien"),
				"placement du bonus OVNI sur la route"):
			return false
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour le transport OVNI"):
		return false

	var first := host.race.players[0]
	var second := host.race.players[1]
	for frame in 12:
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return second.time == guest.race.players[1].time), "rattrapage des trames après le ramassage de l’OVNI"):
		return false
	if not _check(second.spell_queue == ["alien"] and not second.alien_transport_active()
			and guest.race.players[1].spell_queue == second.spell_queue,
			"l’OVNI reste en réserve jusqu’à son activation"):
		return false
	guest.tick(STEP, neutral, 2)
	for frame in 75:
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return first.time == guest.race.players[0].time), "rattrapage des trames pendant l’aspiration"):
		return false
	if not _check(first.alien_ride.get("phase") == "lift" and second.alien_ride.get("phase") == "lift"
			and first.jump_height > 0.0 and first.jump_height == second.jump_height
			and first.jump_height == guest.race.players[0].jump_height
			and second.jump_height == guest.race.players[1].jump_height
			and first.road_z == guest.race.players[0].road_z and second.road_z == guest.race.players[1].road_z
			and first.road_z < second.road_z and pickups == [[1], [1]],
			"les deux postes aspirent les deux bus ensemble et créditent le bonus à J2"):
		return false

	for frame in 620:
		if not first.alien_transport_active():
			break
		host.tick(STEP, neutral.duplicate())
		guest.tick(STEP, neutral)
		await process_frame
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause après l’atterrissage de l’OVNI"):
		return false
	for index in 2:
		var a := host.race.players[index]
		var b := guest.race.players[index]
		if not _check(not a.alien_transport_active() and not b.alien_transport_active()
				and a.jump_height == 0.0 and b.jump_height == 0.0
				and a.depth_offset == 7.0 * index and a.depth_offset == b.depth_offset
				and is_equal_approx(a.course_z(), marker) and a.road_z == b.road_z
				and a.lane_x == b.lane_x and a.speed == b.speed and a.score == b.score,
				"les deux postes redéposent J%d au même emplacement et reprennent la conduite" % (index + 1)):
			return false
	return true


func _test_tricks(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		for player in peer.race.players:
			player.speed = Run.INITIAL_TARGET_SPEED
			player.jumps.take_off()
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour les figures"):
		return false
	guest.tick(STEP, [Vector4.ZERO, Vector4(0, 0, 1, 0)])
	if not _check(await _until(func(): return host._remote_input.z == 1.0), "impulsion avant de l’invité"):
		return false
	host.tick(STEP, [Vector4(-1, 0, 0, 0), Vector4.ZERO])
	guest.tick(STEP, neutral)
	if not _check(await _until(func(): return host._remote_input.z == 0.0), "relâchement de l’invité"):
		return false
	for frame in 12:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause en pleine figure"):
		return false
	for index in 2:
		var a := host.race.players[index]
		var b := guest.race.players[index]
		if not _check(a.spin_axis == [Vector3.BACK, Vector3.LEFT][index] and a.spin_axis == b.spin_axis
				and a.spin_angle > 0.0 and a.spin_angle == b.spin_angle and a.score == b.score,
				"tonneau de J1 et salto de J2 identiques sur les deux postes"):
			return false
		a.jumps.reset()
		b.jumps.reset()
	return true


func _test_dodge(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		# Tester le retour sur la voie centrale dans la ligne droite du deuxième tour.
		driver.set_route(["hills", driver.biome_for_lap(2)])
		driver._objects.clear()
		driver.spawns._next_road_item_z = INF
		for player in peer.race.players:
			# Les 7 m de décalage permettent aux deux bus de rejoindre la même voie.
			player.road_z = player._road_z_at_course(Run.Road.SECTION_METRES * 14.42)
			player.lane_x = -1.0 if player.player_index == 0 else 1.0
			player.world_heading = atan(Run.road_slope(player.road_z))
			player.motion.update_wheel_contact()
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour les esquives"):
		return false
	guest.tick(STEP, neutral, 0, Vector2i(0, -1))
	if not _check(await _until(func(): return host._remote_dodge == -1), "esquive invitée sans changement des axes"):
		return false
	host.tick(STEP, neutral.duplicate(), 0, Vector2i(1, 0))
	for frame in 24:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "rejeu des esquives avant la pause"):
		return false
	for index in 2:
		var a := host.race.players[index]
		var b := guest.race.players[index]
		if not _check(not a.dodging and not b.dodging and is_zero_approx(a.lane_x)
				and a.lane_x == b.lane_x and a.world_heading == b.world_heading,
				"une seule esquive de J%d sur les deux postes" % (index + 1)):
			return false
	return true


func _test_magnet_jump(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		var second := peer.race.players[1]
		driver._objects.clear()
		driver.traffic.clear()
		driver._traffic._next_spawn = INF
		for player in peer.race.players:
			player.spells.clear()
		second.store_spell("super_magnet")
		var z := second.road_z - driver.road_z + 3.0
		driver.spawns.add_object(-1, z, "double_jump")
		driver.spawns.add_object(1, z, "super_saw")
		driver.spawns.add_object(0, z, "barrier")
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour l’aimant de J2"):
		return false
	for cast in 3:
		guest.tick(STEP, neutral, 2)
		if not _check(await _until(func(): return not host._remote_spell_presses.pending.is_empty()), "activation de J2"):
			return false
		host.tick(STEP, neutral.duplicate(), 1 if cast == 1 else 0)
		for frame in 7:
			host.tick(STEP, neutral.duplicate())
		if not _check(await _until(func():
			guest.tick(STEP, neutral)
			return guest.race.players[1].time == host.race.players[1].time), "rejeu des pouvoirs"):
			return false
		if cast == 0:
			for peer: Session in [host, guest]:
				if not _check(peer.race.camera_run().objects.is_empty() and peer.race.players[0].spell_queue == ["super_saw"]
						and peer.race.players[1].spell_queue == ["double_jump"], "partage de l’aimant et suppression de l’obstacle"):
					return false
				var driver := peer.race.camera_run()
				driver.spawns.add_object(1, peer.race.players[1].road_z - driver.road_z + 4.0, "ticket")
		elif cast == 1:
			if not _check(host.race.camera_run().objects.is_empty() and guest.race.camera_run().objects.is_empty()
					and host.race.players[1].impacts == guest.race.players[1].impacts,
					"le SUPER aimant de J2 continue à aspirer les bonus pendant le double saut sur les deux postes"):
				return false
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause après la relance de J2"):
		return false
	var a := host.race.players[0].attack_spell
	var b := guest.race.players[0].attack_spell
	var jumper := host.race.players[1]
	var replay := guest.race.players[1]
	if not _check(a != null and b != null and a.twin != null and b.twin != null
			and a.position == b.position and a.twin.position == b.twin.position
			and jumper.spell_queue.is_empty() and jumper.spell_queue == replay.spell_queue
			and jumper.jump_height > 0.0 and jumper.jump_height == replay.jump_height,
			"les deux postes suivent les deux scies de J1 et la deuxième impulsion de J2"):
		return false
	for peer: Session in [host, guest]:
		for player in peer.race.players:
			player.jumps.reset()
			player.spells.clear()
	return true


func _test_spider_discharge(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	var host_driver := host.race.camera_run()
	var guest_driver := guest.race.camera_run()
	for driver in [host_driver, guest_driver]:
		driver.encounters.begin(Spider)
		driver.encounters.finish_intro()
		driver.continue_boss_dialogue()
		driver.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
		var boss := driver.boss as Spider
		boss.target_lane = driver.lane_x
		boss.charge_z = 0.35
		boss._charge_at = driver.time + STEP * 0.5
	var health := host_driver.health
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour la décharge de l’Araignée"):
		return false
	const BACKLOG := 24
	for frame in BACKLOG:
		host.tick(STEP, neutral.duplicate())
	if not _check(await _until(func(): return guest._incoming.size() == BACKLOG), "réception de la rafale de trames"):
		return false
	var camera := Camera3D.new()
	var view := SpiderView.new()
	root.add_child(camera)
	root.add_child(view)
	var render_guest := func(_delta: float): view.render_boss(guest_driver, guest_driver.boss, camera, false)
	guest.race_advanced.connect(render_guest)
	# Plusieurs pas de rattrapage peuvent précéder le dessin d’une seule image.
	while not guest._incoming.is_empty():
		guest.tick(STEP, neutral)
	guest.race_advanced.disconnect(render_guest)
	var beam_visible := view._beam.visible and view._beam_halo.visible
	var beam_expired := await _until(func():
		render_guest.call(0.0)
		return not view._beam.visible and not view._beam_halo.visible)
	view.free()
	camera.free()
	var host_boss := host_driver.boss as Spider
	var guest_boss := guest_driver.boss as Spider
	if not _check(host_driver.time == guest_driver.time and host_driver.health == health - 0.5
			and guest_driver.health == host_driver.health and guest_boss.explosions == host_boss.explosions,
			"les deux postes appliquent les mêmes dégâts et enregistrent la même décharge"):
		return false
	if not _check(beam_visible, "le rayon de la décharge reste visible sur l’image qui suit le rattrapage LAN"):
		return false
	if not _check(beam_expired, "le rayon disparaît à la fin de son animation"):
		return false
	host.request_action("pause")
	return _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause après la décharge de l’Araignée")


func _test_michu_radar(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		var second := peer.race.players[1]
		driver.encounters.begin(Run.Michu)
		driver.encounters.finish_intro()
		driver.continue_boss_dialogue()
		driver.speed = 40.0
		driver.spawns.add_object(second.lane_x, second.road_z - driver.road_z + 0.1, "radar",
			{"lane_count": 1, "speed_limit": 60})
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour le radar de Michu"):
		return false
	for frame in 24:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "rejeu du passage de J2 sous le radar"):
		return false
	var a := host.race.camera_run()
	var b := guest.race.camera_run()
	return _check(a.boss.health == a.boss.max_health - 1 and a.boss.health == b.boss.health
		and a.boss.invulnerability > 5.5 and a.boss.invulnerability == b.boss.invulnerability
		and a.objects == b.objects, "Michu perd un point et active le même bouclier sur les deux postes")


func _test_surfer_ball(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		var second := peer.race.players[1]
		driver.encounters.begin(Run.Surfer)
		driver.encounters.finish_intro()
		driver.continue_boss_dialogue()
		driver.speed = 0.0
		driver.target_speed = 0.0
		second.lane_x = -2.5
		driver.spawns.add_object(second.lane_x, second.road_z - driver.road_z + 0.1, Run.Surfer.BALL)
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour le duel de Brice"):
		return false
	host.tick(STEP, neutral.duplicate())
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.race.players[1].spell_queue == [Run.Surfer.BALL]), "ballon en réserve chez l’invité"):
		return false
	guest.tick(STEP, neutral, 2)
	if not _check(await _until(func(): return not host._remote_spell_presses.pending.is_empty()), "lancer demandé par l’invité"):
		return false
	const MID_FLIGHT := 24
	for frame in MID_FLIGHT:
		host.tick(STEP, neutral.duplicate())
	var a := host.race.players[1]
	var b := guest.race.players[1]
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return b.time == a.time), "rattrapage du tir de J2"):
		return false
	if not _check(a.spell_queue.is_empty() and b.spell_queue.is_empty()
			and a.boss.projectiles.size() == 1 and a.boss.projectiles == b.boss.projectiles,
			"les deux postes libèrent le socle dès le renvoi et partagent la trajectoire"):
		return false
	for frame in ceili(Run.Surfer.RETURN_SECONDS / STEP) + 2 - MID_FLIGHT:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "rejeu du lancer de J2"):
		return false
	if not _check(a.boss.health == a.boss.max_health - 1 and a.boss.health == b.boss.health
		and a.boss.last_hit_at == b.boss.last_hit_at and a.spell_queue.is_empty() and b.spell_queue.is_empty(),
		"Le ballon de J2 touche Brice au même instant sur les deux postes."):
		return false
	for peer: Session in [host, guest]:
		var driver := peer.race.camera_run()
		driver.boss.health = 1
		driver.boss._take_hit(driver, 0.0)
		peer.race.step(STEP, neutral)
		for frame in ceili(Run.Surfer.OUTRO_SECONDS / STEP) + 1:
			peer.race.step(STEP, neutral)
		driver.road_z = Run.Road.z_for_lap(41) + 50.0
		driver.route.update_lap()
		driver.objects.clear()
		var second := peer.race.players[1]
		second.road_z = second._road_z_at_course(driver.course_z())
		driver.spawns.add_loot(second.lane_x, second.road_z - driver.road_z + 0.1, [Run.Surfer.BALL])
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "retour sur la route après Brice"):
		return false
	host.tick(STEP, neutral.duplicate())
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return b.spell_queue == [Run.Surfer.BALL]), "ramassage du ballon après la victoire"):
		return false
	guest.tick(STEP, neutral, 2)
	if not _check(await _until(func(): return not host._remote_spell_presses.pending.is_empty()), "tir sur la route demandé par J2"):
		return false
	for frame in 55:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "rejeu du premier rebond"):
		return false
	return _check(a.boss == null and b.boss == null and a.attack_spell != null and b.attack_spell != null
		and a.attack_spell.position == b.attack_spell.position and a.attack_spell.progress == b.attack_spell.progress,
		"Les deux postes partagent la position du ballon après son premier rebond sur la route.")


func _test_airstyle(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	var rewards: Array[Array] = [[], []]
	for index in 2:
		var peer := host if index == 0 else guest
		var events := rewards[index]
		peer.race.start(78, false, peer.unlocked_powers) # J2 obtient un ULTRA à quatre figures.
		var driver := peer.race.camera_run()
		driver.spawns.clear_objects()
		driver.traffic.clear()
		driver.spawns._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		driver.spawns.add_object(peer.race.players[1].lane_x, 0.1, "warp")
		for player in peer.race.players:
			var pilot := player.player_index
			player.contacts.encounter({"type": "spring"})
			player.store_spell("jump")
			player.event_happened.connect(func(kind: String, _points: int):
				if kind == "airstyle":
					events.append(pilot))
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour AIRSTYLE"):
		return false
	var origin := Run.Road.metres_at_z(host.race.camera_run().course_z())
	host.tick(STEP, neutral.duplicate())
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return host.race.camera_run().time == guest.race.camera_run().time), "rejeu du warp de J2"):
		return false
	for player in host.race.players:
		if not _check(is_equal_approx(Run.Road.metres_at_z(player.course_z()) - origin - player.distance, 100.0)
				and player.road_z == guest.race.players[player.player_index].road_z,
				"les deux postes avancent chaque joueur de 100 m"):
			return false
	guest.tick(STEP, neutral, 2)
	if not _check(await _until(func(): return not host._remote_spell_presses.pending.is_empty()), "saut de J2"):
		return false
	host.tick(STEP, neutral.duplicate(), 1)
	# Trois 360° pour J1 et quatre pour J2 dans le même vol.
	for turn in 4:
		guest.tick(STEP, neutral, 0, Vector2i(0, 1))
		if not _check(await _until(func(): return host._remote_dodge == 1), "figure de J2"):
			return false
		host.tick(STEP, neutral.duplicate(), 0, Vector2i(-1 if turn < 3 else 0, 0))
		for frame in 29:
			host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause avant la réception"):
		return false
	for peer: Session in [host, guest]:
		for player in peer.race.players:
			if not _check(player.jump_height > 0.0 and player.airstyle_count == 3 + player.player_index
					and player.airstyle_reward.is_empty(), "les figures terminées restent en attente en vol"):
				return false
	if not _check(rewards == [[], []], "aucune récompense à la pause"):
		return false
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise du même saut"):
		return false
	# Rattraper chaque lot avant de remplir la file réseau de l’invité.
	for batch in 5:
		for frame in 90:
			host.tick(STEP, neutral.duplicate())
		if not _check(await _until(func():
			guest.tick(STEP, neutral)
			return host.race.camera_run().time == guest.race.camera_run().time), "rejeu de la descente"):
			return false
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause après la réception"):
		return false
	for index in 2:
		var player := host.race.players[index]
		var rarities := ["C", "U"] if index == 0 else ["EPIC"]
		if not _check(rewards[0].count(index) == 1 and rewards[1].count(index) == 1
				and player.jump_height == 0.0 and player.airstyle_count == 0 and player.airstyle_figures == 3 + index
				and not player.airstyle_reward.is_empty() and player.airstyle_rarity in rarities
				and (index == 0 or player.airstyle_reward in Run.ULTRA_SPELLS),
				"une seule récompense AIRSTYLE à l’atterrissage de J%d" % (index + 1)):
			return false
	return _check(Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
		"les deux postes rejouent les mêmes tirages, files de pouvoirs et effets automatiques")


func _test_spell_burst(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		peer.race.start(42)
		var driver := peer.race.camera_run()
		driver.spawns.clear_objects()
		driver.spawns._next_road_item_z = INF
		peer.race.players[1].contacts.encounter({"type": "hypnosis"})
		for kind in ["jump", "super_saw", "bike"]:
			peer.race.players[1].store_spell(kind)
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour les appuis rapides de J2"):
		return false
	guest.tick(STEP, [Vector4.ZERO, Vector4(0, 1, 0, 0)], 2)
	for press in 3:
		guest.tick(STEP, neutral, 2)
	if not _check(await _until(func(): return host._remote_spell_presses.pending.size() == 4),
			"quatre demandes de J2 reçues avant le prochain pas de l’hôte"):
		return false
	host.tick(STEP, neutral.duplicate())
	if not _check(host.race.players[1].hypnosis_distance_remaining == 0.0
			and host.race.players[1].spell_queue.size() == 3, "seul le premier appui inclut le frein"):
		return false
	for remaining in [2, 1, 0]:
		host.tick(STEP, neutral.duplicate())
		if not _check(host.race.players[1].spell_queue.size() == remaining, "un appui rejoué par pas de l’hôte"):
			return false
	host.request_action("pause")
	return _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused) and host.race.players[1].jump_height > 0.0
		and host.race.players[1].attack_spells.size() == 2 and Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
		"le saut et les deux tirs en vol de J2 donnent le même résultat sur les deux postes")


func _test_epic(host: Session, guest: Session, neutral: Array[Vector4]) -> bool:
	for peer: Session in [host, guest]:
		peer.race.start(42)
		var driver := peer.race.camera_run()
		driver.spawns.clear_objects()
		driver.traffic.clear()
		driver.spawns._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		driver.spawns.add_object(0.0, 25.0, "barrier")
		driver._traffic.add_vehicle("car", -1, 0.0, 45.0)
		driver.store_spell("ultra_cat")
		driver.store_spell("mega_hen")
		peer.race.players[1].store_spell("ultra_moth")
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour les sorts épiques"):
		return false
	guest.tick(STEP, neutral, 2)
	if not _check(await _until(func(): return not host._remote_spell_presses.pending.is_empty()), "invocation du sphynx par J2"):
		return false
	host.tick(STEP, neutral.duplicate(), 1)
	for frame in 26:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause des deux invocations"):
		return false
	var world := host.race.camera_run()
	if not _check(world.objects.is_empty() and world.traffic.is_empty() and not world.epic.shots.is_empty()
		and "ultra_moth" in host.race.players[1].epics
		and Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
		"Le chat et le sphynx effacent les mêmes cibles sur les deux postes"):
		return false
	host.request_action("resume")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return not guest.paused), "reprise pour la MÉGA poule"):
		return false
	host.tick(STEP, neutral.duplicate(), 1)
	for frame in 38:
		host.tick(STEP, neutral.duplicate())
	host.request_action("pause")
	if not _check(await _until(func():
		guest.tick(STEP, neutral)
		return guest.paused), "pause en plein lancer"):
		return false
	return _check(world.objects.size() == 2 and world.objects[1].has("flight")
		and Snapshot.encode_coop(host.race) == Snapshot.encode_coop(guest.race),
		"Mêmes voies et mêmes récompenses pour l’œuf au sol et l’œuf en vol")


func _until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


func _check(condition: bool, label: String) -> bool:
	if not condition:
		push_error("Coop LAN : " + label)
		quit(1)
	return condition

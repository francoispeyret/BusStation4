extends SceneTree
## Les textes dépendent de l’état du pilote et doivent rester testables sans scène 3D.

const Run := preload("res://arcade/run.gd")
const Captions := preload("res://ui/arcade/event_captions.gd")
const RunEvents := preload("res://ui/arcade/run_events.gd")
const Status := preload("res://ui/arcade/driver_status.gd")

var _failed := false


func _initialize() -> void:
	var run := Run.new()
	run.start(42)
	_damage_messages(run)
	_pickup_messages(run)
	_priority(run)
	_coop_events()
	if not _failed:
		print("Notifications de dégâts, gains et priorité des indications vérifiées.")
	quit(1 if _failed else 0)


func _expect(actual: String, expected: String) -> void:
	if actual != expected:
		_failed = true
		push_error("Attendu « %s », reçu « %s »" % [expected, actual])


func _damage_messages(run: Run) -> void:
	run.last_damage_to_hearts = 0.25
	_expect(Captions.describe(run, "road_hazard_hit", -25), "Obstacle percuté · −¼ cœur · −25 pts")
	run.last_damage_to_bumper = 0.25
	_expect(Captions.describe(run, "car_hit", 0), "Accrochage · Pare-choc touché · −¼ cœur")
	run.last_damage_to_hearts = 0.0
	_expect(Captions.describe(run, "car_hit", 0), "Accrochage · Pare-choc touché")
	run.rocket_grace = 0.5
	_expect(Captions.describe(run, "car_hit", 0), "Accrochage · Cœurs protégés")
	run.rocket_grace = 0.0


func _pickup_messages(run: Run) -> void:
	_expect(Captions.describe(run, "dodge", 100), "")
	_expect(Captions.describe(run, "boost", 100), "Turbo · +100 pts")
	_expect(Captions.describe(run, "boss_surfer_ball_unlocked", 0), "")
	_expect(Captions.describe(run, "snowflake", 0), "Flocon en réserve")
	_expect(Captions.describe(run, "alien", 0), "OVNI en réserve")
	_expect(Captions.describe(run, "rocket", 0), "Fusée en réserve")
	_expect(Captions.describe(run, "ultra_ram", 0), "ULTRA moutmout en réserve")
	_expect(Captions.describe(run, "spell_ultra_rabbit", 0), "ULTRA lapin · Sauts illimités !")
	_expect(Captions.describe(run, "spell_ultra_fennec", 0), "ULTRA fennec · Tempête de sable")
	var rewards := PackedStringArray(["Le Tramway des Lilas débloqué"])
	_expect(Captions.describe(run, "boss_defeated", 500, rewards),
		"Boss vaincu ! · Le Tramway des Lilas débloqué · +500 pts")
	run.airstyle_figures = 4
	run.airstyle_rarity = "R"
	run.airstyle_reward = "rocket"
	_expect(Captions.airstyle(run), "AIRSTYLE ×4 · Fusée · Rare")
	run.airstyle_pending.append("rocket")
	_expect(Captions.airstyle(run), "AIRSTYLE ×4 · Fusée · Rare · En attente")
	run.lap = Run.Toll.LAP_INTERVAL
	_expect(Captions.describe(run, "lap", 0), "Péage · 100 % à droite en finale")
	run.lap = Run.ALIEN_BOSS_LAP
	run.route._difficulty_percent = 100
	_expect(Captions.describe(run, "lap", 0), "Dernier duel · 100 %")


func _priority(run: Run) -> void:
	run.spring_ready = true
	run.boost = 1.0
	_expect(Status.describe(run, true, "", null), "Turbo · Ressort prêt")
	_expect(Status.describe(run, false, "", null), "Turbo")
	run.slip = 1.0
	_expect(Status.describe(run, true, "", null), "Glissade · Ressort prêt")
	run.spin_axis = Vector3.LEFT
	run.spin_points = 50
	_expect(Status.describe(run, true, "", null), "Salto avant · +50 pts")


func _coop_events() -> void:
	var events := RunEvents.new()
	_expect(events.coop_prefix("boss_defeated", 0), "")
	_expect(events.coop_prefix("toll_left", 1), "")
	_expect(events.coop_prefix("blockade_balloon", 1), "")
	_expect(events.coop_prefix("blockade_jump", 0), "")
	_expect(events.coop_prefix("boss_player_hit", 0), "J1 · ")
	_expect(events.coop_prefix("boost", 1), "J2 · ")
	if not events.accept_coop_event("boss_defeated") or events.accept_coop_event("boss_defeated"):
		_failed = true
		push_error("La victoire commune doit être annoncée une seule fois.")
	for player in 2:
		if not events.accept_coop_event("boss_player_hit"):
			_failed = true
			push_error("Impact personnel manquant pour le pilote %d." % (player + 1))
	events.finish_coop_frame()
	if not events.accept_coop_event("boss_defeated"):
		_failed = true
		push_error("La déduplication ne doit pas masquer les événements de la prochaine image.")
	events.free()

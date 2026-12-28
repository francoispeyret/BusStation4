extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Michu := preload("res://arcade/bosses/michu.gd")
const STEP := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false
var _run := Run.new()
var _events: Array[String] = []
var _strikes: Array[float] = []


func _initialize() -> void:
	_run.event_happened.connect(func(kind: String, _points: int):
		_events.append(kind)
		if kind == "michu_strike":
			_strikes.append(_run.time))
	_test_road()
	_test_jet_and_stops()
	_test_dodge()
	_test_thresholds()
	_test_coop()
	if not _failed:
		print("Sergeant Michu vérifié en solo et en coop, du dérapage d’arrivée à l’explosion.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _drive(seconds: float) -> void:
	for frame in ceili(seconds / STEP):
		_run.step(STEP, 0.0, false)


func _begin() -> Michu:
	_events.clear()
	_strikes.clear()
	_run.start(45)
	_run.encounters.begin(Michu)
	var boss := _run.boss as Michu
	_check(boss.z > 210.0 and boss.yaw == PI and _run.biome == "city", "Le camion arrive de face en ville.")
	_drive(Michu.ENTRANCE_SECONDS + STEP)
	_check(_run.phase == "boss_dialogue" and is_zero_approx(boss.yaw) and _events.count("boss_drift") == 1
		and is_equal_approx(boss.z, Michu.FOLLOW_DISTANCE), "Le camion termine son dérapage devant le bus.")
	_run.continue_boss_dialogue()
	# Tester les dégâts à l’arrêt après la zone de protection.
	_run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	_run.target_speed = 0.0
	return boss


func _test_road() -> void:
	var boss := _begin()
	_run.road_z += 1100.0
	boss.fill_road(_run)
	var counts := {}
	for item in _run.objects:
		counts[item.type] = counts.get(item.type, 0) + 1
		if item.type == "radar":
			_check(item.lane_count == 1 and item.speed_limit in Run.RADAR_LIMITS and int(item.lane) in _run.lanes,
				"Chaque radar couvre une voie et indique une limitation valide.")
	_check(counts.get("radar", 0) >= 20 and counts.get("shield", 0) in [1, 2]
		and counts.has_all(["boost", "ramp", Run.OIL_SPILL]) and counts.size() == 5,
		"Radars fréquents, sauts, turbos, huile et un ou deux boucliers.")
	_check(boss.attack_spell_targets(_run, "gwen_eagle").is_empty()
		and not boss.receive_attack_spell(_run, _run, "gwen_saw", 0) and boss.health == 6,
		"Seuls les radars permettent de blesser Michu.")


func _test_jet_and_stops() -> void:
	var boss := _begin()
	_drive(1.5)
	_check(boss.attack == "jet" and boss.attack_warning > 0.0 and _run.health == Run.MAX_HEALTH,
		"Le jet est annoncé avant les dégâts.")
	_drive(2.7)
	_check(_events.count("michu_jet_hit") == 1 and _run.health == Run.MAX_HEALTH - 0.25,
		"Un seul quart de cœur est perdu par balayage.")
	_drive(2.35)
	var signs := boss.projectiles
	_check(boss.attack == "stops" and signs.size() == 3 and signs[0].lane != signs[1].lane
		and signs[0].lane + signs[2].lane == 2 * signs[1].lane and signs[0].z > signs[1].z
		and is_equal_approx(signs[0].z + signs[2].z, 2.0 * signs[1].z), "Trois panneaux volent en diagonale.")
	_drive(2.35)
	_check(signs.is_empty() and _events.count("michu_stop_hit") == 1 and _run.health == Run.MAX_HEALTH - 0.5,
		"Le panneau central inflige un quart de cœur puis disparaît.")


func _test_dodge() -> void:
	var boss := _begin()
	boss._next_attack = "stops"
	_drive(2.55)
	if boss.projectiles.size() != 3:
		_check(false, "La volée est en cours.")
		return
	# Changer de voie juste après le passage du premier panneau.
	_run.target_speed = 45.0
	_run.speed = 45.0
	_run.request_dodge(signi(boss.projectiles[2].lane))
	_drive(1.9)
	_check(boss.projectiles.is_empty() and _run.health == Run.MAX_HEALTH,
		"Une esquive d’une voie permet d’éviter toute la diagonale.")


func _test_thresholds() -> void:
	var boss := _begin()
	for lost in boss.max_health:
		boss.pass_limiter(_run)
		_check(boss.health == boss.max_health - lost - 1, "Chaque passage valide enlève un point.")
		if not boss.active:
			break
		_drive(Michu.SHIELD_SECONDS - STEP)
		boss.pass_limiter(_run)
		_check(boss.health == boss.max_health - lost - 1 and boss.invulnerability > 0.0,
			"Michu reste invulnérable six secondes.")
		_drive(2.0 * STEP)
		_check(boss.invulnerability == 0.0, "Le bouclier de Michu s’éteint.")
		if lost == 0:
			_check(not _events.has("michu_grenade_started") and not _events.has("michu_baton_started"),
				"Aucune attaque lourde avant le deuxième impact.")
		elif lost == 1:
			_check(_events.count("michu_blast_hit") == 1 and _events.count("michu_explosion") == 1
				and not _events.has("michu_baton_started") and _run.health == Run.MAX_HEALTH - 1.0,
				"La première grenade retire un demi-cœur après la perte du deuxième point.")
			_run.shield_active = true
		elif lost == 2:
			_check(_strikes.size() == 3 and _events.count("michu_baton_hit") == 2 and not _run.shield_active
				and absf(_strikes[2] - _strikes[0] - 2.0) <= STEP and boss.attack != "baton",
				"Trois coups en trois secondes, dont un absorbé par le bouclier du bus.")
		if lost >= 2:
			_run.health = Run.MAX_HEALTH
	_check(not boss.active and boss.attack.is_empty() and boss.projectiles.is_empty(),
		"La victoire interrompt les attaques.")
	_drive(Michu.OUTRO_SECONDS + 0.1)
	_check(_events.count("michu_boss_explosion") == 1 and _events.count("boss_drift") == 2
		and _run.boss == null and _run.phase == "driving", "Le fourgon dérape, explose et libère la route.")


func _test_coop() -> void:
	var coop := Coop.new()
	coop.start(45)
	var driver := coop.players[0]
	var other := coop.players[1]
	driver.encounters.begin(Michu)
	for frame in ceili(Michu.ENTRANCE_SECONDS / STEP) + 1:
		coop.step(STEP, IDLE)
	coop.continue_boss_dialogue()
	for player in coop.players:
		player.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	driver.target_speed = 0.0
	other.depth_offset = Run.MAX_DEPTH_OFFSET
	other.road_z = other._road_z_at_course(driver.course_z())
	other.lane_x = driver.lane_x
	var boss := driver.boss as Michu
	boss._next_attack = "grenade"
	for frame in 100:
		coop.step(STEP, IDLE)
	_check(boss.attack_warning > 0.0 and absf(driver.boss_relative_z(boss.target_z)) < 2.0
		and absf(other.boss_relative_z(boss.target_z)) > 8.0, "La grenade vise la profondeur du premier bus.")
	for frame in 135:
		coop.step(STEP, IDLE)
	_check(driver.health == Run.MAX_HEALTH - 0.5 and other.health == Run.MAX_HEALTH,
		"À voie identique, la profondeur permet d’éviter la déflagration.")
	for frame in 150:
		coop.step(STEP, IDLE)
	var absolute_z := driver.road_z + boss.target_z
	_check(boss.attack == "jet" and absf(other.boss_relative_z(boss.target_z)) < 2.0,
		"Le jet suivant vise le second bus.")
	other._take_shared_road(driver)
	_check(is_equal_approx(absolute_z, other.road_z + boss.target_z),
		"La zone annoncée reste en place au changement de pilote du monde.")

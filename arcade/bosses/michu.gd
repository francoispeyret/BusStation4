extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const ID := "michu"
const BIOME := "city"
const INSTRUCTION := "Franchis le radar sous la limite"
const FOLLOW_DISTANCE := 32.0
const ENTRANCE_SECONDS := 4.8
const DRIFT_AT := 2.8
const SKID_AT := 1.5
const ROLL_AT := 2.3
const EXPLODE_AT := 3.8
const OUTRO_SECONDS := 5.0
const SHIELD_SECONDS := 6.0
const RADAR_GAP := 58.0
const SUPPLIES := ["ramp", "boost", "oil_spill"]
const JET_WARNING := 0.85
const JET_SECONDS := 2.0
const JET_HEIGHT := 1.1
const JET_RADIUS := 0.48
const JET_HALF_DEPTH := 1.1
const GRENADE_SECONDS := 2.5
const GRENADE_HALF_DEPTH := 4.0
const BLAST_SECONDS := 0.65
const STOP_HEIGHT := 1.3
const STOP_RADIUS := 0.82
const STOP_LAUNCH_Z := 6.5
const STOP_SPACING := 9.0
const BATON_OPEN := 0.6
const STRIKE_AT := 0.75
const STRIKE_COUNT := 3
const STRIKE_HALF_WIDTH := 1.25
const STRIKE_HALF_DEPTH := 2.0

var yaw := PI
var exploded := false
var attack := ""
var attack_elapsed := 0.0
var target_z := 0.0
var strike_index := 0
var strike_progress := 0.0

var _road_rng := RandomNumberGenerator.new()
var _attack_rng := RandomNumberGenerator.new()
var _next_radar_z := 0.0
var _radar_index := 0
var _second_shield := false
var _follow_distance := FOLLOW_DISTANCE
var _next_attack := "jet"
var _next_attack_at := INF
var _aim_depth := 0.0
var _jet_from := 0.0
var _jet_to := 0.0
var _jet_hits: Dictionary[int, bool] = {}
var _blast_z := 0.0
var _outro_start_z := 0.0


func _init() -> void:
	id = ID
	title = "Sergeant Michu"
	speaker = title
	dialogue = "Ceci est un contrôle de police !\n\nJe vais vous demander d’arrêter le véhicule !\n\nToute opposition sera réprimandée dans le respect des institutions !"
	biome = BIOME
	instruction = INSTRUCTION
	max_health = 6
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS


func begin(run) -> void:
	super.begin(run)
	_road_rng.seed = run.course_seed ^ 0x3852a1c7
	_attack_rng.seed = run.course_seed ^ 0x759d368a
	_second_shield = _road_rng.randf() < 0.5
	if run.teammate() != null:
		_follow_distance += run.MAX_DEPTH_OFFSET
	z = _follow_distance + run.course_z() - run.road_z + 225.0


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	if previous < DRIFT_AT and elapsed >= DRIFT_AT:
		run.scoring.record("boss_drift")
	var drift := smoothstep(DRIFT_AT, ENTRANCE_SECONDS, elapsed)
	var approach := minf(elapsed / DRIFT_AT, 1.0)
	z = _follow_distance + run.course_z() - run.road_z + 210.0 * (1.0 - approach) + 15.0 * (1.0 - drift)
	lane = -0.46 * sin(PI * drift)
	yaw = PI * (1.0 - drift) - 0.28 * sin(PI * drift * drift)


func begin_combat(run) -> void:
	_next_radar_z = run.road_z + 52.0
	_next_attack_at = run.time + 1.15


func fill_road(run) -> void:
	if run.phase != "driving":
		return
	while _next_radar_z < run.road_z + 210.0:
		var relative_z: float = _next_radar_z - run.road_z
		var gate: float = run.lanes[_road_rng.randi_range(0, run.lanes.size() - 1)]
		var limit: int = run.RADAR_LIMITS[_road_rng.randi_range(0, run.RADAR_LIMITS.size() - 1)]
		run.spawns.add_object(gate, relative_z, "radar", {"lane_count": 1, "speed_limit": limit})
		var supply: float = run.lanes[_road_rng.randi_range(0, run.lanes.size() - 1)]
		run.spawns.add_object(supply, relative_z + RADAR_GAP * 0.5, SUPPLIES[_radar_index % SUPPLIES.size()])
		if _radar_index == 0 or (_second_shield and _radar_index == 5):
			run.spawns.add_object(-1.0 if supply >= 0.0 else 1.0, relative_z + RADAR_GAP * 0.5, "shield")
		_radar_index += 1
		_next_radar_z += RADAR_GAP


func pass_limiter(player) -> void:
	if not active or invulnerability > 0.0:
		return
	_take_hit(player, SHIELD_SECONDS)
	# Donner la priorité à l’attaque débloquée, sans interrompre une attaque annoncée.
	var lost := max_health - health
	if lost in [2, 3]:
		_next_attack = "grenade" if lost == 2 else "baton"
		_next_attack_at = minf(_next_attack_at, player.time + 0.65)


func attack_spell_targets(_run, _kind: String) -> Array[Dictionary]:
	return []


func receive_attack_spell(_run, _player, _kind: String, _target_id: int) -> bool:
	return false


func rebase(delta: float) -> void:
	super.rebase(delta)
	target_z += delta


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	z = _follow_distance + run.course_z() - run.road_z
	if attack.is_empty():
		if run.time >= _next_attack_at:
			_begin_attack(run)
		return
	var previous := attack_elapsed
	attack_elapsed += dt
	target_z = run.course_z() - run.road_z + _aim_depth
	match attack:
		"jet":
			_advance_jet(run, previous)
		"grenade":
			_advance_grenade(run, previous)
		"stops":
			_advance_stops(run)
		"baton":
			_advance_baton(run, previous)


func _aim(run) -> void:
	var player = _next_attack_target(run)
	target_lane = player.lane_x
	# La profondeur annoncée suit la progression commune, même si les bus changent de place.
	_aim_depth = player.road_z - run.course_z() + 1.25
	target_z = _aim_depth + run.course_z() - run.road_z


func _begin_attack(run) -> void:
	attack = _next_attack
	_next_attack_at = INF
	attack_elapsed = 0.0
	_aim(run)
	match attack:
		"jet":
			_next_attack = "stops"
			_jet_hits.clear()
			var sign := -1.0 if _attack_rng.randf() < 0.5 else 1.0
			var edge: float = run.drivable_half_width / Road.LANE_WIDTH - 0.3
			_jet_from = clampf(target_lane - sign, -edge, edge)
			_jet_to = clampf(target_lane + sign, -edge, edge)
			target_lane = _jet_from
			attack_warning = JET_WARNING
			instruction = "Évite le jet d’eau"
		"grenade":
			_next_attack = "baton" if max_health - health >= 3 else "jet"
			if run.teammate() == null:
				target_lane = 0.5 if target_lane >= 0.0 else -0.5
			attack_warning = GRENADE_SECONDS
			instruction = "Sors de la zone d’explosion"
			run.scoring.record("michu_grenade_started")
		"stops":
			_next_attack = "grenade" if max_health - health >= 2 else "jet"
			var center := clampi(roundi(target_lane), run.lanes.front() + 1, run.lanes.back() - 1)
			var direction := -1 if _attack_rng.randf() < 0.5 else 1
			for i in 3:
				projectiles.append({"id": i, "kind": "michu_stop", "lane": center + (i - 1) * direction,
					"z": z - STOP_LAUNCH_Z, "height": STOP_HEIGHT, "progress": 0.0})
			instruction = "Évite les panneaux STOP"
			run.scoring.record("michu_stops_started")
		"baton":
			_next_attack = "jet"
			strike_index = 0
			strike_progress = 0.0
			attack_warning = BATON_OPEN + STRIKE_AT
			instruction = "Esquive les trois coups"
			run.scoring.record("michu_baton_started")


func _advance_jet(run, previous: float) -> void:
	attack_warning = maxf(0.0, JET_WARNING - attack_elapsed)
	if attack_warning > 0.0:
		return
	if previous < JET_WARNING:
		run.scoring.record("michu_jet_started")
	var progress := minf(1.0, (attack_elapsed - JET_WARNING) / JET_SECONDS)
	target_lane = lerpf(_jet_from, _jet_to, progress)
	_hit_zone(run, JET_HEIGHT + JET_RADIUS, JET_RADIUS, JET_HALF_DEPTH, 0.25, "michu_jet_hit")
	if progress >= 1.0:
		_finish_attack(run)


func _advance_grenade(run, previous: float) -> void:
	attack_warning = maxf(0.0, GRENADE_SECONDS - attack_elapsed)
	if attack_warning > 0.0:
		return
	if previous < GRENADE_SECONDS:
		_blast_z = run.road_z + target_z
		run.scoring.record("michu_explosion")
		_hit_zone(run, 2.35, Road.LANE_WIDTH, GRENADE_HALF_DEPTH, 0.5, "michu_blast_hit")
	target_z = _blast_z - run.road_z
	if attack_elapsed >= GRENADE_SECONDS + BLAST_SECONDS:
		_finish_attack(run)


func _advance_stops(run) -> void:
	# La volée s’étire en diagonale à la sortie du camion.
	var spacing := STOP_SPACING * smoothstep(0.0, 0.85, attack_elapsed)
	for i in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[i]
		var distance: float = maxf(0.0, attack_elapsed - 0.65) * 14.0 + spacing * shot.id
		shot.z = z - STOP_LAUNCH_Z - distance
		shot.progress = minf(1.0, distance / (_follow_distance - STOP_LAUNCH_Z + 8.0))
		if shot.progress >= 1.0:
			projectiles.remove_at(i)
			continue
		for player in run.contact_drivers():
			if _touches_player(player, shot.lane, shot.z, STOP_HEIGHT + STOP_RADIUS, STOP_RADIUS, 0.18):
				projectiles.remove_at(i)
				player.damage.hit_boss_projectile(0.25, "michu_stop_hit")
				if attack.is_empty():
					return
				break
	if projectiles.is_empty():
		_finish_attack(run)


func _advance_baton(run, previous: float) -> void:
	var elapsed := maxf(0.0, attack_elapsed - BATON_OPEN)
	var index := mini(STRIKE_COUNT - 1, floori(elapsed))
	if index != strike_index:
		strike_index = index
		_aim(run)
	strike_progress = minf(1.0, elapsed - strike_index)
	var impact := BATON_OPEN + strike_index + STRIKE_AT
	attack_warning = maxf(0.0, impact - attack_elapsed)
	if previous < impact and attack_elapsed >= impact:
		run.scoring.record("michu_strike")
		_hit_zone(run, 2.35, STRIKE_HALF_WIDTH, STRIKE_HALF_DEPTH, 0.25, "michu_baton_hit")
	if attack_elapsed >= 2.0 * BATON_OPEN + STRIKE_COUNT:
		_finish_attack(run)


func _hit_zone(run, height: float, width: float, depth: float, damage: float, event: String) -> void:
	for player in run.contact_drivers():
		if attack == "jet" and _jet_hits.has(player.player_index):
			continue
		if _touches_player(player, target_lane, target_z, height, width, depth):
			if attack == "jet":
				_jet_hits[player.player_index] = true
			player.damage.hit_boss_projectile(damage, event)


func _touches_player(player, aim_lane: float, aim_z: float, height: float, width: float, depth: float) -> bool:
	return player.health > 0.0 and player.active_bonus != "ghost" and player.jump_height <= height \
		and _touches_zone(player, aim_lane, player.boss_relative_z(aim_z), width, depth)


func _finish_attack(run) -> void:
	var next := minf(_next_attack_at, run.time + 1.65)
	stop_attacks()
	_next_attack_at = next


func stop_attacks() -> void:
	super.stop_attacks()
	_next_attack_at = INF
	attack = ""
	attack_elapsed = 0.0
	instruction = INSTRUCTION


func begin_outro(run) -> void:
	_outro_start_z = run.road_z + z
	scenery_end_z = _outro_start_z + 55.0
	advance_outro(run, 0.0)


func advance_outro(run, elapsed: float) -> void:
	if exit_progress * OUTRO_SECONDS < SKID_AT and elapsed >= SKID_AT:
		run.scoring.record("boss_drift")
	super.advance_outro(run, elapsed)
	var skid := smoothstep(SKID_AT, ROLL_AT, elapsed)
	var roll := smoothstep(ROLL_AT, EXPLODE_AT, elapsed)
	var zigzag := TAU * elapsed / SKID_AT
	lane = lerpf(0.62 * sin(zigzag), 0.84 - 1.6 * roll, skid)
	yaw = lerpf(-0.4 * cos(zigzag) * smoothstep(0.0, 0.28, elapsed), -1.42 - 0.5 * roll, skid)
	var progress := minf(elapsed / EXPLODE_AT, 1.0)
	var absolute_z := _outro_start_z + 32.0 * progress * (2.0 - progress)
	z = absolute_z - run.road_z
	outro_focus = Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 3.6, absolute_z)
	if not exploded and elapsed >= EXPLODE_AT:
		exploded = true
		run.scoring.record("michu_boss_explosion")

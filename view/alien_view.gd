extends Node3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Saucer := preload("res://view/alien_saucer.gd")
const Beam := preload("res://view/alien_beam.gd")
const EscapeTrail := preload("res://view/alien_escape_trail.gd")
const TRACTOR_BODY_FRACTION := 0.80
const TRAIL_REACH := 620.0

var reduced_motion := false
var _boss_ship := Saucer.new()
var _bonus_ship := Saucer.new()
var _attack: Array[Beam] = []
var _tractor := Beam.new()
var _partner_tractor := Beam.new()
var _escape_trail := EscapeTrail.new()


func _ready() -> void:
	name = "AlienSaucers"
	_boss_ship.name = "BossSaucer"
	_boss_ship.is_boss = true
	_bonus_ship.name = "BonusSaucer"
	for ship in [_boss_ship, _bonus_ship]:
		ship.hide()
		add_child(ship)
	for i in Alien.MAX_VEHICLES_PER_WAVE:
		var beam := Beam.new()
		beam.name = "AttackBeam%d" % i
		add_child(beam)
		_attack.append(beam)
	_tractor.name = "TractorBeam"
	add_child(_tractor)
	_partner_tractor.name = "PartnerTractorBeam"
	add_child(_partner_tractor)
	_escape_trail.name = "EscapeTrail"
	add_child(_escape_trail)


func render_run(run, camera: Camera3D, showroom: bool, coach_heights: Vector2) -> void:
	var boss := run.boss as Alien
	if not showroom and boss != null:
		_render_boss(run, boss, camera)
	else:
		_boss_ship.hide()
		_escape_trail.hide()
		for beam in _attack:
			beam.hide()
	var ride: Dictionary = run.alien_ride
	_bonus_ship.visible = not showroom and not ride.is_empty()
	if _bonus_ship.visible:
		_render_bonus(run, ride, camera, coach_heights)
	else:
		_tractor.hide()
		_partner_tractor.hide()


func _render_boss(run, boss: Alien, camera: Camera3D) -> void:
	var elapsed := boss.exit_progress * boss.outro_seconds
	var relative_z: float = run.boss_relative_z(boss.z)
	var pose: Transform3D
	if elapsed >= Alien.ESCAPE_AT:
		pose = _render_escape(run.road_z, boss, elapsed, camera)
	else:
		_escape_trail.hide()
		pose = _road_pose(run.road_z, boss.lane, relative_z, boss.height, camera)
	_boss_ship.visible = elapsed < Alien.ESCAPE_END
	var hit_age := float(run.time) - float(boss.last_hit_at)
	var hit := (1.0 - smoothstep(0.0, 0.48, hit_age)) if hit_age >= 0.0 else 0.0
	var amplitude := 0.30 if reduced_motion else 1.0
	var knock := amplitude * hit * sin(26.0 * hit_age)
	pose.origin += amplitude * hit * Vector3(0.30 * sin(34.0 * hit_age), 0.20 * sin(24.0 * hit_age), 0.0)
	var aim := smoothstep(Alien.FLIGHT_DISTANCE + 1.0, Alien.ATTACK_DISTANCE * 0.82, boss.z)
	var angles := Vector3(boss.pitch + 0.041 * knock, boss.yaw, boss.roll + 0.089 * knock)
	if not reduced_motion:
		# Le Delta présente le pont au bus, puis relève le nez pour dégager les iris.
		# Incliner la pose avant de placer les faisceaux garde leurs origines sur la coque.
		var flight := boss.entrance_progress * (1.0 - smoothstep(0.0, 0.7, elapsed))
		var steering := clampf(run.lane_x - boss.lane, -1.0, 1.0)
		angles.x += flight * (lerpf(0.092, -0.105, aim) + 0.018 * sin(run.time * 1.36))
		angles.z += flight * (0.036 * sin(run.time * 1.6) - 0.065 * steering)
	pose.basis *= Basis.from_euler(angles)
	_boss_ship.transform = pose
	var beams: Array[Dictionary] = boss.beams
	var thrust := smoothstep(0.0, Alien.ESCAPE_AT, elapsed)
	var charges := Vector3.ZERO
	for i in _attack.size():
		if i >= beams.size():
			_attack[i].hide()
			continue
		var target := beams[i]
		var ground := _road_pose(run.road_z, target.lane, target.absolute_z - run.road_z, 0.036, camera)
		var index := _outlet_index(beams, i, boss.lane)
		charges[index] = target.strength
		var outlet := pose * _boss_ship.outlet(index)
		_attack[i].show_beam(outlet, ground, target.strength, run.time + 0.17 * i, false, false, reduced_motion)
	_boss_ship.sample(run.time, reduced_motion, hit, thrust, charges, aim * boss.entrance_progress)


func _render_escape(road_z: float, boss: Alien, elapsed: float, camera: Camera3D) -> Transform3D:
	var start := Vector3(boss.escape_start.x, boss.escape_start.y, road_z - boss.escape_start.z)
	start.y += Biomes.ground_bend(start, camera)
	# La courbure du terrain s'arrête au point de départ de la trajectoire dans le ciel.
	var span := (boss.outro_position - boss.escape_start) * Vector3(1.0, 1.0, -1.0)
	var origin := start + _boss_ship.outlet(1)
	var progress := clampf((elapsed - Alien.ESCAPE_AT) / Alien.ESCAPE_SECONDS, 0.0, 1.0)
	var fade := 1.0 - smoothstep(Alien.ESCAPE_END + 0.28, Alien.OUTRO_SECONDS, elapsed)
	_escape_trail.show_trail(origin, origin + span.limit_length(TRAIL_REACH), progress, fade, reduced_motion)
	var forward := Vector3(Road.road_slope(boss.escape_start.z), 0.0, -1.0)
	return Transform3D(Basis.looking_at(forward), start + span)


static func _outlet_index(beams: Array[Dictionary], index: int, boss_lane: float) -> int:
	if beams.size() == 1:
		return 1
	var direction := 1 if beams.back().lane > beams.front().lane else -1
	var first := -direction
	if beams.size() == 2 and (beams.front().lane + beams.back().lane) * 0.5 * direction > boss_lane * direction:
		first = 0
	return 1 + first + index * direction


func _render_bonus(run, ride: Dictionary, camera: Camera3D, coach_heights: Vector2) -> void:
	var partner = run.teammate()
	var shared: bool = partner != null and not partner.alien_ride.is_empty()
	var ship_lane: float = ride.lane
	var ship_z: float = ride.z
	if shared:
		var centre_z: float = (run.road_z + partner.road_z) * 0.5
		var centre_x := (Road.road_x(run.road_z) + Road.road_x(partner.road_z)) * 0.5
		centre_x += (run.lane_x + partner.lane_x) * 0.5 * Road.LANE_WIDTH
		ship_z += centre_z - run.road_z
		ship_lane = (centre_x - Road.road_x(centre_z)) / Road.LANE_WIDTH
	var pose := _road_pose(run.road_z, ship_lane, ship_z, ride.height, camera)
	_bonus_ship.transform = pose
	var charges := Vector3(ride.beam, 0, ride.beam) if shared else Vector3(0, ride.beam, 0)
	_bonus_ship.sample(run.time, reduced_motion, 0.0, 0.0, charges)
	var ground := _road_pose(run.road_z, run.lane_x, 0.0, 0.040, camera)
	var lifting: bool = ride.phase == "lift"
	if shared:
		var partner_ground := _road_pose(run.road_z, partner.lane_x, partner.road_z - run.road_z, 0.040, camera)
		var first := 0 if (partner_ground.origin - ground.origin).dot(pose.basis.x) >= 0.0 else 2
		_tractor.show_beam(pose * _bonus_ship.outlet(first), ground, ride.beam, run.time, true, lifting, reduced_motion,
			run.jump_height + TRACTOR_BODY_FRACTION * coach_heights.x)
		_partner_tractor.show_beam(pose * _bonus_ship.outlet(2 - first), partner_ground, ride.beam,
			run.time, true, lifting, reduced_motion, partner.jump_height + TRACTOR_BODY_FRACTION * coach_heights.y)
	else:
		_tractor.show_beam(pose * _bonus_ship.outlet(1), ground, ride.beam, run.time, true, lifting, reduced_motion)
		_partner_tractor.hide()


static func _road_pose(road_z: float, lane: float, z: float, height: float, camera: Camera3D) -> Transform3D:
	var absolute_z := road_z + z
	var origin := Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 0.0, -z)
	origin.y = height + Biomes.ground_bend(origin, camera)
	var gradient := Biomes.ground_bend_gradient(origin, camera)
	var forward := Vector3(Road.road_slope(absolute_z), 0.0, -1.0)
	forward.y = gradient.dot(forward)
	return Transform3D(Basis.looking_at(forward, Vector3.UP - gradient), origin)

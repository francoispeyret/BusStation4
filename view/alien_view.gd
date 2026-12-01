extends Node3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Saucer := preload("res://view/alien_saucer.gd")
const Beam := preload("res://view/alien_beam.gd")
const Wreck := preload("res://view/alien_wreck.gd")
const MAX_ATTACK_BEAMS := 3
const OUTER_OUTLET := 4.7

var reduced_motion := false
var _boss_ship := Saucer.new()
var _bonus_ship := Saucer.new()
var _wreck := Wreck.new()
var _attack: Array[Beam] = []
var _tractor := Beam.new()


func _ready() -> void:
	name = "AlienSaucers"
	_boss_ship.name = "BossSaucer"
	_boss_ship.is_boss = true
	_bonus_ship.name = "BonusSaucer"
	for ship in [_boss_ship, _bonus_ship]:
		ship.hide()
		add_child(ship)
	_wreck.name = "BossWreck"
	add_child(_wreck)
	for i in MAX_ATTACK_BEAMS:
		var beam := Beam.new()
		beam.name = "AttackBeam%d" % i
		add_child(beam)
		_attack.append(beam)
	_tractor.name = "TractorBeam"
	add_child(_tractor)


func render_run(run, camera: Camera3D, showroom: bool) -> void:
	var boss = run.boss_for_scenery()
	_boss_ship.visible = not showroom and boss != null and boss.id == "alien"
	if _boss_ship.visible:
		_render_boss(run, boss, camera)
	else:
		_wreck.hide()
		for beam in _attack:
			beam.hide()
	var ride: Dictionary = run.alien_ride
	_bonus_ship.visible = not showroom and not ride.is_empty()
	if _bonus_ship.visible:
		_render_bonus(run, ride, camera)
	else:
		_tractor.hide()


func _render_boss(run, boss, camera: Camera3D) -> void:
	if run.phase == "boss_intro":
		_boss_ship.prepare_breakup()
	var relative_z: float = run.boss_relative_z(boss.z)
	var height: float = boss.height if boss.active else _crash_height(run, boss.lane, relative_z, boss.height)
	var pose := _road_pose(run.road_z, boss.lane, relative_z, height, camera)
	var hit_age := float(run.time) - float(boss.last_hit_at)
	var hit := (1.0 - smoothstep(0.0, 0.48, hit_age)) if hit_age >= 0.0 else 0.0
	var amplitude := 0.30 if reduced_motion else 1.0
	var knock := amplitude * hit * sin(26.0 * hit_age)
	pose.origin += amplitude * hit * Vector3(0.30 * sin(34.0 * hit_age), 0.20 * sin(24.0 * hit_age), 0.0)
	pose.basis *= Basis.from_euler(Vector3(boss.pitch + 0.041 * knock, boss.yaw, boss.roll + 0.089 * knock))
	_boss_ship.transform = pose
	var beams: Array[Dictionary] = boss.beams
	var power := 1.0 if boss.active else 1.0 - smoothstep(0.02, 0.53, boss.exit_progress)
	_boss_ship.sample(run.time, reduced_motion, hit, power)
	var snapshots: Array[Transform3D] = boss.breakup_poses
	_boss_ship.show_breakup(snapshots.size())
	if snapshots.is_empty():
		_wreck.hide()
	else:
		var poses: Array[Transform3D] = []
		for snapshot in snapshots:
			var lane := snapshot.origin.x
			var z: float = snapshot.origin.z - run.road_z
			var mount := _road_pose(run.road_z, lane, z, _crash_height(run, lane, z, snapshot.origin.y), camera)
			mount.basis *= snapshot.basis
			poses.append(mount)
		_wreck.render_breakup(run, camera, poses, boss.exit_progress * boss.outro_seconds, reduced_motion)
	for i in _attack.size():
		if i >= beams.size():
			_attack[i].hide()
			continue
		var target := beams[i]
		var ground := _road_pose(run.road_z, target.lane, target.absolute_z - run.road_z, 0.036, camera)
		var outlet := pose * Vector3(_outlet_x(beams, i, boss.lane), Saucer.BELLY, 0.0)
		_attack[i].show_beam(outlet, ground, target.strength, run.time + 0.17 * i, false, false, reduced_motion)


static func _crash_height(run, lane: float, z: float, height: float) -> float:
	var verge := lane * Road.LANE_WIDTH
	return height + Biomes.height_at(verge, run.road_z + z, run) * smoothstep(5.6, 7.8, absf(verge))


static func _outlet_x(beams: Array[Dictionary], index: int, boss_lane: float) -> float:
	if beams.size() == 1:
		return 0.0
	var direction := signf(beams.back().lane - beams.front().lane)
	var first := -direction
	if beams.size() == 2 and (beams.front().lane + beams.back().lane) * 0.5 * direction > boss_lane * direction:
		first = 0.0
	return (first + index * direction) * OUTER_OUTLET


func _render_bonus(run, ride: Dictionary, camera: Camera3D) -> void:
	var pose := _road_pose(run.road_z, ride.lane, ride.z, ride.height, camera)
	_bonus_ship.transform = pose
	_bonus_ship.sample(run.time, reduced_motion, 0.0, 1.0)
	var ground := _road_pose(run.road_z, run.lane_x, 0.0, 0.040, camera)
	var outlet := pose * Vector3(0.0, Saucer.BELLY, 0.0)
	_tractor.show_beam(outlet, ground, ride.beam, run.time, true, ride.phase == "lift", reduced_motion)


static func _road_pose(road_z: float, lane: float, z: float, height: float, camera: Camera3D) -> Transform3D:
	var absolute_z := road_z + z
	var origin := Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 0.0, -z)
	origin.y = height + Biomes.ground_bend(origin, camera)
	var gradient := Biomes.ground_bend_gradient(origin, camera)
	var forward := Vector3(Road.road_slope(absolute_z), 0.0, -1.0)
	forward.y = gradient.dot(forward)
	return Transform3D(Basis.looking_at(forward, Vector3.UP - gradient), origin)

extends RefCounted
## Superpose le plan de victoire au cadrage courant. Le retour en conduite
## suit la progression du combat et reste identique après une pause.

const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const SnowplowBossView := preload("res://view/snowplow_boss_view.gd")


static func apply(camera: Camera3D, run: Run, facing: Vector3, reduced_motion: bool) -> void:
	if run.boss is Run.Spider and not reduced_motion:
		_spider(camera, run, facing)
		return
	if run.boss is Run.Michu:
		_michu(camera, run, reduced_motion)
		return
	if run.boss.id == "snowplow":
		_snowplow(camera, run, facing, reduced_motion)
		return
	if run.boss is Run.Gwen:
		_gwen(camera, run, reduced_motion)
		return
	if run.boss.id == "surfer":
		_surfer(camera, run, reduced_motion)
		return
	if run.boss.id == "nyc_taxi":
		_taxi(camera, run, facing, reduced_motion)
		return
	_pull_back(camera, run, facing, reduced_motion)


static func _surfer(camera: Camera3D, run: Run, reduced_motion: bool) -> void:
	var progress := run.boss.exit_progress
	var amount := smoothstep(0.0, 0.34, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
	var target := run.boss.outro_focus
	target.z = run.road_z - target.z
	target.y -= 2.1 * smoothstep(0.40, 0.87, progress)
	if not reduced_motion:
		var closeup := target + Vector3(-3.5, 6.5, 9.0)
		camera.position = camera.position.lerp(closeup, 0.64 * amount)
	target.y += Terrain.ground_bend(target, camera)
	_aim(camera, target, amount * (0.40 if reduced_motion else 0.94))


static func _taxi(camera: Camera3D, run: Run, facing: Vector3, reduced_motion: bool) -> void:
	var progress := run.boss.exit_progress
	var amount := smoothstep(0.0, 0.24, progress) * (1.0 - smoothstep(0.68, 1.0, progress))
	var target := run.boss.outro_focus
	target.z = run.road_z - target.z
	if not reduced_motion:
		camera.position += amount * (Vector3.UP * 0.80 - facing * 3.2)
	target.y += Terrain.ground_bend(target, camera)
	_aim(camera, target, amount * (0.32 if reduced_motion else 0.77))


static func _pull_back(camera: Camera3D, run: Run, facing: Vector3, reduced_motion: bool) -> void:
	var progress := run.boss.exit_progress
	var alien := run.boss.id == "alien"
	var blend := smoothstep(0.0, 0.20 if alien else 0.30, progress) \
		* (1.0 - smoothstep(0.82 if alien else 0.72, 1.0, progress))
	var focus := run.boss.outro_focus
	focus.z = run.road_z - focus.z
	focus.y += Terrain.ground_bend(focus, camera)
	if not reduced_motion:
		var pullback := 8.5 if alien else 3.5
		camera.position += blend * (Vector3.UP * (0.7 if alien else 1.3) - facing * pullback)
	_aim(camera, focus, blend * (0.58 if alien else 0.68))


static func _spider(camera: Camera3D, run: Run, facing: Vector3) -> void:
	var boss := run.boss as Run.Spider
	var progress := boss.exit_progress
	var amount := smoothstep(0.0, 0.33, progress) * (1.0 - smoothstep(0.80, 1.0, progress))
	var blast := smoothstep(Run.Spider.EXPLODE_AT - 0.22, Run.Spider.EXPLODE_AT + 0.52,
		progress * boss.outro_seconds)
	var focus := boss.outro_focus
	focus.z = run.road_z - focus.z
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var back := (25.5 + 6.0 * blast) * maxf(1.0, 1.36 / aspect)
	var side := facing.cross(Vector3.UP).normalized()
	var eye := focus - facing * back + side * 8.3 + Vector3.UP * 4.7
	camera.position = camera.position.lerp(eye, amount)
	camera.fov = lerpf(camera.fov, 41.0 + 5.0 * blast, amount)
	focus.y += Terrain.ground_bend(focus, camera) + 2.45 * blast
	_aim(camera, focus, amount)


static func _michu(camera: Camera3D, run: Run, reduced_motion: bool) -> void:
	var boss := run.boss as Run.Michu
	var elapsed := boss.exit_progress * boss.outro_seconds
	var blend := smoothstep(0.14, 2.45, elapsed) * (1.0 - smoothstep(4.12, boss.outro_seconds, elapsed))
	var target := boss.outro_focus
	var wide := run.road_half_width > Road.ROAD_HALF_WIDTH
	var roll := smoothstep(boss.ROLL_AT - 0.32, boss.ROLL_AT + 0.32, elapsed)
	var blast := smoothstep(boss.EXPLODE_AT - 0.24, boss.EXPLODE_AT + 0.38, elapsed)
	# Suivre l’axe de la rue au lieu de couper le virage à travers une façade.
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	var back := (32.0 if wide else 25.0) * maxf(1.0, 1.15 / aspect) + 3.5 * blast
	var eye_z := target.z - back
	if not reduced_motion:
		var offset := lerpf(3.2, -2.6, smoothstep(1.45, 4.1, elapsed))
		var eye := Vector3(Road.road_x(eye_z) + offset, 6.6 + roll * 2.4, run.road_z - eye_z)
		camera.position = camera.position.lerp(eye, blend)
		camera.fov = lerpf(camera.fov, 49.0 + 5.0 * blast, blend)
	target.z = run.road_z - target.z
	target.y += Terrain.ground_bend(target, camera)
	if not reduced_motion:
		target.y += roll * (4.8 if wide else 2.98) * (1.0 - blast) + 1.12 * blast
	_aim(camera, target, blend * (0.32 if reduced_motion else 1.0))


static func _gwen(camera: Camera3D, run: Run, reduced_motion: bool) -> void:
	var boss := run.boss as Run.Gwen
	var elapsed := boss.exit_progress * boss.outro_seconds
	var approach := smoothstep(0.14, 2.30, elapsed)
	var release := smoothstep(3.38, 4.74, elapsed)
	var amount := approach * (1.0 - smoothstep(4.68, boss.outro_seconds, elapsed))
	# Accompagner le premier choc depuis la chaussée, puis laisser filer l'engin
	# hors champ avant de ramener la caméra derrière le bus.
	var crossing := boss.exit_path(run, Run.Gwen.CRASH_AT)
	var eye_z := crossing.y - 18.5
	var point := boss.exit_path(run, minf(elapsed, 3.17))
	var target := Vector3(point.x, 4.1 + 6.0 * boss.crash_progress, run.road_z - point.y + approach)
	target.x = lerpf(target.x, Road.road_x(point.y), release)
	target.y -= 5.0 * release
	if not reduced_motion:
		var lift := smoothstep(1.95, 3.46, elapsed)
		var extra := run.drivable_half_width - Road.DRIVABLE_HALF_WIDTH
		var x := Road.road_x(crossing.y) + signf(boss.lane) * (8.0 + extra + (10.0 + extra) * lift)
		var eye := Vector3(x, 32.0 + extra + 6.0 * lift, run.road_z - eye_z)
		camera.position = camera.position.lerp(eye, amount)
		camera.fov = lerpf(camera.fov, 53.0, amount)
	target.y += Terrain.ground_bend(target, camera)
	_aim(camera, target, amount * (0.40 if reduced_motion else 1.0))


static func _snowplow(camera: Camera3D, run: Run, facing: Vector3, reduced_motion: bool) -> void:
	var boss := run.boss
	var progress := boss.exit_progress
	var blend := smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
	if not reduced_motion:
		var right := facing.cross(Vector3.UP)
		camera.position += blend * (Vector3.UP * 3.1 - facing * 5.2 - right * 5.4)
	var base := SnowplowBossView.road_pose(run.road_z, boss.lane, boss.bridge_start_z - run.road_z, 0.0, camera)
	var along_bridge := lerpf(0.35, 0.83, smoothstep(0.13, 0.82, progress))
	var focus := SnowplowBossView.bridge_pose(base, along_bridge).origin + Vector3.UP * 2.3
	_aim(camera, focus, blend * (0.82 if reduced_motion else 0.94))

static func _aim(camera: Camera3D, target: Vector3, blend: float) -> void:
	var aim := Basis.looking_at(camera.position.direction_to(target))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), blend)

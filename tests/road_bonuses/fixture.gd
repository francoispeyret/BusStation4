extends "../support/check_group.gd"
## Une route sans apparition automatique permet d’isoler chaque ramassage.

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]


func _quiet_run() -> Run:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	return run


func _quiet_coop() -> CoopRun:
	var race := CoopRun.new()
	race.start(27)
	var driver := race.camera_run()
	driver.objects.clear()
	driver._traffic._next_spawn = INF
	driver.spawns._next_road_item_z = INF
	return race


func _place(run: Run, kind: String, z := 0.1, lane := 0.0) -> Dictionary:
	run.spawns._object_id += 1
	var object := {"id": run.spawns._object_id, "type": kind, "lane": lane, "z": z, "passed": false}
	run.objects.append(object)
	return object


func _collect(run: Run, kind: String) -> void:
	_place(run, kind, 0.1, run.lane_x)
	run.step(FRAME, 0.0, false)


func _verify_expiry(run: Run, length: float) -> void:
	var remaining := run.bonus_remaining
	var before := run.distance
	_check(is_equal_approx(remaining, length), "Le bonus démarre avec %d m restants" % length)
	for frame in 2400:
		if run.active_bonus.is_empty():
			break
		run.step(FRAME, 0.0, false)
	_check(run.active_bonus.is_empty() and run.bonus_remaining == 0.0
		and run.distance - before >= remaining - 0.001 and run.distance - before < remaining + 0.6,
		"Le bonus expire après la distance annoncée")

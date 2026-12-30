extends RefCounted
## Pilote du test de bout en bout. Il ne modifie que les commandes du joueur.

const Run := preload("res://arcade/run.gd")

var target := 0.0
var next_cast := 0.0
var last_spell := ""
var spin_at := -5.0
var fork := 1.0


func drive(run: Run) -> void:
	if run.phase == "boss_dialogue":
		run.continue_boss_dialogue()
	if run.phase != "driving":
		run.step(1.0 / 60.0, 0.0, false)
		return
	var stop := false
	if run.boss != null:
		_duel(run)
	elif run.toll != null and not run.toll.paid:
		target = fork
	else:
		target = _road(run)
		stop = run.can_request_stop() and (run.health <= 1.75 or run.lap == 2)
	if not run.spell_queue.is_empty() and not run.alien_transport_active():
		var kind: String = run.spell_queue[0]
		if kind != last_spell:
			last_spell = kind
			next_cast = run.time + (3.2 if kind.begins_with("ultra") else 1.7)
		if run.time >= next_cast and run.boss == null and (kind != "alien" or run.lap_progress > 0.6):
			run.request_power(false)
			next_cast = run.time + 0.6
			last_spell = ""
	if run.can_rabbit_jump() and run.jump_height < 1 and run.time > next_cast:
		run.request_power(true)
		next_cast = run.time + 0.6
	if run.can_spin and run.time - spin_at > 0.44:
		run.request_dodge(1)
		spin_at = run.time
	var steering := clampf((target - run.lane_x) * 4, -1, 1)
	run.step(1.0 / 60.0, steering, false, 1.0 if run.target_speed < 89.99 else 0.0, stop)


func _closest(run: Run, kind: String) -> Dictionary:
	var sought := {}
	for item in run.objects:
		if item.type == kind and item.z > 0 and not item.passed and not item.get("collected", false) \
				and item.z < sought.get("z", INF):
			sought = item
	return sought


func _duel(run: Run) -> void:
	var boss := run.boss
	if boss.id == "nyc_taxi":
		var bike := _closest(run, "boss_bicycle")
		if not bike.is_empty():
			target = bike.lane
		for shot in boss.projectiles:
			if shot.kind == "hotdog" and shot.progress > 0.25 and shot.progress < 0.92 \
					and absf(shot.target_lane - target) < 0.65 and (bike.is_empty() or bike.z > 16):
				target = 1 if shot.target_lane < 0 else -1
	elif boss.id == "snowplow":
		target = boss.course.center_lane(run.road_z + 1.0)
		var shield := _closest(run, "shield")
		if run.shield_active and run.road_z > boss.course.start_z:
			target = -1 if target > 0 else 1
		elif not shield.is_empty() and shield.z < 15:
			target = shield.lane
	elif boss.id == "alien":
		var spring := _closest(run, "spring")
		var ramp := _closest(run, "ramp")
		if not spring.is_empty() and not run.spring_ready:
			target = spring.lane
			if not ramp.is_empty() and ramp.z < spring.z and ramp.z < 26 and absf(ramp.lane - target) < 0.7:
				target = 1 if ramp.lane <= 0 else -1
		elif not ramp.is_empty():
			target = ramp.lane


func _road(run: Run) -> float:
	var best := -INF
	var choice := 0.0
	for lane: float in [-1.0, 0.0, 1.0]:
		var value := -0.15 * absf(lane - run.lane_x) - 0.1 * absf(lane - target) - 0.05 * absf(lane)
		for item in run.objects:
			if item.z < -2 or item.z > 55 or item.get("collected", false) or item.get("passed", false) \
					or absf(lane - item.lane) > 0.65:
				continue
			var weight := 1.0 - clampf(item.z / 55.0, 0, 0.99)
			if item.type in ["radar", "ticket", "cone"]:
				continue
			elif item.type == "repair" and run.health < 3:
				value += 3.5 * weight
			elif item.type in ["shield", "boost", "rocket", "bumper", "ghost", "spring", "super_spring"]:
				value += 2.4 * weight
			elif item.type == "ramp":
				value += 2.2 * weight
			elif Run.is_pickup(item.type):
				value += 0.55 * weight
			else:
				value -= 7.0 * weight * weight
		for truck in run.traffic:
			if truck.z < -6 or truck.z > 51 or absf(truck.lane - lane) > 0.65 or truck.has("impact"):
				continue
			value -= 9.0 * clampf(1.0 - truck.z / 51.0, 0, 1)
		if value > best:
			best = value
			choice = lane
	return choice

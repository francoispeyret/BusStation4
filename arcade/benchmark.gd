extends RefCounted
## Parcours fixe de deux minutes, échantillonné à chaque image.
const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const ROAD_STAGES := ["hills", "village", "desert", "city", "mesa"]
const STATIONS := ["hangar", "garage"]
const STAGES := ROAD_STAGES + STATIONS
const STAGE_SECONDS := 20.0
const ROAD_DURATION := len(ROAD_STAGES) * STAGE_SECONDS
const STATION_SECONDS := 10.0
const DURATION := ROAD_DURATION + len(STATIONS) * STATION_SECONDS
const NIGHT_SPEEDS := [Vector2(0,180), Vector2(4,120), Vector2(8,120), Vector2(11,300), Vector2(13.7,300), Vector2(15.95,120), Vector2(20,180)]
const PROPS := ["cone", "barrier", "oil", "pothole", "ramp", "boost", "repair"]

var run := Run.new(true, false)
var elapsed := 0.0
var stage := 0
var local_time := 0.0
var _intervals: Array[PackedFloat64Array] = []
var _last_usec := -1
var _environment: Dictionary = {}
var started_at: String

func start(settings: Dictionary, viewport_size: Vector2) -> void:
	_intervals.clear()
	for i in STAGES.size():
		_intervals.append(PackedFloat64Array())
	started_at = Time.get_datetime_string_from_system(true)
	_environment = {"os": OS.get_name(), "godot": Engine.get_version_info().string,
		"gameVersion": ProjectSettings.get_setting("application/config/version", ""),
		"renderingMethod": RenderingServer.get_current_rendering_method(),
		"renderer": RenderingServer.get_video_adapter_name(), "width": int(viewport_size.x),
		"height": int(viewport_size.y), "settings": settings.duplicate(true), "coach": "alpin"}
	_last_usec = -1
	run.start(27)
	# Conserver à l’horizon de la Mésa les mêmes tronçons qu’avant le changement de scène.
	run.set_route(ROAD_STAGES + ["snow", "snow"])
	sample(0.0)

func pause() -> void:
	_last_usec = -1

func frame(now_usec: int) -> void:
	if _last_usec >= 0 and now_usec > _last_usec:
		var ms := (now_usec - _last_usec) / 1000.0
		_intervals[stage].append(ms)
		sample(elapsed + ms / 1000.0)
	_last_usec = now_usec

func sample(seconds: float) -> void:
	elapsed = clampf(seconds, 0, DURATION)
	if elapsed >= ROAD_DURATION:
		var station := mini(STATIONS.size() - 1, floori((elapsed - ROAD_DURATION) / STATION_SECONDS))
		stage = ROAD_STAGES.size() + station
		local_time = elapsed - ROAD_DURATION - STATION_SECONDS * station
		return
	stage = floori(elapsed / STAGE_SECONDS)
	local_time = elapsed - STAGE_SECONDS * stage
	_sample_road(local_time)

func _sample_road(local: float) -> void:
	var metres := local * 50
	run.speed = 180
	run.rocket_remaining = 0
	run.rocket_grace = 0
	if stage == 3:
		metres = 0
		for i in range(1, NIGHT_SPEEDS.size()):
			var a: Vector2 = NIGHT_SPEEDS[i - 1]
			var b: Vector2 = NIGHT_SPEEDS[i]
			var dt := minf(local, b.x) - a.x
			run.speed = lerpf(a.y, b.y, dt / (b.x - a.x))
			metres += (a.y + run.speed) * 0.5 * dt / 3.6
			if local <= b.x:
				break
		if local >= 8 and local < 13.7:
			run.rocket_remaining = clampf(700 - metres, 0, 400)
		elif local >= 13.7:
			run.rocket_grace = maxf(0, 15.7 - local)
	run.time = elapsed
	run.distance = stage * 1000 + metres
	run.road_z = Road.z_at_distance(run.distance)
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.score = floori(run.distance)
	run.lap = stage + 1
	run.lap_progress = metres / 1000
	run.biome = ROAD_STAGES[stage]
	# La route traverse les quatre ambiances à des instants fixes.
	var lighting_period := stage % Run.LIGHT_PERIOD_STARTS.size()
	var lighting_cycle := floori(float(stage) / Run.LIGHT_PERIOD_STARTS.size())
	var lighting_start: float = Run.LIGHT_PERIOD_STARTS[lighting_period]
	var lighting_end: float = Run.LIGHT_PERIOD_STARTS[lighting_period + 1] \
		if lighting_period + 1 < Run.LIGHT_PERIOD_STARTS.size() else Run.LIGHT_CYCLE_SECONDS
	run.lighting_time_override = lighting_cycle * Run.LIGHT_CYCLE_SECONDS \
		+ lerpf(lighting_start, lighting_end, local / STAGE_SECONDS)
	run.gear = mini(6, 1 + floori(run.speed / 21))
	run.rpm = roundi(1500 + run.speed * 89 / (1 + (run.gear - 1) * 0.64))
	run.objects.clear()
	var wave := maxi(1, ceili((run.road_z - 20) / 54))
	while wave * 54 < run.road_z + 210:
		if not Road.is_stop_clearway(wave * 54):
			run.objects.append({"id": wave, "type": PROPS[wave % PROPS.size()], "lane": 1 if wave % 2 else -1,
				"z": wave * 54 - run.road_z, "passed": false})
		wave += 1
	var pickup := Road.z_at_distance(3300) - run.road_z
	if pickup > 0 and pickup < 210:
		run.objects.append({"id": -1, "type": "rocket", "lane": 0, "z": pickup, "passed": false})

func record_settings(settings: Dictionary) -> void:
	var changes: Array = _environment.get("settingsChanges", [])
	var last: Dictionary = _environment.settings if changes.is_empty() else changes.back().settings
	if settings != last:
		changes.append({"elapsedMs": roundi(elapsed * 1000), "settings": settings.duplicate(true)})
		_environment["settingsChanges"] = changes

static func stage_duration(index: int) -> float:
	return STAGE_SECONDS if index < ROAD_STAGES.size() else STATION_SECONDS

func report() -> Dictionary:
	var all := PackedFloat64Array()
	var stages: Array[Dictionary] = []
	for i in _intervals.size():
		all.append_array(_intervals[i])
		var record := _summary(_intervals[i])
		record["biome"] = STAGES[i]
		record["targetDurationMs"] = stage_duration(i) * 1000
		stages.append(record)
	return {"game": "Bus Station 4", "benchmarkVersion": 2, "startedAtUTC": started_at,
		"targetDurationMs": DURATION * 1000, "durationMs": roundi(elapsed * 1000),
		"environment": _environment, "summary": _summary(all), "stages": stages}

static func _summary(intervals: PackedFloat64Array) -> Dictionary:
	var frames := intervals.size()
	if frames == 0:
		return {"frames": 0, "measuredMs": 0.0, "averageFps": null, "p95FrameMs": null,
			"p99FrameMs": null, "framesOver33ms": 0, "slowestFrameMs": null}
	var total := 0.0
	for value in intervals:
		total += value
	var sorted := intervals.duplicate()
	sorted.sort()
	return {"frames": frames, "measuredMs": snappedf(total, 0.01), "averageFps": snappedf(1000 * frames / total, 0.01),
		"p95FrameMs": snappedf(sorted[ceili(frames * 0.95) - 1], 0.01),
		"p99FrameMs": snappedf(sorted[ceili(frames * 0.99) - 1], 0.01),
		"framesOver33ms": frames - sorted.bsearch(1000.0 / 30.0, false),
		"slowestFrameMs": snappedf(sorted[-1], 0.01)}

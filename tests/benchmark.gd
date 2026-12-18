extends SceneTree

const Bench := preload("res://arcade/benchmark.gd")
var failed := false

func _check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		printerr(description)

func _initialize() -> void:
	var bench := Bench.new()
	bench.start({}, Vector2(1100, 640))
	for i in Bench.STAGES.size():
		bench.sample(20.0 * i)
		_check(bench.run.biome == Bench.STAGES[i] and is_equal_approx(bench.run.distance, 1000.0*i), "Borne du parcours %d" % i)
	bench.sample(68)
	_check(is_equal_approx(bench.run.distance, 3300) and is_equal_approx(bench.run.rocket_remaining, 400), "Allumage à 300 m")
	bench.sample(71)
	_check(is_equal_approx(bench.run.speed, 300) and bench.run.period == "Nuit", "Ville de nuit à pleine vitesse")
	_check(is_equal_approx(bench.run.time, 71.0) and bench.run.lighting_time() >= Bench.Run.LIGHT_PERIOD_STARTS[3],
		"L’éclairage nocturne du benchmark a sa propre horloge, distincte des effets de course")
	bench.sample(73.7)
	_check(is_equal_approx(bench.run.distance, 3700) and is_equal_approx(bench.run.rocket_grace, 2.0), "Extinction à 700 m")
	bench.sample(120)
	_check(bench.run.distance == 6000 and bench.run.biome == "snow", "Arrivée dans la neige")
	bench.start({}, Vector2(1100,640))
	bench.frame(0)
	bench.frame(16000)
	bench.pause()
	bench.frame(2000000)
	bench.frame(2016000)
	var result := bench.report()
	_check(result.summary.frames == 2 and is_equal_approx(result.summary.averageFps, 62.5), "Mesure des images hors pause")
	_check(result.durationMs == 32 and is_equal_approx(result.summary.p95FrameMs, 16.0), "Durée et 95ᵉ percentile")
	_check(result.environment.gameVersion == ProjectSettings.get_setting("application/config/version")
		and result.environment.renderingMethod == RenderingServer.get_current_rendering_method(),
		"Le rapport identifie la version du jeu et le moteur de rendu")
	_check(result.stages[1].p99FrameMs == null and result.stages[1].framesOver33ms == 0,
		"Une étape sans échantillon ne signale aucune image lente")
	var intervals := PackedFloat64Array()
	intervals.resize(100)
	intervals.fill(16.0)
	intervals[0] = 1000.0 / 30.0
	intervals[1] = 80.0
	intervals[2] = 35.0
	var summary := Bench._summary(intervals)
	_check(summary.p95FrameMs == 16.0 and summary.p99FrameMs == 35.0 and summary.slowestFrameMs == 80.0
		and summary.framesOver33ms == 2, "Les saccades au-delà du budget de 30 images/s sont isolées")
	if not failed:
		print("Benchmark vérifié : six étapes, fusée de nuit, chronométrage et mesures hors pause.")
	quit(int(failed))

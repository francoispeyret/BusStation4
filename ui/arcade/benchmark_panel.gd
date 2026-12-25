extends ScrollContainer
## Isole la mesure et le son du benchmark de la course éventuellement en pause.

const Bench := preload("res://arcade/benchmark.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Audio := preload("res://audio/arcade_audio.gd")

var benchmark := Bench.new()
var audio: Audio
var last_report := {}
var storage_dir: String


func _ready() -> void:
	%Benchmark.pressed.connect(open)
	%BenchSave.pressed.connect(_save_report)


func label() -> String:
	return "%s · %d:%02d / 2:00%s" % [Biomes.NAMES[benchmark.run.biome], floori(benchmark.elapsed / 60),
		floori(benchmark.elapsed) % 60, " · Fusée de nuit" if benchmark.stage == 3 else ""]


func open() -> void:
	%BenchSave.visible = not last_report.is_empty()
	%BenchInfo.text = "Six paysages en deux minutes, dont une traversée de la ville en fusée de nuit."
	if not last_report.is_empty():
		var m: Dictionary = last_report.summary
		%BenchInfo.text = "%.1f images/s en moyenne · 95ᵉ percentile %.1f ms · %d images." % [m.averageFps, m.p95FrameMs, m.frames]
	%Menu.set_panel(%BenchmarkPanel, "Performances", %Benchmark, %BenchStart)


func start() -> void:
	benchmark.start(%CabinetOptions.graphics_settings(), get_viewport().get_visible_rect().size)
	audio = Audio.new()
	add_child(audio)
	audio.start_run(180)
	audio.cue.stop()


func suspend(paused: bool) -> void:
	benchmark.pause()
	audio.set_suspended(paused)


func stop() -> void:
	audio.queue_free()
	audio = null


func advance(delta: float) -> void:
	benchmark.frame(Time.get_ticks_usec())
	%Road.render_run(benchmark.run)
	audio.update_run(benchmark.run, false, delta)


func completed() -> bool:
	if benchmark.elapsed < Bench.DURATION:
		return false
	last_report = benchmark.report()
	return true


func _save_report() -> void:
	var path := storage_dir.path_join("benchmark-%s.json" % last_report.startedAtUTC.replace(":", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		%BenchInfo.text = "Écriture impossible · " + error_string(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(last_report, "  "))
	file.close()
	%BenchInfo.text = "Rapport enregistré dans " + ProjectSettings.globalize_path(path)

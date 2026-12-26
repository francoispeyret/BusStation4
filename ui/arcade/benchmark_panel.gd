extends ScrollContainer
## Isole la mesure et le son du benchmark de la course éventuellement en pause.

const Page := preload("res://ui/arcade/extra_pages.gd")
const Summary := preload("res://ui/arcade/benchmark_summary.gd")
const Bench := preload("res://arcade/benchmark.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Audio := preload("res://audio/arcade_audio.gd")

var benchmark := Bench.new()
var audio: Audio
var last_report := {}
var storage_dir: String
var _summary := Summary.new()


func _ready() -> void:
	%Benchmark.pressed.connect(open)
	%BenchSave.pressed.connect(_save_report)
	var actions := $Inset/Actions
	$Inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 9)
	actions.get_node("Ticket").add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	Page.label(%BenchInfo, 23, 700)
	%BenchInfo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(_summary)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 22)
	actions.add_child(footer)
	for action: Button in [%BenchSave, %BenchStart]:
		action.reparent(footer, false)
		action.icon = null
		action.custom_minimum_size = Vector2(362, 56)
	Page.button(%BenchSave, true)
	Page.button(%BenchStart, true)


func label() -> String:
	return "%s · %d:%02d / 2:00%s" % [Biomes.NAMES[benchmark.run.biome], floori(benchmark.elapsed / 60),
		floori(benchmark.elapsed) % 60, " · Fusée de nuit" if benchmark.stage == 3 else ""]


func open() -> void:
	var done := not last_report.is_empty()
	_summary.present(last_report)
	%BenchSave.visible = done
	%BenchInfo.text = "Test terminé   ·   2 min" if done else "6 paysages en 2 minutes"
	%BenchStart.text = "Relancer le test" if done else "Lancer le test"
	Page.button(%BenchStart, not done)
	%Menu.set_panel(%BenchmarkPanel, "Performances", %Benchmark, %BenchSave if done else %BenchStart)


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

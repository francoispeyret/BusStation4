extends SceneTree
## Mesure les effets isolément. Le même script peut tourner sur deux copies
## importées du jeu grâce à --path et à un chemin absolu pour --script.

const Run := preload("res://arcade/run.gd")
const Tracks := preload("res://view/tire_track_view.gd")
const Chips := preload("res://view/shoulder_spray.gd")
const Smoke := preload("res://view/engine_smoke.gd")
const Elephant := preload("res://view/giants/elephant.gd")
const Whale := preload("res://view/giants/whale_water.gd")
const CASES := ["tracks", "chips", "exhaust", "skid", "elephant", "whale"]
const COACH := {"id": "test", "exhausts": [
	{"outlet": [-0.9, 0.6, -2.2], "direction": [0.0, 0.0, -1.0]},
	{"outlet": [0.9, 0.6, -2.2], "direction": [0.0, 0.0, -1.0]}],
	"wheels": [{"front": false, "radius": 0.48}, {"front": false, "radius": 0.48}]}
const WARM := 120
const LENGTH := 240
const SHOTS := [24, 93, 171, 230]

var game := Node3D.new()
var camera := Camera3D.new()
var wheels: Array[Node3D] = []
var run: Run
var effect: Node3D
var output: String
var failed := false


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Lancer avec une fenêtre et un dossier de mesures après --")
		quit(1)
		return
	output = args[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	root.add_child(game)
	game.add_child(camera)
	camera.current = true
	camera.fov = 52.0
	for i in 2:
		var wheel := Node3D.new()
		game.add_child(wheel)
		wheels.append(wheel)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#405673")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	camera.environment = environment
	RenderingServer.global_shader_parameter_set(&"course_haze", Vector4(300, 600, 1, 0))
	RenderingServer.render_loop_enabled = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var report := {"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(),
		"size": str(root.size), "frames": LENGTH, "warmup": WARM, "results": {}}
	var passes := 1 if args.has("--quick") else 4
	for cycle in passes:
		for key in CASES:
			if not report.results.has(key):
				report.results[key] = []
			var result := await _measure(key, cycle == 0)
			report.results[key].append(result)
			print(key, " ", result)
	var file := FileAccess.open(output.path_join("results.json"), FileAccess.WRITE)
	if not file:
		failed = true
	else:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	RenderingServer.render_loop_enabled = true
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _setup(key: String) -> void:
	run = Run.new(false, false)
	run.start(27)
	run.speed = 72.0
	camera.position = Vector3(3.0, 2.3, 10.0)
	camera.look_at(Vector3(0, 1.0, 4))
	match key:
		"tracks": effect = Tracks.new()
		"chips":
			effect = Chips.new()
			run.speed = 100.0
			camera.position = Vector3(3, 3.2, 15)
			camera.look_at(Vector3(0, 1, 7))
		"exhaust": effect = Smoke.new(true)
		"skid":
			effect = Smoke.new()
			run.motion._dodge_lanes = 1.0
		"elephant":
			effect = Elephant.new()
			for child in effect.get_children():
				child.visible = child.name == &"Averse"
			camera.position = Vector3(27, 8, 24)
			camera.look_at(Vector3(25, 7, 2))
		"whale":
			effect = Whale.new()
			effect.configure(Vector3(-3, 0, 0), Vector3(3, 0, 0))
			camera.position = Vector3(13, 14, 38)
			camera.look_at(Vector3(0, 7, 0))
	game.add_child(effect)


func _advance(key: String, frame: int) -> void:
	run.time = frame / 60.0
	run.road_z = run.time * run.speed / 3.6
	var x := sin(1.7 * run.time)
	if key == "tracks":
		x += Run.Road.road_x(run.road_z)
		camera.position = Vector3(x + 2.0, 6, -3)
		camera.look_at(Vector3(x, 0, 10))
	if key in ["tracks", "chips", "skid"]:
		for i in 2:
			var side := 2.0 * i - 1.0
			wheels[i].position = Vector3(x + side, 0.48, 1.6)
			run.rear_wheels[i] = {"side": side, "x": x + side, "z": run.road_z - 1.6, "contact": 1.0}
	if key == "tracks":
		if frame % 120 == 0:
			run.tire_tracks.soil(run.rear_wheels)
		run.tire_tracks.update(run.rear_wheels, true, true)


func _color(_offset: float, _z: float) -> Color:
	return Color("#cc9146")


func _draw_effect(key: String) -> void:
	match key:
		"tracks": effect.render_run(run, camera)
		"chips": effect.render_run(run, _color)
		"exhaust": effect.render_run(run, Transform3D(Basis.IDENTITY, Vector3(sin(1.7 * run.time), 0, 0)), COACH, false)
		"skid": effect.render_skid(run, wheels, COACH, false)
		"elephant": effect.sample(run.time, false)
		"whale":
			var seconds := run.time - WARM / 60.0
			effect.sample((seconds + 0.65) / Whale.DURATION if seconds < 2 else 0.72 + (seconds - 1.85) / Whale.DURATION)


func _measure(key: String, capture: bool) -> Dictionary:
	_setup(key)
	var script_us := 0
	var frame_us := 0
	var gpu_ms := 0.0
	for frame in WARM + LENGTH:
		_advance(key, frame)
		camera.force_update_transform()
		var start := Time.get_ticks_usec()
		_draw_effect(key)
		# Le rendu forcé précède la synchronisation habituelle de fin de
		# trame. Appliquer les déplacements de cette image avant de dessiner.
		effect.force_update_transform()
		var updated := Time.get_ticks_usec()
		RenderingServer.force_draw(false, 1.0 / 60.0)
		await process_frame
		var end := Time.get_ticks_usec()
		if frame < WARM:
			continue
		script_us += updated - start
		frame_us += end - start
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if capture and frame - WARM in SHOTS:
			var picture := root.get_texture().get_image()
			if picture.save_png(output.path_join("%s-%03d.png" % [key, frame - WARM])) != OK:
				failed = true
	effect.free()
	return {"script_us": script_us, "frame_us": frame_us, "gpu_ms": gpu_ms}

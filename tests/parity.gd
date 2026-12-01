extends SceneTree
## Depuis la racine Git : godot --headless --path bus-station-4 --script res://tests/parity.gd
## Node exécute l'oracle de Bus Station 3. Le jeu exporté n'utilise pas Node.

const Run = preload("res://arcade/run.gd")
const STEP := 1.0 / 64.0

var _events: Array = []
var _failures := 0
var _checkpoints := 0


func _initialize() -> void:
	var output: Array = []
	var oracle := ProjectSettings.globalize_path("res://tests/oracle.cjs")
	var status := OS.execute("node", [oracle], output, true)
	if status != 0:
		printerr("Impossible d'exécuter l'oracle BS3 avec Node (code %d). %s" % [status, "".join(output)])
		quit(1)
		return
	var cases: Variant = JSON.parse_string("".join(output))
	if not cases is Array or cases.is_empty():
		printerr("L'oracle BS3 n'a renvoyé aucun scénario.")
		quit(1)
		return
	for scenario: Dictionary in cases:
		_replay(scenario)
	_check_route()
	print("%d scénarios, %d points de comparaison, %d écarts." % [cases.size(), _checkpoints, _failures])
	quit(0 if _failures == 0 else 1)


func _replay(scenario: Dictionary) -> void:
	var run := Run.new(false, false) # L’oracle BS3 utilise le parcours et les vagues d’origine.
	run.event_happened.connect(func(kind: String, points: int): _events.append([kind, points]))
	_start(run, scenario)
	for action: Dictionary in scenario.actions:
		_events.clear()
		if action.get("restart", false):
			_start(run, scenario)
		if action.get("pause", false):
			run.release_controls() # L'horloge du jeu reste suspendue jusqu'à la reprise.
		if action.get("end", false):
			run.end_run()
		if action.has("speed"):
			run.speed = action.speed
		if action.has("spawn"):
			run.objects.clear()
			run.objects.append({
				"id": -1, "type": action.spawn, "lane": action.get("lane", run.lane_x),
				"z": action.get("z", 1.0), "passed": false,
			})
		for i in range(int(action.get("frames", 1))):
			# Les scénarios de référence de BS3 se déroulent sans véhicules mobiles.
			run.traffic.clear()
			if action.get("ignore", false):
				for object in run.objects:
					object.passed = true
			run.step(STEP, action.get("steer", 0.0), action.get("brake", false), action.get("depth_input", 0.0))
		_checkpoints += 1
		var label := "%s / point %d" % [scenario.name, _checkpoints]
		var expected: Dictionary = action.expected
		for key in expected.state:
			var reference: Variant = expected.state[key]
			if key == "objects":
				# BS3 génère encore ses vagues à l'emplacement des arrêts de BS4.
				reference = reference.filter(func(object: Dictionary):
					return not Run.Road.is_stop_clearway(expected.state.road_z + object.z))
			_compare(label + "/" + key, run.get(key), reference)
		_compare(label + "/événements", _events, expected.events)
		if run.finished:
			var stopped_at := run.distance
			run.step(0.2, 1.0, false)
			_compare(label + "/distance finale", run.distance, stopped_at)


func _start(run: Run, scenario: Dictionary) -> void:
	run.start(int(scenario.seed), scenario.get("cinematic", false))
	if scenario.has("route"):
		run.set_route(scenario.route)


func _check_route() -> void:
	var run := Run.new(true, false)
	var possible_second := {}
	for i in 128:
		run.start(1640531527 * i)
		possible_second[run.biome_for_lap(2)] = true
	_compare("Premier tour des courses", run.biome_for_lap(1), "hills")
	_compare("Changement de paysage au premier kilomètre", possible_second.has("hills"), false)
	_compare("Les huit destinations du tour 2 sont accessibles", possible_second.size(), 8)
	var spectator := Run.new(true, false)
	run.start(19)
	spectator.start(19)
	var eighth := spectator.biome_for_lap(8)
	for tick in 5400:
		for model in [run, spectator]:
			model.traffic.clear()
			for object in model.objects:
				object.passed = true
			model.step(STEP, 0, false)
	_compare("L'anticipation ne change pas les vagues", run.objects, spectator.objects)
	_compare("Le panneau et le changement de tour concordent", run.biome, spectator.biome)
	_compare("L'ordre des lectures ne change pas le tirage", run.biome_for_lap(8), eighth)
	for lap in [2, 3, 4, 8, 100]:
		var marker := Run.Road.z_for_lap(lap)
		_compare("Avant la borne du tour %d" % lap, Run.Road.lap_at_z(marker - 0.001), lap - 1)
		_compare("À la borne du tour %d" % lap, Run.Road.lap_at_z(marker), lap)


func _compare(label: String, actual: Variant, expected: Variant) -> void:
	if expected is Array and actual is Array and actual.size() == expected.size():
		for i in range(expected.size()):
			_compare(label + "[%d]" % i, actual[i], expected[i])
		return
	if expected is Dictionary and actual is Dictionary:
		for key in expected:
			_compare(label + "/" + key, actual.get(key), expected[key])
		return
	if expected is float or expected is int:
		# Plusieurs kilomètres sont parcourus en double précision dans les deux moteurs.
		if (actual is int or actual is float) and absf(float(actual) - float(expected)) <= 2e-6:
			return
	elif actual == expected:
		return
	if _failures < 12:
		printerr("%s : Godot %s, BS3 %s" % [label, actual, expected])
	_failures += 1

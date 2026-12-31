extends MultiMeshInstance3D
## Bouffées du moteur, des pots et des pneus, échantillonnées sur l’horloge de course.

var _exhaust: bool
var _rate: int
var _lifetime: float
var _puffs: Array[Dictionary] = []
var _uploaded := 0
var _previous_origins: Array[Vector3] = []
var _last_time := -1.0
var _run_id := 0
var _sequence := -1
var _coach_id := ""

func _init(exhaust := false) -> void:
	_exhaust = exhaust
	_rate = 16 if exhaust else 12
	_lifetime = 1.05 if exhaust else 1.8

func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/engine_smoke.gdshader")
	paint.set_shader_parameter("exhaust", _exhaust)
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	# Le nuage peut parcourir le tiers de sa vitesse initiale (fusée à
	# 300 km/h), puis monter de 5,6 m. Les instances restent au point de tir.
	extra_cull_margin = 36.0
	hide()

func render_run(run, chassis: Transform3D, model: Dictionary, reduced_motion: bool, opacity := 1.0) -> void:
	var pipes: Array = model.get("exhausts", []) if _exhaust else []
	var emitting: bool = not pipes.is_empty() if _exhaust else run.phase in ["stopping", "crashing"]
	if not emitting:
		if visible:
			_clear_puffs()
			multimesh.visible_instance_count = 0
			hide()
		return

	var origins: Array[Vector3] = []
	var jets: Array[Vector3] = []
	if _exhaust:
		for pipe: Dictionary in pipes:
			var outlet: Array = pipe.outlet
			var axis: Array = pipe.direction
			var direction := Vector3(axis[0], axis[1], -axis[2])
			origins.append(chassis * (Vector3(outlet[0], outlet[1], -outlet[2]) + direction * 0.055))
			jets.append(chassis.basis * direction * 2.6)
	else:
		var lamps: Array = model.headlamp
		origins.append(chassis * Vector3(lamps[0] * 0.9, model.height * 0.68, -lamps[2] - 0.08))
		jets.append(Vector3.ZERO)
	var time: float = run.time
	for i in origins.size():
		origins[i].z -= run.road_z
	var coach_id: String = model.get("id", "")
	var per_outlet := ceili(_lifetime * _rate) + 1
	if not visible or _run_id != run.get_instance_id() or _sequence != run.sequence \
			or coach_id != _coach_id or _previous_origins.size() != origins.size() or time < _last_time:
		_clear_puffs()
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_coach_id = coach_id
		var count := per_outlet * origins.size()
		if multimesh.instance_count != count:
			multimesh.instance_count = count
		for i in origins.size():
			_emit(time, origins[i], -chassis.basis.z * run.speed / 3.6 + jets[i], i)
		show()
	elif time > _last_time:
		var tick := floori(time * _rate)
		var first := maxi(floori(_last_time * _rate) + 1, tick - per_outlet + 1)
		for t in range(first, tick + 1):
			if reduced_motion and t % 2 != 0:
				continue
			var birth := float(t) / _rate
			var fraction := (birth - _last_time) / (time - _last_time)
			for i in origins.size():
				var previous := _previous_origins[i]
				var velocity := (origins[i] - previous) / (time - _last_time) + jets[i]
				_emit(birth, previous.lerp(origins[i], fraction), velocity, i)
	_previous_origins = origins
	_last_time = time
	if _exhaust:
		(material_override as ShaderMaterial).set_shader_parameter("opacity", opacity)
	_draw_puffs(time, run.road_z)

func render_skid(run, wheels: Array[Node3D], model: Dictionary, reduced_motion: bool) -> void:
	var time: float = run.time
	if _run_id != run.get_instance_id() or _sequence != run.sequence or time < _last_time or reduced_motion:
		_clear_puffs()
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_last_time = -1.0
	if run.dodging and not reduced_motion:
		if multimesh.instance_count == 0:
			_rate = 24
			_lifetime = 0.42
			var paint := material_override as ShaderMaterial
			paint.set_shader_parameter("tint", Color("#ccd7db"))
			paint.set_shader_parameter("opacity", 0.56)
		var capacity := wheels.size() * (ceili(_lifetime * _rate) + 1)
		if multimesh.instance_count < capacity:
			multimesh.instance_count = capacity
			_uploaded = 0
		if floori(time * _rate) > floori(_last_time * _rate):
			# Les essieux arrière de la flotte peuvent aussi appartenir à la remorque.
			for i in wheels.size():
				var axle: Dictionary = model.wheels[i]
				if axle.front:
					continue
				# Le MultiMesh défile avec les anciennes bouffées. Les roues
				# restent repérées par rapport au parent (la scène du bus).
				var point := get_parent_node_3d().to_local(wheels[i].global_position)
				point.y -= float(axle.radius) * 0.75
				point.z -= run.road_z
				_emit(time, point, Vector3.ZERO, i)
			_last_time = time
	_draw_puffs(time, run.road_z)
	visible = not _puffs.is_empty()

func _clear_puffs() -> void:
	_puffs.clear()
	_uploaded = 0


func _draw_puffs(time: float, road_z: float) -> void:
	# La transparence impose de conserver l’ordre d’émission. Seule la sortie
	# des plus anciennes bouffées oblige à décaler les instances restantes.
	while not _puffs.is_empty() and time - _puffs.front().birth >= _lifetime:
		_puffs.pop_front()
		_uploaded = 0
	multimesh.visible_instance_count = _puffs.size()
	if _puffs.is_empty():
		return

	# Les dates et les positions envoyées au GPU restent proches de zéro,
	# même après des centaines de tours. Le défilement est commun au lot.
	var first := _puffs[0]
	var anchor: float = first.origin.z
	position.z = road_z + anchor
	for i in range(_uploaded, _puffs.size()):
		var puff := _puffs[i]
		var point: Vector3 = puff.origin
		point.z -= anchor
		var v: Vector3 = puff.velocity
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
		multimesh.set_instance_color(i, Color(puff.seed, 0.0, 0.0))
		multimesh.set_instance_custom_data(i, Color(v.x, v.y, v.z, puff.birth - first.birth))
	_uploaded = _puffs.size()
	(material_override as ShaderMaterial).set_shader_parameter(&"puff_clock", Vector2(time - first.birth, _lifetime))


func _emit(birth: float, origin: Vector3, velocity: Vector3, outlet: int) -> void:
	var seed_value := fposmod(floor(birth * _rate) * 0.618034 + outlet * 0.37, 1.0)
	_puffs.append({"birth": birth, "origin": origin, "velocity": velocity, "seed": seed_value})

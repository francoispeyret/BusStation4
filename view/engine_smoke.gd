extends MultiMeshInstance3D
## Les bouffées quittent le moteur avec son élan, puis montent au-dessus de la route.

const RATE := 12
const LIFETIME := 1.8
var _puffs: Array[Dictionary] = []
var _previous_front := Vector3.ZERO
var _last_time := -1.0
var _run_id := 0
var _sequence := -1

func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/engine_smoke.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = ceili(LIFETIME * RATE) + 1
	multimesh.visible_instance_count = 0
	extra_cull_margin = 2.0
	hide()

func render_run(run, chassis: Transform3D, model: Dictionary, reduced_motion: bool) -> void:
	if run.phase != "stopping" and run.phase != "crashing":
		if visible:
			_puffs.clear()
			multimesh.visible_instance_count = 0
			hide()
		return

	var time: float = run.time
	var lamps: Array = model.headlamp
	var front := chassis * Vector3(lamps[0] * 0.9, model.height * 0.68, -lamps[2] - 0.08)
	front.z -= run.road_z
	if not visible or _run_id != run.get_instance_id() or _sequence != run.sequence or time < _last_time:
		_puffs.clear()
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_emit(time, front, -chassis.basis.z * run.speed / 3.6)
		show()
	elif time > _last_time:
		var velocity := (front - _previous_front) / (time - _last_time)
		var tick := floori(time * RATE)
		var first := maxi(floori(_last_time * RATE) + 1, tick - multimesh.instance_count + 1)
		for i in range(first, tick + 1):
			if reduced_motion and i % 2 != 0:
				continue
			var birth := float(i) / RATE
			var fraction := (birth - _last_time) / (time - _last_time)
			_emit(birth, _previous_front.lerp(front, fraction), velocity)
	_previous_front = front
	_last_time = time
	while not _puffs.is_empty() and time - _puffs.front().birth >= LIFETIME:
		_puffs.pop_front()

	multimesh.visible_instance_count = _puffs.size()
	for i in _puffs.size():
		var puff := _puffs[i]
		var age: float = time - puff.birth
		# La traînée de l'air amortit l'élan du bus ; la fumée monte aussi à l'arrêt.
		var center: Vector3 = puff.origin + puff.velocity * (1.0 - exp(-3.0 * age)) / 3.0
		center.z += run.road_z
		center.y += age * (2.3 + 0.8 * puff.seed)
		center.x += age * (0.4 + 0.32 * sin(age * 3.0 + TAU * puff.seed))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, center))
		multimesh.set_instance_custom_data(i, Color(age / LIFETIME, puff.seed, 0.0, 1.0))

func _emit(birth: float, front: Vector3, velocity: Vector3) -> void:
	var seed_value := fposmod(floor(birth * RATE) * 0.618034, 1.0)
	_puffs.append({"birth": birth, "origin": front, "velocity": velocity, "seed": seed_value})

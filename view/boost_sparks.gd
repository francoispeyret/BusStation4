extends MultiMeshInstance3D
## Les étincelles conservent le repère de leur tuyère à l'instant du départ.

# 32 salves à 48 Hz couvrent la durée maximale d'un ruban (0,48 + 0,14 s).
const BURST_COUNT := 32
const BURST_RATE := 48.0
const SPARKS_PER_BURST := 12
const MAX_LIFETIME := 0.62
var _paint := ShaderMaterial.new()
var _births := PackedFloat32Array()
var _run_id := 0
var _sequence := -1
var _last_time := -1.0
var _last_emission := -1.0
var _was_emitting := false
var _previous_exhaust := Transform3D.IDENTITY

func _ready() -> void:
	_paint.shader = preload("res://view/boost_sparks.gdshader")
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ribbon := QuadMesh.new()
	ribbon.subdivide_depth = 5
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ribbon
	multimesh.instance_count = BURST_COUNT * SPARKS_PER_BURST
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	# Le shader déplace les sommets autour des points d'émission du MultiMesh.
	extra_cull_margin = 9.0
	_births.resize(BURST_COUNT)
	hide()

func render_run(run, exhaust: Transform3D, spacing: float, reduced_motion: bool) -> void:
	var time: float = run.time
	if _run_id != run.get_instance_id() or _sequence != run.sequence or time < _last_time:
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		_births.fill(-1.0)
		_last_emission = -1.0
		_was_emitting = false
	# Seule la translation longitudinale du monde est commune aux rubans.
	position.z = run.road_z
	exhaust.origin.z -= run.road_z
	var emitting: bool = run.boost > 0.0 or run.rocket_remaining > 0.0
	if emitting:
		var tick := floori(time * BURST_RATE)
		if not _was_emitting:
			_emit(tick, time, exhaust, spacing)
		else:
			var first := maxi(floori(_last_time * BURST_RATE) + 1, tick - BURST_COUNT + 1)
			for i in range(first, tick + 1):
				var birth := i / BURST_RATE
				var fraction := (birth - _last_time) / (time - _last_time)
				_emit(i, birth, _previous_exhaust.interpolate_with(exhaust, fraction), spacing)
		_paint.set_shader_parameter("spark_birth", _births)
	_previous_exhaust = exhaust
	_was_emitting = emitting
	_last_time = time
	visible = time - _last_emission < MAX_LIFETIME
	if visible:
		multimesh.visible_instance_count = multimesh.instance_count / 3 if reduced_motion else multimesh.instance_count
		_paint.set_shader_parameter("spark_clock", time)

func _emit(tick: int, birth: float, exhaust: Transform3D, spacing: float) -> void:
	var slot := tick % BURST_COUNT
	_births[slot] = birth
	_last_emission = birth
	var left := exhaust.translated_local(Vector3.LEFT * spacing)
	var right := exhaust.translated_local(Vector3.RIGHT * spacing)
	for i in SPARKS_PER_BURST:
		multimesh.set_instance_transform(i * BURST_COUNT + slot, left if i % 2 == 0 else right)

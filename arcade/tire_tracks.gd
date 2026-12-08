extends RefCounted
## Trajectoires absolues des deux pneus arrière après un passage dans la bouse.

const Road := preload("res://arcade/road.gd")
const SOILED_METRES := 50.0
const SAMPLE_METRES := 0.6

var remaining := 0.0
var marks: Array[PackedVector2Array] = []
var _previous := PackedVector2Array()
var _start := PackedVector2Array()
var _sample_distance := 0.0


func reset() -> void:
	remaining = 0.0
	marks.clear()
	_previous.clear()
	_start.clear()
	_sample_distance = 0.0


func soil(wheels: Array[Dictionary]) -> void:
	if remaining <= 0.0:
		_previous = _positions(wheels)
		_start = _previous
		_sample_distance = 0.0
	remaining = SOILED_METRES


func update(wheels: Array[Dictionary], rolling: bool, grounded: bool) -> void:
	if not marks.is_empty():
		# La caméra commune peut rester en retrait du bus qui a marqué la route.
		var cutoff: float = minf(wheels[0].z, wheels[1].z) - Road.REAR_VISIBILITY_METRES - 16.0
		while not marks.is_empty() and maxf(marks.front()[2].y, marks.front()[3].y) < cutoff:
			marks.pop_front()
	if remaining <= 0.0:
		return
	var current := _positions(wheels)
	var travelled := 0.5 * (current[0] + current[1]).distance_to(_previous[0] + _previous[1])
	var marked := minf(remaining, travelled) if rolling else 0.0
	remaining -= marked
	if not rolling or not grounded:
		_start = current
		_sample_distance = 0.0
	elif marked > 0.0:
		_sample_distance += marked
		if _sample_distance >= SAMPLE_METRES or remaining <= 0.0:
			var end := current
			if marked < travelled:
				var portion := marked / travelled
				end = PackedVector2Array([_previous[0].lerp(current[0], portion),
					_previous[1].lerp(current[1], portion)])
			marks.append(PackedVector2Array([_start[0], _start[1], end[0], end[1]]))
			_start = end
			_sample_distance = 0.0
	_previous = current


static func _positions(wheels: Array[Dictionary]) -> PackedVector2Array:
	return PackedVector2Array([Vector2(wheels[0].x, wheels[0].z), Vector2(wheels[1].x, wheels[1].z)])

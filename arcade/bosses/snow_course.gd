extends RefCounted
## Deux bancs de neige délimitent un couloir. Les Z sont absolus.

const BANK_SHOULDER_LANES := 0.65
const CLEAR_BEHIND := 4.0
const CLEAR_AHEAD := 20.0
const WEAVE_AMPLITUDE := 0.45
const WEAVE_LENGTH := 132.0
const WEAVE_ENTRY_LENGTH := 32.0
const JET_ATTACK_LENGTH := 52.0
const JET_ATTACK_TRANSITION := 14.0

var start_z: float
var end_z: float
var _corridor_half_width: float
var _bank_outer_lane: float
var _weave_amplitude: float
var _clearings: Array[Dictionary] = []
var _jet_attacks: Array[Dictionary] = []


func _init(first_z: float, corridor_width: float, road_half_lanes: float) -> void:
	start_z = first_z
	end_z = first_z
	_corridor_half_width = corridor_width * 0.5
	_bank_outer_lane = road_half_lanes + BANK_SHOULDER_LANES
	_weave_amplitude = clampf(road_half_lanes - _corridor_half_width, 0.0, WEAVE_AMPLITUDE)


func extend(absolute_z: float) -> void:
	end_z = maxf(end_z, absolute_z)


func add_jet_attack(absolute_z: float, corridor_lane: float) -> void:
	_jet_attacks.append({"z": absolute_z, "lane": corridor_lane})


func center_lane(absolute_z: float) -> float:
	var distance := absolute_z - start_z
	var weave := _weave_amplitude * sin(TAU * distance / WEAVE_LENGTH) \
		* smoothstep(0.0, WEAVE_ENTRY_LENGTH, distance)
	for index in range(_jet_attacks.size() - 1, -1, -1):
		var attack := _jet_attacks[index]
		var progress: float = absolute_z - attack.z
		if progress >= 0.0:
			var reach := minf(progress, JET_ATTACK_LENGTH - progress)
			return lerpf(weave, attack.lane, smoothstep(0.0, JET_ATTACK_TRANSITION, reach))
	return weave


# Les bornes latérales restent accessibles lorsque le banc n'est pas encore déposé.
func bounds(absolute_z: float, side: int) -> Vector2:
	var center := center_lane(absolute_z)
	if side < 0:
		return Vector2(-_bank_outer_lane, center - _corridor_half_width)
	return Vector2(center + _corridor_half_width, _bank_outer_lane)


func bank_side(lane: float, absolute_z: float, extra_width := 0.0) -> int:
	if absolute_z <= start_z or absolute_z > end_z:
		return 0
	for side: int in [-1, 1]:
		var bank := bounds(absolute_z, side)
		if lane >= bank.x - extra_width and lane <= bank.y + extra_width and not is_cleared(absolute_z, side):
			return side
	return 0


func clear(absolute_z: float, side: int) -> void:
	_clearings.append({"side": side, "from_z": absolute_z - CLEAR_BEHIND, "to_z": absolute_z + CLEAR_AHEAD})


func is_cleared(absolute_z: float, side: int) -> bool:
	for clearing in _clearings:
		if clearing.side == side and absolute_z >= clearing.from_z and absolute_z <= clearing.to_z:
			return true
	return false


func clearings_between(from_z: float, to_z: float, side: int) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	for clearing in _clearings:
		if clearing.side == side and clearing.to_z > from_z and clearing.from_z < to_z:
			spans.append(Vector2(maxf(from_z, clearing.from_z), minf(to_z, clearing.to_z)))
	spans.sort_custom(func(left: Vector2, right: Vector2) -> bool: return left.x < right.x)
	var count := 0
	for span in spans:
		if count > 0 and span.x <= spans[count - 1].y:
			var previous := spans[count - 1]
			spans[count - 1] = Vector2(previous.x, maxf(previous.y, span.y))
		else:
			spans[count] = span
			count += 1
	spans.resize(count)
	return spans


func prune(behind_z: float) -> void:
	for index in range(_clearings.size() - 1, -1, -1):
		if _clearings[index].to_z < behind_z:
			_clearings.remove_at(index)
	while not _jet_attacks.is_empty() and _jet_attacks.front().z + JET_ATTACK_LENGTH < behind_z:
		_jet_attacks.pop_front()

extends RefCounted
## Contact des deux carrosseries dans le repère du placement (décalage, profondeur).

const CONTACT_EPSILON := 0.00005
const RELEASE_GAP := 0.26
const IMPACT_SPEED := 5.4
const IMPACT_PLACEMENT := 0.20
const STEERING_PUSH_SPEED := 4.0
const BUMP_SECONDS := 0.32
const SPARK_INTERVAL := 0.16
const SOUND_INTERVAL := 0.14
const PRESSURE_EPSILON := 0.0001

var _axis := -1
var _direction := 0.0
var _hard_contact := false
var _pressing := false
var _ghost_overlap := false
var _next_sparks := 0.0
var _next_sound := 0.0


func reset() -> void:
	_axis = -1
	_direction = 0.0
	_hard_contact = false
	_pressing = false
	_ghost_overlap = false
	_next_sparks = 0.0
	_next_sound = 0.0


func resolve(first, second, first_motion: Vector2, second_motion: Vector2,
	first_input: Vector2, second_input: Vector2, dt: float, path: float) -> Dictionary:
	var first_start := Vector2(first.lane_x * first.LANE_WIDTH, first.depth_offset)
	var second_start := Vector2(second.lane_x * second.LANE_WIDTH, second.depth_offset)
	var extent: Vector2 = 0.5 * (first.coach_contact_size + second.coach_contact_size)
	var original_gap := second_start - first_start
	if _passes_through(first, second, original_gap, extent):
		return {}
	var first_limit: Vector2 = first.motion.coach_contact_limit()
	var second_limit: Vector2 = second.motion.coach_contact_limit()
	var first_low := Vector2(-first_limit.x, 0.0)
	var second_low := Vector2(-second_limit.x, 0.0)
	# Côté terre-plein, reporter la poussée sur le bus qui dispose encore de place.
	var first_edge: float = first.motion.median_contact_limit(path, first_motion.y)
	var second_edge: float = second.motion.median_contact_limit(path, second_motion.y)
	if first_edge > 0.0:
		first_low.x = first_edge
	elif first_edge < 0.0:
		first_limit.x = first_edge
	if second_edge > 0.0:
		second_low.x = second_edge
	elif second_edge < 0.0:
		second_limit.x = second_edge
	var first_end := (first_start + first_motion).clamp(first_low, first_limit)
	var second_end := (second_start + second_motion).clamp(second_low, second_limit)
	var proposed_gap := second_end - first_end
	var overlap := extent - proposed_gap.abs()
	if not _touching(overlap):
		return {}

	# Résoudre le contact sur l’axe le moins enfoncé, en conservant l’ordre initial.
	var axis := 0 if overlap.x <= overlap.y else 1
	var direction := signf(original_gap[axis])
	if direction == 0.0:
		direction = 1.0 if first.player_index < second.player_index else -1.0
	var first_travel: float = first_end[axis] - first_start[axis]
	var second_travel: float = second_end[axis] - second_start[axis]
	var closure := (first_travel - second_travel) * direction
	var original_clearance := absf(original_gap[axis]) - extent[axis]
	var contact_time := clampf(original_clearance / closure, 0.0, 1.0) if closure > CONTACT_EPSILON else 0.0
	var first_pressure := first_input[axis] * direction
	var second_pressure := -second_input[axis] * direction
	var opposed := first_pressure > 0.0 and second_pressure > 0.0
	var pressing_side := axis == 0 and (first_pressure > 0.0 or second_pressure > 0.0)
	var advantage := first_pressure - second_pressure
	var tied := opposed and absf(advantage) <= PRESSURE_EPSILON
	var impact_speed := maxf(0.0, closure) / dt
	var translation := 0.5 * (first_travel + second_travel)
	if opposed:
		translation = 0.0 if tied else 0.75 * first.PLACEMENT_SPEED * dt * advantage * direction
	elif pressing_side and impact_speed < IMPACT_SPEED:
		# Le braquage continue de pousser lorsque le contact aligne les carrosseries.
		var pressure := maxf(first_pressure, 0.0) - maxf(second_pressure, 0.0)
		var push := STEERING_PUSH_SPEED * dt * pressure * direction
		if absf(push) > absf(translation):
			translation = push

	var new_contact := _axis != axis or _direction != direction
	var strong := impact_speed >= IMPACT_SPEED and not tied
	var strong_onset := strong and (new_contact or not _hard_contact)
	_hard_contact = strong or (not new_contact and _hard_contact)
	_axis = axis
	_direction = direction

	# Les bus restent de part et d’autre du milieu, dans les limites de la chaussée.
	var strength := clampf(impact_speed / 9.0, 0.15, 1.0)
	var midpoint_before := 0.5 * (first_start[axis] + second_start[axis])
	var midpoint: float = midpoint_before + 0.5 * (first_travel + second_travel) * contact_time
	midpoint += (1.0 - contact_time) * translation
	var half_gap := 0.5 * extent[axis]
	var first_offset := -direction * half_gap
	var second_offset := direction * half_gap
	var first_min: float = first_low[axis]
	var second_min: float = second_low[axis]
	midpoint = clampf(midpoint, maxf(first_min - first_offset, second_min - second_offset),
		minf(first_limit[axis] - first_offset, second_limit[axis] - second_offset))
	first_end[axis] = midpoint + first_offset
	second_end[axis] = midpoint + second_offset
	if strong_onset:
		var winner := signf(advantage) * direction if opposed else signf(translation)
		var shove := winner * strength * IMPACT_PLACEMENT * (absf(advantage) if opposed else 1.0)
		if winner == direction:
			second_end[axis] = clampf(second_end[axis] + shove, second_min, second_limit[axis])
		else:
			first_end[axis] = clampf(first_end[axis] + shove, first_min, first_limit[axis])

	var pressing := closure > CONTACT_EPSILON or opposed or pressing_side
	var feedback := _feedback(first.time, pressing, new_contact, strong, strong_onset)
	if feedback.spark:
		feedback.point = _contact_point(first, second, first_end, second_end)
	feedback.first = first_end - first_start
	feedback.second = second_end - second_start
	feedback.strength = minf(0.55, strength) if tied else strength
	return feedback


func _passes_through(first, second, gap: Vector2, extent: Vector2) -> bool:
	if first.active_bonus == "ghost" or second.active_bonus == "ghost":
		reset()
		_ghost_overlap = true
		return true
	if _ghost_overlap:
		# L’expiration du fantôme laisse d’abord sortir les carrosseries qui se chevauchent.
		var clearance := gap.abs() - extent
		if clearance.x < -CONTACT_EPSILON and clearance.y < -CONTACT_EPSILON:
			return true
		_ghost_overlap = false
	return false


func _touching(overlap: Vector2) -> bool:
	if overlap.x >= -CONTACT_EPSILON and overlap.y >= -CONTACT_EPSILON:
		return true
	# Une légère séparation ne suffit pas à redéclencher le son du choc.
	if overlap.x < -RELEASE_GAP or overlap.y < -RELEASE_GAP:
		_axis = -1
		_hard_contact = false
		_pressing = false
	return false


func _feedback(time: float, pressing: bool, new_contact: bool, strong: bool, strong_onset: bool) -> Dictionary:
	var pressure_onset := pressing and (new_contact or not _pressing)
	_pressing = pressing
	var spark: bool = pressing and (pressure_onset or strong_onset or time >= _next_sparks)
	var sound := ""
	if spark:
		_next_sparks = time + SPARK_INTERVAL
		if (pressure_onset or strong_onset) and time >= _next_sound:
			sound = "coop_bus_impact" if strong else "coop_bus_contact"
			_next_sound = time + SOUND_INTERVAL
	return {"spark": spark, "sound": sound, "point": Vector2.ZERO}


func _contact_point(first, second, first_end: Vector2, second_end: Vector2) -> Vector2:
	var point := Vector2.ZERO
	var first_half: Vector2 = first.coach_contact_size * 0.5
	var second_half: Vector2 = second.coach_contact_size * 0.5
	point[_axis] = 0.5 * (first_end[_axis] + second_end[_axis] + _direction * (first_half[_axis] - second_half[_axis]))
	var tangent := 1 - _axis
	point[tangent] = 0.5 * (maxf(first_end[tangent] - first_half[tangent], second_end[tangent] - second_half[tangent])
		+ minf(first_end[tangent] + first_half[tangent], second_end[tangent] + second_half[tangent]))
	return point

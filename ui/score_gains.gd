extends Control
## Un seul cumul par pilote. La simulation crédite les points immédiatement.

signal gain_started(rank: int, points: int)
signal series_finished(rank: int)

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const PopCitron := preload("res://ui/pop_citron.gd")


class Gain extends PopCitron:
	var driver: Run
	var side: int
	var start: float
	var last: float
	var rank := 0
	var total := 0
	var value := 0
	var initial := 0
	var duration := 0.0
	var pulse := 0.0
	var pending := 0
	var closed := false

	func add(points: int) -> void:
		# Si le montant défile encore, repartir du chiffre affiché, sans saut.
		initial = value
		last = driver.time
		rank += 1
		total += points
		pending += points
		duration = clampf(0.165 + 0.012 * sqrt(total - initial), 0.185, 0.39)

	func count(age: float, reduced: bool) -> void:
		if reduced:
			value = total
			pulse = 0.0
			return
		var progress := minf(1.0, (age + 1.0 / 60.0) / duration)
		value = maxi(maxi(value, 1), total - roundi((total - initial) * pow(1.0 - progress, 1.72)))
		pulse = smoothstep(0.0, 0.078, age) * (1.0 - smoothstep(0.078, 0.255, age))


var _active: Array[Gain] = [null, null]


func clear() -> void:
	for gain in _active:
		if gain:
			discard(gain.driver)


func discard(driver: Run) -> void:
	var gain := _active[driver.player_index]
	if gain:
		_active[driver.player_index] = null
		gain.free()


func displayed_score(driver: Run) -> int:
	var gain := _active[driver.player_index]
	if gain and gain.driver == driver:
		return maxi(0, driver.score - (gain.total - gain.value))
	return driver.score


func score_pulse(driver: Run) -> float:
	var gain := _active[driver.player_index]
	return gain.pulse if gain and gain.driver == driver else 0.0


func add_start_previews(viewport: SubViewport) -> void:
	viewport.oversampling_override = get_viewport().get_oversampling()
	var sample := PopCitron.new()
	viewport.add_child(sample)
	sample.size = Vector2(640, 240)
	sample.present(Vector2(50, 100), 1, 0.12, 0.12, 1023456789, 2, 0.12, false)


func add_gain(driver: Run, points: int) -> void:
	var gain := _active[driver.player_index]
	if gain and (gain.closed or gain.driver != driver or driver.time < gain.last \
			or driver.time - gain.last >= PopCitron.WINDOW):
		discard(driver)
		gain = null
	if not gain:
		gain = Gain.new()
		gain.driver = driver
		gain.start = driver.time
		_active[driver.player_index] = gain
		add_child(gain)
		gain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	gain.add(points)


func _choose_side(driver: Run, road: RoadView) -> int:
	var partner: Run = driver.teammate()
	if partner:
		if is_equal_approx(driver.lane_x, partner.lane_x):
			return -1 if driver.player_index == 0 else 1
		return -1 if driver.lane_x < partner.lane_x else 1
	return -1 if road.score_anchor(driver, 1).x < size.x * 0.5 - 6.0 else 1


func render_run(state: Run, road: RoadView, reduced_motion: bool) -> void:
	if get_child_count() == 0:
		return
	for gain in _active:
		if not gain:
			continue
		var driver := gain.driver
		var age := driver.time - gain.last
		if driver.finished or age < 0.0 or age >= PopCitron.DURATION \
				or (driver != state and driver != state.teammate()):
			discard(driver)
			continue
		# Un aimant peut déclencher plusieurs gains au même pas. Une seule attaque suffit.
		if gain.pending > 0:
			gain_started.emit(gain.rank, gain.pending)
			gain.pending = 0
		if age >= PopCitron.WINDOW and not gain.closed:
			gain.closed = true
			series_finished.emit(gain.rank)
		if gain.side == 0 or driver.teammate():
			gain.side = _choose_side(driver, road)
		gain.count(age, reduced_motion)
		gain.present(road.score_anchor(driver, gain.side), gain.side, age, driver.time - gain.start,
			gain.value, gain.rank, driver.time, reduced_motion)

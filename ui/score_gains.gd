extends Control

const Pixel := preload("res://ui/pixel.gd")
## Les gains suivent le bus et l'horloge de chaque pilote, y compris en coop.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const DURATION := 1.5
const DRIFT := 80.0
const GAP := 12.0
const FULL_SIZE_POINTS := 100.0

class Gain extends Label:
	var player: int
	var start: float
	var side: int
	var row := 0

var _rng := RandomNumberGenerator.new()


func clear() -> void:
	for gain in get_children():
		gain.free()


func _choose_side(driver: Run) -> int:
	var partner: Run = driver.teammate()
	if partner != null:
		if is_equal_approx(driver.lane_x, partner.lane_x):
			return -1 if driver.player_index == 0 else 1
		return -1 if driver.lane_x < partner.lane_x else 1
	if get_child_count() > 0:
		return -get_child(-1).side
	return -1 if _rng.randi_range(0, 1) == 0 else 1


func add_start_previews(viewport: SubViewport) -> void:
	# La taille de la fenêtre détermine la résolution des glyphes et des contours.
	viewport.oversampling_override = get_viewport().get_oversampling()
	# Évitement, bonus courant et gain à taille maximale (ticket).
	for points in [10, 50, 100]:
		var gain := _make_label(points)
		gain.theme = preload("res://ui/arcade_theme.tres")
		gain.text = "+0123456789pts"
		viewport.add_child(gain)


func _make_label(points: int) -> Gain:
	var gain := Gain.new()
	gain.text = "+%dpts" % points
	gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gain.theme_type_variation = &"StatValue"
	var text_scale := lerpf(0.55, 1.0, minf(points / FULL_SIZE_POINTS, 1.0))
	gain.add_theme_font_override("font", Pixel.font(700))
	gain.add_theme_font_size_override("font_size", roundi(40 * text_scale))
	gain.add_theme_color_override("font_color", Pixel.GOLD)
	gain.add_theme_color_override("font_outline_color", Pixel.INK)
	gain.add_theme_constant_override("outline_size", roundi(5 * text_scale))
	gain.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	return gain


func add_gain(driver: Run, points: int) -> void:
	var gain := _make_label(points)
	gain.player = driver.player_index
	gain.start = driver.time
	gain.side = _choose_side(driver)
	var occupied: Array[int] = []
	for other: Gain in get_children():
		if other.player == gain.player and other.side == gain.side:
			occupied.append(other.row)
	while gain.row in occupied:
		gain.row += 1
	add_child(gain)
	gain.reset_size()
	gain.pivot_offset = Vector2(gain.size.x if gain.side < 0 else 0.0, gain.size.y * 0.5)
	gain.rotation = -gain.side * 0.065


func render_run(state: Run, road: RoadView, reduced_motion: bool) -> void:
	if get_child_count() == 0:
		return
	for gain: Gain in get_children():
		var driver: Run = state if state.player_index == gain.player else state.teammate()
		var age := driver.time - gain.start
		if age < 0.0 or age >= DURATION or driver.finished:
			gain.free()
			continue
		var anchor := road.score_anchor(driver, gain.side)
		gain.visible = anchor.is_finite()
		if not gain.visible:
			continue
		var travel := 0.0 if reduced_motion else age / DURATION
		var burst := 0.0 if reduced_motion else 1.0 - smoothstep(0.0, 0.2, age)
		# Sur les voies extérieures, réserver aussi la place de la dérive.
		var space := anchor.x if gain.side < 0 else size.x - anchor.x
		var fit := clampf((space - GAP * 2.0) / (gain.size.x + DRIFT), 0.0, 1.0)
		gain.scale = Vector2.ONE * fit * Pixel.UI_SCALE * (1.0 + 0.14 * burst)
		gain.position = anchor - gain.pivot_offset + Vector2(gain.side * (GAP + DRIFT * fit * travel),
			-58.0 * gain.row - 14.0 * travel)
		gain.modulate.a = 1.0 - smoothstep(1.1, DURATION, age)

extends "res://ui/arcade/hud_draw.gd"
## Indicateurs communs de course et total individuel en solo.

const Run := preload("res://arcade/run.gd")
const FLAG := preload("res://ui/icons/hud/drapeau.svg")
const ARM := preload("res://ui/icons/hud/bras-muscle.svg")

var fps := ""
var score := ""
var distance := ""
var unit := ""
var lap := 0
var difficulty := 0
var _wins := 0
var _endless := false
var _pulse := 0.0
var _coop := false
var _benchmark := ""
var _shade := GradientTexture2D.new()


func _ready() -> void:
	# Ombre douce sur le ciel pour garder la rangée lisible à contre-jour.
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color("03192399"), Color("03192300")])
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5, 0.0)
	_shade.fill_to = Vector2(1.0, 0.0)


func refresh(points: String, state: Run, coop: bool, benchmark: String, pulse := 0.0) -> void:
	var m := maxi(0, floori(state.distance))
	var next_unit := "m" if m < 1000 else "km"
	var value := str(m) if m < 1000 else ("%d,%02d" % [floori(m / 1000.0), floori(m / 10.0) % 100])
	if score == points and distance == value and unit == next_unit and _coop == coop \
			and lap == state.lap and difficulty == state.difficulty_percent and _benchmark == benchmark \
			and _wins == state.powers.victories.size() and _endless == state.endless and _pulse == pulse:
		return
	score = points
	distance = value
	unit = next_unit
	lap = state.lap
	difficulty = state.difficulty_percent
	_wins = state.powers.victories.size()
	_endless = state.endless
	_pulse = pulse
	_coop = coop
	_benchmark = benchmark
	var progress := "Route infinie" if _endless else "%d boss sur %d" % [_wins, Run.Career.BOSSES.size()]
	accessibility_name = benchmark if not benchmark.is_empty() else (
		"Tour %s · %s %s · Difficulté %d %% · %s" % [_lap_text(), distance, unit, difficulty, progress]
		+ ("" if coop else " · " + score + " pts"))
	queue_redraw()


func _lap_text() -> String:
	return "%02d" % lap if _endless else "%02d/%d" % [lap, Run.ALIEN_BOSS_LAP]


func _draw() -> void:
	if not _benchmark.is_empty():
		_draw_benchmark(size.y * 0.5)
		return
	draw_set_transform(Vector2(size.x * 0.5, 0))
	draw_texture_rect(_shade, Rect2(Vector2(-462, 0) * UNIT, Vector2(924, 212) * UNIT), false)
	# Les grands nombres s’allongent vers les bords pour préserver le kilométrage.
	var lap_text := _lap_text()
	var extra := mini(2, lap_text.length() - 2) * 8
	_stat(FLAG, -176 - 2 * extra, lap_text, -131 - extra)
	_draw_progress(-131 - extra)
	number(distance + " " + unit, Vector2(-11, 40), 29, 163)
	_stat(ARM, 117, "%d %%" % difficulty, 186 if difficulty >= 100 else 178)
	if not _coop:
		var stretch := Vector2(1.0 + 0.093 * _pulse, 1.0 + 0.136 * _pulse)
		draw_set_transform(size - Vector2(141, 108) * UNIT, deg_to_rad(-1.5), stretch)
		number(score.replace(" ", " ") + " pts", Vector2(0, 15), 43, 243, CREAM.lerp(GOLD, 0.86 * _pulse))


func _stat(icon: Texture2D, x: float, value: String, label_x: float) -> void:
	var rect := Rect2(Vector2(x - 19.5, 10.5) * UNIT, Vector2.ONE * 39 * UNIT)
	draw_texture_rect(icon, Rect2(rect.position + Vector2(0, 4), rect.size), false, SHADOW)
	draw_texture_rect(icon, rect, false)
	number(value, Vector2(label_x, 40), 29, 2 * (label_x - x - 24))


func _draw_progress(x: float) -> void:
	var center := Vector2(x, 52) * UNIT
	if _endless:
		var points := PackedVector2Array()
		for i in 41:
			var angle := TAU * i / 40.0
			points.append(center + Vector2(12 * cos(angle), 5 * sin(2 * angle)) * UNIT)
		draw_polyline(points, SHADOW, 5 * UNIT, true)
		draw_polyline(points, GOLD, 2.5 * UNIT, true)
	else:
		for i in Run.Career.BOSSES.size():
			var pos := center + Vector2((i - 1) * 15 * UNIT, 0)
			draw_circle(pos, 5.2 * UNIT, SHADOW, true, -1, true)
			draw_circle(pos, 3.6 * UNIT, GOLD if i < _wins else Color(CREAM, 0.35), true, -1, true)


func _draw_benchmark(bottom: float) -> void:
	var fields := _benchmark.split(" · ")
	txt(fields[0], 43, 55, 47, 700)
	txt(fps, size.x * 0.5 - 44, 50, 30, 600, PAPER, "r")
	if fields.size() >= 3:
		txt(fields[2], 44, 101, 28, 600, GOLD)
	if fields.size() < 2:
		return
	var times := fields[1].split(" / ")
	if times.size() != 2:
		return
	var duration := _seconds(times[1])
	var center := size.x * 0.25
	txt(fields[1], center, bottom - 93, 32, 600, PAPER, "c")
	bar(center - 246, bottom - 60, 492, 13, float(_seconds(times[0])) / maxi(1, duration), MINT, 24)


func _seconds(clock: String) -> int:
	return clock.get_slice(":", 0).to_int() * 60 + clock.get_slice(":", 1).to_int()

extends "res://ui/pixel_draw.gd"
## Les mesures changent moins souvent que la simulation, surtout après le premier kilomètre.

var _lap := 0
var _difficulty := 0
var _wins := 0
var _endless := false
var fps := ""
var score := ""
var distance := ""
var unit := ""
var _pulse := 0.0
var _progress := 0.0
var _coop := false
var _benchmark := ""


func route_status(lap: int, difficulty: int, wins: int, endless := false) -> void:
	if _lap == lap and _difficulty == difficulty and _wins == wins and _endless == endless:
		return
	_lap = lap
	_difficulty = difficulty
	_wins = wins
	_endless = endless
	_update_description()
	queue_redraw()


func refresh(points: String, metres: float, coop: bool, benchmark: String, pulse := 0.0) -> void:
	var m := maxi(0, floori(metres))
	var next_unit := "m" if m < 1000 else "km"
	var value := str(m) if m < 1000 else ("%d,%02d" % [floori(m / 1000.0), floori(m / 10.0) % 100])
	var progress := ceilf((m % 1000) / 125.0) / 8.0
	if score == points and distance == value and unit == next_unit and _coop == coop \
			and _progress == progress and _benchmark == benchmark and _pulse == pulse:
		return
	score = points
	distance = value
	unit = next_unit
	_pulse = pulse
	_progress = progress
	_coop = coop
	_benchmark = benchmark
	_update_description()
	queue_redraw()


func _update_description() -> void:
	accessibility_name = _benchmark if not _benchmark.is_empty() else (
		("" if _coop else score + " pts · ") + distance + " " + unit
		+ (" · Route infinie · Tour %d" % _lap if _endless else ""))


func _draw() -> void:
	var right := size.x * 0.5 - 32
	var bottom := size.y * 0.5
	if not _benchmark.is_empty():
		_draw_benchmark(bottom)
	elif _coop:
		var center := size.x * 0.25
		txt(distance + " " + unit, center, bottom - 69, 35, 700, PAPER, "c", -1, 150)
		bar(center - 60, bottom - 44, 120, 8, _progress, MINT, 8)
	else:
		var pivot := Vector2(right * 2.0, 104.0)
		var stretch := Vector2(1.0 + 0.093 * _pulse, 1.0 + 0.136 * _pulse)
		draw_set_transform(pivot * (Vector2.ONE - stretch), 0.0, stretch)
		var color := PAPER.lerp(GOLD, 0.86 * _pulse)
		txt(score, right - width("pts", 400, 43) - 9, 52, 58, 700, color, "r", 7, 490)
		txt("pts", right, 53, 43, 400, PAPER, "r", 5.5)
		draw_set_transform(Vector2.ZERO)
		var metres_width: float = width(distance, 700, 45)
		txt(distance, 32, bottom - 66, 45, 700, PAPER, "l", 4)
		txt(unit, 40 + metres_width, bottom - 63, 37.5, 400, PAPER, "l", 3.5)
		bar(32, bottom - 42.5, 8 + metres_width + width(unit, 400, 37.5), 8, _progress, MINT, 8)

	if _benchmark.is_empty() and _lap > 0:
		# Trois tampons de ligne. L’or marque les combats gagnés.
		var x := size.x * .25 if _coop else 148.0
		var y := bottom - 119.0
		panel(x - 116, y - 17, 232, 34, 17, Color(INK, 0.88))
		if _endless:
			var points := PackedVector2Array()
			for i in 41:
				var angle := TAU * i / 40.0
				points.append(Vector2(x - 86 + 14 * cos(angle), y + 7 * sin(2 * angle)) * 2)
			draw_polyline(points, GOLD, 5, true)
			txt("TOUR %d" % _lap, x - 59, y, 18, 700, PAPER, "l", 0, 100)
		else:
			txt("TOUR %d/9" % _lap, x - 100, y, 18, 700, PAPER, "l", 0)
			for i in 3:
				draw_circle(Vector2(x - 8 + i * 15, y) * 2, 9.0, GOLD if i < _wins else Color(PAPER, .35), true, -1, true)
		txt("%d %%" % _difficulty, x + 100, y, 19, 700, GOLD if _difficulty >= 100 else MINT, "r", 0)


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

extends Control
## Cumul Pop citron d’un pilote. Toutes les impulsions suivent le temps de course.

const Pixel := preload("res://ui/pixel.gd")
const FACE := preload("res://ui/quicksand_bold.tres")
const WINDOW := 1.05
const DURATION := WINDOW + 0.37
const PAPER := Color("ffedc8")
const GOLD := Color("ffcf01")
const DIGIT_ADVANCE := 36.5

static var _star_points := PackedVector2Array([Vector2.UP, Vector2(0.23, -0.23), Vector2.RIGHT, Vector2(0.23, 0.23),
	Vector2.DOWN, Vector2(-0.23, 0.23), Vector2.LEFT, Vector2(-0.23, -0.23)])

## Emprise du montant avec ses contours, hors éclats.
var bounds := Rect2()
var _age := 0.0
var _rank := 0
var _digits := ""
var _charge := 0.0
var _pose := Transform2D.IDENTITY
var _extra := 0.0
var _twinkle := 0.0
var _reduced := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


static func _pulse(t: float, peak: float, end: float) -> float:
	return smoothstep(0.0, peak, t) * (1.0 - smoothstep(peak, end, t))


func present(anchor: Vector2, side: int, age: float, series_age: float, value: int, rank: int,
		now: float, reduced_motion: bool) -> void:
	visible = anchor.is_finite() and size.x > 0.0 and size.y > 0.0 and age < DURATION
	if not visible:
		bounds = Rect2()
		return
	_age = age
	_rank = rank
	var digits := str(value)
	if _digits != digits:
		_digits = digits
		accessibility_name = "+%s pts" % digits
		_extra = (digits.length() - 3) * DIGIT_ADVANCE * 0.5
	_reduced = reduced_motion
	var rise := 1.0 if _reduced else smoothstep(0.0, 0.115, age)
	var level := clampf((rank - 2 + rise) / 6.0, 0.0, 1.0)
	_charge = 0.76 * level + 0.24 * minf(1.0, value / 450.0)
	# L’ancre projetée est en coordonnées écran, le dessin suit la grille 1536 × 864 du HUD.
	var ratio := minf(size.x / 1536.0, size.y / 864.0)
	var weight := (0.92 + _charge * 0.34) * ratio
	var tilt := deg_to_rad(-9.0)
	var zoom := Vector2.ONE * weight
	var offset := 11.0 - 12.0 * _charge
	if not _reduced:
		var hit := _pulse(age, 0.083, 0.237) - 0.19 * _pulse(age - 0.132, 0.109, 0.232)
		var entry := smoothstep(-0.02, 0.105, series_age)
		zoom *= (0.57 + 0.43 * entry) * (1.0 + 0.139 * hit + 0.12 * _pulse(age - WINDOW, 0.06, 0.17))
		zoom *= Vector2(1.0 - 0.037 * hit, 1.0 + 0.066 * hit)
		tilt += sin(27.0 * age) * exp(-age * 10.0) * 0.074
		offset += 10.0 * (1.0 - entry) - 5.0 * hit + 1.6 * sin(now * 5.0) - 36.0 * smoothstep(WINDOW, WINDOW + 0.213, age)
		_twinkle = 0.58 + 0.42 * sin(now * 9.3)
	# Réserver les deux bords du texte, y compris au sommet du rebond et en coop.
	var space := anchor.x if side < 0 else size.x - anchor.x
	var half := 116.0 + _extra
	var fit := minf(1.0, maxf(112.0, space - 24.0) / (2.0 * half * weight * 1.16))
	zoom *= fit
	var center := anchor + Vector2(side * (half + 2.0) * weight * fit, offset * ratio)
	var radius := Vector2(half * zoom.x, (44.0 + half * absf(tilt)) * zoom.y)
	var margin := radius + Vector2.ONE * 5.0
	center = center.clamp(margin, size - margin)
	bounds = Rect2(center - radius, 2.0 * radius)
	_pose = Transform2D(tilt, zoom, 0.0, center)
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - smoothstep(WINDOW + 0.03, WINDOW + 0.185, _age)
	var pose := _pose
	if not _reduced:
		_sparks(_age >= WINDOW)
		pose = pose.scaled_local(Vector2.ONE * (1.0 - 0.8 * smoothstep(WINDOW + 0.04, WINDOW + 0.19, _age)))
	if fade <= 0.0:
		return
	_underline(pose, fade)
	var flash := 0.0 if _reduced else _pulse(_age, 0.066, 0.31)
	var fill := Color("ffbf00").lerp(PAPER, 0.68 * flash)
	for i in range(-1, _digits.length() + 1):
		var unit := i == _digits.length()
		var glyph := "pts" if unit else ("+" if i < 0 else _digits[i])
		var leap := 0.0 if _reduced else _pulse(_age - 0.017 * (i + 1), 0.091, 0.224)
		var x := 3.0 + (i - (_digits.length() - 1) * 0.5) * DIGIT_ADVANCE + (11.0 if unit else 0.0)
		var baseline := 9.0 if unit else (12.0 if i < 0 else 19.0)
		var pos := Vector2(x, baseline - 4.9 * leap)
		draw_set_transform_matrix(pose.translated_local(pos).scaled_local(Vector2(0.5, 0.5 + 0.043 * leap)))
		_letter(glyph, 56 if unit else (94 if i < 0 else 124), PAPER if unit else fill, fade)
	var shine := 1.0 if _reduced else 0.76 + 0.24 * _twinkle + 0.4 * flash
	_star(pose, Vector2(-95.0 - _extra, 25.0), 11.5 * shine, 0.0, fade)


func _letter(glyph: String, px: int, fill: Color, fade: float) -> void:
	# La fonte est dessinée au double de sa taille pour conserver les arrondis.
	var width: float = FACE.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := Vector2(-width * 0.5, 0.0).round()
	var edge := 12 if glyph == "pts" else 16
	var ink := Color(Pixel.INK, fade)
	draw_string_outline(FACE, base + Vector2(0, 7), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge + 1, ink)
	draw_string_outline(FACE, base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge, ink)
	draw_string_outline(FACE, base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4 if glyph == "pts" else 6, Color(fill, fade))
	draw_string(FACE, base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(fill, fade))


func _underline(pose: Transform2D, fade: float) -> void:
	var line := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		line.append(Vector2(lerpf(-89.0 - _extra, 95.0 + _extra, u), 42.0 - 34.0 * u + 20.0 * u * u))
	for i in range(15, 0, -1):
		line.append(line[i] + Vector2.DOWN * (3.0 + 1.8 * _charge) * sin(PI * i / 16.0))
	draw_set_transform_matrix(pose)
	draw_colored_polygon(line, Color(Pixel.INK, fade))
	draw_set_transform_matrix(pose.translated_local(Vector2(0, -1.5)))
	draw_colored_polygon(line, Color(GOLD.lerp(Color("ff9324"), smoothstep(0.74, WINDOW, _age)), fade))


func _star(pose: Transform2D, pos: Vector2, radius: float, angle: float, fade: float) -> void:
	var star := pose * Transform2D(angle, Vector2.ONE * radius, 0.0, pos)
	draw_set_transform_matrix(star)
	draw_colored_polygon(_star_points, Color(Pixel.INK, fade))
	draw_set_transform_matrix(star.scaled_local(Vector2.ONE * 0.74))
	draw_colored_polygon(_star_points, Color(PAPER, fade))


func _sparks(release: bool) -> void:
	var t := (_age - (WINDOW if release else 0.0)) / 0.365
	if t <= 0.0 or t >= 1.0:
		return
	var radius := (5.4 + 3.0 * _charge + (2.0 if release else 0.0)) * sin(PI * pow(t, 0.68))
	for i in 10:
		var angle := 0.16 + TAU * (i + 0.21 * sin(i * 7.0 + _rank * 2.7)) / 10.0
		var dir := Vector2.from_angle(angle)
		var travel := (1.0 - pow(1.0 - t, 3.0)) * (21.0 + 17.0 * sin(4.0 * i) + (13.0 if release else 0.0))
		var pos := dir * Vector2(100.0 + _extra, 38.0) + dir * travel + Vector2.DOWN * 17.0 * t * t
		if release:
			pos *= 0.82
		draw_set_transform_matrix(_pose)
		match i % 3:
			0:
				_star(_pose, pos, radius * 1.3, angle, 1.0)
			1:
				draw_circle(pos, radius * 0.63, Pixel.INK, true, -1.0, true)
				draw_circle(pos, radius * 0.44, GOLD, true, -1.0, true)
			2:
				var tip := pos + dir * radius * 1.28
				draw_line(pos, tip, Pixel.INK, radius * 0.88, true)
				draw_line(pos, tip, GOLD, radius * 0.58, true)

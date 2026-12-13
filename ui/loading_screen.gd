extends Control
## Affiche animée en coordonnées de la maquette. La progression vient du chargeur.

const TICKET := preload("res://assets/busstation4-title.png")
const TYPE := preload("res://assets/rubik.woff2")
const SIZE := Vector2(1672, 941)
const SKY := Color("#0c242d")
const CREAM := Color("#ffe4b9")
const GOLD := Color("#f89d20")
const CORAL := Color("#f24f36")
const TEAL := Color("#418687")
const SPEED := 365.0
const RADIUS := 30.5
const AXLES := [Vector2(706, 615), Vector2(956, 615)]

var reduced_motion := false
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var elapsed := 0.0
var caption := "CHARGEMENT..."
var _font := FontVariation.new()
# Lier les illustrations à cette instance pour les libérer dès l’arrivée au garage.
var _body := load("res://assets/loading/alpin.png") as Texture2D
var _peaks := load("res://assets/loading/mountains.png") as Texture2D
var _pines := load("res://assets/loading/pines.png") as Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_font.base_font = TYPE
	_font.variation_embolden = 0.85
	_font.spacing_glyph = 6
	accessibility_name = "Chargement de Bus Station 4"


func _process(delta: float) -> void:
	if not reduced_motion:
		# Une compilation du pilote peut retarder une image. Garder les roues lisibles à la reprise.
		elapsed += minf(delta, 0.05)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SKY)
	var scale_factor := minf(size.x / SIZE.x, size.y / SIZE.y)
	var origin := (size - SIZE * scale_factor) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * scale_factor)
	_draw_network()
	draw_texture_rect(TICKET, Rect2(440, 113, 785, 262), false)
	_draw_landscape()
	_draw_road()
	_draw_bus()
	_draw_progress()
	var width := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 35).x
	draw_string(_font, Vector2((SIZE.x - width) * 0.5, 807), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 35, CREAM)


func _draw_network() -> void:
	var line := Color(0.55, 0.78, 0.77, 0.085)
	for shift: float in [0.0, 11.0]:
		draw_polyline(PackedVector2Array([Vector2(1382 - shift * 0.4, 0), Vector2(1456, 77 + shift),
			Vector2(1468, 86 + shift), Vector2(1487, 91 + shift), Vector2(1672, 91 + shift)]), line, 1.5, true)
		draw_polyline(PackedVector2Array([Vector2(0, 862 + shift), Vector2(39, 862 + shift),
			Vector2(59, 858 + shift), Vector2(73, 849 + shift), Vector2(159, 760 + shift)]), line, 1.5, true)


func _draw_landscape() -> void:
	draw_circle(Vector2(1143, 475), 47, GOLD, true, -1, true)
	for x: float in [385.0, 1240.0]:
		var offset := fposmod(x + 190.0 - elapsed * 8.0, SIZE.x + 190.0) - 190.0
		var cloud := PackedVector2Array([Vector2(0, 0), Vector2(37, -4), Vector2(53, -8),
			Vector2(65, -7), Vector2(80, -13), Vector2(94, -15), Vector2(106, -14),
			Vector2(121, -7), Vector2(139, -8), Vector2(154, -4), Vector2(184, 0)])
		if x > 800:
			cloud = Transform2D.IDENTITY.scaled(Vector2(0.74, 0.7)) * cloud
		cloud = Transform2D(0.0, Vector2(offset, 437 if x < 800 else 431)) * cloud
		draw_colored_polygon(cloud, CREAM)
		draw_polyline(cloud, CREAM, 1.0, true)
	# Les pans de montagne se recouvrent légèrement au raccord.
	for tile in 3:
		var left := 66.0 + (tile - 1) * 1470.0 - fposmod(elapsed * 19.0, 1470.0)
		draw_texture_rect(_peaks, Rect2(left, 290, 1510, 403), false)
	for i in 3:
		var center := fposmod(280.0 + i * 544.0 - elapsed * 127.0, 1632.0)
		var height := 112.0 if i % 2 == 0 else 89.0
		var width := height * 2.64
		var strength := smoothstep(0.0, 140.0, minf(center, 1632.0 - center))
		var span := -width if i == 2 else width
		draw_texture_rect(_pines, Rect2(center - width * 0.5, 630 - height, span, height), false,
			Color(0.81, 0.84, 0.88, strength))
	# Les extrémités du panorama s'estompent, quelle que soit la largeur de la fenêtre.
	for x in [125.0, SIZE.x - 125.0]:
		var end: float = x + (145.0 if x < 800 else -145.0)
		var edge: float = x - 440.0 if x < 800 else x + 440.0
		draw_rect(Rect2(minf(x, edge), 350, 440, 282), SKY)
		_gradient(x, end, 350, 632, SKY, Color(SKY, 0.0))


func _gradient(left: float, right: float, top: float, bottom: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(right, bottom),
		Vector2(left, bottom)]), PackedColorArray([a, b, b, a]))


func _draw_road() -> void:
	var asphalt := Color("#453f3f")
	draw_colored_polygon(PackedVector2Array([Vector2(161, 632), Vector2(1511, 632),
		Vector2(1342, 654), Vector2(324, 654)]), asphalt)
	for i in 14:
		var x := 302.0 + i * 101.0 - fposmod(SPEED * elapsed, 101.0)
		var alpha := smoothstep(211.0, 315.0, minf(x, SIZE.x - x - 49.0))
		draw_line(Vector2(x, 643), Vector2(x + 49, 643), Color(CREAM, alpha), 4, true)
		for edge: float in [x, x + 49]:
			draw_circle(Vector2(edge, 643), 2.0, Color(CREAM, alpha), true, -1, true)
	for x in [158.0, SIZE.x - 158.0]:
		_gradient(x, x + (168 if x < 800 else -168), 631, 655, SKY, Color(SKY, 0))
	draw_line(Vector2(628, 645), Vector2(1012, 645), Color("#15202cd9"), 5, true)


func _draw_bus() -> void:
	var bounce := 2.2 * sin(elapsed * 10.0) + 0.85 * sin(elapsed * 16.0)
	for i in 3:
		var y := 574.0 + i * 14 + bounce
		var tail := 574.0 - 8.0 * sin(elapsed * 10.0 + i)
		var length := 136.0 + 48.0 * sin(elapsed * 8.0 + i * 1.4)
		var streak := PackedVector2Array([Vector2(tail, y - 3.5), Vector2(tail - length, y), Vector2(tail, y + 3.5)])
		var color := CORAL if i == 2 else GOLD
		draw_colored_polygon(streak, color)
		draw_polyline(streak, color, 1.0, true)
	var light := 577 + bounce
	draw_polygon(PackedVector2Array([Vector2(1039, light - 9), Vector2(1210, light - 46),
		Vector2(1210, light + 45), Vector2(1039, light + 9)]),
		PackedColorArray([Color("#ffce6be0"), Color("#ffce6b00"), Color("#ffce6b00"), Color("#ffce6be0")]))
	for hub: Vector2 in AXLES:
		draw_arc(hub + Vector2(0, bounce), RADIUS, PI, TAU, 40, Color("#331719"), 9, true)
	draw_rect(Rect2(635, 613 + bounce, 385, 15), SKY)
	draw_texture_rect(_body, Rect2(542, 441 + bounce, 550, 188), false)
	for hub: Vector2 in AXLES:
		_draw_wheel(hub, elapsed * SPEED / RADIUS)


func _draw_wheel(hub: Vector2, angle: float) -> void:
	draw_circle(hub, RADIUS, Color("#342927"), true, -1, true)
	draw_circle(hub, 18.5, CREAM, true, -1, true)
	draw_circle(hub, 13, Color("#c49b78"), true, -1, true)
	draw_circle(hub, 10, Color("#512f26"), true, -1, true)
	draw_circle(hub, 5, Color("#81503b"), true, -1, true)
	for i in 3:
		var phase := angle + i * TAU / 3.0
		draw_circle(hub + Vector2.from_angle(phase) * 14, 2.0, Color("#83543d"), true, -1, true)
		draw_arc(hub, 26.0, phase, phase + 0.83, 10, Color("#57453b"), 2.8, true)


func _draw_progress() -> void:
	var from := Vector2(589, 728)
	var to := Vector2(1083, 728)
	var tip := from.lerp(to, progress)
	draw_line(from, to, TEAL, 6, true)
	if progress > 0.0:
		_gradient(from.x, tip.x, 725, 731, GOLD, CORAL)
	for i in 5:
		var point := from.lerp(to, float(i) / 4.0)
		if absf(point.x - tip.x) < 22.0:
			continue
		var reached := progress * 4.0 >= i
		draw_circle(point, 12, GOLD if reached else TEAL, true, -1, true)
		draw_circle(point, 7, CREAM if reached else SKY, true, -1, true)
	draw_circle(tip, 17.5, CORAL, true, -1, true)
	draw_circle(tip, 11.5, CREAM, true, -1, true)

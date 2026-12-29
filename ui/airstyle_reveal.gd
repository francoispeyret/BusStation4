extends Node2D
## La fumée et l’éclat sont derrière le TextureRect. Seul le pouvoir reçoit le voile.

const SMOKE := preload("res://assets/pickups/airstyle_smoke.svg")
const MASKS := preload("res://assets/pickups/airstyle_masks.png")
const HEN_MASKS := preload("res://assets/pickups/hen_masks.svg")
const HEN_TILES := ["hen", "super_hen", "mega_hen"]
# Planches de silhouettes de 256 px. Le gris à 50 % marque le contour
# du pouvoir dans son icône de 512 px, avec une marge de 8 px pour l’encrage.
const TILES := [
	"spring", "shield", "bumper", "gwen_eagle", "bike", "surfer_ball", "jump", "balloon",
	"warp", "super_spring", "double_jump", "gwen_saw", "magnet", "super_bike", "super_eagle", "super_shield",
	"snowflake", "alien", "super_magnet", "super_saw", "rocket", "mega_eagle", "ultra_eagle", "ultra_ram",
	"ultra_moth", "ultra_butterfly", "ultra_turtle", "ultra_cat", "ultra_rabbit", "ultra_fennec", "ultra_whale", "giga_eagle",
]
const COLORS := {
	"C": Color("64eb14"), "U": Color("088bff"), "R": Color("b715ff"), "EPIC": Color("ffbf07"),
}
const INK := Color("101330")
const PAPER := Color("fffbed")
const TIPS := 17
const BURST_START := 0.40
const BURST_FULL := 0.90
const POWER_START := BURST_FULL + 0.20
const REVEAL := 1.45
const GLINT_START := REVEAL + 0.10
const GLINT_END := 2.10
const DURATION := GLINT_END + 0.40

var paint := ShaderMaterial.new()
var _burst := Node2D.new()
var _accent: Color
var _age := 0.0


func _init() -> void:
	show_behind_parent = true
	paint.shader = preload("res://ui/airstyle_reveal.gdshader")
	_burst.draw.connect(_draw_burst)
	add_child(_burst)
	hide()


static func has_mask(kind: String) -> bool:
	return kind in TILES or kind in HEN_TILES


func start(kind: String, rarity: String) -> void:
	var hen := kind in HEN_TILES
	var atlas := HEN_MASKS if hen else MASKS
	var tile := HEN_TILES.find(kind) if hen else TILES.find(kind)
	var grid := atlas.get_size() / 256.0
	paint.set_shader_parameter("masks", atlas)
	paint.set_shader_parameter("grid", grid)
	paint.set_shader_parameter("tile", Vector2(tile % int(grid.x), floorf(tile / grid.x)))
	_accent = COLORS[rarity]
	_burst.queue_redraw()


func present(age: float, area: Vector2) -> void:
	_age = age
	position = area * 0.5
	scale = area / 512.0
	var expansion := smoothstep(BURST_START, BURST_FULL, age)
	var shake := smoothstep(BURST_FULL - 0.09, BURST_FULL, age) * (1.0 - smoothstep(POWER_START - 0.05, POWER_START, age))
	_burst.visible = expansion > 0.0
	_burst.scale = Vector2.ONE * maxf(0.001, expansion)
	_burst.position = Vector2(sin(age * 109.0), cos(age * 141.0)) * 5.0 * shake
	_burst.rotation = 0.026 * shake * sin(age * 126.0)
	paint.set_shader_parameter("zoom", smoothstep(POWER_START, REVEAL, age))
	paint.set_shader_parameter("reveal", smoothstep(REVEAL, GLINT_START, age))
	paint.set_shader_parameter("glint", clampf(inverse_lerp(GLINT_START, GLINT_END, age), 0.0, 1.0))
	show()
	queue_redraw()


func _draw() -> void:
	# Les petits nuages partent sous le grand. Ils continuent leur course au ralenti
	# pendant l’ouverture de l’éclat, sans déborder sur les cœurs en dessous.
	var launch := clampf(_age / BURST_START, 0.0, 1.0)
	var drift := clampf(inverse_lerp(BURST_START, DURATION, _age), 0.0, 1.0)
	var spread := 0.76 * launch + 0.24 * drift
	for i in 16:
		var ray := Vector2.from_angle(i * TAU / 16.0 + 0.08 * sin(i * 7.0))
		var offset := ray * Vector2(327, 254) * spread * (1.0 + 0.13 * sin(i * 13.0))
		if ray.y > 0.0:
			offset.y *= 0.75
		var width := (76.0 + 25.0 * cos(i * 5.0)) * launch * (1.0 - 0.58 * drift)
		_cloud(offset, width, ray.x * 0.45 * spread)
		_cloud(offset * 1.17 + ray.orthogonal() * 21.0 * spread, width * 0.37, -ray.x)
	if _age < BURST_FULL:
		_cloud(Vector2.ZERO, 335.0 * launch * (2.0 - launch), 0.0)


func _cloud(at: Vector2, width: float, angle: float) -> void:
	var extent := Vector2(width, width * 0.83)
	draw_set_transform(at, angle)
	draw_texture_rect(SMOKE, Rect2(-extent * 0.5, extent), false)


func _draw_burst() -> void:
	# Le dessin reste en cache pendant que le nœud grandit puis tremble.
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in TIPS:
		var angle := TAU * i / TIPS - 0.13
		points.append(Vector2.from_angle(angle) * (224 + 13 * cos(i * 5.0)))
		points.append(Vector2.from_angle(angle + 0.17 + 0.025 * sin(i * 2.0)) * (176 + 12 * sin(i * 3.0)))
		colors.append(_accent.darkened(0.12))
		colors.append(_accent.lightened(0.12))
	var border := points.duplicate()
	border.append(points[0])
	_burst.draw_set_transform(Vector2(0, 6))
	_burst.draw_polyline(border, INK, 22.0, true)
	_burst.draw_set_transform(Vector2.ZERO)
	_burst.draw_polyline(border, PAPER, 19.0, true)
	_burst.draw_polyline(border, INK, 10.0, true)
	_burst.draw_polygon(points, colors)
	for i in TIPS:
		var tip := points[2 * i]
		var ray := tip.normalized()
		var side := ray.orthogonal()
		if i % 3 == 1:
			_burst.draw_colored_polygon(PackedVector2Array([
				ray * 88, tip * 0.85 - side * 8, tip * 0.85 + side * 8,
			]), PAPER)
		else:
			for row in 5:
				for col in row + 1:
					var dot := tip - ray * (20 + 10 * row) + side * (col - row * 0.5) * 10
					_burst.draw_circle(dot, 3.6 - row * 0.45, Color(INK, 0.44), true, -1.0, true)

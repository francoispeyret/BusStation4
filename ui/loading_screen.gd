extends Control
## Le logo et la progression restent groupés au centre, quel que soit le format.

const Pixel := preload("res://ui/pixel.gd")
const TITLE := preload("res://assets/busstation4-title.png")
const SIZE := Vector2(1280, 720)
const SEGMENTS := 20
const LOGO := Rect2(376, 246, 528, 132)
const TRACK := Rect2(460, 412, 360, 14)
const BACKGROUND := Color("47314a")
const REGION := Rect2(8, 102, 2160, 540)

var reduced_motion := false
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var elapsed := 0.0
var caption := "":
	set(value):
		caption = value
		queue_redraw()
var _background := GradientTexture2D.new()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Les bords rejoignent la couleur de fond de l’image de démarrage de Godot.
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("72465f"), Color("563750"), BACKGROUND])
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	_background.gradient = gradient
	_background.width = 1024
	_background.height = 576
	_background.fill = GradientTexture2D.FILL_RADIAL
	_background.fill_from = Vector2(0.5, 0.46)
	_background.fill_to = Vector2(0.96, 0.46)
	accessibility_name = "Chargement de Bus Station 4"


func _process(delta: float) -> void:
	if not reduced_motion and progress < 1.0:
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var ratio := size / SIZE
	draw_texture_rect(_background, Rect2(Vector2.ZERO, size), false)
	var factor := minf(ratio.x, ratio.y)
	draw_set_transform((size - SIZE * factor) / 2, 0.0, Vector2.ONE * factor)
	draw_texture_rect_region(TITLE, Rect2(LOGO.position + Vector2(0, 5), LOGO.size), REGION, Color("210a1194"))
	draw_texture_rect_region(TITLE, LOGO, REGION)
	var step := TRACK.size.x / SEGMENTS
	for i in SEGMENTS:
		var segment := Rect2(TRACK.position + Vector2(step * i + 1, 0), Vector2(step - 2, TRACK.size.y))
		var shade := Color("372439")
		if not reduced_motion and i == floori(progress * SEGMENTS):
			shade = shade.lerp(Pixel.GOLD, 0.24 + 0.12 * sin(elapsed * 5.0))
		draw_rect(segment, shade)
		segment.size.x *= clampf(progress * SEGMENTS - i, 0.0, 1.0)
		if segment.size.x > 0.0:
			draw_rect(segment, Pixel.GOLD)
	var text := "Chargement…  %d %%" % roundi(progress * 100) if caption.is_empty() else caption
	draw_string(Pixel.font(600), Vector2(0, 468), text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 33, Pixel.PAPER)

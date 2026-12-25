extends Control
## Panorama du trajet, logo original et progression réelle du chargement.

const Pixel := preload("res://ui/pixel.gd")
const TITLE := preload("res://assets/busstation4-title.png")
const SIZE := Vector2(1280, 720)
const SEGMENTS := 20
const LOGO := Rect2(285, 73, 710, 177.5)
const REGION := Rect2(8, 102, 2160, 540)

var reduced_motion := false
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
var elapsed := 0.0
var caption := "Chargement…":
	set(value):
		caption = value
		queue_redraw()
var _scene := load("res://assets/loading/cine.webp") as Texture2D


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name = "Chargement de Bus Station 4"


func _process(delta: float) -> void:
	if not reduced_motion and progress < 1.0:
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var ratio := size / SIZE
	var cover := SIZE * maxf(ratio.x, ratio.y)
	draw_texture_rect(_scene, Rect2((size - cover) / 2, cover), false)
	var factor := minf(ratio.x, ratio.y)
	draw_set_transform((size - SIZE * factor) / 2, 0.0, Vector2.ONE * factor)
	draw_texture_rect_region(TITLE, Rect2(LOGO.position + Vector2(0, 5), LOGO.size), REGION, Color("210a1194"))
	draw_texture_rect_region(TITLE, LOGO, REGION)
	_text(caption, Vector2(732, 590), 36, Pixel.PAPER, 700, 300)
	_text("%d %%" % roundi(progress * 100), Vector2(1030, 588), 28, Pixel.MINT, 600, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in SEGMENTS:
		var outer := Rect2(729 + i * 20, 622, 19, 19)
		draw_rect(outer, Pixel.INK)
		var bar := outer.grow(-3)
		var color := Color("58405b")
		if not reduced_motion and i == floori(progress * SEGMENTS):
			color = color.lerp(Pixel.MINT, 0.32 + 0.23 * sin(elapsed * 5))
		draw_rect(bar, color)
		bar.size.x *= clampf(progress * SEGMENTS - i, 0.0, 1.0)
		draw_rect(bar, Pixel.MINT)


func _text(value: String, at: Vector2, height: int, color: Color, weight: int,
		width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Pixel.font(weight)
	while height > 14 and face.get_string_size(value, align, -1, height).x > width:
		height -= 1
	draw_string_outline(face, at + Vector2(0, 2), value, align, width, height, 8, Pixel.INK)
	draw_string(face, at, value, align, width, height, color)

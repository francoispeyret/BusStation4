extends Control
## Le logo et la progression restent groupés au centre, quel que soit le format.

const Pixel := preload("res://ui/pixel.gd")
const TITLE := preload("res://assets/busstation4-title.png")
const SIZE := Vector2(1280, 720)
const LOGO := Rect2(376, 246, 528, 132)
const TRACK := Rect2(460, 412, 360, 14)
const Backdrop := preload("res://ui/start_backdrop.gd")
const REGION := Rect2(8, 102, 2160, 540)

var _track := StyleBoxFlat.new()
var _fill := StyleBoxFlat.new()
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


func _ready() -> void:
	_track.set_corner_radius_all(7)
	_fill.set_corner_radius_all(7)
	_fill.bg_color = Pixel.GOLD
	var backdrop := Backdrop.new()
	backdrop.show_behind_parent = true
	add_child(backdrop)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name = "Chargement de Bus Station 4"


func _process(delta: float) -> void:
	if not reduced_motion and progress < 1.0:
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	var ratio := size / SIZE
	var factor := minf(ratio.x, ratio.y)
	draw_set_transform((size - SIZE * factor) / 2, 0.0, Vector2.ONE * factor)
	draw_texture_rect_region(TITLE, Rect2(LOGO.position + Vector2(0, 5), LOGO.size), REGION, Color("210a1194"))
	draw_texture_rect_region(TITLE, LOGO, REGION)
	var pulse := 0.0 if reduced_motion else 0.06 * (1.0 + sin(elapsed * 5.0))
	_track.bg_color = Color("58405b").lerp(Pixel.GOLD, pulse)
	draw_style_box(_track, TRACK)
	if progress > 0:
		draw_style_box(_fill, Rect2(TRACK.position, Vector2(TRACK.size.x * progress, TRACK.size.y)))
	var text := "Chargement…  %d %%" % roundi(progress * 100) if caption.is_empty() else caption
	draw_string(Pixel.font(600), Vector2(0, 468), text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 26, Pixel.PAPER)

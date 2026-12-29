extends "res://ui/pixel_draw.gd"
## Une pause fige aussi la file des objectifs.

signal appeared(talent: bool)
signal cleared

const ENTER := 0.25
const HOLD := 2.6
const EXIT := 0.32
const DURATION := ENTER + HOLD + EXIT

var _queue: Array[Dictionary] = []
var _elapsed := 0.0
var _pending := false
var _title := ""
var _reward := ""


func _init() -> void:
	name = "QuestNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1024, 216)
	hide()


func push(title: String, point: bool) -> void:
	_queue.append({"title": title, "point": point})
	if _queue.size() == 1:
		modulate.a = 0.0
		_show_first()


func _show_first() -> void:
	var entry := _queue[0]
	_pending = true
	_title = entry.title
	_reward = "+1 point de talent" if entry.point else "Défi bonus"
	accessibility_name = "Quête accomplie · %s · %s" % [_title, _reward]
	queue_redraw()
	show()


func clear_all() -> void:
	_queue.clear()
	_pending = false
	cleared.emit()
	_elapsed = 0.0
	hide()


func advance(delta: float, reduced: bool, top: float) -> void:
	if _queue.is_empty():
		return
	_elapsed += maxf(0.0, delta)
	while _elapsed >= DURATION:
		_elapsed -= DURATION
		_queue.pop_front()
		if _queue.is_empty():
			clear_all()
			return
		_show_first()
	show()
	# Une quête peut être créditée pendant un dialogue ou derrière le menu de pause.
	if _pending and is_visible_in_tree():
		_pending = false
		appeared.emit(_queue[0].point)
	var enter := smoothstep(0.0, ENTER, _elapsed)
	var leave := smoothstep(ENTER + HOLD, DURATION, _elapsed)
	modulate.a = 1.0 if reduced else enter * (1.0 - leave)
	var slide := 0.0 if reduced else 22.0 * (1.0 - enter) + 22.0 * leave
	var area := get_parent_area_size()
	var ratio := Pixel.fit(area)
	scale = Vector2.ONE * ratio * 0.5
	position = Vector2(-slide, top) * ratio


func _draw() -> void:
	check(49, 45)
	txt(_title, 82, 45, 33, 700, PAPER, "l", -1, 430)
	txt(_reward, 82, 89, 29, 600, MINT)


func check(x: float, y: float) -> void:
	var center := Vector2(x, y) * 2
	draw_circle(center, 29, MINT, true, -1, true)
	draw_circle(center, 29, INK, false, 4, true)
	draw_polyline(PackedVector2Array([center + Vector2(-14, -1), center + Vector2(-4, 9),
		center + Vector2(14, -10)]), INK, 6, true)

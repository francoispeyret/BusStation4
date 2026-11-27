extends Label

const DURATION := 1.12
const TIMES := [0.0, 0.18, 0.30, 0.49, 0.73, 1.0]
const SCALE := [0.12, 1.0, 0.94, 1.0, 1.0, 0.95]
const ROTATION := [7.0, -2.0, 1.0, 0.0, 0.0, 0.0]
const HEIGHT := [0.0, -3.0, -2.0, -5.0, -10.0, -52.0]

const COLORS := {
	"boost": Color("#ffda75"), "jump": Color("#ffda75"), "repair": Color("#a0f7d3"),
	"rocket": Color("#ffb96b"), "oil": Color("#b1eaff"),
	"lap": Color("#e0c3ff"), "spin": Color("#e0c3ff"),
	"stop_arrived": Color("#a4efd2"), "stop_departed": Color("#a4efd2")
}

var reduced_motion := false
var _card: Control
var _queue: Array[Dictionary] = []
var _elapsed := 0.0
var _last_y := INF
var _rest_y := 0.0

func _ready() -> void:
	_card = get_parent() if get_parent() is PanelContainer else self
	reset_notices()

func push_notice(message: String, kind := "") -> void:
	if message.is_empty():
		return
	_queue.append({"message": message, "kind": kind})
	if _queue.size() == 1:
		_elapsed = 0.0
		_show_first()
		show()
		_animate(0.0)

func reset_notices() -> void:
	_queue.clear()
	_elapsed = 0.0
	text = ""
	_lift(0.0)
	hide()

func advance(dt: float) -> void:
	if _queue.is_empty() or dt < 0.0:
		return
	_elapsed += dt
	while _elapsed >= DURATION:
		_elapsed -= DURATION
		_queue.pop_front()
		if _queue.is_empty():
			reset_notices()
			return
		_show_first()
	_animate(_elapsed / DURATION)

func _show_first() -> void:
	text = _queue[0].message
	add_theme_color_override("font_color", COLORS.get(_queue[0].kind, Color("#ff9b84")))

func _animate(t: float) -> void:
	if reduced_motion:
		_card.modulate.a = smoothstep(0, 0.10, t) * (1.0 - smoothstep(0.78, 1.0, t))
		_card.scale = Vector2.ONE
		_card.rotation = 0.0
		_card.pivot_offset = _card.size * 0.5
		_lift(0.0)
		return
	_card.modulate.a = smoothstep(0, 0.18, t) * (1.0 - smoothstep(0.73, 1.0, t))
	var index := 1
	while index < TIMES.size() - 1 and t > TIMES[index]:
		index += 1
	var u := smoothstep(TIMES[index - 1], TIMES[index], t)
	var zoom := lerpf(SCALE[index - 1], SCALE[index], u)
	_card.scale = Vector2.ONE * zoom
	_card.rotation_degrees = lerpf(ROTATION[index - 1], ROTATION[index], u)
	_card.pivot_offset = _card.size * 0.5
	_lift(lerpf(HEIGHT[index - 1], HEIGHT[index], u))

func _lift(amount: float) -> void:
	# Un conteneur peut réancrer le label après un changement de taille ou de texte.
	if not is_equal_approx(_card.position.y, _last_y):
		_rest_y = _card.position.y
	_card.position.y = _rest_y + amount
	_last_y = _card.position.y

extends TextureRect
## Une seule illustration à la fois, même quand un aimant distribue plusieurs objets.

signal appeared(cue: String)

const ICONS := {
	"boost": preload("res://assets/pickups/boost.webp"),
	"repair": preload("res://assets/pickups/repair.webp"),
	"ticket": preload("res://assets/pickups/ticket.webp"),
	"ghost": preload("res://assets/pickups/ghost.webp"),
	"spring": preload("res://assets/pickups/spring.webp"),
	"shock_absorber": preload("res://assets/pickups/shock_absorber.webp"),
	"shield": preload("res://assets/pickups/shield.webp"),
	"bumper": preload("res://assets/pickups/bumper.webp"),
	"gwen_eagle": preload("res://assets/pickups/gwen_eagle.webp"),
	"bike": preload("res://assets/pickups/bike.webp"),
	"surfer_ball": preload("res://assets/pickups/surfer_ball.webp"),
	"jump": preload("res://assets/pickups/jump.webp"),
	"balloon": preload("res://assets/pickups/balloon.webp"),
	"warp": preload("res://assets/pickups/warp.webp"),
	"super_spring": preload("res://assets/pickups/super_spring.webp"),
	"double_jump": preload("res://assets/pickups/double_jump.webp"),
	"hypnosis": preload("res://assets/pickups/hypnosis.webp"),
	"gwen_saw": preload("res://assets/pickups/gwen_saw.webp"),
	"magnet": preload("res://assets/pickups/magnet.webp"),
	"super_bike": preload("res://assets/pickups/super_bike.webp"),
	"super_eagle": preload("res://assets/pickups/super_eagle.webp"),
	"super_shield": preload("res://assets/pickups/super_shield.webp"),
	"snowflake": preload("res://assets/pickups/snowflake.webp"),
	"alien": preload("res://assets/pickups/alien.webp"),
	"super_magnet": preload("res://assets/pickups/super_magnet.webp"),
	"super_saw": preload("res://assets/pickups/super_saw.webp"),
	"rocket": preload("res://assets/pickups/rocket.webp"),
	"mega_eagle": preload("res://assets/pickups/mega_eagle.webp"),
	"ultra_eagle": preload("res://assets/pickups/ultra_eagle.webp"),
	"giga_eagle": preload("res://assets/pickups/giga_eagle.webp"),
	"ultra_ram": preload("res://assets/pickups/ultra_ram.webp"),
	"ultra_moth": preload("res://assets/pickups/ultra_moth.webp"),
	"ultra_butterfly": preload("res://assets/pickups/ultra_butterfly.webp"),
	"ultra_turtle": preload("res://assets/pickups/ultra_turtle.webp"),
	"ultra_cat": preload("res://assets/pickups/ultra_cat.webp"),
	"ultra_rabbit": preload("res://assets/pickups/ultra_rabbit.webp"),
	"ultra_fennec": preload("res://assets/pickups/ultra_fennec.webp"),
	"ultra_whale": preload("res://assets/pickups/ultra_whale.webp"),
}
const MAX_PIXELS := 400.0
const RISE := 0.46
const EXIT := 0.18
const DURATION := 1.0

var _queue: Array[Dictionary] = []
var _elapsed := 0.0


func clear() -> void:
	_queue.clear()
	texture = null
	hide()


func enqueue(kind: String, cue := "") -> bool:
	if not ICONS.has(kind):
		return false
	_queue.append({"icon": ICONS[kind], "cue": kind if cue.is_empty() else cue})
	if _queue.size() == 1:
		_start()
	return true


func _start() -> void:
	_elapsed = 0.0
	texture = _queue[0].icon
	appeared.emit(_queue[0].cue)


func advance(dt: float, reduced_motion: bool, bottom: float) -> void:
	if _queue.is_empty():
		return
	_elapsed += dt * (2.2 if _queue.size() > 1 else 1.0)
	if _elapsed >= DURATION:
		_queue.pop_front()
		if _queue.is_empty():
			clear()
			return
		_start()

	# Le HUD est en unités logiques. La limite de 400 px s'applique à l'image rendue.
	var viewport := get_viewport_rect().size
	var pixel_scale := get_viewport().get_stretch_transform().get_scale()
	var screen := viewport * pixel_scale
	# Sur les formats panoramiques, laisser la route visible au-dessus du bus.
	var pixels := minf(minf(screen.x / 6.0, screen.y / 3.0), MAX_PIXELS)
	size = Vector2.ONE * pixels / pixel_scale
	var leave := smoothstep(DURATION - EXIT, DURATION, _elapsed)
	var rise := 1.0
	if not reduced_motion:
		rise = Tween.interpolate_value(0.0, 1.0, minf(_elapsed, RISE), RISE, Tween.TRANS_SPRING, Tween.EASE_OUT)
		rise *= 1.0 - leave
	position = Vector2((viewport.x - size.x) * 0.5, viewport.y - (size.y + bottom) * rise)
	modulate.a = (smoothstep(0.0, 0.07, _elapsed) if reduced_motion else 1.0) * (1.0 - leave)
	show()

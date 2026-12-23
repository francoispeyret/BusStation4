extends TextureRect
## Une seule illustration à la fois, même quand un aimant distribue plusieurs objets.

signal appeared(cue: String)
signal revealed(message: String, cue: String)

const Reveal := preload("res://ui/airstyle_reveal.gd")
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
var _reveal := Reveal.new()


func _ready() -> void:
	add_child(_reveal)


func clear() -> void:
	_queue.clear()
	_reveal.hide()
	material = null
	texture = null
	hide()


func pending_notices() -> Array[Dictionary]:
	# Une sauvegarde conserve les annonces, même si les icônes transitoires ne sont pas rejouées.
	var pending: Array[Dictionary] = []
	for item in _queue:
		if not item.message.is_empty():
			pending.append({"message": item.message, "kind": item.cue})
	return pending


func enqueue(kind: String, rarity := "", message := "") -> bool:
	if not ICONS.has(kind):
		return false
	if not rarity.is_empty() and (not Reveal.COLORS.has(rarity) or kind not in Reveal.TILES):
		return false
	var cue := kind if rarity.is_empty() else "airstyle_" + rarity
	_queue.append({"kind": kind, "cue": cue, "rarity": rarity, "message": message,
		"duration": DURATION if rarity.is_empty() else Reveal.DURATION})
	if _queue.size() == 1:
		_start()
	return true


func _start() -> void:
	_elapsed = 0.0
	var item := _queue[0]
	texture = ICONS[item.kind]
	if not item.rarity.is_empty():
		_reveal.start(item.kind, item.rarity)
	appeared.emit(item.cue)


func advance(dt: float, reduced_motion: bool, bottom: float) -> void:
	if _queue.is_empty():
		return
	var item := _queue[0]
	# Seuls les ramassages peuvent défiler plus vite quand la file se remplit.
	_elapsed += dt * (2.2 if item.rarity.is_empty() and _queue.size() > 1 else 1.0)
	if not item.message.is_empty() and (reduced_motion or _elapsed >= Reveal.REVEAL):
		revealed.emit(item.message, item.cue)
		item.message = ""
	if _elapsed + 1e-8 >= item.duration:
		_queue.pop_front()
		if _queue.is_empty():
			clear()
			return
		_start()
		item = _queue[0]

	# Le HUD est en unités logiques. La limite de 400 px s'applique à l'image rendue.
	var viewport := get_viewport_rect().size
	var pixel_scale := get_viewport().get_stretch_transform().get_scale()
	var screen := viewport * pixel_scale
	# Sur les formats panoramiques, laisser la route visible au-dessus du bus.
	var pixels := minf(minf(screen.x / 6.0, screen.y / 3.0), MAX_PIXELS)
	size = Vector2.ONE * pixels / pixel_scale
	show()
	if not item.rarity.is_empty() and not reduced_motion:
		position = Vector2((viewport.x - size.x) * 0.5, viewport.y - size.y - bottom)
		modulate.a = 1.0
		material = _reveal.paint
		_reveal.present(_elapsed, size)
		return
	_reveal.hide()
	material = null
	var leave := smoothstep(item.duration - EXIT, item.duration, _elapsed)
	var rise := 1.0
	if not reduced_motion:
		rise = Tween.interpolate_value(0.0, 1.0, minf(_elapsed, RISE), RISE, Tween.TRANS_SPRING, Tween.EASE_OUT)
		rise *= 1.0 - leave
	position = Vector2((viewport.x - size.x) * 0.5, viewport.y - (size.y + bottom) * rise)
	modulate.a = (smoothstep(0.0, 0.07, _elapsed) if reduced_motion else 1.0) * (1.0 - leave)

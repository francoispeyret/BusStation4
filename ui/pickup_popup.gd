extends TextureRect
## Une file par pilote, même quand un aimant distribue plusieurs objets.

signal appeared(cue: String, scored: bool)
signal revealed(message: String, cue: String)

const Pixel := preload("res://ui/pixel.gd")
const Reveal := preload("res://ui/airstyle_reveal.gd")
const ICONS := {
	"boost": preload("res://ui/icons/hud/acceleration.svg"),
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
	"hen": preload("res://assets/pickups/hen.svg"),
	"super_shield": preload("res://assets/pickups/super_shield.webp"),
	"snowflake": preload("res://assets/pickups/snowflake.webp"),
	"alien": preload("res://assets/pickups/alien.webp"),
	"super_magnet": preload("res://assets/pickups/super_magnet.webp"),
	"super_saw": preload("res://assets/pickups/super_saw.webp"),
	"rocket": preload("res://assets/pickups/rocket.webp"),
	"mega_eagle": preload("res://assets/pickups/mega_eagle.webp"),
	"super_hen": preload("res://assets/pickups/super_hen.svg"),
	"mega_hen": preload("res://assets/pickups/mega_hen.svg"),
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
const ENTRY := 0.26
const EXIT := 0.18
const DURATION := 1.0
const BOTTOM_MARGIN := 112.0
const SOLO_BOTTOM := 141.0 # Espace au-dessus du score, en unités du HUD.
const SOLO_MARGIN := 73.0
const TITLE_CENTER := 245.0
const CAPTION_HEIGHT := 64.0

@export var right_side := false

var solo := false
var _queue: Array[Dictionary] = []
var _elapsed := 0.0
var _reveal := Reveal.new()
var _figures := Label.new()
var _title := Label.new()
var _notice := ""


func _ready() -> void:
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	add_child(_reveal)
	for caption: Label in [_figures, _title]:
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(caption)
	Pixel.label(_figures, 34, 700, Pixel.GOLD, 7)
	Pixel.label(_title, 38, 700, Pixel.LILAC, 7)


func clear() -> void:
	_queue.clear()
	_title.hide()
	_figures.hide()
	_reveal.hide()
	material = null
	texture = null
	hide()


func shows_notice(message: String) -> bool:
	return visible and _title.visible and message == _notice


func pending_notices() -> Array[Dictionary]:
	# Une sauvegarde conserve les annonces, même si les icônes transitoires ne sont pas rejouées.
	var pending: Array[Dictionary] = []
	for item in _queue:
		if not item.message.is_empty():
			pending.append({"message": item.message, "kind": item.cue})
	return pending


func enqueue(kind: String, rarity := "", message := "", scored := false) -> bool:
	if not ICONS.has(kind):
		return false
	if not rarity.is_empty() and (not Reveal.COLORS.has(rarity) or not Reveal.has_mask(kind)):
		return false
	var cue := kind if rarity.is_empty() else "airstyle_" + rarity
	_queue.append({"kind": kind, "cue": cue, "rarity": rarity, "message": message, "scored": scored,
		"duration": DURATION if rarity.is_empty() else Reveal.DURATION})
	if _queue.size() == 1:
		_start()
	return true


func _start() -> void:
	_elapsed = 0.0
	var item := _queue[0]
	texture = ICONS[item.kind]
	_notice = item.message
	_figures.hide()
	_title.hide()
	if not item.rarity.is_empty():
		_reveal.start(item.kind, item.rarity)
		var separator := _notice.find(" · ", _notice.find("AIRSTYLE"))
		if separator >= 0:
			_figures.text = _notice.left(separator)
			_title.text = _notice.substr(separator + 3).get_slice(" · ", 0)
			_figures.show()
	appeared.emit(item.cue, item.scored)


func advance(dt: float, reduced_motion: bool, turbo := false) -> void:
	if _queue.is_empty():
		_show_turbo(turbo)
		return
	var item := _queue[0]
	# Seuls les ramassages peuvent défiler plus vite quand la file se remplit.
	_elapsed += dt * (2.2 if item.rarity.is_empty() and _queue.size() > 1 else 1.0)
	if not item.message.is_empty() and (reduced_motion or _elapsed >= Reveal.REVEAL):
		_title.visible = _figures.visible
		revealed.emit(item.message, item.cue)
		item.message = ""
	if _elapsed + 1e-8 >= item.duration:
		_queue.pop_front()
		if _queue.is_empty():
			clear()
			_show_turbo(turbo)
			return
		_start()
		item = _queue[0]

	var viewport := get_viewport_rect().size
	var ratio := Pixel.fit(viewport)
	var bottom := viewport.y - (SOLO_BOTTOM if solo else BOTTOM_MARGIN) * ratio
	show()
	if not item.rarity.is_empty():
		size = Vector2.ONE * 210 * ratio
		_place(viewport.x, 72 * ratio, bottom - (TITLE_CENTER + CAPTION_HEIGHT * 0.5) * ratio)
		for caption: Label in [_figures, _title]:
			caption.size = Vector2(maxf(330.0, caption.get_minimum_size().x), CAPTION_HEIGHT)
			var factor := minf(1.0, 330.0 / caption.size.x)
			caption.scale = Vector2.ONE * ratio * factor
			var center := Vector2(105, -37 if caption == _figures else TITLE_CENTER) * ratio
			caption.position = center - caption.size * caption.scale * 0.5
		modulate.a = 1.0
		if reduced_motion:
			_reveal.hide()
			material = null
		else:
			material = _reveal.paint
			_reveal.present(_elapsed, size)
		return
	_reveal.hide()
	material = null
	size = _pickup_size(viewport)
	var leave := smoothstep(item.duration - EXIT, item.duration, _elapsed)
	var margin := (SOLO_MARGIN if solo else 32.0) * ratio
	if turbo and item.kind == "boost" and _queue.size() == 1:
		leave = 0.0
	if not reduced_motion:
		var slide: float = Tween.interpolate_value(0.0, 1.0, minf(_elapsed, ENTRY), ENTRY, Tween.TRANS_BACK, Tween.EASE_OUT)
		margin = lerpf(-size.x, margin, slide * (1.0 - leave))
	_place(viewport.x, margin, bottom - size.y)
	modulate.a = (smoothstep(0.0, 0.07, _elapsed) if reduced_motion else 1.0) * (1.0 - leave)


# Garder un carré en pixels physiques, même après l’arrondi de la fenêtre.
func _pickup_size(viewport: Vector2) -> Vector2:
	var pixel_scale := get_viewport().get_stretch_transform().get_scale()
	var screen := viewport * pixel_scale
	var side := 150.0 * Pixel.fit(screen) if solo else minf(screen.x / 8.0, screen.y * 0.45)
	return Vector2.ONE * side / pixel_scale


# Le turbo reste visible après l’animation et s’efface devant les autres ramassages.
func _show_turbo(active: bool) -> void:
	if not active:
		if visible:
			clear()
		return
	var viewport := get_viewport_rect().size
	var ratio := Pixel.fit(viewport)
	texture = ICONS.boost
	modulate.a = 1.0
	size = _pickup_size(viewport)
	_place(viewport.x, SOLO_MARGIN * ratio, viewport.y - SOLO_BOTTOM * ratio - size.y)
	show()


func _place(width: float, margin: float, top: float) -> void:
	position = Vector2(width - size.x - margin if right_side or solo else margin, top)

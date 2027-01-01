extends Control

const Run := preload("res://arcade/run.gd")
const HEARTS: Array[Texture2D] = [
	preload("res://ui/icons/hud/coeur-vide.svg"),
	preload("res://ui/icons/hud/coeur-1-quart.svg"),
	preload("res://ui/icons/hud/coeur-demi.svg"),
	preload("res://ui/icons/hud/coeur-3-quarts.svg"),
	preload("res://ui/icons/hud/coeur.svg"),
]
const SHIELD := preload("res://ui/icons/hud/bouclier.svg")
const DURATION := 0.69
const DAMAGE_ORDER: Array[Vector2] = [Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]

var coop := false
var _health := 3.0
var _bumper := 0.0
var _shield_active := false
var _ages: Array[float] = [DURATION, DURATION, DURATION]
var _previous_fill: Array[float] = [1.0, 1.0, 1.0]


func refresh(state: Run, dt := 0.0, animate := false) -> void:
	update_lives(state.health, dt, animate, state.bumper_health, state.shield_active)


func update_lives(value: float, dt: float, animate: bool, bumper := 0.0, shield_active := false) -> void:
	value = clampf(snappedf(value, 0.25), 0.0, 3.0)
	bumper = clampf(snappedf(bumper, 0.25), 0.0, 1.0)
	var changed := value != _health or bumper != _bumper or shield_active != _shield_active or tooltip_text.is_empty()
	if not changed and _ages.min() >= DURATION:
		return
	for i in 3:
		var before := clampf(_health - i, 0.0, 1.0)
		if before != clampf(value - i, 0.0, 1.0):
			_previous_fill[i] = before
			_ages[i] = 0.0
		_ages[i] = minf(DURATION, _ages[i] + dt) if animate else DURATION
	if changed:
		var whole := floori(value)
		var quarters := roundi((value - whole) * 4)
		var amount := "%d %s" % [whole, "cœur" if whole <= 1 else "cœurs"]
		if quarters > 0:
			var fractions := ["", "un quart", "un demi", "trois quarts"]
			if whole == 0:
				amount = "un demi-cœur" if quarters == 2 else "%s de cœur" % fractions[quarters]
			else:
				amount += " et demi" if quarters == 2 else " et %s" % fractions[quarters]
		tooltip_text = "Vie du bus, %s sur 3" % amount
		if bumper > 0.0:
			tooltip_text += " · Pare-choc à %d %%" % roundi(bumper * 100.0)
		if shield_active:
			tooltip_text += " · Bouclier actif"
		accessibility_name = tooltip_text
	_health = value
	_bumper = bumper
	_shield_active = shield_active
	queue_redraw()


func _draw() -> void:
	# En solo, le quatrième emplacement reste réservé même sans protection.
	var center := size * 0.5 if coop else Vector2(155, size.y * 0.5)
	var step := 120.0 if coop else 106.0
	for i in 3:
		var t := _ages[i] / DURATION
		var fill := clampf(_health - i, 0.0, 1.0)
		var pulse := sin(PI * t) * (1.0 - t) * 0.22 * signf(fill - _previous_fill[i])
		var pos := center + Vector2((i - 1) * step, 0)
		_draw_icon(HEARTS[roundi(fill * 4)], pos, size.y * (1.0 + pulse))
	if _bumper > 0.0 or _shield_active:
		# En coop, placer la protection du côté extérieur de chaque pilote.
		var offset := 217.0
		if coop:
			offset = -2.0 * step if position.x < get_parent_area_size().x * 0.5 else 2.0 * step
		_draw_icon(SHIELD, center + Vector2(offset, 0), size.y)


func _draw_icon(icon: Texture2D, center: Vector2, width_px: float) -> void:
	var pos := center - Vector2.ONE * width_px * 0.5
	var rect := Rect2(pos, Vector2.ONE * width_px)
	draw_texture_rect(icon, Rect2(pos + Vector2(0, 4), rect.size), false, Color("100c1e70"))
	if icon != SHIELD or _bumper == 0.0 or _bumper == 1.0:
		draw_texture_rect(icon, rect, false)
		return

	# Un pare-choc entamé perd ses quarts dans le même sens que les cœurs.
	draw_texture_rect(SHIELD, rect, false, Color(0.34, 0.36, 0.39))
	var source_half := SHIELD.get_size() * 0.5
	var quarter := rect.size * 0.5
	for i in range(roundi((1.0 - _bumper) * 4.0), 4):
		var quadrant := DAMAGE_ORDER[i]
		draw_texture_rect_region(SHIELD, Rect2(pos + quadrant * quarter, quarter),
			Rect2(quadrant * source_half, source_half), Color.WHITE, false, false)

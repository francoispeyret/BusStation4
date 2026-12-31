extends RefCounted
## Rejoue des commandes au pas du master, avec la route, les contacts et la caméra du jeu.

const Run := preload("res://arcade/run.gd")
const FPS := preload("res://view/trailer_shots.gd").FPS
const Readings := preload("res://ui/arcade/race_readings.gd")
const CareerUI := preload("res://ui/career_ui.gd")

# « offset » est la durée de conduite avant la coupe, en images à 60 Hz.
# Les commandes sont datées depuis le départ de chaque partie.
const TAKES := {
	"slalom": {"seed": 111, "offset": 87, "light": 34.0,
		"dodges": {287: -1}, "wheel": [
			[0, 0.9749], [43, -0.7309], [71, -0.9802], [98, -0.0143], [127, 0.9786],
			[157, -0.0865], [182, -0.62], [206, -0.2447], [234, -0.5056], [258, 0.2054],
			[278, 0.3714], [288, 0.242], [305, 0.54], [329, -0.1113], [346, 0.3065],
			[374, -0.1859], [406, 0.1842]]},
	"airstyle": {"seed": 139, "offset": 104, "light": 83.0,
		"dodges": {276: 1}, "roll": 196, "flip": 236, "wheel": [
			[0, -0.9292], [48, 0.2408], [65, 0.9032], [86, 0.7473], [112, -0.9621],
			[134, -0.9674], [157, -0.3814], [170, 0.7449], [183, 0.1329], [211, -0.0826],
			[254, 0.0158], [293, -0.1914], [332, -0.2084], [354, 0.2687], [383, 0.9221]]},
	"pointe": {"seed": 189, "offset": 225, "light": 199.0, "dodges": {229: 1, 269: -1, 348: 1}},
}

var run: Run
var _take: Dictionary
var _frame: int


func start(shot: Dictionary) -> void:
	_take = TAKES[shot.id]
	run = Run.new(true, false)
	run.start(_take.seed, false, 0.0, _take.light)
	run.set_route([shot.biome])
	run.spawns.reset(0.0, 0)
	run.spawns.fill()
	run.guidance_enabled = not _take.has("wheel")
	_frame = 0
	_advance(_take.offset)


# Courbes du volant analogique [image, braquage], y compris le contre-braquage.
# Le bus conserve son cap lorsque le volant revient au centre.
func _steering() -> float:
	if _frame == _take.get("roll", -1):
		return 1.0
	var wheel: Array = _take.get("wheel", [])
	for i in range(1, wheel.size()):
		var end: Array = wheel[i]
		if _frame <= end[0]:
			var start: Array = wheel[i - 1]
			return lerpf(start[1], end[1], inverse_lerp(start[0], end[0], _frame))
	return 0.0


func _advance(until: int) -> void:
	while _frame < until:
		if _take.dodges.has(_frame):
			run.request_dodge(_take.dodges[_frame])
		if "rocket" in run.spell_queue:
			run.request_power(false)
		# L'esquive en vol déclenche un 360°, les commandes latérales et longitudinales
		# donnent respectivement un tonneau et un salto.
		var steer := _steering()
		var depth := 1.0 if _frame < 80 or _frame == _take.get("flip", -1) else 0.0
		run.step(1.0 / FPS, steer, false, depth)
		_frame += 1


func render(road, frame: int) -> void:
	var previous := _frame
	_advance(_take.offset + frame)
	road.render_run(run)
	var hud := road.get_node_or_null("TrailerHUD") as HUD
	if not hud:
		hud = HUD.new()
		road.add_child(hud)
	hud.display(run, float(_frame - previous) / FPS, road._stage.reduced_motion)


static func hide_hud(road) -> void:
	var hud := road.get_node_or_null("TrailerHUD") as HUD
	if hud:
		hud.hide()


# Les contrôles de la course solo à l'échelle du SubViewport, sans les invites de saisie.
class HUD extends Readings:
	var speed := preload("res://ui/arcade/speedometer.gd").new()
	var combo := preload("res://ui/combo.gd").new()
	var life := preload("res://ui/lives.gd").new()
	var airstyle := preload("res://ui/airstyle_meter.gd").new()

	func _init() -> void:
		name = "TrailerHUD"
		# Même canevas logique et mêmes marges que le HUD solo de la course en 16:9.
		size = Vector2(2560, 1440) / Pixel.UI_SCALE
		mouse_filter = MOUSE_FILTER_IGNORE
		speed.position = Vector2(70, size.y - 350)
		speed.size = Vector2(360, 282)
		life.position = Vector2(449, size.y - 232)
		life.size = Vector2(432, 94)
		combo.position = size - Vector2(531, 179)
		combo.size = Vector2(460, 120)
		airstyle.position = Vector2(64, 50)
		for control: Control in [speed, combo, life, airstyle]:
			control.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(control)
		hide()

	func display(state: Run, dt: float, reduced: bool) -> void:
		scale = get_viewport_rect().size / size
		var opening := not visible
		if opening:
			combo.restore(state.combo_hundredths, state.time, reduced, null)
			show()
		refresh(CareerUI.format_stat(state.score), state, false, "")
		speed.refresh(state.speed)
		combo.set_multiplier(state.combo_hundredths, state.time, reduced)
		life.refresh(state, dt, not (reduced or opening))
		airstyle.refresh(state, reduced)

extends RefCounted
## Rejoue des commandes au pas du master, avec la route, les contacts et la caméra du jeu.

const Run := preload("res://arcade/run.gd")
const FPS := preload("res://view/trailer_shots.gd").FPS
const Readings := preload("res://ui/arcade/race_readings.gd")
const CareerUI := preload("res://ui/career_ui.gd")

# « offset » est la durée de conduite avant la coupe, en images à 60 Hz.
# Les commandes sont datées depuis le départ de chaque partie.
const TAKES := {
	"slalom": {"seed": 111, "offset": 87, "light": 34.0, "dodges": {189: 1, 229: -1, 287: -1, 367: 1}},
	"airstyle": {"seed": 139, "offset": 104, "light": 83.0,
		"dodges": {106: 1, 145: -1, 276: 1}, "roll": 196, "flip": 236},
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
	run.guidance_enabled = true
	_frame = 0
	_advance(_take.offset)


func _advance(until: int) -> void:
	while _frame < until:
		if _take.dodges.has(_frame):
			run.request_dodge(_take.dodges[_frame])
		if "rocket" in run.spell_queue:
			run.request_power(false)
		# L'esquive en vol déclenche un 360°, les commandes latérales et longitudinales
		# donnent respectivement un tonneau et un salto.
		var steer := 1.0 if _frame == _take.get("roll", -1) else 0.0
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

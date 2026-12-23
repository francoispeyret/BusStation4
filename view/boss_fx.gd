extends "res://view/projectile_fx.gd"
## Un lot de halos et une seule lumière locale sans ombres, même pour une salve.
## Les effets sont reconstruits au temps de la course, y compris après une pause.

const SHOTS := {
	"hotdog": Color("#ff792d"), "bicycle": Color("#b7ff26"), "michu_stop": Color("#ff3245"),
	"snowball": Color("#71dcff"), "surfer_ball": Color("#ffb43b"),
}
const DISCO := Color("#eb6dff")
const IMPACT := Color("#ffae42")

var _lamp := OmniLight3D.new()
var _night := 0.0
var _reduced := false


func _ready() -> void:
	super()
	name = "LueursBoss"
	_lamp.name = "LumiereImpact"
	_lamp.light_specular = 0.32
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 64.0
	_lamp.distance_fade_length = 28.0
	_lamp.hide()
	add_child(_lamp)


func start(night: float, reduced: bool) -> void:
	begin_frame()
	_night = night
	_reduced = reduced
	_lamp.light_energy = 0.0


func end_frame() -> void:
	super()
	_lamp.visible = _lamp.light_energy > 0.0


func _light(point: Vector3, color: Color, energy: float, reach: float) -> void:
	if _reduced or energy <= _lamp.light_energy:
		return
	_lamp.position = point
	_lamp.light_color = color
	_lamp.light_energy = energy
	_lamp.omni_range = reach


func projectile(shot: Dictionary, point: Vector3) -> void:
	var tint: Color = SHOTS[shot.kind]
	if shot.get("returning", false):
		tint = Color("#58ffce")
	var radius := 1.65 if shot.kind in ["bicycle", "michu_stop"] else 1.15
	_stamp(Form.HALO, point, radius, tint, (0.27 + 0.21 * _night) * (0.6 if _reduced else 1.0))
	_light(point, tint, _night * 1.2, 4.1)


func damage(run, boss, camera: Camera3D) -> void:
	var age: float = run.time - boss.last_hit_at
	if age < 0.0 or age >= 0.38 or _reduced:
		return
	# Le centre du tir tient compte des cibles aériennes et du déport des cabines.
	var targets: Array = boss.attack_spell_targets(run, "")
	var target: Dictionary = targets.front() if not targets.is_empty() else {
		"lane": boss.lane, "z": boss.z, "height": 2.4, "footprint": Vector2(3.2, 4.0)}
	var pose := BossActor.road_pose(run.road_z, target.lane, run.boss_relative_z(target.z), target.height, camera)
	var point: Vector3 = pose * (Vector3.BACK * target.footprint.y)
	impact_light(point, age / 0.38)


func impact_light(point: Vector3, progress: float) -> void:
	if _reduced:
		return
	var fade := 1.0 - smoothstep(0.0, 1.0, progress)
	_stamp(Form.HALO, point, 2.3 + 2.4 * progress, IMPACT, 0.62 * fade)
	_stamp(Form.STAR, point, 1.9 * fade, Color("#ffe4a3"), 0.84 * fade)
	_light(point, IMPACT, (4.4 + _night * 2.0) * fade, 7.4)


func warning(pose: Transform3D, progress: float) -> void:
	var radius := 1.08 if _reduced else lerpf(1.38, 0.87, progress)
	_stamp(Form.RING, pose.origin, radius, IMPACT, 0.74, pose.basis)
	_stamp(Form.HALO, pose.origin + pose.basis.y * 0.73, 0.89, IMPACT, 0.22 + 0.34 * progress)


func disco(point: Vector3, reveal_age: float, duration: float, hotdog: bool) -> void:
	# La boule reste neutre jusqu'au dévoilement par la simulation.
	var progress := clampf(reveal_age / duration, 0.0, 1.0)
	var tint := DISCO if reveal_age < 0.0 else (IMPACT if hotdog else Color("#bc67ff"))
	var fade := 1.0 - smoothstep(0.0, 1.0, progress)
	var burst := 0.0 if _reduced or reveal_age < 0.0 else fade
	_stamp(Form.HALO, point, 1.48 + 1.3 * burst, tint, (0.28 + 0.42 * burst) * fade)
	_light(point, tint, (1.8 * _night + 2.3 * burst) * fade, 4.8)


func link(start_point: Vector3, end_point: Vector3, tint: Color) -> void:
	_ribbon(start_point, end_point, 0.14, tint, 0.52 if _reduced else 0.78)
	_stamp(Form.HALO, end_point, 0.98, tint, 0.78)

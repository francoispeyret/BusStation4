extends MultiMeshInstance3D
## Une seule passe pour les traînées, les halos, les étincelles colorées et les impacts des deux joueurs.

const Attack := preload("res://arcade/attack_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Items := preload("res://view/road_item_models.gd")
const COLORS := {
	Attack.EAGLE: Color("#ffb52e"), Attack.SUPER_EAGLE: Color("#1482ff"), Attack.MEGA_EAGLE: Color("#ff590c"),
	Attack.ULTRA_EAGLE: Color("#ff0a34"),
	Attack.SAW: Color("#41ebff"), Attack.SUPER_SAW: Color("#ff25ae"), Attack.BALL: Color("#00ffc7"),
	Attack.BIKE: Color("#b7ff26"), Attack.SUPER_BIKE: Color("#f531ff"),
}
enum Form { HALO, RIBBON, RING, STAR, UMBRA }

# La traînée suit l’identité du projectile, même si la fin d’un tir précédent
# lui attribue un autre modèle à l’image suivante.
var _tracks: Dictionary[int, PackedVector4Array] = {}
var _previous_tracks: Dictionary[int, PackedVector4Array] = {}
var _count := 0


func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/projectile_fx.gdshader")
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 1024
	multimesh.visible_instance_count = 0
	extra_cull_margin = 8.0
	hide()


func begin_frame(volleys := 0) -> void:
	_count = 0
	var reuse := _previous_tracks
	_previous_tracks = _tracks
	_tracks = reuse
	_tracks.clear()
	# Jusqu’à trois oiseaux par lancer et 128 particules par oiseau.
	var needed := volleys * 3 * 128
	if needed > multimesh.instance_count:
		multimesh.instance_count = maxi(needed, 2 * multimesh.instance_count)


func end_frame() -> void:
	multimesh.visible_instance_count = _count
	visible = _count > 0


func _stamp(form: Form, point: Vector3, radius: float, color: Color, strength: float,
		axes := Basis.IDENTITY, head := Vector2.ZERO) -> void:
	if _count >= multimesh.instance_count:
		return
	color.a = strength
	multimesh.set_instance_transform(_count, Transform3D(axes, point))
	multimesh.set_instance_color(_count, color)
	multimesh.set_instance_custom_data(_count, Color(float(form), radius, head.x, head.y))
	_count += 1


func _ribbon(a: Vector3, b: Vector3, radius: float, color: Color, strength: float, head := Vector2.ZERO) -> void:
	var span := b - a
	if span.length_squared() < 0.00001:
		return
	var up := Vector3.RIGHT if absf(span.normalized().y) > 0.96 else Vector3.UP
	var axes := Basis.looking_at(span, up)
	axes.z = -span
	_stamp(Form.UMBRA if head.x > 0.0 else Form.RIBBON, (a + b) * 0.5, radius, color, strength, axes, head)


func shoot(index: int, run, shot: Attack, pose: Transform3D, camera: Camera3D, reduced: bool, twin: bool) -> void:
	var color: Color = COLORS[shot.kind]
	var light := 0.72 if not twin and shot.kind in [Attack.BIKE, Attack.SAW] else 1.0
	var mega := shot.kind == Attack.MEGA_EAGLE
	var ultra := shot.kind == Attack.ULTRA_EAGLE
	var bike := shot.kind in [Attack.BIKE, Attack.SUPER_BIKE]
	var center := pose.origin
	if bike:
		center = pose * Vector3(0, Items.BIKE_RADIUS, 0)
		var axle := pose.basis.rotated(pose.basis.z.normalized(), PI * 0.5)
		for side: float in [-1, 1]:
			var wheel := center + pose.basis.z * (0.5 * Items.BIKE_WHEELBASE * side)
			_stamp(Form.RING, wheel, Items.BIKE_RADIUS * 1.12, color, 0.94 * light, axle)
		if shot.kind == Attack.BIKE:
			var z: float = shot.landing_z() - run.road_z
			var goal := BossActor.road_pose(run.road_z, shot.position.x / run.LANE_WIDTH, z, 0.09, camera)
			_stamp(Form.RING, goal.origin, Attack.BIKE_RADIUS / 0.89, color, 0.62, goal.basis)
	var radius := 3.2 if mega or ultra else (2.5 if shot.kind in Attack.EAGLES else 1.7)
	_stamp(Form.HALO, center, radius, color, light * (0.23 if reduced or bike else 0.52))
	if reduced:
		return
	var id := shot.get_instance_id()
	var trail: PackedVector4Array = _previous_tracks.get(id, PackedVector4Array())
	var lifetime := 0.23 if mega else (0.13 if shot.kind == Attack.SUPER_EAGLE else 0.17)
	if ultra:
		lifetime = 0.32
	while not trail.is_empty() and trail[0].w < shot.age - lifetime:
		trail.remove_at(0)
	if trail.is_empty() or shot.age - trail[-1].w > 0.007:
		trail.append(Vector4(center.x, center.y, center.z - run.road_z, shot.age))
	_tracks[id] = trail
	var width := 1.45 if mega else (0.67 if shot.kind in Attack.EAGLES else 0.41)
	var tip := center
	var head := Vector2(2.0, 1.0)
	for i in range(trail.size() - 1, -1, -1):
		var sample := trail[i]
		var point := Vector3(sample.x, sample.y, sample.z + run.road_z)
		var fade := clampf(1.0 - (shot.age - sample.w) / lifetime, 0.0, 1.0)
		if ultra:
			var spread := 1.38 + 0.23 * sin(79.0 * sample.w + index)
			var tail := smoothstep(0.0, 0.055, sample.w - trail[0].w)
			var end := Vector2(spread * (0.45 + fade), sqrt(fade)) * tail
			_ribbon(tip, point, end.x, color, end.y, head)
			head = end
			var side := 1.0 if i % 2 else -1.0
			var spark := point + Vector3(side * (0.6 + spread * fade), sin(64.0 * sample.w), 0.0)
			_ribbon(spark, spark + Vector3(side * 0.45, 0.45, 2.4), 0.23 * fade, color, fade)
		else:
			_ribbon(tip, point, width * (0.3 + fade), color, fade * light)
		if mega:
			var flame := point + Vector3.UP * (0.8 + 0.7 * sin(82.0 * sample.w)) * (1.0 - fade)
			_stamp(Form.HALO, flame, 1.6 * fade, color, 0.5 * fade)
			var ember := flame + Vector3(1.7 * sin(sample.w * 94.0), 0.65 * cos(sample.w * 59.0), 0.0)
			_ribbon(ember, ember + Vector3.UP * fade + Vector3.BACK * 1.32, 0.18 * fade, color, fade)
			_stamp(Form.STAR, ember, 0.31 * fade, Color("#ffbd1a"), fade)
		tip = point
	# Les aigles détachent des plumes lumineuses des ailes. Les roues
	# projettent leurs étincelles au ras du sol.
	for i in (28 if mega or ultra else 14):
		var t := fposmod(shot.age * 4.7 + 0.618 * i, 1.0)
		var side := 1.0 if i % 2 else -1.0
		var offset := 1.25 if shot.kind in Attack.EAGLES else 0.22
		var point := center + pose.basis * Vector3(side * (offset + 1.5 * t), t * sin(i * 7.1), 5.0 * t)
		var hue := color.lerp(Color("#ffed72") if mega else Color.WHITE, 0.48 * t)
		_stamp(Form.STAR, point, (0.45 + 0.2 * sin(i)) * (1.0 - t), hue, (1.0 - t) * light)


func impact(hit: Dictionary, age: float, road_z: float, camera: Camera3D) -> void:
	var t: float = age / hit.duration
	if t < 0.0 or t >= 1.0:
		return
	var color: Color = COLORS.get(hit.spell, Color.WHITE)
	var lane: float = (hit.x - Attack.Road.road_x(hit.z)) / Attack.Road.LANE_WIDTH
	var pose := BossActor.road_pose(road_z, lane, hit.z - road_z, hit.height + 0.08, camera)
	var radius: float = hit.strength * (1.0 - (1.0 - t) * (1.0 - t)) * 4.0
	_stamp(Form.STAR, pose.origin, hit.strength * 4.5, color, (1.0 - t) * (1.0 - t))
	_stamp(Form.RING, pose.origin, radius, color, 1.0 - t, pose.basis)
	for i in 12:
		var angle := TAU * i / 12.0
		var flash := Vector3(cos(angle), absf(sin(i * 5.3)), sin(angle)) * radius
		_ribbon(pose.origin + flash * t, pose.origin + flash, 0.18 * (1.0 - t), color, 1.0 - t)

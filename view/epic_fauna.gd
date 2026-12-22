extends Node3D
## Les compagnons suivent la position de la route commune, même quand J2 lance le pouvoir.

const BossActor := preload("res://view/boss_actor.gd")
const Road := preload("res://arcade/road.gd")
const Fx := preload("res://view/projectile_fx.gd")
const Tsunami := preload("res://view/epic_tsunami.gd")
const MODELS := {
	"ultra_ram": preload("res://assets/giants/ram.glb"),
	"ultra_whale": preload("res://assets/giants/whale.glb"),
	"ultra_fennec": preload("res://assets/giants/fennec.glb"),
	"ultra_moth": preload("res://assets/giants/moth.glb"),
	"ultra_butterfly": preload("res://assets/giants/moth.glb"),
}
const COLORS := {
	"ultra_ram": Color("#ffac28"), "ultra_whale": Color("#26edff"),
	"ultra_fennec": Color("#ff8c1a"), "ultra_moth": Color("#aa56ff"),
	"ultra_butterfly": Color("#1effb2"),
}

const GOLD := Color("#ffe573")
const ROSE := Color("#ff57bd")
const SAND := Color("#ff9d28")
const RAM_FORMATION := [Vector2(0, -2.0), Vector2(-1.9, -0.75), Vector2(1.9, -0.75),
	Vector2(-0.88, 1.65), Vector2(0.88, 1.65), Vector2(-2.66, 2.85), Vector2(2.66, 2.85)]

var pool_paint := ShaderMaterial.new()
var _fx := Fx.new()
var _casts: Array[Node3D] = [null, null]


class Companion extends Node3D:
	var rig: Skeleton3D
	var skin := ShaderMaterial.new()
	var cyclone: MeshInstance3D
	var tsunami: Tsunami

	func _init(kind: String) -> void:
		var avatar: Node3D = MODELS[kind].instantiate()
		add_child(avatar)
		rig = avatar.get_node("Rig/Skeleton3D")
		var mesh: MeshInstance3D = rig.get_node("Body")
		var original := mesh.get_active_material(0) as StandardMaterial3D
		skin.shader = preload("res://view/epic_fauna.gdshader")
		skin.set_shader_parameter("coat", original.albedo_texture)
		skin.set_shader_parameter("aura", COLORS[kind])
		skin.set_shader_parameter("daylight_wings", kind == "ultra_butterfly")
		mesh.material_override = skin
		mesh.extra_cull_margin = 12.0
		if kind == "ultra_whale":
			tsunami = Tsunami.new()
			add_child(tsunami)
		if kind == "ultra_fennec":
			# Un entonnoir en volume par bus. Le brouillard du décor reste commun.
			cyclone = MeshInstance3D.new()
			cyclone.top_level = true
			var wall := CylinderMesh.new()
			wall.radial_segments = 72
			wall.rings = 28
			wall.cap_bottom = false
			wall.cap_top = false
			cyclone.mesh = wall
			cyclone.custom_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 15, 20))
			cyclone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sand := ShaderMaterial.new()
			sand.shader = preload("res://view/epic_sandstorm.gdshader")
			sand.set_shader_parameter(&"dust", preload("res://view/cloud_noise.tres"))
			sand.set_shader_parameter(&"radius", 1.25 * Road.LANE_WIDTH)
			sand.render_priority = -1
			cyclone.material_override = sand
			add_child(cyclone)

	func turn(bone: StringName, axis: Vector3, angle: float) -> void:
		rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion(axis, angle))


func _ready() -> void:
	pool_paint.shader = preload("res://view/epic_pool.gdshader")
	add_child(_fx)
	_fx.multimesh.instance_count = 1024


func _cast(index: int, kind: String) -> Node3D:
	var cast := _casts[index]
	var label := "%s_%d" % [kind, index]
	if cast != null and cast.name != label:
		cast.hide()
		cast.queue_free()
		cast = null
	if cast == null:
		cast = Node3D.new()
		_casts[index] = cast
		cast.name = label
		add_child(cast)
		for i in (RAM_FORMATION.size() if kind == "ultra_ram" else 1):
			cast.add_child(Companion.new(kind))
	cast.show()
	return cast


func render_run(run, camera: Camera3D, showroom: bool, reduced: bool) -> void:
	var visible_casts := 0
	_fx.begin_frame()
	if not showroom:
		for player in run.contact_drivers():
			var state: Dictionary = player.epic
			if not state.is_empty() and state.kind in MODELS:
				var cast := _cast(player.player_index, state.kind)
				var pose := cast.get_child(0) as Companion
				visible_casts |= 1 << player.player_index
				# L'invocation et la disparition suivent la durée réelle du sort, pause comprise.
				var power := smoothstep(0.0, 0.26, state.age) * smoothstep(0.0, 0.32, state.duration - state.age)
				power = maxf(power, 0.001)
				match state.kind:
					"ultra_ram":
						_herd(cast, state, run.road_z, camera, reduced, power)
					"ultra_whale":
						_whale(pose, state, run.road_z, camera, reduced, power)
					"ultra_fennec":
						_cyclone(pose, player, run.road_z, camera, reduced, power)
					_:
						_wings(pose, player, run, camera, reduced, power)
			if not reduced:
				_impacts(run.road_z, player, camera)
	for index in _casts.size():
		if _casts[index] != null and not (visible_casts & (1 << index)):
			_casts[index].hide()
	_fx.end_frame()


func _herd(cast: Node3D, state: Dictionary, road_z: float, camera: Camera3D, reduced: bool, power: float) -> void:
	var pose := BossActor.road_pose(road_z, state.lane, state.z - road_z, 0.05, camera)
	pose.basis *= Basis(Vector3.UP, -state.yaw)
	for index in RAM_FORMATION.size():
		var ram := cast.get_child(index) as Companion
		var offset: Vector2 = RAM_FORMATION[index]
		var phase: float = 0.0 if reduced else state.age * 20.0 + index * 2.4
		var size := (0.092 if index == 0 else 0.070) * power
		var leap := 0.0 if reduced else 0.38 * pow(maxf(0.0, sin(phase)), 1.4)
		var feet := Vector3(offset.x, leap, offset.y)
		var yaw := PI * 0.5 + 0.12 * offset.x
		ram.transform = pose * Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), feet)
		ram.skin.set_shader_parameter("gallop", not reduced)
		ram.skin.set_shader_parameter("stride", phase)
		ram.turn("Head", Vector3.BACK, -0.35 + sin(phase) * 0.16)
		_fx._stamp(Fx.Form.HALO, pose * (feet + Vector3.UP), 2.0, SAND, 0.15 * power)
		if reduced:
			continue
		for i in 9:
			var p := fposmod(state.age * 3.2 + i * 0.618 + index * 0.32, 1.0)
			var point := pose * (feet + Vector3(0.8 * sin(i * 5.1), p * p * 1.55, 1.0 + 5.9 * p))
			_fx._stamp(Fx.Form.HALO, point, 0.63 + p * 0.9, SAND, 0.30 * (1.0 - p) * power)
			_fx._ribbon(point, point + pose.basis.z * (1.5 - p), 0.10, SAND, (1.0 - p) * power)


func _whale(whale: Companion, state: Dictionary, road_z: float, camera: Camera3D, reduced: bool, power: float) -> void:
	whale.tsunami.slide(whale, state, road_z, camera, reduced, power, _fx)


func _wings(insect: Companion, player, run, camera: Camera3D, reduced: bool, power: float) -> void:
	var state: Dictionary = player.epic
	var night: bool = state.kind == "ultra_moth"
	var tint: Color = COLORS[state.kind]
	var t: float = 0.0 if reduced else state.age
	var lane: float = player.lane_x - 1.13 + 0.30 * sin(t * 2.2)
	var z: float = player.road_z - run.road_z + 4.5 + 1.55 * cos(t * 2.1)
	var flap := sin(t * 12.0)
	var lift := cos(t * 12.0)
	var altitude := 5.8 + 0.29 * sin(t * 5.2) - 0.11 * flap
	var base := BossActor.road_pose(run.road_z, lane, z, altitude, camera)
	var size := 0.23 * power
	# Le modèle est posé à la verticale, tête vers +Y et dos vers -Z.
	# Le coucher sur le ventre puis orienter les antennes dans le sens du bus.
	var bank := -0.16 * sin(t * 2.2)
	var heading := PI if reduced else PI - 0.16 * cos(t * 2.2)
	var axes := Basis(Vector3.UP, heading) * Basis(Vector3.BACK, bank) * Basis(Vector3.RIGHT, 1.08)
	axes = axes.scaled(Vector3.ONE * size)
	insect.transform = base * Transform3D(axes, axes * Vector3(0, -16.0, 6.35))
	# Les ailes changent d’incidence entre montée et descente.
	var pitch := Quaternion(Vector3.RIGHT, 0.52 + 0.13 * lift)
	for side: float in [-1, 1]:
		var bone := "WingNear" if side < 0 else "WingFar"
		var beat := Quaternion(Vector3.UP, side * (0.06 + 0.79 * flap))
		var fan := Quaternion(Vector3.BACK, side * (1.14 - 0.07 * lift))
		var index := insect.rig.find_bone(bone)
		# Au repos, une aile se replie sur l’autre. Compenser le décalage
		# entre les deux surfaces pour que les attaches restent sur le thorax.
		var hinge := insect.rig.get_bone_rest(index).origin - Vector3.RIGHT * side * 2.55
		hinge += beat * pitch * Vector3.FORWARD * side * 1.48
		var rotation := beat * pitch * fan
		insect.rig.set_bone_pose_position(index, hinge)
		insect.rig.set_bone_pose_rotation(index, rotation)
		insect.turn("PlumeNear" if side < 0 else "PlumeFar", Vector3.RIGHT, side * flap * 0.31)
		var jewel := Vector3(side * 1.0, -11.55, -0.85 + 1.5 * side)
		var eye := insect.transform * (hinge + rotation * jewel)
		_fx._stamp(Fx.Form.STAR, eye, 0.46 * power, ROSE if night else GOLD, 0.72 * power)
	_fx._stamp(Fx.Form.HALO, base.origin, 4.6, tint, 0.16 * power)
	if reduced:
		return
	if night:
		# Chaque onde émise par les ailes se propage en direction de la circulation.
		for i in 6:
			var p := fposmod(0.62 * t + i / 6.0, 1.0)
			var ring := BossActor.road_pose(run.road_z, lane * (1.0 - p), z + p * 55.0, altitude * (1.0 - p), camera)
			var color := ROSE if i % 2 else tint
			_fx._stamp(Fx.Form.RING, ring.origin, 0.84 + 12.0 * p, color, power * (1.0 - p), ring.basis * Basis(Vector3.RIGHT, 1.22))
	for i in (24 if night else 104):
		var p := fposmod(t * 0.76 + 0.618 * i, 1.0)
		var x: float = sin(7.5 * i + t * 1.46) * (3.4 + p * run.road_half_width)
		var point := base * Vector3(x, 0.88 * sin(i + t) - p * p * altitude, -p * (12.0 + 18.0 * sin(i * 4.3)))
		var color := tint if i % 3 == 0 else (ROSE if night or i % 2 else GOLD)
		_fx._stamp(Fx.Form.STAR, point, 0.20 + 0.32 * pow(sin(i - t * 4.4), 2), color, (1.0 - p) * power)


func _cyclone(fox: Companion, player, road_z: float, camera: Camera3D, reduced: bool, power: float) -> void:
	var t: float = 0.0 if reduced else player.epic.age
	var base := BossActor.road_pose(road_z, player.lane_x, player.road_z - road_z, 0.08, camera)
	var radius := 1.25 * Road.LANE_WIDTH
	fox.cyclone.global_transform = base
	fox.cyclone.material_override.set_shader_parameter(&"age", t)
	fox.cyclone.material_override.set_shader_parameter(&"strength", power * (0.46 if reduced else 1.0))
	var zoom := 0.116 * power
	var rise := 1.0 if reduced else smoothstep(0.0, 0.66, t)
	var pose := Basis(Vector3.UP, -0.60 + 0.22 * sin(t * 2.7) + (1.0 - rise) * 1.6)
	var center := Vector3(0, 4.1 + rise * 2.0 + 0.28 * sin(t * 4.6), -1.7)
	fox.transform = base * Transform3D(pose.scaled(Vector3.ONE * zoom), center)
	fox.turn("Head", Vector3.LEFT, rise * (0.18 + 0.08 * sin(t * 3.2)))
	fox.turn("EarLeft", Vector3.UP, 0.29 * sin(t * 6.0))
	fox.turn("EarRight", Vector3.UP, 0.26 * sin(t * 6.0 + 1.1))
	_fx._stamp(Fx.Form.HALO, base * (center + Vector3.FORWARD * 2.6), 4.4, SAND, 0.52 * power)
	_fx._stamp(Fx.Form.RING, base.origin, radius / 0.89, SAND, 0.53 * power, base.basis)
	if reduced:
		return
	for i in 3:
		var tip := Vector3.ZERO
		for j in 38:
			var p := j / 37.0
			var angle := t * 5.0 + p * 8.5 + i * TAU / 3.0
			var r := radius * (0.96 + p * p * 0.82) + 0.34 * sin(t * 3.0 + i + 8.0 * p)
			var point := base * Vector3(cos(angle) * r, 0.15 + p * 11.6, sin(angle) * r)
			var tint := SAND if i % 2 else GOLD
			var strength := power * (1.0 - smoothstep(0.57, 1.0, p)) * (0.60 - 0.42 * sin(angle))
			if j > 0:
				_fx._ribbon(tip, point, 0.12 + 0.31 * p, tint, strength)
			if j % 3 == 0:
				_fx._stamp(Fx.Form.HALO, point, 1.4, SAND, strength * 0.26)
				var spark := point + Vector3(sin(1.3 * j), cos(j + i + t), 0)
				_fx._stamp(Fx.Form.STAR, spark, 0.35, tint, strength)
			tip = point
	# Les grains suivent des orbites excentrées qui s’élargissent en montant.
	for i in 128:
		var p := fposmod(t * (0.48 + 0.15 * cos(i)) + i * 0.618, 1.0)
		var angle := TAU * (i * 0.293 + 1.4 * p)
		var radial := Vector3(cos(angle), 0, sin(angle))
		var r := radius + p * p * 7.0 + sin(17.3 * i) * 1.6
		var pos := radial * r + Vector3.UP * 11.0 * p
		var wind := Vector3(-radial.z, 0.34, radial.x) * (0.68 + 0.59 * sin(1.7 * i))
		var energy := sin(p * PI) * (0.64 - 0.32 * radial.z)
		_fx._ribbon(base * pos, base * (pos + wind), 0.036 + (i % 5) * 0.012, GOLD if i % 3 else SAND, power * energy)


func _impacts(road_z: float, player, camera: Camera3D) -> void:
	for hit: Dictionary in player.impacts:
		if hit.type != "epic_displace" or hit.kind not in MODELS or absf(hit.z - road_z) > 85.0:
			continue
		var p: float = (player.time - hit.start) / hit.duration
		var tint: Color = COLORS[hit.kind]
		var floor_pose := BossActor.road_pose(road_z, hit.item.lane, hit.z - road_z, 0.11, camera)
		_fx._stamp(Fx.Form.RING, floor_pose.origin, 0.95 + 2.3 * p, tint, 0.73 * (1.0 - p), floor_pose.basis)
		for i in 6:
			var theta: float = i * TAU / 6.0 + hit.item.id
			var ray := floor_pose.basis * Vector3(cos(theta) * 2.1, 1.5 + sin(i * 7.3), sin(theta) * 2.1)
			var spark := floor_pose.origin + ray * p
			_fx._stamp(Fx.Form.STAR, spark, 0.58, ROSE if i % 2 and hit.kind == "ultra_butterfly" else tint, 1.0 - p)


## Les vrais objets ont quitté la simulation. Les projections réutilisent leurs
## maillages et leurs identifiants le temps de l'animation, sans nouveau contact.
static func displaced(run, group: String, reduced: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for player in run.contact_drivers():
		for hit: Dictionary in player.impacts:
			if hit.type != "epic_displace" or hit.group != group or hit.kind not in MODELS:
				continue
			var t: float = (player.time - hit.start) / hit.duration
			if t < 0.0 or t >= 1.0:
				continue
			var pose: Dictionary = hit.item.duplicate()
			pose.z = hit.z - run.road_z
			pose.collected = false
			var side := signf(pose.lane) if pose.lane != 0.0 else (1.0 if pose.id % 2 else -1.0)
			var lift := t * (2.0 - t)
			if hit.kind == "ultra_butterfly" or reduced:
				pose.height = -5.0 * smoothstep(0.0, 0.87, t)
			elif hit.kind == "ultra_fennec":
				var turn := 4.4 * lift + side * PI * 0.5
				var radius := 4.5 + 6.0 * t * t
				pose.lane = lerpf(pose.lane, player.lane_x + sin(turn) * radius / Road.LANE_WIDTH, lift)
				pose.z = lerpf(pose.z, player.road_z - run.road_z + cos(turn) * radius, lift)
				pose.height = t * (14.0 + 5.0 * t)
				pose.yaw = 5.0 * lift
				pose.roll = 5.2 * side * lift
			else:
				var crash: bool = hit.kind == "ultra_moth"
				pose.lane += side * (4.5 if crash else 3.2) * lift
				pose.z += 11.0 * t
				pose.height = (11.0 if crash else 24.0) * t * (1.0 - t)
				pose.yaw = side * lift * 3.7
				pose.roll = side * lift * 4.8
				pose.pitch = lift * 1.9
			result.append(pose)
	return result

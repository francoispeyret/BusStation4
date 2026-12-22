extends Node3D
## Les compagnons suivent la position de la route commune, même quand J2 lance le pouvoir.

const BossActor := preload("res://view/boss_actor.gd")
const Road := preload("res://arcade/road.gd")
const Fx := preload("res://view/projectile_fx.gd")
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
const CYAN := Color("#32ecff")
const SAND := Color("#ff9d28")
const RAM_FORMATION := [Vector2(0, -2.0), Vector2(-1.9, -0.75), Vector2(1.9, -0.75),
	Vector2(-0.88, 1.65), Vector2(0.88, 1.65), Vector2(-2.66, 2.85), Vector2(2.66, 2.85)]

var pool_paint := ShaderMaterial.new()
var _fx := Fx.new()
var _casts: Array[Node3D] = [null, null]
var _storm := MeshInstance3D.new()
var _dust := ShaderMaterial.new()


class Companion extends Node3D:
	var rig: Skeleton3D
	var skin := ShaderMaterial.new()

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

	func turn(bone: StringName, axis: Vector3, angle: float) -> void:
		rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion(axis, angle))


func _ready() -> void:
	pool_paint.shader = preload("res://view/epic_pool.gdshader")
	add_child(_fx)
	_fx.multimesh.instance_count = 1024
	_dust.shader = preload("res://view/epic_sandstorm.gdshader")
	_dust.set_shader_parameter("dust", preload("res://view/cloud_noise.tres"))
	_dust.render_priority = 80
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	_storm.mesh = sheet
	_storm.material_override = _dust
	_storm.extra_cull_margin = 2.0
	_storm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_storm.hide()
	add_child(_storm)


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
	var storm := 0.0
	var weight := 0.0
	var focus := Vector2.ZERO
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
						focus += _cyclone(pose, player, run.road_z, camera, reduced, power) * power
						weight += power
						storm = maxf(storm, power)
					_:
						_wings(pose, player, run, camera, reduced, power)
			if not reduced:
				_impacts(run.road_z, player, camera)
	for index in _casts.size():
		if _casts[index] != null and not (visible_casts & (1 << index)):
			_casts[index].hide()
	_storm.visible = storm > 0.0
	if _storm.visible:
		# Deux cyclones décalés partagent un seul voile, sans doubler l'opacité.
		_storm.global_position = camera.global_position - camera.global_basis.z
		_dust.set_shader_parameter("strength", storm * (0.40 if reduced else 0.84))
		_dust.set_shader_parameter("center", focus / weight)
		_dust.set_shader_parameter("age", 0.0 if reduced else run.time)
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
	var base := BossActor.road_pose(road_z, 0.0, state.z - road_z, 0.09, camera)
	var beat := 0.0 if reduced else sin(state.age * TAU)
	# Le dos émerge au milieu d'une lame d'eau. La queue achève le plongeon.
	var size := 0.24 * power
	var turn := Basis(Vector3.UP, 0.65 + beat * 0.34) * Basis(Vector3.BACK, 0.08 + beat * 0.34)
	whale.transform = base * Transform3D(turn.scaled(Vector3.ONE * size), Vector3.UP * power * (2.0 + 1.28 * beat))
	whale.turn("Chest", Vector3.BACK, beat * 0.09)
	whale.turn("Spine", Vector3.BACK, -beat * 0.23)
	whale.turn("Peduncle", Vector3.BACK, -beat * 0.30)
	whale.turn("Flukes", Vector3.BACK, 0.0 if reduced else cos(state.age * TAU) * 0.49)
	for side: float in [-1, 1]:
		whale.turn("NearFin" if side > 0 else "FarFin", Vector3.RIGHT, side * beat * 0.25)
		var edge := base * Vector3(side * 2.7, 0.25, 0)
		_fx._stamp(Fx.Form.RING, edge, 5.3, CYAN, power * 0.76, base.basis)
		if reduced:
			continue
		for i in 52:
			var p := fposmod(2.5 * state.age + i * 0.618, 1.0)
			var height := p * (1.0 - p) * (8.0 + 7.7 * sin(i * 3.5))
			var point := base * Vector3(side * (1.0 + 7.0 * p), 0.2 + height, 12.0 * p - 4.0 + sin(i) * 2.5)
			var tint := Color.WHITE if i % 4 == 0 else CYAN
			_fx._stamp(Fx.Form.HALO, point, 1.3 - p, tint, power * (1.0 - p) * 0.50)
			_fx._ribbon(point, point + base.basis * Vector3(side * 0.6, (0.5 - p) * 2.5, 1.17), 0.22, tint, power * (1.0 - p))


func _wings(insect: Companion, player, run, camera: Camera3D, reduced: bool, power: float) -> void:
	var state: Dictionary = player.epic
	var night: bool = state.kind == "ultra_moth"
	var tint: Color = COLORS[state.kind]
	var t: float = 0.0 if reduced else state.age
	var lane: float = player.lane_x - 1.13 + 0.30 * sin(t * 2.2)
	var z: float = player.road_z - run.road_z + 4.5 + 1.55 * cos(t * 2.1)
	var altitude := 5.8 + 0.33 * sin(t * 5.2)
	var base := BossActor.road_pose(run.road_z, lane, z, altitude, camera)
	var size := 0.23 * power
	var axes := Basis(Vector3.UP, 0.24 * sin(t * 2.1)) * Basis(Vector3.RIGHT, 1.1)
	axes = axes.scaled(Vector3.ONE * size)
	insect.transform = base * Transform3D(axes, axes * Vector3(0, -16.0, 6.35))
	var flap := sin(t * 12.0)
	for side: float in [-1, 1]:
		var bone := "WingNear" if side < 0 else "WingFar"
		var beat := Quaternion(Vector3.UP, side * (0.17 + 0.57 * flap))
		var fan := Quaternion(Vector3.BACK, side * 1.13)
		var index := insect.rig.find_bone(bone)
		# La pose au repos replie les ailes vers l'abdomen. Rapprocher
		# les deux attaches une fois les ailes complètement déployées.
		insect.rig.set_bone_pose_position(index, insect.rig.get_bone_rest(index).origin - Vector3.RIGHT * side * 2.55)
		insect.rig.set_bone_pose_rotation(index, beat * fan)
		insect.turn("PlumeNear" if side < 0 else "PlumeFar", Vector3.RIGHT, side * flap * 0.31)
		var eye := base * Vector3(side * size * 4.6, 0.42, 0.11)
		_fx._stamp(Fx.Form.STAR, eye, 1.09 * power, ROSE if night else GOLD, 0.88 * power)
	_fx._stamp(Fx.Form.HALO, base.origin, 5.7, tint, 0.22 * power)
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
		_fx._stamp(Fx.Form.STAR, point, 0.28 + 0.42 * pow(sin(i - t * 4.4), 2), color, (1.0 - p) * power)


func _cyclone(fox: Companion, player, road_z: float, camera: Camera3D, reduced: bool, power: float) -> Vector2:
	var t: float = 0.0 if reduced else player.epic.age
	var base := BossActor.road_pose(road_z, player.lane_x, player.road_z - road_z, 0.08, camera)
	var radius := 1.25 * Road.LANE_WIDTH
	var zoom := 0.09 * power
	var pose := Basis(Vector3.UP, -0.39 + 0.15 * sin(t * 2.7))
	fox.transform = base * Transform3D(pose.scaled(Vector3.ONE * zoom), Vector3(0, 5.0 + 0.38 * sin(t * 4.6), -1.7))
	fox.turn("EarLeft", Vector3.UP, 0.29 * sin(t * 6.0))
	fox.turn("EarRight", Vector3.UP, 0.26 * sin(t * 6.0 + 1.1))
	var focus := camera.unproject_position(base.origin.lerp(fox.position, 0.45)) / camera.get_viewport().get_visible_rect().size
	_fx._stamp(Fx.Form.RING, base.origin, radius / 0.89, SAND, power, base.basis)
	if reduced:
		return focus
	for i in 4:
		var tip := Vector3.ZERO
		for j in 26:
			var p := j / 25.0
			var angle := t * 6.4 + p * 8.5 + i * TAU * 0.25
			var r := radius * (0.83 + p * 0.49)
			var point := base * Vector3(cos(angle) * r, 0.15 + p * 8.2, sin(angle) * r)
			var tint := SAND if i % 2 else GOLD
			var strength := power * (1.0 - smoothstep(0.56, 1.0, p)) * (0.64 - 0.33 * sin(angle))
			if j > 0:
				_fx._ribbon(tip, point, 0.27 + 0.25 * p, tint, strength * 0.72)
			if j % 2 == 0:
				_fx._stamp(Fx.Form.HALO, point, 1.7, SAND, strength * 0.28)
				var spark := point + Vector3(sin(1.3 * j), cos(j + i + t), 0)
				_fx._stamp(Fx.Form.STAR, spark, 0.39, tint, strength)
			tip = point
	return focus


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

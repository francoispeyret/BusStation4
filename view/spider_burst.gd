extends Node3D
## Projection balistique à partir des marques de la simulation. Les lots sont
## réutilisés et une pose peut être reconstruite après une reprise de partie.

const Model := preload("res://view/spider_model.gd")
const Ground := preload("res://view/spider_ground.gdshader")
const Flame := preload("res://view/spider_fire.gdshader")
const Smoke := preload("res://view/engine_smoke.gdshader")
const Flare := preload("res://view/spider_flare.gdshader")
const COPPER := Color("#ffa12d")
const GOLD := Color("#fff394")

var _fire: MultiMesh
var _sparks: MultiMesh
var _dust: MultiMesh
var _shock := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _flash: MeshInstance3D
var _parts: Array[MeshInstance3D] = []
var _sources: Array[MeshInstance3D] = []


func _ready() -> void:
	var volume := SphereMesh.new()
	volume.radial_segments = 12
	volume.rings = 7
	var flame := ShaderMaterial.new()
	flame.shader = Flame
	_fire = batch(self, "Front de flamme", volume, flame, 36, true)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.vertex_color_use_as_albedo = true
	var spark := SphereMesh.new()
	spark.radial_segments = 5
	spark.rings = 2
	_sparks = batch(self, "Étincelles", spark, hot, 96, false)
	var dust := ShaderMaterial.new()
	dust.shader = Smoke
	dust.set_shader_parameter("tint", Color("#edac67"))
	dust.set_shader_parameter("size_scale", 2.45)
	_dust = batch(self, "Sable soulevé", QuadMesh.new(), dust, 40, true)
	var ring := ShaderMaterial.new()
	ring.shader = Ground
	_shock.mesh = PlaneMesh.new()
	_shock.material_override = ring
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shock)
	_flash = flare(self, "Éclair", Color("#ff7623"))
	_light.light_color = Color("#ff973a")
	_light.omni_attenuation = 0.96
	add_child(_light)
	reset()


func reset() -> void:
	_fire.visible_instance_count = 0
	_sparks.visible_instance_count = 0
	_dust.visible_instance_count = 0
	_shock.hide()
	_flash.hide()
	_light.hide()
	for part in _parts:
		part.hide()


func stomp(pose: Transform3D, age: float, reduced: bool) -> void:
	_sand(pose, age, 0.59, 2.8, 5 if reduced else 12)
	if not reduced:
		_trails(pose, age, 0.32, 13, 0.1)


func cutting(pose: Transform3D, time: float) -> void:
	for i in 12:
		var t := fposmod(time * 4.1 + float(i) / 12.0, 1.0)
		var drift := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
		var velocity := drift * (2.0 + _seed(i) * 5.0) + Vector3.UP * 5.1
		var point := velocity * t * 0.24 - Vector3.UP * t * t * 0.93
		_spark(pose, point, velocity - Vector3.UP * t * 7.75, t, 0.072, 0.78)


func explode(pose: Transform3D, age: float, final: bool, reduced: bool, model: Model) -> void:
	var strength := 1.0 if final else 0.44
	var blast_height := 2.7 if final else 0.67
	var center := pose.translated_local(Vector3.UP * blast_height)
	var t := age if final else age * 1.57
	if t < 0.85:
		var extent := (3.0 + 34.0 * (1.0 - pow(1.0 - t / 0.85, 2.0))) * strength
		_shock.show()
		_shock.transform = pose.translated_local(Vector3.UP * 0.052).scaled_local(Vector3(extent, 1, extent * 0.86) * 0.5)
		_shock.material_override.set_shader_parameter("decal", Vector4(4.0, 0.0, 0.0, 1.0 - smoothstep(0.13, 0.85, t)))
		var light := (1.0 - smoothstep(0.04, 0.82, t)) + 0.35 * sin(PI * smoothstep(0.16, 0.55, t))
		_light.show()
		_light.position = center.origin + Vector3.UP * (0.95 + t * 3.0)
		_light.omni_range = 36.0 * strength
		_light.light_energy = (5.5 if reduced else 12.0) * strength * light
		if not reduced and t < 0.35:
			_flash.show()
			_flash.position = center.origin + pose.basis.z * (1.5 + 6.5 * t) * strength
			_flash.scale = Vector3.ONE * strength * 28.0 * (1.0 - smoothstep(0.035, 0.38, t))
	# Le cœur est déjà visible sur l'image de disparition de la carapace.
	if t < 1.32:
		_fire_front(center, t, strength, reduced)
	_sand(pose, t, 1.24, strength * 13.0, 9 if reduced else 24)
	if not reduced:
		_trails(center, t, strength * 1.28, 64 if final else 30, blast_height)
		if final and age < 1.8:
			_scatter(pose, age, model)


func _fire_front(center: Transform3D, age: float, strength: float, reduced: bool) -> void:
	for i in (12 if reduced else 26):
		var seed := _seed(i * i + 3 * i + 5)
		var outer := i % 3 != 0
		var delay := (0.10 if outer else 0.18) * _seed(i * 13 + 1)
		var life := (age - (0.0 if i == 0 else delay)) / (0.69 + seed * 0.31)
		if life < 0.0 or life >= 1.0 or _fire.visible_instance_count >= _fire.instance_count:
			continue
		var angle := 2.4 * i + seed * 0.87
		var drift := Vector3(cos(angle), 0, sin(angle))
		var reach := 1.6 + (5.8 if outer else 2.9) * (1.0 - pow(1.0 - life, 3.0))
		var rise := 1.3 + 3.2 * seed if outer else 5.6 + 4.8 * seed
		var point := drift * reach + Vector3.UP * (life * rise - (1.4 if outer else 0.0))
		var size := (3.3 + seed * 3.1) * smoothstep(0.0, 0.17, life)
		if i == 0:
			point = Vector3.UP * 5.8 * life
			size = 5.0 + 2.8 * smoothstep(0.0, 0.26, life)
		size *= strength * (1.0 - smoothstep(0.38, 1.0, life))
		if size < 0.01:
			continue
		var turn := Basis(Vector3(0.6, 0.0, 0.8), angle + life * 1.6)
		var shape := Vector3(1.0, 0.84 if outer else 1.19, 1.0)
		var n := _fire.visible_instance_count
		_fire.set_instance_transform(n, center * Transform3D(turn.scaled_local(shape * size), point * strength))
		_fire.set_instance_custom_data(n, Color(life, seed, 0.0, 1.0))
		_fire.visible_instance_count = n + 1


func _sand(pose: Transform3D, age: float, duration: float, radius: float, count: int) -> void:
	var t := age / duration
	if t < 0.0 or t >= 1.0:
		return
	var n := _dust.visible_instance_count
	for i in count:
		if n >= _dust.instance_count:
			break
		var seed := _seed(i + 3)
		var angle := TAU * float(i) / count + seed * 0.14
		var reach := (0.32 + t * (1.42 - t * 0.86)) * radius * (0.80 + 0.30 * seed)
		var center := Vector3(cos(angle) * reach, 0.26 + t * (0.94 + seed) * duration, sin(angle) * reach)
		_dust.set_instance_transform(n, pose.translated_local(center))
		_dust.set_instance_custom_data(n, Color(t, seed, duration * 0.41, 0.75))
		n += 1
	_dust.visible_instance_count = n


func _trails(pose: Transform3D, age: float, power: float, count: int, height: float) -> void:
	for i in count:
		var seed := _seed(i * i + 17 * i + 7)
		var t := age / power - 0.08 * _seed(i * 7)
		var life := t / (0.46 + 0.74 * _seed(i * 7))
		if t < 0.0 or life >= 1.0:
			continue
		var angle := 2.4 * i + _seed(i * i * 5 + 2)
		var speed := Vector3(cos(angle), 0.0, sin(angle)) * (6.0 + 15.0 * seed)
		speed.y = 3.0 + 16.0 * _seed(i * (i + 11) * 3 + 5)
		var point := (speed * t - Vector3.UP * 11.0 * t * t) * power
		if point.y > -height:
			_spark(pose, point, speed - Vector3.UP * 22.0 * t, life, power * 0.095, power * 1.93)


func _spark(pose: Transform3D, point: Vector3, velocity: Vector3, age: float, width: float, length: float) -> void:
	var n := _sparks.visible_instance_count
	if n >= _sparks.instance_count:
		return
	var axis := Basis.looking_at(velocity, Vector3.UP)
	var scale := Vector3(width, width, length) * (1.0 - age * 0.92)
	_sparks.set_instance_transform(n, pose * Transform3D(axis.scaled_local(scale), point))
	_sparks.set_instance_color(n, GOLD.lerp(COPPER, age))
	_sparks.visible_instance_count = n + 1


func prepare(model: Model) -> void:
	# Réutiliser les maillages sans leurs enfants et sans allouer au moment du choc.
	_sources = model.fragments()
	var steel := ShaderMaterial.new()
	steel.shader = Model.STEEL_SHADER
	for source in _sources:
		var part := MeshInstance3D.new()
		part.mesh = source.mesh
		part.material_override = steel
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		add_child(part)
		_parts.append(part)


func _scatter(pose: Transform3D, age: float, model: Model) -> void:
	var frame := model.global_transform.affine_inverse()
	for i in _parts.size():
		var part := _parts[i]
		var start := frame * _sources[i].global_transform
		var pivot := part.get_aabb().get_center()
		var center := start * pivot
		var seed := _seed(i * (i + 9) + 13)
		var v := 5.4 + seed * 8.5
		var gravity := 23.0
		var floor_y := 0.56
		var impact := (v + sqrt(v * v + 2.0 * gravity * maxf(0.0, center.y - floor_y))) / gravity
		var bounce := maxf(0.0, age - impact)
		var drift := Vector3(center.x, 0.0, center.z).normalized().rotated(Vector3.UP, 0.78 * (seed - 0.5))
		center += drift * (age - bounce * 0.75) * (3.0 + _seed(3 * i) * 4.5)
		center.y += v * age - 0.5 * gravity * age * age
		if bounce > 0.0:
			center.y = floor_y + maxf(0, bounce * (v * 0.34 - 0.5 * gravity * bounce))
		var size := 1.0 - smoothstep(1.1 + seed * 0.24, 1.8, age)
		var turn := Basis(Vector3(seed, 0.3, 0.8).normalized(), minf(age, impact + 0.24) * (4.0 + 8.0 * seed))
		var rotation := turn * start.basis.orthonormalized().scaled(Vector3.ONE * size)
		part.transform = pose * Transform3D(rotation, center - rotation * pivot)
		part.show()


static func batch(parent: Node, label: String, geometry: Mesh, paint: Material, count: int, custom: bool) -> MultiMesh:
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = custom
	instances.use_colors = not custom
	instances.mesh = geometry
	instances.instance_count = count
	instances.visible_instance_count = 0
	var group := MultiMeshInstance3D.new()
	group.name = label
	group.multimesh = instances
	group.material_override = paint
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.extra_cull_margin = 12.0
	parent.add_child(group)
	return instances


static func flare(parent: Node3D, label: String, tint: Color) -> MeshInstance3D:
	var glow := MeshInstance3D.new()
	var paint := ShaderMaterial.new()
	paint.shader = Flare
	paint.set_shader_parameter("tint", tint)
	glow.name = label
	glow.mesh = QuadMesh.new()
	glow.material_override = paint
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.hide()
	parent.add_child(glow)
	return glow


static func _seed(id: int) -> float:
	return fposmod(0.6180339887499 * (id + 1), 1.0)

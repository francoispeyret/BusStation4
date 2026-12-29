extends Node3D
## Décor d’horizon unique par vue. Il suit les ondulations lointaines du tracé,
## indépendamment du recyclage des tronçons et de la rotation de caméra.

const Terrain := preload("res://view/biomes/terrain.gd")
const Road := preload("res://arcade/road.gd")
const Steam := preload("res://view/biomes/steam.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const CRATER := 58.0
const LAVA := Color("#ff7327")
static var _cone: Mesh


func _init() -> void:
	name = "Volcan"
	visible = false


func sample(run, water: ShaderMaterial) -> void:
	var z: float = run.road_z
	var lap := Terrain.lap_at(z)
	var presence := 0.0
	if run.biome_for_lap(lap) == "caldera":
		presence = Terrain.terrain_scale(z, lap, "caldera", run)
	if presence <= 0.0:
		if visible:
			hide()
			water.set_shader_parameter("caldera_crater", Vector4.ZERO)
		return
	if get_child_count() == 0:
		if not _cone:
			_cone = _build()
		var cone := MeshInstance3D.new()
		cone.mesh = _cone
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cone)
		var plume := Steam.new(Steam.Kind.CRATER)
		plume.position.y = CRATER
		add_child(plume)
	show()
	position = Vector3(Road.road_x(z) * 0.27 - 112.0, -196.0 * (1.0 - presence) - 13.0, -482.0)
	water.set_shader_parameter("caldera_crater", Vector4(position.x, CRATER + position.y, position.z, presence))


static func _build() -> Mesh:
	var paint := Paint.new()
	var lower := PackedVector3Array()
	var last := Vector3.ZERO
	for i in 12:
		var t := float(i) / 11.0
		var radius := 25.0 + 39.0 * t + 85.0 * t * t
		var y := CRATER * (1.0 - t) - 25.0 * t * t
		var rim := Paint.ring(Vector3.UP * y, Vector2.ONE * radius, 36)
		for j in rim.size():
			var ridge := 0.077 * sin(1.48 * j) + 0.044 * cos(4.79 * j)
			rim[j] *= Vector3(1.0 + ridge, 1.0, 1.0 + ridge)
		if i == 0:
			paint.bands(rim, Paint.ring(Vector3.UP * (y + 0.4), Vector2.ONE * 22, 36), LAVA)
		else:
			paint.bands(rim, lower, Color("#48467a").lerp(Color("#75537c"), 1.0 - t))
		var flow := rim[7].lerp(rim[8], 0.49 + 0.47 * sin(i * 1.33))
		flow.z += 0.55
		if i > 0 and i < 10:
			paint.tube(last, flow, 1.04, 1.18, LAVA)
		lower = rim
		last = flow
	# Sous la ligne d’horizon, prolonger le pied au-delà de la courbure
	# maximale des dernières rangées visibles, même en panoramique.
	for level in 4:
		var foot := Paint.ring(Vector3.DOWN * (46.0 + 51.0 * level), Vector2.ONE * (217.0 + 36.0 * level), 36)
		for j in foot.size():
			foot[j].y += 8.0 * sin(j * 1.65 + level)
		paint.bands(foot, lower, Color("#474879").darkened(level * 0.06))
		lower = foot
	var result := paint.mesh()
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://view/biomes/volcano.gdshader")
	result.surface_set_material(0, rock)
	return result

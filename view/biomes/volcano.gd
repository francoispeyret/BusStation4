extends Node3D
## Un massif d’horizon par vue, indépendant du recyclage des tronçons.

const Terrain := preload("res://view/biomes/terrain.gd")
const Steam := preload("res://view/biomes/steam.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const CRATER := 76.0
const SECTORS := 44
const DEPTH := 460.0
const LAVA := Color("#ff7327")
static var _cone: Mesh
var _presence := 0.0
var _parallax := 0.0


func _init() -> void:
	name = "Volcan"
	visible = false


func sample(run, water: ShaderMaterial, camera: Camera3D) -> void:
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
		plume.position.y = CRATER - 15.0
		add_child(plume)
	show()
	_presence = presence
	_parallax = 0.032 * sin(z * 0.006)
	frame(water, camera)


func frame(water: ShaderMaterial, camera: Camera3D) -> void:
	if not visible or not camera.is_inside_tree():
		return
	# La caméra a déjà cadré le bus ou la rencontre. Garder la parallaxe
	# des virages dans le tiers gauche, quelle que soit la largeur de la vue.
	var basis_view := camera.get_camera_transform().basis
	var u := clampf(0.213 + _parallax + 0.104 * basis_view.z.x, 0.135, 0.30)
	var size := camera.get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var summit := camera.project_position(size * Vector2(u, 0.071), DEPTH)
	# Pendant le panoramique, redescendre le pied du massif à l’horizon
	# dans le plan de la caméra afin de conserver l’abscisse du cratère.
	var drop := maxf(0.0, summit.y - CRATER) / maxf(0.1, basis_view.y.y)
	summit -= basis_view.y * (drop + 234.0 * (1.0 - _presence))
	global_position = summit - Vector3.UP * CRATER
	var eye := camera.global_position - summit
	rotation.y = atan2(eye.x, eye.z)
	water.set_shader_parameter("caldera_crater", Vector4(summit.x, summit.y, summit.z, _presence))


# Les nervures suivent les mêmes secteurs sur toute la pente. La lèvre
# éventrée et les contreforts ont chacun leur propre profil de hauteur.
static func _slope(row: int) -> PackedVector3Array:
	var t := row / 9.0
	var radius := 27.0 + 29.0 * t + 125.0 * t * t
	var ring := PackedVector3Array()
	for j in SECTORS:
		var a := TAU * j / SECTORS
		var rib := 0.53 * sin(7.0 * a) + 0.47 * cos(17.0 * a)
		var fault := sin(31.3 * j + 2.71 * row + 0.63 * j * row)
		var rim := 7.0 * cos(2.0 * a + 0.45) + 6.0 * sin(5.0 * a) + 7.0 * rib + 4.0 * cos(a)
		var spur := maxf(0.0, sin(3.0 * a + 1.6) + 0.6 * cos(8.0 * a)) * 15.0
		var shoulder := sin(PI * t) * (spur + 17.0 * rib + 4.0 * fault)
		var y := CRATER - 127.0 * t + rim * (1.0 - t) + shoulder + 3.2 * fault
		var r := radius * (1.0 + 0.18 * rib + 0.10 * cos(3.0 * a) + 0.055 * fault)
		# Une aiguille excentrée rompt la pente de l’épaulement droit.
		if j == 2 and row == 5:
			y += 39.0
		elif j == 1 and row == 6:
			y += 29.0
		var angle := a + 0.041 * sin(j * 7.7 + 1.63 * row) + 0.17 * t
		ring.append(Vector3(r * cos(angle) - 22.0 * t, y, r * sin(angle)))
	return ring


static func _build() -> Mesh:
	var paint := Paint.new()
	var upper := _slope(0)
	var throat := Paint.ring(Vector3.UP * (CRATER - 14.0), Vector2(17, 15), SECTORS)
	paint.bands(throat, upper, LAVA)
	paint.cap(throat, Vector3.UP * (CRATER - 16.0), LAVA, true)
	for row in range(1, 10):
		var lower := _slope(row)
		for j in SECTORS:
			var k := (j + 1) % SECTORS
			var ridge := clampf(0.45 + (lower[j].y - lower[k].y) * 0.027, 0.0, 1.0)
			var basalt := Color("#272446").lerp(Color("#815575"), ridge)
			var hot := Color("#ad4450") if row == 1 and j % 3 != 0 else basalt
			paint.face(lower[j], lower[k], upper[k], basalt)
			paint.face(lower[j], upper[k], upper[j], hot)
		# Chaque tronçon de lave emprunte une arête de la triangulation,
		# y compris la bifurcation sous la corniche centrale.
		if row <= 7:
			_flow(paint, upper[11], lower[11], row, 2.45)
		if row >= 2 and row <= 6:
			_flow(paint, upper[maxi(9, 13 - row)], lower[maxi(9, 12 - row)], row, 1.80)
		if row <= 6:
			_flow(paint, upper[15 if row <= 3 else 14], lower[15 if row < 3 else 14], row, 1.69)
		if row <= 3:
			_flow(paint, upper[6], lower[6], row, 1.24)
		upper = lower
	# Fermer le pied sous la courbure des dernières rangées de terrain.
	for level in 4:
		var foot := Paint.ring(Vector3.DOWN * (85.0 + 57.0 * level), Vector2.ONE * (265.0 + 31.0 * level), SECTORS, 0.17)
		paint.bands(foot, upper, Color("#39385e").darkened(level * 0.06))
		upper = foot
	var result := paint.mesh()
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://view/biomes/volcano.gdshader")
	result.surface_set_material(0, rock)
	return result


static func _flow(paint: Paint, start: Vector3, end: Vector3, row: int, width: float) -> void:
	var radius := width * (1.0 - 0.121 * row)
	paint.tube(start, end, radius + 0.121 * width, radius, LAVA.lerp(Color("#ff4518"), row * 0.13))

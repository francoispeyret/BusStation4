extends Node3D
## Le boulevard garde ses halos au loin. Seuls les objets proches ont besoin de sources 3D.

const City := preload("res://view/biomes/city_layout.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const MAX_LIGHTS := 5
const REACH := 58.0
const BOULEVARD_FADE := Vector2(75.0, 130.0)
const REAR_MARGIN := 14.0
# Deux longueurs d'îlot autour de la caméra recoupent au plus trois tronçons.
# Chacun porte au plus 6 lampadaires et 10 vitrines sur le boulevard.
const MAX_REFLECTIONS := 3 * (6 + 10)
enum Kind { STREET, LANTERN, PORCH, BRIDGE, FOUNTAIN, METRO, SHOP_LEFT, SHOP_RIGHT }
const COLORS := [Color("#98c9ef"), Color("#ffca85"), Color("#ffd7a3"), Color("#e6eddc"), Color("#a3e6dc"), Color("#c7eed3"), Color("#ff993f"), Color("#ff993f")]
const RANGES := [13.0, 10.0, 10.0, 23.0, 9.0, 9.0, 11.5, 11.5]
const ENERGY := [2.3, 3.2, 3.8, 7.8, 2.2, 2.7, 3.8, 3.8]
# XYZ en coordonnées locales du modèle et type de photométrie.
const MOUNTS := {
	"cityStreetLamp": Vector4(1.11, 4.93, 0.0, Kind.STREET),
	"villageLamp": Vector4(0.0, 3.43, 0.0, Kind.LANTERN),
	"villageMarket": Vector4(0.0, 2.57, 0.0, Kind.PORCH),
	"villageChurch": Vector4(1.52, 2.63, 7.65, Kind.PORCH),
	"villageBarn": Vector4(2.34, 2.62, 3.88, Kind.PORCH),
	"lifeguard_station": Vector4(0.36, 2.92, 0.88, Kind.PORCH),
	"market_kiosk": Vector4(0.0, 1.94, 0.76, Kind.PORCH),
	"snowChalet0": Vector4(1.48, 1.67, 2.70, Kind.PORCH),
	"snowChalet1": Vector4(-1.48, 1.67, 2.70, Kind.PORCH),
	"snowChalet2": Vector4(1.48, 1.67, 2.70, Kind.PORCH),
	"bridgePortal0": Vector4(0.0, 10.12, 0.0, Kind.BRIDGE),
	"metroEntrance0": Vector4(0.0, 2.69, -1.05, Kind.METRO),
	"cityFountain": Vector4(0.0, 0.90, 0.0, Kind.FOUNTAIN),
}

var reflections := PackedVector4Array()
var reflection_count := 0
var _lights: Array[OmniLight3D] = []
var _nearest := PackedVector4Array()
var _distances := PackedFloat32Array()

func _ready() -> void:
	reflections.resize(MAX_REFLECTIONS)
	_nearest.resize(MAX_LIGHTS + 1)
	_distances.resize(MAX_LIGHTS + 1)
	for i in MAX_LIGHTS:
		var lamp := OmniLight3D.new()
		lamp.light_specular = 0.18
		lamp.omni_attenuation = 0.82
		lamp.hide()
		add_child(lamp)
		_lights.append(lamp)

func _project(point: Vector3, kind: int, eye: Vector3, level: float) -> void:
	# Les lampadaires des avenues parallèles n'éclairent pas le boulevard.
	if absf(point.x) >= City.AVENUES.front() or reflection_count >= MAX_REFLECTIONS:
		return
	var depth := eye.z - point.z
	if depth <= -REAR_MARGIN or depth >= BOULEVARD_FADE.y:
		return
	var gain := level * smoothstep(-REAR_MARGIN, -6.0, depth)
	gain *= 1.0 - smoothstep(BOULEVARD_FADE.x, BOULEVARD_FADE.y, depth)
	# Hauteur au-dessus de la chaussée avant courbure. Son signe indique le côté
	# de la boutique, celui du gain distingue les lampadaires des vitrines.
	var height := -point.y if kind == Kind.SHOP_LEFT else point.y
	reflections[reflection_count] = Vector4(point.x, height, point.z, -gain if kind == Kind.STREET else gain)
	reflection_count += 1

func sample(sections: Dictionary, camera: Camera3D, level: float, detail: int) -> void:
	reflection_count = 0
	if level <= 0.001:
		hide()
		return
	show()
	var limit := mini(MAX_LIGHTS, 2 + detail)
	var eye := camera.global_position
	var focus := eye - 12.0 * camera.global_basis.z
	_distances.fill(REACH * REACH)
	for index: int in sections:
		var section = sections[index]
		var origin: Vector3 = section.global_position
		var nearby: bool = absf(origin.z - focus.z - section.CHUNK * 0.5) <= REACH + section.CHUNK * 0.5
		if not nearby and origin.z < eye.z - BOULEVARD_FADE.y:
			continue
		for mount: Vector4 in section.population.light_mounts:
			var point := Vector3(mount.x, mount.y, mount.z) + origin
			var kind := int(mount.w)
			if kind == Kind.STREET or kind >= Kind.SHOP_LEFT:
				_project(point, kind, eye, level)
			if not nearby:
				continue
			var distance := point.distance_squared_to(focus)
			# Favoriser les commerces côté embarquement, puis ceux d'en face.
			if kind == Kind.SHOP_RIGHT:
				distance *= 0.115
			elif kind == Kind.SHOP_LEFT:
				distance *= 0.37
			if distance >= _distances[limit]:
				continue
			var at := limit
			while at > 0 and distance < _distances[at - 1]:
				_distances[at] = _distances[at - 1]
				_nearest[at] = _nearest[at - 1]
				at -= 1
			_distances[at] = distance
			_nearest[at] = Vector4(point.x, point.y, point.z, mount.w)
	# Le premier luminaire hors budget donne la distance d'extinction des derniers retenus.
	var cutoff := sqrt(_distances[limit])
	for i in _lights.size():
		var lamp := _lights[i]
		var gain := level * (1.0 - smoothstep(maxf(0.0, cutoff - 6.0), cutoff, sqrt(_distances[i])))
		lamp.visible = i < limit and gain > 0.001
		if lamp.visible:
			var mount := _nearest[i]
			var point := Vector3(mount.x, mount.y, mount.z)
			point.y += Terrain.ground_bend(point, camera)
			lamp.global_position = point
			var kind := int(mount.w)
			lamp.light_color = COLORS[kind]
			lamp.omni_range = RANGES[kind]
			lamp.light_energy = ENERGY[kind] * gain

extends RefCounted
## Les arcs de la voûte partagent leur coupe aux limites des tronçons.
## Le miroir et les lampes suivent les mêmes positions que leurs sources.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const Lights := preload("res://view/roadside_lights.gd")
const ARC := [Vector2(-87, -5), Vector2(-81, 11), Vector2(-72, 22), Vector2(-62, 33),
	Vector2(-43, 40), Vector2(-25, 38), Vector2(-11, 34), Vector2(1, 36),
	Vector2(15, 32), Vector2(24, 25), Vector2(30, 13), Vector2(35, -5)]
const SHALE := [Color("#1a254c"), Color("#27355e"), Color("#323362"), Color("#452d66"),
	Color("#302752"), Color("#342760"), Color("#503270"), Color("#292345")]
const AMETHYST := Color("#ac60fa")
const CYAN := Color("#47d9fe")
const WATER_Y := -0.78
const MAX_SOURCES := 24

static var _rock: ShaderMaterial
static var _crystal: ShaderMaterial
static var _bead: ShaderMaterial


class Gallery extends Node3D:
	# La quatrième valeur désigne le type de reflet sur le bassin.
	var lights := PackedVector4Array()
	var drops := PackedVector4Array()
	var wing := Vector3.ZERO

	func add_light(p: Vector3, kind: float) -> void:
		lights.append(Vector4(p.x, p.y, p.z, kind))


static func rock_material() -> ShaderMaterial:
	if not _rock:
		_rock = ShaderMaterial.new()
		_rock.shader = preload("res://view/biomes/geode.gdshader")
		_rock.set_shader_parameter("oil_brush", preload("res://view/biomes/oil_strokes.png"))
		_crystal = _rock.duplicate()
		_crystal.set_shader_parameter("kind", 1)
		_bead = _rock.duplicate()
		_bead.set_shader_parameter("kind", 2)
	return _rock


static func populate(plot, center := INF) -> void:
	var gallery := Gallery.new()
	gallery.name = "Géode"
	plot.add_child(gallery)
	var shell := Paint.new()
	var prisms := Paint.new()
	var lanterns := Paint.new()
	var drops := Paint.new()
	var near := PackedVector3Array()
	var first: float = plot.start
	var last: float = plot.start + plot.CHUNK
	var transition: Terrain.Transition = plot.grid.transition
	if transition:
		if transition.before == "geode":
			last = minf(last, transition.marker)
		else:
			first = maxf(first, transition.marker)
	var z := first
	while z < last:
		if plot.budget_spent():
			await plot.placement_resumed
		var to := minf(last, 6.0 * (floorf(z / 6.0) + 1.0))
		if near.is_empty():
			near = _slice(plot, z)
		var far := _slice(plot, to)
		var row := floori(z / 6.0)
		for j in ARC.size() - 1:
			var stone: Color = SHALE[posmod(j + row, SHALE.size())]
			shell.quad(near[j], far[j], far[j + 1], near[j + 1], stone)
		if transition and z == transition.marker:
			plot.Landforms.append_arch(plot.relief, near)
		elif transition and to == transition.marker:
			_portal(shell, far)
		if absf(to - z - 6.0) < 0.0001:
			_features(plot, gallery, shell, prisms, lanterns, drops, row, near, center)
		near = far
		z = to
	if center >= first and center < last:
		# La gerbe principale est derrière la membrane déployée. Elle ne
		# traverse ni la pointe de l’aile à gauche ni la tête en contrebas.
		var hook := Vector3(Road.road_x(center) - 32.0 - plot.road_expansion, 24.0, plot.start - center)
		gallery.wing = hook + Vector3(-12.0, -8.0, 5.0)
		var root := hook + Vector3(-30.0, WATER_Y - hook.y - 1.0, -6.0)
		_cluster(prisms, gallery, root, 28.0, true, 0.39)
	_commit(gallery, shell, "Voûte", rock_material())
	_commit(gallery, prisms, "Quartz", _crystal)
	_commit(gallery, drops, "Perles", _bead)
	_commit(gallery, lanterns, "Lanternes", null)


static func _commit(gallery: Gallery, shape: Paint, label: String, paint: ShaderMaterial) -> void:
	var mesh := shape.mesh()
	if not mesh or mesh.get_surface_count() == 0:
		return
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	if paint:
		piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds := mesh.get_aabb()
	if label == "Perles":
		bounds = bounds.expand(Vector3(bounds.position.x, WATER_Y, bounds.position.z))
	piece.custom_aabb = Terrain.bent_bounds(bounds)
	gallery.add_child(piece)


static func _slice(plot, z: float) -> PackedVector3Array:
	var axis := Road.road_x(z)
	var rim := PackedVector3Array()
	var portal := 1.0
	# La borne d’entrée et celle de sortie doivent avoir le même profil.
	if plot.grid.transition:
		portal = plot.grid.transition.relief(z)
	for j in ARC.size():
		var p: Vector2 = ARC[j]
		var side := signf(p.x)
		var rough := 2.4 * sin(0.184 * z + 2.67 * j) + 1.4 * cos(0.43 * z - 1.5 * j)
		var x := p.x + 0.76 * rough + 1.82 * cos(z * 0.042)
		var y := p.y + rough + 1.8 * cos(z * 0.079 + j * 0.72)
		# L’entrée se resserre autour des voies, en laissant les sauts libres.
		x *= lerpf(0.53 if side < 0 else 0.79, 1.0, portal)
		y *= lerpf(0.86, 1.0, portal)
		rim.append(Vector3(axis + x + side * plot.road_expansion, y, plot.start - z))
	return rim


static func _portal(shell: Paint, rim: PackedVector3Array) -> void:
	var pivot := rim[7] - Vector3.UP * rim[7].y
	var outer := PackedVector3Array()
	for p in rim:
		outer.append(pivot + (p - pivot) * 1.64)
	for j in rim.size() - 1:
		shell.quad(rim[j], outer[j], outer[j + 1], rim[j + 1], SHALE[j % 5])


static func _features(plot, gallery: Gallery, shell: Paint, prisms: Paint, lamps: Paint, drops: Paint,
		row: int, rim: PackedVector3Array, center: float) -> void:
	var z := 6.0 * row
	var axis := Road.road_x(z)
	var seed: float = plot.Grid.sample(3, row, 692)
	var expansion: float = plot.road_expansion
	var under_bat := absf(z - center) < 40.0
	var gate: bool = plot.run.route.toll_clearway_at(z)
	var entrance: bool = plot.grid.transition != null and absf(z - plot.grid.transition.marker) < Terrain.TRANSITION
	var local_z: float = plot.start - z
	if row % 3 == 1 and not gate:
		var bulb := Vector3(axis - plot.ROAD - 1.15 - expansion, 0.0, local_z)
		bulb.y = plot.grid.height(bulb.x, z)
		_lamp(plot, gallery, lamps, bulb)
	if entrance:
		return
	if row % 3 == 0:
		var shore := Vector3(axis + 18.8 + expansion + 1.7 * seed, 0.0, local_z)
		if not gate and not Road.is_stop_clearway(z):
			_cluster(prisms, gallery, shore - Vector3.UP, 6.0 + 8.5 * seed, row % 12 == 0, seed)
			shell.stone(shore - 0.55 * Vector3.UP, Vector3(10, 2.4, 9), SHALE[1], seed)
	if row % 4 == 1:
		var bank := Vector3(axis - 66.0 - 4.0 * seed - expansion, -2.0, local_z)
		if not under_bat:
			_cluster(prisms, gallery, bank, 12.0 + 13.0 * seed, row % 12 == 1, seed)
		shell.stone(bank, Vector3(19, 4.0, 24), SHALE[2], seed)
	# Une aiguille reste solidaire d’un sommet commun à deux arcs.
	var index := 6 + row % 3
	if not under_bat and row % 2 == 0:
		index = 5
	var root := rim[index] + Vector3.UP
	var tip := root - Vector3.UP * (3.4 + seed * 5.3)
	shell.tube(root, tip, 1.73 + seed * 1.6, 0.11, SHALE[4], 5)
	if seed > 0.42:
		var twin := root + Vector3(-2.2, 0.6, 0.93)
		shell.tube(twin, twin - Vector3.UP * (2.31 + seed * 3.06), 1.15, 0.09, SHALE[6], 5)
	if index == 5 and not gate and plot.grid.is_wet("geode", tip.x, z):
		# Une même phase pilote la perle et le cercle sous son point de chute.
		# Le canal entier de la première UV identifie la phase de cette goutte.
		var age := roundf(fposmod(z * 0.0382, 1.0) * 255.0) / 255.0
		_drop(drops, tip, age)
		gallery.drops.append(Vector4(tip.x, tip.y, tip.z, age))


static func _lamp(plot, gallery: Gallery, paint: Paint, foot: Vector3) -> void:
	const BRASS := Color("#965a44")
	var bulb := foot + 0.95 * Vector3.UP
	paint.tube(foot - Vector3.UP * 0.12, foot + Vector3.UP * 0.33, 0.48, 0.35, SHALE[2], 6)
	paint.tube(foot + Vector3.UP * 0.32, bulb - Vector3.UP * 0.31, 0.17, 0.11, BRASS)
	paint.lamp_box(bulb, Vector3(0.39, 0.59, 0.39), Color("#ffba58"))
	for h: float in [-0.32, 0.32]:
		var cap := bulb + Vector3.UP * h
		paint.tube(cap, cap + Vector3.UP * 0.07, 0.34, 0.26, BRASS, 6)
	for i in 4:
		var corner := bulb + Vector3(0.21, 0, 0.21).rotated(Vector3.UP, PI * 0.5 * i)
		paint.tube(corner - Vector3.UP * 0.32, corner + Vector3.UP * 0.32, 0.027, 0.027, BRASS, 4)
	plot.light_mounts.append(Vector4(bulb.x, bulb.y, bulb.z, Lights.Kind.LANTERN))
	gallery.add_light(bulb, 0.0)


static func _cluster(paint: Paint, gallery: Gallery, root: Vector3, height: float, blue: bool, seed: float) -> void:
	for i in 8:
		var angle := seed * TAU + 2.39996 * i
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var size := height * (1.0 - i * 0.10) * (1.0 if i == 0 else 0.90 + 0.16 * sin(4.0 * angle))
		var foot := root + radial * i * 0.025 * height
		var top := foot + size * (Vector3.UP + radial * (0.13 + i * 0.066))
		var cold := blue if i < 2 else i % 3 == 2
		var tint := CYAN if cold else AMETHYST
		var radius := size * (0.106 + 0.051 * seed)
		var base := Paint.ring(foot, Vector2.ONE * radius, 6, angle)
		var edge := Paint.ring(top, Vector2.ONE * radius * 0.89, 6, angle)
		var tip := top + Vector3.UP * radius * 0.36
		var face := Paint.ring(tip, Vector2.ONE * radius * 0.69, 6, angle)
		for j in 6:
			# Terminaison plane taillée en biais sur l’axe du cristal.
			face[j].y -= radial.dot(face[j] - tip) * (0.13 + i * 0.052)
			edge[j].y -= radial.dot(edge[j] - top) * (0.13 + i * 0.052)
		for j in 6:
			var k := (j + 1) % 6
			var key := tint.darkened(0.23 * absf(sin(angle + j)))
			paint.quad(base[j], base[k], edge[k], edge[j], key)
		paint.bands(edge, face, tint.lightened(0.47))
		paint.cap(face, tip, tint.lightened(0.38), true)
		if i == 0:
			gallery.add_light(foot.lerp(top, 0.62), 1.0 if cold else 2.0)


static func _drop(paint: Paint, tip: Vector3, phase: float) -> void:
	var rim := Paint.ring(tip - Vector3.UP * 0.16, Vector2.ONE * 0.15, 5)
	paint.signal_channel = roundi(phase * 255.0)
	paint.cap(rim, tip, Color.WHITE, true)
	paint.cap(rim, tip - Vector3.UP * 0.43, Color.WHITE, false)


## Les coordonnées du miroir restent dans le repère du bus. Les points des
## deux rives se projettent dans l’eau du tronçon voisin sans dédoublement.
static func publish(chunks: Dictionary, paint: ShaderMaterial, interior: float) -> void:
	paint.set_shader_parameter(&"geode_interior", interior)
	if interior <= 0.0:
		return
	var sources := PackedVector4Array()
	var drops := PackedVector4Array()
	for section in chunks.values():
		var origin: Vector3 = section.position
		if origin.z < -145.0 or origin.z > 130.0:
			continue
		var gallery := section.population.get_node_or_null("Géode") as Gallery
		if not gallery:
			continue
		for source: Vector4 in gallery.lights:
			var spot := Vector3(source.x, source.y, source.z) + origin
			if spot.z > -145.0 and spot.z < 65.0 and sources.size() < MAX_SOURCES:
				sources.append(Vector4(spot.x, spot.y, spot.z, source.w))
		if gallery.wing != Vector3.ZERO and sources.size() < MAX_SOURCES:
			var spot := gallery.wing + origin
			sources.append(Vector4(spot.x, spot.y, spot.z, 3.0))
		for drop: Vector4 in gallery.drops:
			var point := Vector3(drop.x, drop.y, drop.z) + origin
			if point.z > -48.0 and point.z < 48.0 and drops.size() < 8:
				drops.append(Vector4(point.x, point.y, point.z, drop.w))
	paint.set_shader_parameter(&"geode_count", sources.size())
	paint.set_shader_parameter(&"geode_drips", drops.size())
	sources.resize(MAX_SOURCES)
	drops.resize(8)
	paint.set_shader_parameter(&"geode_lights", sources)
	paint.set_shader_parameter(&"geode_drops", drops)

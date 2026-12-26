extends RefCounted
## Style de L’Alpin. Les composantes x, y et z désignent la peinture, les roues et les flancs.

const MODELS := preload("res://view/arcade_meshes.res")
const PARTS := preload("res://view/alpin_parts.res")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const RIMS := preload("res://assets/alpin-wheels.png")
const VINYLS := preload("res://assets/alpin-stickers.png")
# Rugosité, métal, intensité de la réflexion spéculaire.
const FINISHES := {
	"Émail": Vector3(0.61, 0.02, 0.32),
	"Laqué": Vector3(0.22, 0.08, 0.62),
	"Satiné": Vector3(0.48, 0.05, 0.46),
	"Mat": Vector3(0.95, 0.0, 0.16),
	"Métallisé": Vector3(0.34, 0.51, 0.69),
}
const PAINTS := [
	{"name": "Rouge Alpin", "color": Color("#f42f32"), "finish": "Émail"},
	{"name": "Clémentine", "color": Color("#ff7825"), "finish": "Émail"},
	{"name": "Bouton d’or", "color": Color("#ffbf12"), "finish": "Émail"},
	{"name": "Prairie", "color": Color("#70b93c"), "finish": "Émail"},
	{"name": "Lac d’Annecy", "color": Color("#01babc"), "finish": "Émail"},
	{"name": "Bleu glacier", "color": Color("#2184e3"), "finish": "Émail"},
	{"name": "Framboise", "color": Color("#de1557"), "finish": "Laqué"},
	{"name": "Griotte", "color": Color("#961432"), "finish": "Laqué"},
	{"name": "Aubergine", "color": Color("#692978"), "finish": "Laqué"},
	{"name": "Gentiane", "color": Color("#3945c4"), "finish": "Laqué"},
	{"name": "Sapin", "color": Color("#097353"), "finish": "Laqué"},
	{"name": "Réglisse", "color": Color("#222334"), "finish": "Laqué"},
	{"name": "Sorbet pêche", "color": Color("#ff9981"), "finish": "Satiné"},
	{"name": "Dragée", "color": Color("#ffafd3"), "finish": "Satiné"},
	{"name": "Lavande", "color": Color("#b899ed"), "finish": "Satiné"},
	{"name": "Ciel", "color": Color("#8ad8fa"), "finish": "Satiné"},
	{"name": "Menthe", "color": Color("#78e2bb"), "finish": "Satiné"},
	{"name": "Vanille", "color": Color("#ffe395"), "finish": "Satiné"},
	{"name": "Terre cuite", "color": Color("#c66547"), "finish": "Mat"},
	{"name": "Cacao", "color": Color("#78463e"), "finish": "Mat"},
	{"name": "Sable", "color": Color("#daab72"), "finish": "Mat"},
	{"name": "Lichen", "color": Color("#9b9e57"), "finish": "Mat"},
	{"name": "Pin cembro", "color": Color("#456b64"), "finish": "Mat"},
	{"name": "Ardoise", "color": Color("#566584"), "finish": "Mat"},
	{"name": "Cuivre", "color": Color("#da754c"), "finish": "Métallisé"},
	{"name": "Champagne", "color": Color("#e8bf72"), "finish": "Métallisé"},
	{"name": "Opale", "color": Color("#50b4b1"), "finish": "Métallisé"},
	{"name": "Saphir", "color": Color("#2461a4"), "finish": "Métallisé"},
	{"name": "Titane", "color": Color("#838c9c"), "finish": "Métallisé"},
	{"name": "Neige", "color": Color("#fcfbf2"), "finish": "Métallisé"},
]
const WHEELS := [
	"Alpin", "Grand hôtel", "Rallye", "Étoile", "Turbine",
	"Raid", "Marguerite", "Glacier", "Soleil", "Damier",
]
const STICKERS := [
	"Cimes", "Grand large", "Épicéas", "Lac de lune", "Bolide",
	"Édelweiss", "Montgolfière", "Aurore", "Carpes", "Arc-en-ciel",
]


static func mesh(key: String, style: Vector3i) -> Mesh:
	if style.y > 0 and key.begins_with("alpin-wheel-"):
		var side := "L" if key.right(1).to_int() < 2 else "R"
		return _piece("Wheel%d%s" % [style.y, side])
	var source := MODELS.get_item_mesh(MODELS.find_item_by_name(key))
	if key != "alpin" or (style.x == 0 and style.z == 0):
		return source
	# Réutiliser les coups de pinceau des pièces fixes. Seul l’assemblage du joueur
	# reçoit la nouvelle laque, la flotte et les autres pilotes gardent leurs matériaux.
	var body := ArrayMesh.new()
	body.resource_name = key
	_layer(body, "Trim")
	_layer(body, "Red" if style.x == 0 else "Base")
	if style.x > 0:
		var paint := body.surface_get_material(1).duplicate() as StandardMaterial3D
		var finish: Vector3 = FINISHES[PAINTS[style.x].finish]
		paint.albedo_color = PAINTS[style.x].color
		paint.roughness = finish.x
		paint.metallic = finish.y
		paint.metallic_specular = finish.z
		body.surface_set_material(1, paint)
	_layer(body, "Vinyl%d" % style.z)
	# Vitrages et feux d’origine, après la tôle que les trois couches remplacent.
	for i in range(1, source.get_surface_count()):
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(i))
		body.surface_set_material(body.get_surface_count() - 1, source.surface_get_material(i))
	return body


static func _piece(key: String) -> Mesh:
	return PARTS.get_item_mesh(PARTS.find_item_by_name(key))


static func _layer(body: ArrayMesh, key: String) -> void:
	var piece := PaintedMesh.standard(_piece(key))
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.surface_get_arrays(0))
	body.surface_set_material(body.get_surface_count() - 1, piece.surface_get_material(0))


static func thumbnail(category: int, index: int) -> Texture2D:
	var texture := AtlasTexture.new()
	texture.atlas = RIMS if category == 1 else VINYLS
	var tile := texture.atlas.get_size() / Vector2(5, 2)
	texture.region = Rect2(Vector2(index % 5, floori(index / 5.0)) * tile, tile)
	texture.filter_clip = true
	return texture

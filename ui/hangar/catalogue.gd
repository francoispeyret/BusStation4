extends RefCounted
## Chaque ligne des atlas suit l’ordre des véhicules dans la bibliothèque de la flotte.
const Paints := preload("res://view/coach_paints.gd")
const Wheels := preload("res://view/wheel_names.gd")
const Stickers := preload("res://view/sticker_names.gd")
const ALPIN_RIMS := preload("res://assets/alpin-wheels.png")
const ALPIN_VINYLS := preload("res://assets/alpin-stickers.png")
const RIMS := preload("res://assets/fleet-wheels.png")
const VINYLS := preload("res://assets/fleet-stickers.png")
const ALPIN_WHEELS := [
	"Alpin", "Grand hôtel", "Rallye", "Étoile", "Turbine",
	"Raid", "Marguerite", "Glacier", "Soleil", "Damier",
]
const ALPIN_STICKERS := [
	"Cimes", "Grand large", "Épicéas", "Lac de lune", "Bolide",
	"Édelweiss", "Montgolfière", "Aurore", "Carpes", "Arc-en-ciel",
]


static func options(id: String, category: int) -> Array:
	if category == 1:
		return ALPIN_WHEELS if id == "alpin" else Wheels.NAMES[id]
	if category == 2:
		return ALPIN_STICKERS if id == "alpin" else Stickers.NAMES[id]
	var swatches := []
	for i in Paints.TINTS[id].size():
		swatches.append(Paints.paint(id, i))
	return swatches


static func preview(id: String, category: int, index: int) -> Texture2D:
	var texture := AtlasTexture.new()
	if id == "alpin":
		texture.atlas = ALPIN_RIMS if category == 1 else ALPIN_VINYLS
		var tile := texture.atlas.get_size() / Vector2(5, 2)
		texture.region = Rect2(Vector2(index % 5, floori(index / 5.0)) * tile, tile)
	else:
		texture.atlas = RIMS if category == 1 else VINYLS
		var ids := Wheels.NAMES.keys() if category == 1 else Stickers.NAMES.keys()
		var tile := texture.atlas.get_size() / Vector2(10, ids.size())
		texture.region = Rect2(Vector2(index, ids.find(id)) * tile, tile)
	texture.filter_clip = true
	return texture

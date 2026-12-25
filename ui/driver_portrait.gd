extends Control
## Les indices de la planche correspondent aux avatars enregistrés dans player.json.

const Pixel := preload("res://ui/pixel.gd")
const SHEET := preload("res://assets/profiles/drivers.png")
const COLUMNS := 4
const NAMES := [
	"Conductrice à la casquette turquoise", "Conducteur à moustache", "Fille aux tresses rousses", "Dragon vert",
	"Conductrice aux lunettes rouges", "Conducteur à la casquette rouge", "Garçon à la casquette jaune", "Renard",
	"Conductrice au foulard jaune", "Conducteur à barbe blanche", "Fille au nœud papillon", "Monstre violet",
]

var portrait: AtlasTexture:
	set(value):
		portrait = value
		queue_redraw()


static func texture(index: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = SHEET
	var side := SHEET.get_width() / COLUMNS
	var origin := Vector2(index % COLUMNS, floori(float(index) / COLUMNS)) * side
	# Écarter les pixels voisins quand le portrait devient une petite icône.
	tile.region = Rect2(origin, Vector2.ONE * side).grow(-2)
	tile.filter_clip = true
	return tile


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	if portrait == null:
		return
	draw_style_box(Pixel.box("gold"), Rect2(Vector2.ZERO, size))
	draw_texture_rect(portrait, Rect2(Vector2.ZERO, size).grow(-11), false)

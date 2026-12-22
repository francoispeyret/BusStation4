extends Control
## Les indices de la planche correspondent aux avatars enregistrés dans player.json.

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
var accent := Color("ffce73")
var add_badge := false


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
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 5
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 96:
		var direction := Vector2.from_angle(i * TAU / 96)
		points.append(center + direction * radius)
		var pixel := portrait.region.get_center() + direction * portrait.region.size * 0.5
		uv.append(pixel / SHEET.get_size())
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, SHEET)
	draw_arc(center, radius + 1.5, 0, TAU, 96, accent, 4, true)
	if add_badge:
		var badge := center + Vector2(0.73, 0.67) * radius
		draw_circle(badge, 23, Color("102b38"), true, -1, true)
		draw_circle(badge, 19, accent, true, -1, true)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(badge - axis * 8, badge + axis * 8, Color("102b38"), 3, true)

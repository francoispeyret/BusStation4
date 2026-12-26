extends "res://ui/pixel_draw.gd"
## Affiche le premier résultat à côté du tableau sur les grands écrans.

const Style := preload("res://ui/cabinet_options_style.gd")
const ICONS := preload("res://ui/cockpit/visor.svg")

var champion: String
var record: String
var version: String


func refresh(first: TreeItem) -> void:
	champion = first.get_text(1)
	record = first.get_text(2)
	accessibility_name = "Premier · %s · %s" % [champion, record]
	version = first.get_text(3) if first.get_tree().columns == 4 else ""
	queue_redraw()


func _draw() -> void:
	if champion.is_empty():
		return
	var ratio := minf(1, minf(size.x / 390, size.y / 340))
	var origin := (size - Vector2(390, 340) * ratio) * 0.5
	draw_set_transform(origin, 0, Vector2.ONE * ratio * 0.5)
	var cx := 195
	# Même coupe dorée que sur le classement déplié du pare-soleil.
	var unit := ICONS.get_height()
	draw_texture_rect_region(ICONS, Rect2(228, 0, 324, 290), Rect2(4 * unit, 0, unit, unit))
	txt(champion, cx, 174, 60, 700, Style.INK, "c", 0, 362)
	txt(record.trim_suffix(" pts"), cx, 244, 51, 700, Style.TEAL, "c", 0, 365)
	if not version.is_empty() and version != "—":
		txt("v" + version, cx, 295, 24, 600, Style.MUTED, "c", 0, 365)
	elif record.ends_with(" pts"):
		txt("points", cx, 295, 27, 600, Style.MUTED, "c", 0)

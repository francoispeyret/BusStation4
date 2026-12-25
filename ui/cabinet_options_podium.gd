extends "res://ui/pixel_draw.gd"
## Affiche le premier résultat à côté du tableau sur les grands écrans.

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
	_cup(cx, 12)
	txt(champion, cx, 174, 60, 700, PAPER, "c", -1, 362)
	txt(record.trim_suffix(" pts"), cx, 244, 51, 700, GOLD, "c", -1, 365)
	if not version.is_empty() and version != "—":
		txt("v" + version, cx, 295, 24, 500, MUTED, "c")
	elif record.ends_with(" pts"):
		txt("points", cx, 295, 27, 500, MUTED, "c")


func _cup(cx: int, y: int) -> void:
	var amber := Color("f49e27")
	for side in [-1, 1]:
		var handle := Vector2(cx + side * 36, y + 32) * 2
		draw_circle(handle, 46, amber, false, 16, true)
	panel(cx - 8, y + 68, 16, 45, 4, amber)
	panel(cx - 30, y + 106, 60, 12, 6, GOLD)
	draw_circle(Vector2(cx, y + 44) * 2, 80, GOLD, true, -1, true)
	panel(cx - 40, y + 4, 80, 42, 0, GOLD)
	panel(cx - 46, y, 92, 9, 4.5, amber)
	txt("1", cx, y + 41, 45, 700, INK, "c", 0)

extends "res://ui/pixel_draw.gd"
## Vignettes du parcours fixe capturées en jeu. Le rapport lit les mesures du dernier test.

const Page := preload("res://ui/arcade/extra_pages.gd")
const Bench := preload("res://arcade/benchmark.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const STAGES := [
	preload("res://assets/benchmark/bench10.png"), preload("res://assets/benchmark/bench30.png"),
	preload("res://assets/benchmark/bench50.png"), preload("res://assets/benchmark/bench71.png"),
	preload("res://assets/benchmark/bench91.png"), preload("res://assets/benchmark/bench101.png"),
	preload("res://assets/benchmark/bench110.png"),
]
const METRICS := ["Fréquence moyenne", "95ᵉ percentile", "Images rendues"]

var _values := PackedStringArray()
var _captions := PackedStringArray()


static func stage_name(index: int) -> String:
	var id: String = Bench.STAGES[index]
	return Biomes.NAMES.get(id, id.capitalize())


func present(report: Dictionary) -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var summary: Dictionary = report.get("summary", {})
	var stages: Array = report.get("stages", [])
	_values.clear()
	_captions.clear()
	var details := PackedStringArray()
	if not summary.is_empty():
		_values.append(_reading(summary.averageFps, "images/s"))
		_values.append(_reading(summary.p95FrameMs, "ms"))
		_values.append(CareerUI.format_stat(summary.frames))
		for i in METRICS.size():
			details.append(METRICS[i] + " · " + _values[i])
	for i in STAGES.size():
		var caption := _reading(stages[i].averageFps, "i/s") if i < stages.size() else "%d s" % Bench.stage_duration(i)
		_captions.append(caption)
		details.append(stage_name(i) + " · " + caption)
	accessibility_name = "Parcours du test" if summary.is_empty() else "Résultats du test"
	accessibility_description = "\n".join(details)
	custom_minimum_size.y = 300 if summary.is_empty() else 266
	queue_redraw()


func _reading(value: Variant, unit: String) -> String:
	return "—" if value == null else ("%.1f " % value).replace(".", ",") + unit


func _draw() -> void:
	if _captions.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * .5)
	var done := not _values.is_empty()
	if done:
		var col := size.x / METRICS.size()
		for i in METRICS.size():
			var center := col * (i + .5)
			txt(METRICS[i], center, 15, 27, 600, Page.INK, "c", 0, col - 12)
			txt(_values[i], center, 60, 49, 700, Page.TEAL, "c", 0, col - 12)
		draw_line(Vector2(0, 192), Vector2(size.x * 2, 192), Color(Page.TEAL, .42), 3)
	# Quatre vignettes puis trois avant le départ, une seule ligne dans le rapport.
	var tile_height := 91.0 if done else 109.0
	for i in STAGES.size():
		var second_row := not done and i >= 4
		var columns := STAGES.size() if done else (3 if second_row else 4)
		var tile_width := floorf((size.x - (columns - 1) * 16.0) / columns)
		var x := (i - 4 if second_row else i) * (tile_width + 16)
		var y := 110.0 if done else (156.0 if second_row else 0.0)
		var texture: Texture2D = STAGES[i]
		var extent := Vector2(tile_width, tile_height)
		var crop := extent / maxf(tile_width / texture.get_width(), tile_height / texture.get_height())
		draw_texture_rect_region(texture, Rect2(Vector2(x, y) * 2, extent * 2),
			Rect2((texture.get_size() - crop) * .5, crop))
		var title := stage_name(i)
		if done:
			txt(title, x + tile_width * .5, y + tile_height + 16, 25, 700, Page.INK, "c", 0, tile_width)
			txt(_captions[i], x + tile_width * .5, y + tile_height + 46, 26, 700, Page.TEAL, "c", 0, tile_width)
		else:
			panel(x + 9, y + 9, 41, 31, 8, Page.GOLD)
			txt("%02d" % (i + 1), x + 29, y + 24, 24, 700, Page.INK, "c", 0)
			txt(title, x, y + tile_height + 18, 28, 700, Page.INK, "l", 0, tile_width - 72)
			txt(_captions[i], x + tile_width, y + tile_height + 18, 26, 600, Page.TEAL, "r", 0)

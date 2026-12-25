extends "res://ui/pixel_draw.gd"
## Vignettes du parcours fixe capturées en jeu. Le rapport lit les mesures du dernier test.

const Bench := preload("res://arcade/benchmark.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const STAGES := [
	preload("res://assets/benchmark/bench10.png"), preload("res://assets/benchmark/bench30.png"),
	preload("res://assets/benchmark/bench50.png"), preload("res://assets/benchmark/bench71.png"),
	preload("res://assets/benchmark/bench91.png"), preload("res://assets/benchmark/bench112.png"),
]

var summary := {}


func present(report: Dictionary) -> void:
	summary = report.get("summary", {})
	custom_minimum_size.y = 282 if summary else 362
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 0.5)
	if not summary.is_empty():
		card(0, 0, 464, 282, 0.85)
		txt("Fréquence moyenne", 26, 40, 26, 500, PAPER, "l", 0)
		var fps := ("%.1f" % summary.averageFps).replace(".", ",")
		txt(fps, 24, 106, 77, 700, MINT, "l", 0, 262)
		txt("images/s", 438, 115, 32, 400, MINT, "r", 0)
		line(26, 159, 412)
		txt("95e percentile", 26, 201, 25, 500, PAPER, "l", 0)
		txt(("%.1f ms" % summary.p95FrameMs).replace(".", ","), 438, 201, 29, 700, GOLD, "r", 0)
		txt("Images rendues", 26, 247, 25, 500, PAPER, "l", 0)
		txt(CareerUI.format_stat(summary.frames), 438, 247, 29, 700, GOLD, "r", 0)
		return
	var w := floorf((size.x - 32) / 3)
	for i in STAGES.size():
		var x := (i % 3) * (w + 16)
		var y := 186 * floori(i / 3.0)
		card(x, y, w, 176, 0.93)
		var texture: Texture2D = STAGES[i]
		var crop := texture.get_size()
		crop.y = minf(crop.y, crop.x * 126 / (w - 12))
		draw_texture_rect_region(texture, Rect2(2 * (x + 6), 2 * (y + 6), 2 * (w - 12), 252),
			Rect2((texture.get_size() - crop) * 0.5, crop))
		txt("%02d" % (i + 1), x + 19, y + 30, 30, 700, GOLD)
		txt(Biomes.NAMES[Bench.STAGES[i]], x + 18, y + 152, 27, 600, PAPER, "l", 0, w - 96)
		txt("%d s" % Bench.STAGE_SECONDS, x + w - 18, y + 152, 23, 400, MINT, "r", 0)

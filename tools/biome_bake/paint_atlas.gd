extends SceneTree
## Recadre les touches de la texture source et enregistre le masque dans l'alpha.

const TILE := 128
const BORDER := 4
const CENTERS := [Vector2(0.427, 0.139), Vector2(0.487, 0.420), Vector2(0.346, 0.618), Vector2(0.564, 0.803)]
const LENGTHS := [Vector2(0.188, -0.060), Vector2(0.157, -0.066), Vector2(0.130, -0.057), Vector2(0.150, 0.064)]
const WIDTHS := [Vector2(0.023, 0.073), Vector2(0.027, 0.073), Vector2(0.030, 0.077), Vector2(-0.030, 0.062)]
const CUTS := [0.46, 0.54, 0.49, 0.58]
const LEANS := [0.25, -0.28, 0.34, -0.16]

func _initialize() -> void:
	var source := Image.new()
	if source.load_png_from_buffer(FileAccess.get_file_as_bytes("res://view/biomes/oil_brush.png")) != OK:
		quit(1)
		return
	var atlas := Image.create_empty(TILE * CENTERS.size(), TILE, false, Image.FORMAT_RGBA8)
	for swatch in CENTERS.size():
		for y in TILE:
			for x in TILE:
				var face := ((Vector2(x, y) - Vector2.ONE * BORDER) / (TILE - 1 - 2 * BORDER)).clampf(0.0, 1.0)
				var point := face - Vector2(0.5, 0.42)
				var uv: Vector2 = CENTERS[swatch] + point.x * LENGTHS[swatch] + point.y * WIDTHS[swatch]
				var grain := _sample(source, uv)
				var edge: float = face.x + (face.y - 0.4) * LEANS[swatch]
				var fade := 1.0 - smoothstep(CUTS[swatch] - 0.22, CUTS[swatch] + 0.16, edge)
				# Proche du blanc pour servir aussi de détail multiplicatif aux matériaux 3D standard.
				var ink := clampf(0.928 + 0.18 * (grain - 0.55), 0.0, 1.0)
				atlas.set_pixel(swatch * TILE + x, y, Color(ink, ink, ink, 0.56 * fade))
	quit(atlas.save_png("res://view/biomes/oil_strokes.png"))

func _sample(source: Image, uv: Vector2) -> float:
	var point := uv * Vector2(source.get_size() - Vector2i.ONE)
	var cell := Vector2i(point.floor())
	var f := point - Vector2(cell)
	var top := lerpf(source.get_pixelv(cell).r, source.get_pixelv(cell + Vector2i.RIGHT).r, f.x)
	var bottom := lerpf(source.get_pixelv(cell + Vector2i.DOWN).r, source.get_pixelv(cell + Vector2i.ONE).r, f.x)
	return lerpf(top, bottom, f.y)

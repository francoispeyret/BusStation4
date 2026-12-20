extends Button
## Conserve le libellé et son émoji même sans police système pour les pictogrammes.

const CAMERA := "🎥"
const CAMERA_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
<g fill="white">
	<circle cx="6" cy="6" r="3" fill="none" stroke="white" stroke-width="2.5"/>
	<circle cx="15" cy="6" r="3" fill="none" stroke="white" stroke-width="2.5"/>
	<rect x="2" y="11" width="15" height="11" rx="2"/>
	<path d="M18 14l5-3v11l-5-3z"/>
</g></svg>"""


func _ready() -> void:
	var line := TextLine.new()
	var font := get_theme_font("font")
	line.add_string(CAMERA, font, get_theme_font_size("font_size"))
	for glyph in TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid()):
		if glyph.font_rid.is_valid() and glyph.index != 0:
			return

	# Une variante locale évite de modifier la police partagée par les menus.
	var face := FontVariation.new()
	face.base_font = font
	face.fallbacks = [_camera_font()]
	add_theme_font_override("font", face)


func _camera_font() -> FontFile:
	var image := Image.new()
	image.load_svg_from_string(CAMERA_SVG, 4)
	var font := FontFile.new()
	var glyph := CAMERA.unicode_at(0)
	var size_key := Vector2i(16, 0)
	font.fixed_size = 16
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.set_cache_ascent(0, 16, 15)
	font.set_cache_descent(0, 16, 4)
	font.set_texture_image(0, size_key, 0, image)
	font.set_glyph_advance(0, 16, glyph, Vector2(22, 0))
	font.set_glyph_offset(0, size_key, glyph, Vector2(0, -16))
	font.set_glyph_size(0, size_key, glyph, Vector2(22, 22))
	font.set_glyph_uv_rect(0, size_key, glyph, Rect2(Vector2.ZERO, image.get_size()))
	font.set_glyph_texture_idx(0, size_key, glyph, 0)
	return font

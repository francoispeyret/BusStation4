extends RefCounted
## Palette commune aux panneaux et au HUD. Un seul jeu de ressources par graisse et par état.

const FACE := preload("res://assets/PixelifySans.ttf")
const INK := Color("390d2a")
const PAPER := Color("fff3d4")
const MINT := Color("89ed9b")
const GOLD := Color("ffdb38")
const RED := Color("ff7980")
const LILAC := Color("d7b8ff")
const BLUE := Color("92e7ff")
const MUTED := Color("cdc3d6")
const WHITE := Color("fffbea")
const PLUM := Color("24182e")
const FILL := {"gold":GOLD, "cream":PAPER, "mint":MINT, "coral":RED, "off":Color("71637a"),
	"dark":Color("47314a"), "blue":BLUE, "solo":Color("df372c"), "coop":Color("46d783"), "panel":Color(PLUM,0.87)}
const BASE := {"gold":Color("f39921"), "cream":Color("e4b892"), "mint":Color("35b088"),
	"coral":Color("cc3553"), "off":Color("504359"), "dark":Color("322238"), "blue":Color("36a2d0"),
	"solo":Color("92182a"), "coop":Color("148558"), "panel":Color("351729ce")}

static var _faces := {}
static var _boxes := {}


static func font(weight: int = 600) -> Font:
	if not _faces.has(weight):
		var face := FontVariation.new()
		face.base_font = FACE
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		face.variation_opentype = {tag: weight}
		_faces[weight] = face
	return _faces[weight]


static func _step(image: Image, inset: int, bottom: int, step: int, color: Color) -> void:
	var w := image.get_width() - inset * 2
	var h := image.get_height() - bottom - inset
	for edge in 2:
		var cut := (2 - edge) * step
		for row in [inset + edge * step, inset + h - (edge+1)*step]:
			image.fill_rect(Rect2i(inset+cut,row,w-2*cut,step),color)
	image.fill_rect(Rect2i(inset,inset+2*step,w,h-4*step),color)


static func box(kind: String, state := "normal") -> StyleBox:
	var key := kind + "/" + state
	if _boxes.has(key):
		return _boxes[key]
	var img := Image.create_empty(36,36,false,Image.FORMAT_RGBA8)
	var fill: Color = FILL.get(kind,PAPER)
	var pressed := state.begins_with("pressed")
	var shade: Color = BASE.get(kind,BASE.cream)
	if state.contains("hover"):
		fill = fill.lerp(WHITE,0.18)
	if kind == "panel":
		_step(img,0,0,6,fill)
	elif kind == "focus":
		_step(img,0,0,5,GOLD)
		_step(img,3,3,4,INK)
		_step(img,5,5,3,Color.TRANSPARENT)
	else:
		_step(img,0,0,5,INK)
		_step(img,3,3,4,shade)
		_step(img,3,4 if pressed else 8,4,fill)
		img.fill_rect(Rect2i(12,3,12,2),fill.lerp(WHITE,0.33))
	var style := StyleBoxTexture.new()
	style.texture = ImageTexture.create_from_image(img)
	style.set_texture_margin_all(15)
	style.content_margin_top = 3
	style.content_margin_bottom = 7
	style.content_margin_left = 10
	style.content_margin_right = 10
	if kind == "focus":
		style.set_expand_margin_all(4)
	_boxes[key] = style
	return style


static func button(b: Button, kind: String = "cream", size: int = 24) -> void:
	var action := kind in ["solo","coop"]
	var color := WHITE if action else (PAPER if kind in ["panel","dark"] else INK)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_override("font",font(700 if action or kind in ["mint","gold"] else 600))
	b.add_theme_font_size_override("font_size",size)
	for state: String in ["normal","hover","pressed","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(state,box("off" if state=="disabled" else kind,state))
	for item: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(item,color)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_color_override("font_outline_color",INK)
	b.add_theme_constant_override("outline_size",6 if action else 0)
	b.add_theme_stylebox_override("focus",box("focus"))


static func label(l: Label, size: int, weight := 600, color := PAPER, outline := 0) -> void:
	l.add_theme_font_override("font",font(weight))
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",INK)
	l.add_theme_constant_override("outline_size",outline)
	l.add_theme_color_override("font_shadow_color",INK if outline > 0 else Color.TRANSPARENT)
	l.add_theme_constant_override("shadow_offset_x",0)
	l.add_theme_constant_override("shadow_offset_y",maxi(1,outline / 3))


static func install(theme: Theme) -> void:
	if theme.default_font == font(500):
		return
	theme.default_font = font(500)
	for type in theme.get_type_list():
		for key in theme.get_font_list(type):
			theme.set_font(key,type,font(700 if theme.get_font(key,type).resource_path.contains("archivo") else 500))
	theme.set_color("font_color","Label",PAPER)
	theme.set_color("font_outline_color","Label",INK)
	theme.set_color("font_color","LineEdit",INK)
	theme.set_color("caret_color","LineEdit",INK)
	theme.set_stylebox("normal","LineEdit",box("cream"))
	theme.set_stylebox("focus","LineEdit",box("focus"))
	theme.set_stylebox("panel","PanelContainer",box("panel"))
	theme.set_stylebox("panel","PopupMenu",box("panel"))
	theme.set_stylebox("hover","PopupMenu",box("gold"))
	theme.set_color("font_color","PopupMenu",PAPER)
	theme.set_color("font_hover_color","PopupMenu",INK)

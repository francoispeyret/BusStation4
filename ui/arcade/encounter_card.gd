extends Button
## Vignette de sélection. Les géants ont leur propre sprite, indépendant du rendu 3D.

const Pixel := preload("res://ui/pixel.gd")
const Portraits := preload("res://ui/boss_dialogue.gd").PORTRAITS
const ANCHOR := {
	"nyc_taxi": 0.26, "snowplow": 0.24, "alien": 0.10, "mechanical_spider": 0.60,
	"jackie_tuning": 0.23, "surfer": 0.20, "gwen": 0.17, "michu": 0.24,
}

var title: String
var subtitle: String
var image: Texture2D
var boss_id: String


func setup(id: String, heading: String, detail: String, boss: bool) -> void:
	title = heading
	subtitle = detail
	accessibility_name = title + " · " + subtitle
	if boss:
		boss_id = id
		image = Portraits[id]
	else:
		image = _sprite(id)
	custom_minimum_size.y = 233 if boss else 146
	size_flags_horizontal = SIZE_EXPAND_FILL
	Pixel.button(self, "dark")
	add_theme_stylebox_override("focus", Pixel.box("gold"))
	add_theme_stylebox_override("hover", Pixel.box("gold", "hover"))
	add_theme_stylebox_override("pressed", Pixel.box("gold", "pressed"))


func _draw() -> void:
	var active := has_focus() or is_hovered() or is_pressed()
	var main := Pixel.INK if active else Pixel.PAPER
	if boss_id.is_empty():
		var side := minf(110.0, size.x * 0.29)
		var scale_factor := floorf(side / maxf(image.get_width(), image.get_height()))
		var extent := image.get_size() * maxf(1, scale_factor)
		draw_texture_rect(image, Rect2((Vector2(side + 15, size.y - 5) - extent).round() * 0.5, extent), false)
		_line(title, Vector2(side + 16, size.y / 2 - 11), 26, main)
		_line(subtitle, Vector2(side + 16, size.y / 2 + 25), 23, Pixel.INK if active else Pixel.MINT)
		return
	var dest := Rect2(7, 7, size.x - 14, size.y - 59)
	var dimensions := image.get_size()
	var crop := dest.size / maxf(dest.size.x / dimensions.x, dest.size.y / dimensions.y)
	var origin := (dimensions - crop) * Vector2(0.5, ANCHOR[boss_id])
	draw_texture_rect_region(image, dest, Rect2(origin, crop))
	var baseline := Vector2(19, dest.end.y - 10)
	draw_string_outline(Pixel.font(), baseline, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 3, Pixel.INK)
	draw_string(Pixel.font(), baseline, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Pixel.GOLD if active else Pixel.PAPER)
	_line(title, Vector2(10, size.y - 22), 23, main, HORIZONTAL_ALIGNMENT_CENTER)


func _line(value: String, pos: Vector2, height: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	height = Pixel.font_size(height)
	var face := Pixel.font(700)
	var width := size.x - pos.x - 10
	while height > 12 and face.get_string_size(value, align, -1, height).x > width:
		height -= 1
	draw_string(Pixel.button_font(self), pos, value, align, width, height, color)


const PIXELS := {
	"octopus": [
		"...........DDDDDD.....",
		"..........DUUUUUDD....",
		"...R.....DUUUUUUUUD...",
		"..WWW....DUUUUUUUUD...",
		".YYYYY...DYKWUUYKWD...",
		"..DDDD...DUUUUUUUUD...",
		".DUUUDD.DDUUUUUUUUDD..",
		"..DDUUDDUUUDUUUDUUUD..",
		"....DUUUUDDUUUDUUDDUD.",
		".....DDDD.DUUDDUD..DUD",
		"...DUUUUDDUUD.DUUDDDUD",
		"..DUDDDDUUDD...DUUUUD.",
		".ADAAAAADDAAAAAADDDDAA",
	],
	"elephant": [
		"......DDDDDDDD........",
		"....DDBBBBBBBBD.......",
		".DDDBBBDDDDBBBBBD.....",
		"DBBBBBBDLLLDBBBDD.....",
		"DBBBBDDLLLLDBBKBD.....",
		"DBBBBDDLLLLDBBBBDD....",
		"DBBBBDDLDLDBBBYDBD....",
		"DBBBBBDDDDBWWY.BBD....",
		"DBBBBBDDBBBBY..BDD....",
		".DBBDDBDDBBD...DDA....",
		".DBBD.DBDBBD...AA.A...",
		".DLLD.DDDLLD..A.A..A..",
		"...............A..A...",
	],
	"flamingo": [
		"......RRRRRR......",
		".....RWWWRYKR.....",
		"....RWWR.RRRPPK...",
		"....RWR.....KKK...",
		"....RWR......K....",
		"....RRWR..........",
		".....RRWR.........",
		"......RRWR..WWW...",
		"..LL...RRWWRWRRR..",
		".VRLLRRRWWWRRRRRR.",
		"..RRWRRWWWRRRRRR..",
		"...RRRRRRRRRRR....",
		".......O...O......",
		".......O...O......",
		"......OO...O......",
		".....O.....O......",
		"......OO...O......",
		"...........O......",
		".........AAAAA....",
	],
	"bat": [
		"..V...............V..",
		"..XV....X...X....VX..",
		"..XUV..XUXXXUX..VUX..",
		".XXURVXXYYXYYXXVRUXX.",
		".XVURRXKWWKWWKXRRUVX.",
		"XVRVUYXKKKKKKKXYUVRVX",
		"XVROOYYXKKKKKXYYOORVX",
		"XROXYXXVVXXXVVXXYXORX",
		"XX.X.X.XUVVVUX.X.X.XX",
		"X......XXUUUXX......X",
		"........XKXKX........",
		"........K...K........",
	],
	"ram": [
		"...GGG.....GGG...",
		"..GYYYGWWWGYYYG..",
		".GYYOGWWWWWGOYYG.",
		"GYOGBWWWWWWWBGOYG",
		"GYBGWWWWWWWWWGBYG",
		"GOOGWPPPPPPPWGOOG",
		"BGOGPPPPPPPPPGOGB",
		".BB.BPKPPPKPB.BB.",
		".GYYPPKPPPKPPYYG.",
		"..BOCPPCCCPPCOB..",
		"....CCBBBBBCC....",
		".....CPKBKPC.....",
		"......CPPPC......",
		".......CCC.......",
	],
	"cat": [
		".O.............O.",
		".YO...........OY.",
		".YOO.........OOY.",
		".YRRO..YOY..ORRY.",
		".YRRROOYOYOORRRY.",
		".YOROYOYOYOYOROY.",
		"OYYOYYOYOYOYYOYYO",
		"OYOYYYOYOYOYYYOYO",
		"OYYKKYYOWOYYKKYYO",
		"OYYKKYWWWWWYKKYYO",
		"ORRYYWWWRWWWYYRRO",
		".OWWWWWBKBWWWWWO.",
		"..WWWWWWWWWWWWW..",
		"...CCCCCCCCCCC...",
	],
	"stag": [
		"..G...........G..",
		"..G..G.....G..G..",
		"G.G..G.....G..G.G",
		".GG..G.....G..GG.",
		"..GG.G.....G.GG..",
		"...GGG.....GGG...",
		".OO..G..O..G..OO.",
		"OBBO.OOOOOOO.OBBO",
		".OOOYOYOYOYOYOOO.",
		"...OYYOYOYOYYO...",
		"...OKKOOOOOKKO...",
		"...OKKOPPPOKKO...",
		"...OOPPBKBPPOO...",
		"....PPBBBBBPP....",
		".....CPPPPPC.....",
	],
	"turtle": [
		".......EEE.......",
		".....EMMMMME.....",
		"....EMEEEEEME....",
		"...EMMEEEEEMME...",
		"..EEMMEMMMEMMEE..",
		"..EEMEEEEEEEMEE..",
		"..EEMEEEEEEEMEE..",
		"..MMMLLLLLLLMMM..",
		".EMMMMLLLLLMMMME.",
		".EMKMLLLKLLLMKME.",
		".EMKMLLLKLLLMKME.",
		"..EELLLLLLLLLEE..",
		"....ELLMEMLLE....",
		".EEME.......EMEE.",
		".MME.........EMM.",
	],
	"fennec": [
		"O...............O",
		"YO.............OY",
		"YYO...........OYY",
		"YPYO.........OYPY",
		"YRRWO.......OWRRY",
		"OYRPWO.....OWPRYO",
		".YRRWYOOOOOYWRRY.",
		".OYYWYYYYYYYWYYO.",
		"..OOYYOYOYOYYOO..",
		"...YYYOOYOOYYY...",
		"..PYYKYYYYYKYYP..",
		"..WWYKYWWWYKYWW..",
		"...WWWWBKBWWWW...",
		"....WWWWPWWWW....",
		"......CCWCC......",
	],
	"hermit_crab": [
		"......GGGGG......",
		".....OPPPPPO.....",
		"....GPOOOOOPG....",
		"...OPPOGGGOPPO...",
		"...OGOOPPPOOGO...",
		"...GPOOPPPOOPG...",
		"...GGOOOGOOOGG...",
		".R.RGOWRORWOGR.R.",
		"RR.RRKWOROWKRR.RR",
		"RRRRRKKOROKKRRRRR",
		".DRRRORRRRRORRRD.",
		"..DDRRRRRRRRRDD..",
		"...RDRDDDDDRDR...",
		"..RD.D..D..D.DR..",
		"..D..D..D..D..D..",
	],
	"moth": [
		"....U.......U....",
		"LLL..U.....U..LLL",
		"LVVL..U...U..LVVL",
		"LVVVL..UUU..LVVVL",
		"UVYGVLUVDVULVGYVU",
		"UVGUVVXGXGXVVUGVU",
		".UVVVUXGXGXUVVVU.",
		"..UUUUXGXGXUUUU..",
		"...UVVXGXGXVVU...",
		"..UVLUXGXGXULVU..",
		"..VYGVXGXGXVGYV..",
		"..VGYUXUXUXUYGV..",
		"...VVU.X.X.UVV...",
		"....U.......U....",
	],
	"salamander": [
		"..LLLL.................",
		".L....L................",
		"..LLLL...XXX...........",
		"......X.XYKYX..........",
		"....XXXXXYWYX..........",
		"..XXYYXXVXXXVXX........",
		"..XKXXXXXXYYXVXXX......",
		"...XXXXVVXYYVXYYXXX....",
		".....VVVVXXXVXXXXVXX...",
		".......XYXXVXYXXVXYYX..",
		".....XXVX...XXXVVXVXX..",
		"....X.X.X...X.VX..XVX..",
		"...........X.X.X..XYX..",
		"......XXXX.......XYYX..",
		".........XXYYXXXXVXX...",
		"...........XXXXXXX.....",
	],
	"butterfly": [
		".XXX...............XXX.",
		"XPXPXX...........XXPXPX",
		"XROYRXP.........PXRYORX",
		"XPYOROXX.X...X.XXOROYPX",
		".XOYORVX..X.X..XVROYOX.",
		".PXORRVBX..X..XBVRROXP.",
		"..XRYORVBA.X.ABVROYRX..",
		"..XORVVBBA#L#ABBVVROX..",
		"...XPVBAAA#V#AAABVPX...",
		"....XXXXXX#X#XXXXXX....",
		"...XPORVBA#V#ABVROPX...",
		"..XPOYRRVB#X#BVRRYOPX..",
		"..XROYORRXXVXXRROYORX..",
		"..PXRYOYXX.X.XXYOYRXP..",
		"...XXPXPX..X..XPXPXX...",
		".....XXX.......XXX.....",
	],
	"rabbit": [
		"...LL.......LL...",
		"..WWLW.....WLWW..",
		"..WRRW.....WRRW..",
		"..WRRL.....LRRW..",
		"..WRRL.....LRRW..",
		"..WRRL.....LRRW..",
		"..LWWLWWWWWLWWL..",
		"...LWWWWWWWWWL...",
		"..LWWWWWWWWWWWL..",
		"..WWKKWWWWWKKWW..",
		"..WWKKWWRWWKKWW..",
		"..WRRWWWRWWWRRW..",
		"...LWWWWKWWWWL...",
		"....LLLWWWLLL....",
		"......LLLLL......",
	],
	"hen": [
		"........R.R........",
		".......RRRRR.......",
		"......RRWWWRR......",
		"......WWWWWWW......",
		".....WWKWWWKWW.....",
		".YY..WKWOYOWKW..YY.",
		"YYOYYWWYKKKYWWYYOYY",
		"OYYYYWWROOORWWYYYYO",
		"YYOOYWWWRRRWWWYOOYY",
		"GOYYWWWWWRWWWWWYYOG",
		".OOPPWWWWWWWWWPPOO.",
		"..GPPPPWWWWWPPPPG..",
		"..CPPPPPPPPPPPPPC..",
		"...CCPPPPPPPPPCC...",
		".....CCCCCCCCC.....",
	],
	"whale": [
		".......A............",
		".....A.A.A..........",
		"......AAA...........",
		".......A............",
		".....AAAAAA.........",
		"...AAABBBBBB....A..A",
		"..ABBBBBBBBBB..BBABB",
		".ABBBBBBBBBBBB..BBB.",
		".ABBBKKBBBBBBB..DB..",
		"BBBBBKKBBBBBBBBBBB..",
		"BWAABBBBDDDBBBBBB...",
		".BWWWWWBBDDDDDDD....",
		"..WWWWWWBDDDDD......",
		"....WWWWWWDD........",
		"......WWW...........",
	],
}


func _sprite(animal: String) -> Texture2D:
	var cols={"#":Pixel.INK,"G":Color("d18736"),"Y":Color("ffcc50"),"O":Color("fb8638"),"W":Color("fff9e8"),"C":Color("e4bf8e"),"P":Color("ffe2aa"),"B":Color("478cee"),"K":Color("36112a"),"R":Color("ff7885"),"D":Color("3650a1"),"A":Color("91e6ff"),"L":Color("d6c9ff"),"V":Color("be73ff"),"U":Color("8054cb"),"X":Color("562c83"),"M":Color("90ed9e"),"E":Color("0c997a")}
	if animal=="ram" or animal=="cat" or animal=="stag" or animal=="fennec":
		cols["B"]=Color("a55127")
		cols["D"]=Color("652c42")
	if animal in ["hermit_crab", "hen"]:
		cols["D"]=Color("d52f51")
		cols["R"]=Color("ff5459")
	if animal=="turtle":
		cols["L"]=Color("caec83")
	var rows: Array = PIXELS[animal]
	var canvas := Image.create_empty(rows[0].length() + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				canvas.fill_rect(Rect2i(x, y, 3, 3), Pixel.INK)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				canvas.set_pixel(x + 1, y + 1, cols[rows[y][x]])
	return ImageTexture.create_from_image(canvas)

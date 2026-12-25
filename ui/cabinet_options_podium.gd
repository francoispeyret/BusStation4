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
	var colors={"#":INK,"Y":GOLD,"O":Color("f49e27"),"W":Color("fffbb7"),"B":Color("a14720"),"L":Color("ffef7e")}
	var lines=[
		"....#################....",
		"...#WWWWLLLLLLLLLLLYO#...",
		"...#YYYYYYYYYYYYYYYYO#...",
		".#######################.",
		"#WLL#YWLYYYYYYYYYYYO#LLY#",
		"#YO.#YWLYYYYYYYYYYYO#.YO#",
		"#YO.#YWLYYYYYYYYYYYO#.YO#",
		"#YO.#YWLYYYYYYYYYYYO#.YO#",
		".#YO#YWLYYYYYYYYYYYO#YO#.",
		".#YO#YLLYYYYYYYYYYYO#YO#.",
		"..#OO#YLYYYYYYYYYYO#OO#..",
		"...#O#YLYYYYYYYYYYO#O#...",
		"....###YLYYYYYYYYO###....",
		".......#YLYYYYYOO#.......",
		"........#YYYYOOO#........",
		".........#OOOOO#.........",
		"..........#####..........",
		"..........#WYO#..........",
		"..........#WYO#..........",
		".........#LWYYO#.........",
		".......##LYYYYO##........",
		"......###########........",
		"......#LLLLLLLLL#........",
		".....#YOOOOOOOOOO#.......",
		".....#############......."
	]
	for j in lines.size():
		for i in lines[j].length():
			var pixel=lines[j][i]
			if pixel!=".":
				box(cx-62+i*5,y+j*5,5,5,colors[pixel])
	txt("1",cx+1,y+43,37,700,INK,"c",0)

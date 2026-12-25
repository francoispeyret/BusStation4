extends Control
## Dessin sur une grille logique 1280 × 720, avec deux pixels par unité.

const INK = Color("390d2a")
const PAPER = Color("fff3d4")
const MINT = Color("89ed9b")
const GOLD = Color("ffdb38")
const RED = Color("ff7980")
const LILAC = Color("d7b8ff")
const BLUE = Color("92e7ff")
const MUTED = Color("cdc3d6")
const WHITE = Color("fffbea")
const PLUM = Color("24182e")
const DEEP = Color("2c1029")
const FILL = {"gold":GOLD,"cream":PAPER,"mint":MINT,"coral":RED,"off":Color("71637a"),"dark":Color("47314a"),"blue":BLUE}
const BASE = {"gold":Color("f39921"),"cream":Color("e4b892"),"mint":Color("35b088"),"coral":Color("cc3553"),"off":Color("504359"),"dark":Color("322238"),"blue":Color("36a2d0")}
const Pixel = preload("res://ui/pixel.gd")
var fonts = {400:Pixel.font(400),500:Pixel.font(500),600:Pixel.font(600),700:Pixel.font(700)}


func width(t,w,s):
	return fonts[w].get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(s*2)).x*0.5

func txt(t,x,y,size=26,w=600,c=PAPER,a="l",b=-1,mx=0):
	t=str(t)
	if t.is_empty(): return
	var s=roundi(size*2)
	var font=fonts[w]
	var ln=width(t,w,s*0.5)
	if mx>0 and ln>mx:
		s=floori(s*mx/ln)
		while width(t,w,s*0.5)>mx: s-=1
		ln=width(t,w,s*0.5)
	var pos=Vector2(roundi(2*x-(2*ln if a=="r" else (ln if a=="c" else 0.0))),roundi(2*y+0.314*s))
	var thick=clampi(roundi(s*0.084),3,11) if b<0 else roundi(b*2)
	if thick:
		var sink=maxi(1,roundi(thick*0.57))
		draw_string_outline(font,pos+Vector2(0,sink),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,thick*2,INK)
		draw_string_outline(font,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,thick*2,INK)
	draw_string(font,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)


func box(x,y,w,h,c):
	if w<=0 or h<=0: return
	draw_rect(Rect2(roundi(2*x),roundi(2*y),roundi(2*(x+w))-roundi(2*x),roundi(2*(y+h))-roundi(2*y)),c)


func panel(x,y,w,h,step,c):
	var k=minf(step,minf(w,h)*0.25)
	box(x+2*k,y,w-4*k,k,c)
	box(x+k,y+k,w-2*k,k,c)
	box(x,y+2*k,w,h-4*k,c)
	box(x+k,y+h-2*k,w-2*k,k,c)
	box(x+2*k,y+h-k,w-4*k,k,c)


func pad(x,y,w,h,kind="cream"):
	var f=FILL[kind]
	var base=BASE[kind]
	var k=clampi(roundi(h*0.08),3,6)
	var d=3 if h>=42 else 2
	var z=clampi(roundi(h*0.095),3,6)
	panel(x,y,w,h,k,INK)
	panel(x+d,y+d,w-d*2,h-d*2,k-1,base)
	panel(x+d,y+d,w-d*2,h-d*2-z,k-1,f)
	box(x+3*k,y+d,w-6*k,1.5,Color(1.0,1.0,0.93,0.28 if kind!="dark" else 0.09))


func btn(t,x,y,w,height=52,kind="cream",s=26):
	pad(x,y,w,height,kind)
	var c=INK
	if kind=="dark": c=PAPER
	if kind=="off": c=MUTED
	txt(t,x+w*0.5,y+height*0.5-2,s,700 if kind in ["gold","mint"] else 600,c,"c",0,w-19)


func card(x,y,w,h,alpha=0.86):
	panel(x,y+4,w,h,7,Color(INK,0.28*alpha))
	panel(x,y,w,h,7,Color(PLUM,alpha))
	box(x+15,y,w-30,1,Color(PAPER,0.18))

func line(x,y,w):
	box(x,y,w,1.5,Color(PAPER,0.22))

func bar(x,y,w,h,val,c=MINT,n=10):
	var unit=float(w)/n
	var border=clampi(roundi(h*0.15),1,3)
	for i in n:
		var sx=x+unit*i
		box(sx,y,unit-1,h,INK)
		var filled=clampf(val*n-i,0,1)
		box(sx+border,y+border,unit-1-2*border,h-2*border,Color("58405b"))
		box(sx+border,y+border,(unit-1-2*border)*filled,h-2*border,c)

func check(x,y,on=true):
	panel(x-14,y-14,28,28,2,INK)
	panel(x-11,y-11,22,22,2,MINT if on else PAPER)
	if on:
		for i in 3: box(x-8+i*2,y-2+i*2,4,4,INK)
		for i in 6: box(x-4+i*2,y+3-i*2,4,4,INK)

func arrow(x,y,direction="l",c=GOLD,unit=3):
	for i in 5:
		var offset=(i-2.5)*unit if direction in ["l","u"] else (1.5-i)*unit
		var span=unit*(1+2*i)
		if direction in ["l","r"]: box(x+offset,y-span*0.5,unit,span,c)
		else: box(x-span*0.5,y+offset,span,unit,c)

func sprite(x,y,unit,rows,colors):
	for j in rows.size():
		for i in rows[j].length():
			var p=rows[j][i]
			if p!=".": box(x+i*unit,y+j*unit,unit,unit,colors[p])


func heart(x,y,unit=3,fill=1.0):
	var rows=["..####...####..",".#pppr#.#rrrd#.","#ppwrrr#rrrrrd#","#pwwrrrrrrrrrd#","#pwrrrrrrrrrrd#","#rrrrrrrrrrrdb#",".#rrrrrrrrrdb#.","..#rrrrrrrdb#..","...#rrrrrdb#...","....#rrrdb#....",".....#rdb#.....","......#b#......",".......#......."]
	var colors={"#":INK,"p":Color("ff6072"),"w":Color("fff6df"),"r":Color("ff2039"),"d":Color("df143d"),"b":Color("a81034")}
	for j in 13:
		for i in 15:
			var p=rows[j][i]
			if p!=".": box(x+(i-7.5)*unit,y+(j-6.5)*unit,unit,unit,colors[p] if (p=="#" or i<fill*15) else Color("62425e"))

func lock(x,y,unit=2):
	sprite(x-5.5*unit,y-6.5*unit,unit,["...#####...","..##www##..",".##w###w##.",".#ww#.#ww#.",".#ww#.#ww#.","###########","#wyyyyyyyy#","#wyyy#yyyy#","#yyy###yyy#","#yyyy#yyyy#","#yyyy#yyyy#","#bbbbbbbbb#","###########"],{"#":INK,"y":GOLD,"w":PAPER,"b":Color("ef9a37")})


func art(path, x, y, w, h, alpha = 1.0):
	var tex = load(path) if path is String else path
	if tex == null: return
	var ratio = minf(float(w)/tex.get_width(), float(h)/tex.get_height())
	var target = tex.get_size()*ratio
	draw_texture_rect(tex,Rect2(Vector2(2*x+w,2*y+h)-target,target*2),false,Color(1,1,1,alpha))

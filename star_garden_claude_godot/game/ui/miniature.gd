extends Control
## 도감 카드 한 장. 바탕색이 등급을, 아래 띠가 이름을 말한다.
## 버튼은 스크롤과 포커스 안에 그대로 두고, 화면에 들어온 카드만 그린다.
const D=preload("res://field/palette.gd")
const A=D.A
const Day=preload("res://ui/porcelain.gd")
var ink
var caption=""
var grade=""
var owned=false
var badge=""
var status=""
var upgrade=false
var relic=false
var wide=false
var wash
var label_px=16
var day=false
var memory=false
var portrait=false
var formation_face=false
var figure=""
var order=0
# 넓은 화면에서 왼쪽 판에 펼쳐진 카드
var chosen=false:
	set(on):
		if chosen!=on:
			chosen=on
			queue_redraw()

func mount(page,id,stamp,mark,boost):
	var item=page.catalog[id]
	relic=page.kind=="relic"
	memory=page.kind=="album"
	owned=page.has_memory(id) if memory else page.table[id].owned
	caption=item.name
	grade=item.rarity
	badge=stamp
	status=mark
	upgrade=boost
	wide=page.wide
	day=page.bright
	label_px=17 if wide else 15
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait=not memory and not relic
	var book=("album" if owned else "figures") if memory else "relics" if relic else "figures"
	ink=A.thumb(id,book)
	if memory:wash=A.gradient([Color("16245000"),Color("162450d9"),Color("162450f2")],false,[0.,.62,1.])
	return self

# 편성 창의 카드. 이름 아래에 전투력을, 편성된 칸이면 순번을 적는다.
func enlist(page,id,power,slot):
	var item=page.P.H[id]
	owned=true
	portrait=false
	formation_face=true
	caption=item.name
	grade=item.rarity
	figure=page.fmt(power)
	order=slot
	chosen=slot>0
	status="파견" if page.P.away(page.p,id) else ""
	wide=page.wide
	day=page.bright
	label_px=15
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ink=A.thumb(id,"faces")
	return self

func fit_text(value,at,px,col,weight,width,outline=0,family="body"):
	while px>A.least(value) and A.measure(value,px,weight,family)>width:px-=1
	A.draw_label(self,value,at,px,col,weight,family,1,outline,-1,Color.WHITE if day else Color("141d44"))

func seal(where,glyph,fill,n=11.):
	draw_circle(where,n+1.8,Color.WHITE if day else Color("26346e"),true,-1.,true)
	draw_circle(where,n,fill,true,-1.,true)
	A.ico(self,glyph,where,n*1.35,Color.WHITE)

func _draw():
	if not ink:return
	if memory:
		_draw_page()
		return
	var w=size.x
	var h=size.y
	var strip=47. if figure else clampf(h*.215,28.,38.)
	var top=h-strip
	var tone=A.GRADE[grade]
	# Small lists share one SD atlas. Keep the entire silhouette visible.
	if portrait:
		var aura=Color(tone,.20 if day else .37)
		draw_texture_rect(A._light,Rect2(2.,2.,w-4.,top-2.),false,aura)
		draw_texture_rect(A._light,Rect2(w*.14,top-15.,w*.72,15.),false,Color(.09,.11,.32,.38))
	elif owned:
		var n=w*.34
		var a=.55 if day else .16
		for i in (3 if grade=="UR" else 2 if grade=="SR" else 1):
			A.slab(self,Rect2(w*(.60-.36*i),4.,n*(.62-.12*i),top-4.),Color(1,1,1,a*(1.-.25*i)),0.,.32)
	var frame=Rect2(w*.13,h*.09,w*.74,top-h*.12) if relic else Rect2(5.,7.,w-10.,top-12.)
	if not owned:frame=frame.grow(-3.)
	var art=A.fit(frame,ink,Vector2(.5,.62) if relic else Vector2(.5,.5) if formation_face else Vector2(.5,1.))
	if owned:draw_texture_rect(ink,art,false)
	else:draw_texture_rect(ink,art,false,Color(.38,.47,.63,.42) if day else Color(.42,.48,.68,.62))
	var base=Color.WHITE if day else Color("1a2350")
	A.slab(self,Rect2(1.,top,w-2.,strip-1.),base,7.,0.,Color.TRANSPARENT,0,Vector4(0,0,1,1))
	draw_rect(Rect2(1.,top-1.5,w-2.,3.5),tone if owned else Color("b8c5d8") if day else Color("3c4b85"))
	var text=Color("1b2a56") if day else Color.WHITE
	if not owned:text=Color("5c6c90") if day else Color("93a3cf")
	if figure:
		fit_text(caption,Vector2(w*.5,top+14.),label_px,text,820,w-10.)
		fit_text(figure,Vector2(w*.5,top+31.),15,Color("1f6fc4") if day else Color("8fd8ff"),880,w-10.,0,"num")
	else:fit_text(caption,Vector2(w*.5,top+strip*.5+1.),label_px,text,800 if owned else 650,w-10.)
	A.grade_mark(self,grade,Vector2(5.,5.),34. if wide else 30.)
	if not owned:
		seal(Vector2(w-16.,top-14.),"lock",Color("8fa0bf") if day else Color("4b5b97"),10.)
		return
	if badge:
		var px=16 if wide else 14
		var tab=Vector2(A.measure(badge,px,900,"num")+13.,19. if wide else 17.)
		var at=Vector2(w-4.-tab.x,5.)
		A.slab(self,Rect2(at,tab),Color("1b2a56"),2.5,.2)
		A.draw_label(self,badge,at+tab*.5+Vector2(-.5,0),px,Color.WHITE,900,"num")
	if upgrade:seal(Vector2(w-17.,top-15.),"up",Color("12b98f"))
	if chosen:
		A.slab(self,Rect2(1.5,1.5,w-3.,h-3.),Color.TRANSPARENT,8.,0.,A.AQUA,4)
	if order:
		A.slab(self,Rect2(w-34.,top-29.,30.,25.),A.AQUA,5.,.18)
		A.draw_label(self,str(order),Vector2(w-19.,top-16.),18,Color("12305c"),900,"num",1)
	if status=="heart":seal(Vector2(18.,top-15.),"love",Color("ff5f83"))
	elif status=="check":seal(Vector2(18.,top-15.),"check",Color("24407f") if day else Color("5470d2"))
	elif status:
		A.slab(self,Rect2(6.,top-26.,42.,19.),Color("24407f"),3.,.2)
		fit_text(status,Vector2(27.,top-16.5),13,Color.WHITE,800,38.)

func _draw_page():
	var w=size.x
	var h=size.y
	if owned:
		draw_texture_rect(ink,A.fit(Rect2(3,3,w-6,h-6),ink),false)
		draw_texture_rect(wash,Rect2(3,h-50,w-6,47),false)
		fit_text(caption,Vector2(w*.5,h-18),15 if wide else 13,Color.WHITE,800,w-10.)
		return
	draw_texture_rect(ink,A.fit(Rect2(5.,6.,w-10.,h-57.),ink),false,Color(.62,.72,.90,.30) if day else Color(.50,.58,.86,.26))
	var base=Color.WHITE if day else Color("1a2350")
	A.slab(self,Rect2(1.,h-46.,w-2.,45.),base,7.,0.,Color.TRANSPARENT,0,Vector4(0,0,1,1))
	draw_rect(Rect2(1.,h-47.,w-2.,2.),Color("d5e0ee") if day else Color("3c4b85"))
	fit_text(caption,Vector2(w*.5,h-32),14 if wide else 13,Color("1b2a56") if day else Color.WHITE,760,w-8.)
	fit_text(status if status else "미보유",Vector2(w*.5,h-14),12,(Color("c8234c") if day else A.ROSE) if status else Color("56678d") if day else Color("93a3cf"),760,w-8.)
	seal(Vector2(w-15.,15.),"lock",Color("8fa0bf") if day else Color("4b5b97"),9.)

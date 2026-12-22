extends Control
## One hit surface and one retained drawing per print. The book only reveals
## ink near its opening. The buttons stay in the scroll and focus chains.
const D=preload("res://field/palette.gd")
const A=D.A
var ink
var foil
var tint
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
var stars=0
const Day=preload("res://ui/porcelain.gd")
var day=false
var memory=false

func mount(page,id,stamp,mark,boost):
	var item=page.catalog[id]
	relic=page.kind=="relic"
	memory=page.kind=="album"
	owned=page.has_memory(id) if memory else page.table[id].owned
	caption=item.name
	grade=item.rarity
	foil=A.GRADE[grade]
	tint=Color(item.color).lerp(foil,.48)
	stars=3 if grade=="UR" else 2 if grade=="SR" else 1
	badge=stamp
	status=mark
	upgrade=boost
	wide=page.wide
	day=page.bright
	label_px=17 if wide else 16
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var book=("album" if owned else "faces") if memory else "relics" if relic else "faces"
	ink=A.thumb(id,book)
	if day and not memory:
		wash=A.gradient([Color("18386100"),Color("234b79ee"),Color("112e56")] if owned else [Color("1c355000"),Color("53667bfa"),Color("445872")],false,[0.,.54,1.])
	elif memory:
		wash=A.gradient([Color("07132900"),Color("04143183"),Color("07142efb")],false,[0.,.43,1.])
	else:
		wash=A.gradient([Color("08152a00"),Color("07132ee9"),Color("07152aff")],false,[0.,.54,1.])
	return self

func fit_text(value,at,px,col,weight,width,outline=0):
	while px>10 and A.measure(value,px,weight)>width:px-=1
	A.draw_label(self,value,at,px,col,weight,"body",1,outline)

func bezel(where,dim,value,paint,px,solid):
	var rim=paint.lightened(.19)
	var shape=D.octagon(where,dim*.5,4.)
	var high=paint.lightened(.24) if solid else Color("15253a")
	var low=paint.darkened(.08) if solid else Color("08132b")
	draw_polygon(shape,PackedColorArray([high,high,high,low,low,low,low,high]))
	draw_polyline(D.outline(shape),Color(rim,.82 if solid else .64),.95,true)
	fit_text(value,where,px,A.INK if solid else paint,800,dim.x-3.)

func coin(where,glyph,paint,n=13.5):
	draw_circle(where,n+1.5,Color("050d20a5"),true,-1.,true)
	draw_circle(where,n,Color("15384e") if glyph!="lock" else Color("122038"),true,-1.,true)
	draw_arc(where,n,0.,TAU,24,Color(paint,.85 if glyph!="lock" else .53),1.,true)
	A.ico(self,glyph,where,n*1.46,paint)

func footer(top,cut):
	var inset=4.1 if cut>6. else 2.85
	var x=size.x-inset
	var y=size.y-inset
	var a=maxf(2.,cut-inset*.4)
	var hi=Vector2(inset,top)
	var span=Vector2(x-inset,y-top)
	var border=PackedVector2Array([hi,Vector2(x,top),Vector2(x,y-a),Vector2(x-a,y),Vector2(inset+a,y),Vector2(inset,y-a)])
	var texcoords=PackedVector2Array()
	for point in border:texcoords.append((point-hi)/span)
	draw_polygon(border,PackedColorArray([Color.WHITE]),texcoords,wash)

func _draw():
	if not ink:return
	if memory:
		_draw_page()
		return
	var w=size.x
	var h=size.y
	var cap=clampf(h*.21,30.,44.)
	var y=h-cap
	var x=w*.5
	var center=Vector2(x,y*.55)
	var face_h=y+1
	if owned:
		D.glow(self,center,Vector2(w*1.27,y*1.42),Color(tint,.58))
		# A cut arc behind the silhouette recalls the dial on the inspection stand.
		var rad=minf(x*.908,y*.539)
		for side in [-1,1]:
			var angle=PI*.5*(2+side)
			var a=angle-.94
			draw_arc(center,rad,a,a+1.88,24,Color(foil,.55),.88,true)
		for k in stars:
			var dir=Vector2.from_angle((-.64+k*.49) if k%2==0 else PI-.25)
			var p=center+dir*(rad+1.3)
			D.glow(self,p,Vector2(21.,19.),Color(foil,.77))
			D.star(self,p,6.-k,Color(foil.lightened(.66),.96),.27)
	else:
		D.glow(self,center,Vector2(w,y)*1.24,Color(tint,.14))
	var frame=Rect2(5.,6.,w-10.,face_h-8.) if relic else Rect2(2.,3.,w-4.,face_h-1.)
	if not owned:frame=frame.grow(-2.)
	var art=A.fit(frame,ink,Vector2(.5,.68))
	if day and not owned:
		draw_texture_rect(ink,art,false,Color("00000055"))
	else:
		draw_texture_rect(ink,art,false,Color.WHITE if owned else Color(.56,.61,.71,.74))
	var tail=28. if not relic else 16.
	footer(y-tail,w*.071)
	var text_pos=Vector2(x,y+cap*.50-1.)
	var line_color=Color(foil,.68 if owned else .28)
	for side in [-1.,1.]:
		var v=Vector2(side,0)
		draw_line(Vector2(x,y)+v*5.,Vector2(x,y)+v*(x-7.),line_color,1.,true)
	if owned:
		D.star(self,Vector2(x,y),4.1,foil)
		D.glow(self,Vector2(x,y),Vector2(w*.67,8.),Color(foil,.27))
	fit_text(caption,text_pos,label_px,A.MILK if owned else Color.WHITE if day else A.QUIET,735 if owned else 600,w-10.)
	var n=37. if wide else 32.
	bezel(Vector2(5.+n*.5,16.),Vector2(n,20.),grade,foil if owned else foil.darkened(.12),14 if wide else 13,true)
	if not owned:
		coin(Vector2(w-19,y-19),"lock",A.QUIET,12.5)
		return
	if upgrade:coin(Vector2(w-20.,y-19.),"up",A.MINT)
	if badge:
		var width=maxf(41.,A.measure(badge,14,800)+9.)
		bezel(Vector2(w-5-width*.5,16.),Vector2(width,21.),badge,foil,14,false)
	if status=="heart":A.ico(self,"heart",Vector2(20,y-19),25)
	elif status=="check":coin(Vector2(20,y-19),"check",A.MINT)
	elif status:bezel(Vector2(28,y-17),Vector2(45,22),status,A.SKY,13,false)

func _draw_page():
	var w=size.x
	var h=size.y
	if owned:
		draw_texture_rect(ink,A.fit(Rect2(2,2,w-4,h-4),ink),false)
	else:
		draw_texture_rect(ink,A.fit(Rect2(4,8,w-8,h-48),ink,Vector2(.5,.58)),false,Color("00000051") if day and not status else Color(.75,.82,1.,.60) if status else Color(.36,.47,.61,.78))
		A.ico(self,"lock",Vector2(w-16,17),19,Day.SLATE if day else A.QUIET)
	var rise=54 if owned else 78
	footer(h-rise,6.)
	fit_text(caption,Vector2(w*.5,h-(20 if owned else 43)),16 if wide else 14,A.MILK if owned else A.ICE,690 if owned else 660,w-6.,1)
	if not owned:fit_text(status if status else "미보유",Vector2(w*.5,h-20),14,A.ROSE if status else A.QUIET,680,w-8.)

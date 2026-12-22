extends Control
const INK=Color("101932")
const DEEP=Color("091327")
const MILK=Color("fff6df")
const GOLD=Color("f8cf8c")
const LEMON=Color("ffe2a4")
const MINT=Color("8bf2e0")
const BLUE=Color("a9c1dc")
const LILAC=Color("c6bdfa")
const ROSE=Color("ff939a")
const SMOKE=Color("7186a9")
const LINE=Color("3b4c68")
const PAPER=Color("16243d")
const C=HORIZONTAL_ALIGNMENT_CENTER
const R=HORIZONTAL_ALIGNMENT_RIGHT
const L=HORIZONTAL_ALIGNMENT_LEFT
var app
var ar
var lib
var d
var p
var W=450.
var H=950.
var zoom=1.
var wide=false
var now=0.
var page="home"
var hot=""
var pressed=""
var focus=""
var areas=[]
var fonts={}
var wraps={}
var score_t=0.
var changed=0.
var enter=0.
var direction=1
var scroll=0.
var maxscroll=0.
var msg=""
var msg_until=-1.
var navigation=[]
var safe=Rect2()
var field=Rect2()
var selected=0
var detail=""
var list_kind="vocab"
var query=""
var q={}
var answer={}
var task=""
var resume_page=""
var shown={}
var result={}
var feedback={}
var cues=[]
var banner={}
var flash_at=-100.
var ring_at=-100.
var ring_pos=Vector2.ZERO
var font_main
var font_show
var face_cache={}
var tint=Color("83dfef")
var clip_y0=0.
var clip_y1=10000.
var in_list=false

func bind(owner_node):
	app=owner_node
	ar=app.archive
	d=ar.data
	lib=app.art
	p=ar.p
	font_main=load("res://type/NotoSansKR.ttf")
	font_show=load("res://type/Cinzel.ttf")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in [400,500,600,700,800,900,-500,-600,-700,-800]: face(i)

const SEALS=["stardust","eclipse","phoenix","lily","snow","clock","night","oath","hourglass","corona","sacred"]
var seals={}
func active_seal():
	var g=app.game
	var h=app.hero
	var items=g.artifacts if app.running and g else ar.active_relics()
	var index=10 if "holyflame" in items else (9 if "sun" in items else int(d.HEROES[h].get("kit",h)))
	return seal_texture(index)

func seal_texture(index):
	if not seals.has(index):seals[index]=load("res://ui/seals/"+SEALS[index]+".svg")
	return seals[index]

func face(weight):
	if not fonts.has(weight):
		var f=FontVariation.new()
		f.base_font=font_main if weight>0 else font_show
		f.variation_opentype={0x77676874:float(abs(weight))}
		fonts[weight]=f
	return fonts[weight]

func alpha(c,a):
	return Color(c,clampf(a,0,1))

func txt(s,x,y,px=16,col=MILK,wt=600,width=-1,align=L,shadow=false):
	s=str(s)
	if s.is_empty():return
	var f=face(wt)
	var n=int(round(px))
	if width>0:
		var length=f.get_string_size(s,L,-1,n).x
		if length>width:n=max(9,floori(n*width/length))
	var pos=Vector2(snappedf(x,.5),snappedf(y+f.get_ascent(n)-f.get_height(n)*.5,.5))
	if shadow:draw_string_outline(f,pos,s,align,width,n,4,Color("081426af"))
	draw_string(f,pos,s,align,width,n,col)

func lines_for(s,px,wt,w):
	var key=str(px,"|",wt,"|",int(w),"|",s)
	if wraps.has(key):return wraps[key]
	var f=face(wt)
	var rows=[]
	for line in str(s).split("\n"):
		var current=""
		for word in line.split(" "):
			var test=(current+" "+word).strip_edges()
			if current and f.get_string_size(test,L,-1,px).x>w:
				rows.append(current)
				current=word
			else:current=test
		rows.append(current)
	if wraps.size()>500:wraps.clear()
	wraps[key]=rows
	return rows

func body(s,x,y,w,px=15,col=BLUE,wt=500,space=0.,center=false):
	var dy=space if space>0 else px*1.52
	for line in lines_for(str(s),px,wt,w):
		if y>=-dy and y<H+dy:txt(line,x,y+dy*.5,px,col,wt,w,C if center else L)
		y+=dy
	return y

func number(n,digits=0):
	var val=str(roundi(n)).pad_zeros(digits)
	var out=""
	for i in val.length():
		if i>0 and (val.length()-i)%3==0:out+=","
		out+=val[i]
	return out

func bar(a,b,col,w=1.):
	draw_line(a,b,col,w,true)

func rule(x,y,w,col=LINE):
	if w>0:bar(Vector2(x,y),Vector2(x+w,y),col)

func fill(r,c):
	draw_rect(r,c)

func poly(points,c):
	draw_colored_polygon(PackedVector2Array(points),c)

func path(points,c,w=1.4):
	draw_polyline(PackedVector2Array(points),c,w,true)

func gem(at,rx,ry,col):
	poly([at+Vector2(0,-ry),at+Vector2(rx,0),at+Vector2(0,ry),at+Vector2(-rx,0)],col)

func glint(at,r,col,rot=0.):
	var pts=PackedVector2Array()
	for i in 8:pts.append(at+Vector2.from_angle(rot+PI*i*.25)*r*(1. if i%2==0 else .25))
	draw_colored_polygon(pts,col)

func border(r,base,edge=LINE,b=6.,thick=1.):
	var a=r.position
	var end=r.end
	if b<=0:
		if base.a>0:fill(r,base)
		if edge.a>0:draw_rect(r,edge,false,thick)
		return
	b=minf(b,minf(r.size.x,r.size.y)*.45)
	var pts=PackedVector2Array([a+Vector2(b,0),Vector2(end.x,a.y),end-Vector2(0,b),end-Vector2(b,0),Vector2(a.x,end.y),a+Vector2(0,b)])
	if base.a>0:draw_colored_polygon(pts,base)
	if edge.a>0:
		pts.append(pts[0])
		draw_polyline(pts,edge,thick,true)

func disk(at,r,fill_col,rim=Color.TRANSPARENT,weight=1.):
	if fill_col.a>0:draw_circle(at,r,fill_col,true,-1,true)
	if rim.a>0:draw_arc(at,r,0,TAU,max(32,int(r*.9)),rim,weight,true)

func picture(texture,at,w,mod=Color.WHITE,angle=0.):
	if texture==null:return
	var half=Vector2(w,w*texture.get_height()/texture.get_width())*.5
	if angle!=0:
		draw_set_transform(at*zoom+safe.position,angle,Vector2.ONE*zoom)
		draw_texture_rect(texture,Rect2(-half,half*2),false,mod)
		canvas()
	else:draw_texture_rect(texture,Rect2(at-half,half*2),false,mod)

func crop(texture,rect,center=Vector2(.5,.5),portion=1.,mod=Color.WHITE):
	var size2=texture.get_size()
	var area=rect.size*minf(size2.x/rect.size.x,size2.y/rect.size.y)*portion
	var offset=(size2*center-area*.5).clamp(Vector2.ZERO,size2-area)
	draw_texture_rect_region(texture,rect,Rect2(offset,area),mod)

func canvas():
	draw_set_transform(safe.position,0.,Vector2.ONE*zoom)

func halo(center,r,c):
	picture(app.flare,center,2*r,c)

func active(id):
	return id!="" and (hot==id or focus==id or pressed==id)

func target(id,r):
	if id=="":return
	var full=r
	if in_list:r=r.intersection(Rect2(-200,clip_y0,W+400,clip_y1-clip_y0))
	if r.has_area():areas.append([id,r,in_list,full])
	if focus==id:draw_rect(r.grow(1.5),MINT,false,1.8,true)

func hit(pt):
	for i in range(areas.size()-1,-1,-1):
		if areas[i][1].has_point(pt):return areas[i][0]
	return ""

# Give only touch events a little forgiveness at small controls. A direct hit
# wins first. Do not steal movement from the field or cross the scroll mask.
func touch_hit(pt):
	var direct=hit(pt)
	if direct or page=="flight" or pt.x<0 or pt.x>W or pt.y<0 or pt.y>H:return direct
	var key=""
	var near=INF
	for a in areas:
		var b=a[1]
		if a[2] and (pt.y<clip_y0 or pt.y>clip_y1 or not b.is_equal_approx(a[3])):continue
		var pad=Vector2(clampf((50.-b.size.x)*.5,0.,7.),clampf((50.-b.size.y)*.5,0.,7.))
		if (pad.x<=0 and pad.y<=0) or not Rect2(b.position-pad,b.size+pad*2).has_point(pt):continue
		var delta=pt.distance_squared_to(pt.clamp(b.position,b.end))
		if delta<near:
			key=a[0]
			near=delta
	return key

func keycap(id,r,label,style=0,px=16,ico=""):
	var main=style==1
	var light=active(id)
	var fg=DEEP if main else (MINT if style==2 else (ROSE if style==3 else MILK))
	var bg=GOLD if main else (Color("173740") if style==2 else PAPER)
	var edge=LEMON if main else (MINT if style==2 else LINE)
	if id=="":fg=SMOKE
	if light:bg=bg.lightened(.11);edge=LEMON
	if pressed==id:bg=bg.darkened(.16)
	border(r,bg,edge,7,1.2)
	if main:
		rule(r.position.x+8,r.position.y+3,r.size.x-10,alpha(MILK,.75))
		rule(r.position.x+2,r.end.y-3,r.size.x-11,Color("c68b55"))
	if ico:
		symbol(ico,r.position+Vector2(22,r.size.y*.5),10,fg)
	txt(label,r.position.x+(28 if ico else 4),r.get_center().y,px,fg,800,r.size.x-(34 if ico else 8),C)
	target(id,r)

func roundkey(id,at,ico,r=19.,col=MILK):
	disk(at,r,Color("283853") if active(id) else Color("0d1932df"),GOLD if active(id) else alpha(BLUE,.36))
	symbol(ico,at,r*.51,col)
	target(id,Rect2(at-Vector2.ONE*(r+3),Vector2.ONE*(r+3)*2))

func symbol(k,a,r,col=GOLD):
	var u=Vector2(r,0)
	var v=Vector2(0,r)
	var w=max(1.6,r*.13)
	match k:
		"next","back","drop":
			var t=u if k=="next" else -u
			var z=v
			if k=="drop":t=v;z=u
			path([a-t*.34-z*.7,a+t*.38,a-t*.34+z*.7],col,w)
		"pause":
			for s in [-1,1]:bar(a+u*.39*s-v*.73,a+u*.39*s+v*.73,col,w*2)
		"cog":
			disk(a,r*.75,Color.TRANSPARENT,col,w)
			disk(a,r*.24,col)
			for i in 8:
				var o=u.rotated(TAU*i/8.)
				bar(a+o*.69,a+o,col,w*1.45)
		"expand":
			for x in [-1,1]:
				for y in [-1,1]:path([a+u*.4*x+v*.9*y,a+(u*x+v*y)*.9,a+u*.9*x+v*.4*y],col,w)
		"book":
			for s in [-1,1]:
				path([a+v*.78,a+u*s*.4+v*.62,a+u*s+v*.65,a+u*s-v*.74,a+u*s*.42-v*.78,a-v*.52,a+v*.78],col,w)
		"bag":
			path([a-u*.74-v*.4,a+u*.74-v*.4,a+u*.9+v*.85,a-u*.9+v*.85,a-u*.74-v*.4],col,w)
			draw_arc(a-v*.4,r*.47,PI,TAU,16,col,w,true)
			glint(a+v*.22,r*.37,col)
		"relic":
			path([a-v,a+u*.87-v*.2,a+v,a-u*.87-v*.2,a-v],col,w)
			gem(a,r*.34,r*.55,col)
		"trophy":
			path([a-u*.61-v*.88,a+u*.61-v*.88,a+u*.47,a+v*.36,a-u*.47,a-u*.61-v*.88],col,w)
			for s in [-1,1]:path([a+u*s*.6-v*.63,a+u*s-v*.63,a+u*s*.88-v*.12,a+u*s*.51],col,w)
			bar(a+v*.3,a+v*.9,col,w)
			bar(a+v*.9-u*.54,a+v*.9+u*.54,col,w)
		"hang":
			path([a-u*.24-v*.57,a-v,a+u*.29-v*.71,a-v*.24,a+u+v*.57,a-u+v*.57,a-v*.24],col,w)
		"lock":
			draw_arc(a-v*.14,r*.55,PI,TAU,16,col,w,true)
			draw_rect(Rect2(a-u*.81-v*.2,Vector2(r*1.62,r*1.12)),col)
			disk(a+v*.21,r*.18,INK)
		"heart":
			var pts=PackedVector2Array()
			for i in 32:
				var t=TAU*i/32.
				var x=sin(t)
				pts.append(a+u*x*x*x-v*(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)+2)/16.)
			poly(pts,col)
			pts.append(pts[0])
			draw_polyline(pts,col,1.,true)
			if col==ROSE:bar(a-u*.67-v*.43,a-u*.42-v*.62,alpha(MILK,.72),1.4)
		"sound","mute":
			poly([a-u-v*.32,a-u*.63-v*.32,a-u*.07-v*.84,a-u*.07+v*.84,a-u*.63+v*.32,a-u+v*.32],col)
			if k=="sound":
				for s in [.5,.92]:draw_arc(a,r*s,-1,1,14,col,w,true)
			else:
				for s in [-1,1]:bar(a+u*.2-v*.34*s,a+u*.94+v*.34*s,col,w)
		"bloom":
			for i in 5:
				var o=-v.rotated(TAU*i/5.)
				var l=o.orthogonal()
				poly([a,a+o*.54-l*.23,a+o,a+o*.54+l*.23],col)
		"cross":
			bar(a-(u+v)*.6,a+(u+v)*.6,col,w)
			bar(a-(u-v)*.6,a+(u-v)*.6,col,w)
		"check":path([a-u*.83,a-u*.24+v*.57,a+u*.88-v*.61],col,w*1.2)
		"help":txt("?",a.x-r,a.y,2*r,col,800,r*2,C)
		_:glint(a,r,col)

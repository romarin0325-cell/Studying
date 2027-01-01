extends Control
## 장의 규칙을 한눈에 보여 주는 작은 전장. 실제 전장의 칸과 길 좌표를 줄여서 그린다.
## 동료는 남색, 적은 산호색 말로만 나타낸다. 값은 journey.json의 RULES에서 읽는다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const NAVY=Color("1b2a56")
const SUN=Color("ffd23a")
const MOON=Color("7f97ff")
const SETS=[[2,8,15],[6,9,17],[0,13,16]]
var rule=""
var day=true
var still=false
var time=0.
var road:PackedVector2Array
var moon:PackedVector2Array

func setup(id,bright,quiet):
	rule=id
	day=bright
	still=quiet
	mouse_filter=MOUSE_FILTER_IGNORE
	road=PackedVector2Array([D.road(0.)])
	moon=preload("res://field/climate.gd").moon_shape(17.)
	time=1.2
	set_process(not quiet)

func _process(dt):
	time+=minf(dt,.05)
	queue_redraw()

func _draw():
	if not rule:return
	# 길 바깥 폭 640, 높이 616인 전장을 칸 안에 맞춘다.
	var k=minf(size.x/652.,size.y/634.)
	draw_set_transform((size-Vector2(720,832)*k)*.5,0.,Vector2.ONE*k)
	var a=road[0]
	var span=at(1110.)-a
	var hem=Color.WHITE if day else Color("6f82c4")
	A.slab(self,Rect2(a-Vector2(44,44),span+Vector2(88,88)),hem,34.)
	A.slab(self,Rect2(a-Vector2(35,35),span+Vector2(70,70)),Color("dfe8f5") if day else Color("3a4886"),27.)
	A.slab(self,Rect2(a+Vector2(28,28),span-Vector2(56,56)),hem,22.)
	A.slab(self,Rect2(a+Vector2(36,36),span-Vector2(72,72)),Color("a9dcc9") if day else Color("2c3f7c"),16.)
	for i in B.CELLS:
		draw_colored_polygon(D.masks[i],Color("c5e6f6") if day else Color("4b62b4"))
		draw_polyline(D.outline(D.masks[i]),Color(1,1,1,.95 if day else .30),4.,true)
	match rule:
		"empire","temple","canyon","ruins":regional()
		"shower":shower()
		"moonlit":moonlit()
		"mist":mist()
		"march":march()
	draw_set_transform(Vector2.ZERO)

func at(p):
	return D.road(fposmod(p,2220.))

func foe(p,n=25.,a=1.):
	var c=at(p)
	draw_circle(c,n+6.,Color(1,1,1,a),true,-1.,true)
	draw_circle(c,n,Color(A.CORAL,a),true,-1.,true)

func ally(i,n=25.,c=Color("2f55a8")):
	var p=D.cell(i)+Vector2(0,-2)
	draw_circle(p,n+6.,Color.WHITE,true,-1.,true)
	draw_circle(p,n,c,true,-1.,true)

func note(p,value,fill,ink,px=56):
	var info_=get_canvas_transform()
	var w=A.measure(value,px,900,"num")+px*.72
	A.slab(self,Rect2(p-Vector2(w*.5+5.,px*.66+5.),Vector2(w+10.,px*1.32+10.)),Color.WHITE,9.,.2)
	A.slab(self,Rect2(p-Vector2(w*.5,px*.66),Vector2(w,px*1.32)),fill,7.,.2)
	A.draw_label(self,value,p,px,ink,900,"num")

func shower():
	for i in 5:foe(180.+i*150.+(0. if still else time*26.),22.)
	for i in [7,11,13]:ally(i)
	var gold=Color("ffb800") if day else SUN
	for i in 5:
		var f=.62 if still else fposmod(time*.42+i*.37,1.)
		var to=Vector2(120.+i*122.,360.+110.*fposmod(i*.618,1.))
		var dir=Vector2(-.60,.80)
		var head=to-dir*420.*(1.-f)
		var a=smoothstep(0.,.15,f)*(1.-smoothstep(.80,1.,f))
		var side=dir.orthogonal()*15.
		draw_polygon(PackedVector2Array([head+side,head-side,head-dir*190.]),PackedColorArray([Color(gold,a),Color(gold,a),Color(gold,0.)]))
		D.star(self,head,40.,Color(1,1,1,a),.50,5,-.3)
		D.star(self,head,31.,Color(gold,a),.50,5,-.3)
	note(Vector2(360,610),"+%d"%B.trail_rules.shower.starlight,SUN,NAVY)

func moonlit():
	var step=0 if still else int(time/2.2)%SETS.size()
	var f=1. if still else clampf(fposmod(time,2.2)/.35,0.,1.)*(1.-clampf((fposmod(time,2.2)-1.95)/.25,0.,1.))
	for i in 3:foe(260.+i*620.+(0. if still else time*30.),22.)
	for i in SETS[step]:
		var c=D.cell(i)
		draw_colored_polygon(D.masks[i],Color(MOON,f))
		draw_polyline(D.outline(D.masks[i]),Color(1,1,1,f),9.,true)
		draw_set_transform_matrix(get_draw_base()*Transform2D(-.25,Vector2.ONE*1.75,0.,c))
		draw_colored_polygon(moon,Color(1,1,1,f))
		draw_set_transform_matrix(get_draw_base())
	note(Vector2(360,612),"+%d%%"%roundi(B.trail_rules.moonlit.power*100.),MOON,Color.WHITE)

func get_draw_base():
	var k=minf(size.x/652.,size.y/634.)
	return Transform2D(0.,Vector2.ONE*k,0.,(size-Vector2(720,832)*k)*.5)

func mist():
	var r=B.trail_rules.mist
	for i in 7:foe(60.+i*165.+(0. if still else fposmod(time*30.,165.)),22.)
	# 안개를 벗어난 길
	var y0=at(r.until).y+44.
	var y1=at(r.clear).y
	var x=at(700.).x
	draw_polygon(PackedVector2Array([Vector2(x-38,y0),Vector2(x+38,y0),Vector2(x+38,y1),Vector2(x-38,y1)]),PackedColorArray([SUN,SUN,Color(SUN,.35),Color(SUN,.35)]))
	for i in 3:
		var f=fposmod(i/3.+(0. if still else time*.35),1.)
		var y=lerpf(y0+20.,y1-16.,f)
		draw_polyline(PackedVector2Array([Vector2(x-20,y-13),Vector2(x,y+7),Vector2(x+20,y-13)]),Color(1,1,1,sin(f*PI)),12.,true)
	for i in 11:
		var c=at(-10.+i*60.)+Vector2(9.*sin((0. if still else time)*.9+i*1.7),7.*cos(i*2.1))
		var n=44.+12.*sin(i*1.3)
		draw_circle(c,n,Color(Color.WHITE if day else Color("b9c8f2"),.90),true,-1.,true)
	for i in 10:
		var c=at(12.+i*60.)+Vector2(8.*sin((0. if still else time)*.7+i*2.2),16.)
		draw_circle(c,31.,Color(Color("d6ebf7") if day else Color("8fa3dd"),.85),true,-1.,true)
	note(Vector2(268,172),"-%d%%"%roundi(r.guard*100.),Color("3b4f8f"),Color.WHITE,52)
	note(Vector2(548,392),"+%d%%"%roundi(r.open*100.),SUN,NAVY,52)

func march():
	for i in [6,8,12]:ally(i)
	var lead=0. if still else fposmod(time*95.,2220.)
	for group in 2:
		for i in 5:foe(620.+lead-group*640.-i*62.,24.)
	var tail=at(620.+lead-430.)
	for i in 3:
		var p=at(620.+lead-372.-i*62.)
		draw_circle(p,8.,Color(NAVY if day else Color.WHITE,.28),true,-1.,true)

func regional():
	var info=B.trail_rules[rule]
	var glow=Color(info.color)
	for i in [0,4,20,24]:ally(i,24.)
	if rule=="canyon":
		for i in info.cells:
			draw_colored_polygon(D.masks[i],Color("ffd15c"))
			draw_texture_rect(A.icon("rule-canyon"),A.center(D.cell(i),55.),false,NAVY)
		return
	var at_=D.cell(12)
	var k=.6 if still else fposmod(time*.42,1.)
	if rule=="ruins":
		draw_circle(at_,93.,Color("b92e54"))
		draw_texture_rect(A.icon("rule-ruins"),A.center(at_,130.),false,Color.WHITE)
		note(Vector2(360,615),"기절 %s초"%str(info.stun),Color("b92e54"),Color.WHITE,45)
	else:
		draw_arc(at_,92.+80.*k,0,TAU,44,Color(glow,1.-k),12.,true)
		draw_circle(at_,82.,NAVY)
		draw_texture_rect(A.icon("rule-"+rule),A.center(at_,112.),false,glow)
		note(Vector2(360,615),"+%d"%info.starlight if rule=="empire" else "×%d"%info.buffMultiplier,glow,NAVY)

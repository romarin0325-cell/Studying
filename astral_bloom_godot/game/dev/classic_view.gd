extends Node2D
## Developer-only native rendering of the older balance reference. The two
## lanes share the restored prints, not simulation or animation state.
const WIDTH=450.
const BOSS=[164,164,164,164,164,184,190,156,218,190,246,200]
const OFFSET=[0,0,0,0,0,0,3,1,17,13,44,11]
const WHITE=Color("fff9f1")
const INK=Color("15122d")
var lane
var art
var g
var h=900.
var t=0.
var hit=0.
var shock=0.
var shake=0.
var color=Color.WHITE
var accent=Color.WHITE
var font
var heart=PackedVector2Array()

func bind(host):
	lane=host
	art=host.art
	font=lane.ui.face(700)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var low=Vector2(0,7)
	var dip=Vector2(0,-4)
	for i in 10:
		heart.append(dip.bezier_interpolate(Vector2(-4,-10),Vector2(-13,-1),low,i/10.))
	for i in 10:
		heart.append(low.bezier_interpolate(Vector2(12,-1),Vector2(5,-10),dip,i/10.))

func begin(value):
	g=value
	h=g.height
	t=0.
	hit=0.
	shake=0.
	shock=0.
	accent=Color(g.hero.color)
	color=Color(g.stage.color)
	visible=true
	queue_redraw()

func feedback(e):
	match e.type:
		"hurt":shake=10.;hit=.55
		"bomb":shake=7.;shock=.9
		"bossDefeated":shake=12.;shock=.8
		"powerup":shock=.25

func paint(dt):
	if not g:return
	t=g.totalTime
	hit=maxf(0.,hit-dt*2.)
	shock=maxf(0.,shock-dt*1.4)
	shake=maxf(0.,shake-dt*36.)
	lane.lens.offset=Vector2(sin(t*103.),cos(t*137.)*.4)*shake
	queue_redraw()

func at(v):return Vector2(v.x,v.y)
func tone(c,a):return Color(c,clampf(a,0.,1.))
func arc(p,r,c,w=1.,a=0.,b=TAU):
	if r>0.01 and w>.01:draw_arc(p,r,a,b,clampi(int(r*.60),16,84),c,w,true)
func poly(points,body,stroke=null,w=1.5):
	var pts=PackedVector2Array(points)
	draw_colored_polygon(pts,body)
	if stroke!=null:
		pts.append(pts[0])
		draw_polyline(pts,stroke,w,true)
func star(p,r,c,count=4,turn=0.,stroke=null):
	if r<.05:return
	var pts=PackedVector2Array()
	for ix in (count*2):
		pts.append(p+Vector2.UP.rotated(turn+PI*ix/count)*r*(1. if ix%2==0 else .42))
	poly(pts,c,stroke)
func spr(tex,p,width,turn=0.,alpha=1.):
	if tex and alpha>.001:
		var dims=tex.get_size()
		dims*=width/maxf(dims.x,dims.y)
		draw_set_transform(p,turn)
		draw_texture_rect(tex,Rect2(-dims*.5,dims),false,tone(Color.WHITE,alpha))
		draw_set_transform(Vector2.ZERO)
func glow(p,r,c):
	draw_texture_rect(lane.flare,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,c)
func label(text,p,c,size):
	draw_string(font,p+Vector2(-40,size*.34),str(text),HORIZONTAL_ALIGNMENT_CENTER,80,size,c)

func _draw():
	if not g:return
	var bounds=Rect2(0,0,WIDTH,h)
	var mh=maxf(h+360.,1320.)
	var travel=clampf(g.time/g.stage.duration,0.,1.)
	draw_rect(bounds.grow(28),Color("070d1b"))
	draw_texture_rect(art.get_tex("worlds",g.stageIndex),Rect2(0,-(mh-h)*(1.-travel),WIDTH,mh),false)
	draw_rect(bounds,Color("050a193e"))
	for side in [0,1]:
		var main=Color("061021") if side==0 else Color("080c20")
		var y=h*side
		var shift=h*(.2 if side==0 else -.2)
		var a=tone(main,.6)
		var b=tone(main,.063)
		draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(WIDTH,y),Vector2(WIDTH,y+shift),Vector2(0,y+shift)]),PackedColorArray([a,a,b,b]))
	draw_rect(Rect2(0,h*.2,450,h*.6),Color("070f2010"))
	for i in 35:
		var p=Vector2(fposmod(i*97.7,450.)+sin(t*.3+i)*12.,fposmod(i*156.3+t*(21.+i%6*12.),h))
		draw_circle(p,1.+i%3*.75,tone(color,.15+sin(t+i)*.1))
	for v in g.hazards:hazard(v)
	for z in g.zones:
		var c=tone(Color("f8d8ec" if z.kind=="haven" else "c496ff"),minf(.35,z.life*.35))
		glow(at(z),z.r,c)
		arc(at(z),z.r,c,2.)
		for j in 5:star(at(z)+Vector2.RIGHT.rotated(t*.7+j*TAU/5.)*z.r*.7,5.,c)
	if g.weapon=="orbit" and (g.bombTime<=0 or not g.usesHeroBomb):
		for orb in g.orbitCenters():spr(art.get_tex("sigil"),at(orb),100.8,-t*2, .8)
	if g.weapon=="laser" and g.phase in ["wave","boss"]:
		var base=at(g.player)-Vector2(0,25)
		var w=13.+g.power*3.
		for pair in [[2*w,"f5cf792e"],[w,"ffe3a299"],[5,"ffffefe6"]]:
			draw_rect(Rect2(base.x-pair[0]*.5,0,pair[0],base.y),Color(pair[1]))
		glow(base,20,Color("ffdf82"))
	for s in g.shots:shot(s)
	for e in g.enemies:enemy(e)
	for drop in g.pickups:
		var p=at(drop)+Vector2(0,sin(t*5+drop.x)*3)
		if drop.type=="score":star(p,7,Color("fff0b3"),4,t*1.5,Color("906539"))
		else:
			draw_rect(Rect2(p-Vector2(12,12),Vector2(24,24)),Color("53d6e6" if drop.type=="power" else "ff9cb8"))
			draw_rect(Rect2(p-Vector2(12,12),Vector2(24,24)),WHITE,false,2.)
			label("P" if drop.type=="power" else "♥",p,INK,15)
	for item in g.effects:
		if item.type!="beam":effect(item)
	if g.bombTime>0:bloom()
	pilot()
	for b in g.bullets:bullet(b)
	for m in g.particles:star(at(m),m.r,tone(Color(m.color),m.life/.4),4,m.life*2.)
	if shock>0:draw_rect(bounds,tone(accent,shock*.38))
	if hit>0:draw_rect(bounds,tone(Color("ff6e8c"),hit),false,22.)

func hazard(v):
	var live=v.age>v.warn
	var line=WHITE if live else Color("ffb7f1")
	if v.get("kind")=="targetBlast":
		var progress=minf(1.,v.age/maxf(.001,v.warn))
		var p=at(v)
		if live and v.age<=v.warn+v.activeDuration:draw_circle(p,v.radius,Color("b7f4ff66"))
		else:arc(p,v.radius*(1.-progress),Color("ffe39f"),2.)
		arc(p,v.radius,line,3. if live else 1.5)
	else:
		var horizontal=v.get("axis")=="horizontal"
		var start=Vector2(0,v.x) if horizontal else Vector2(v.x,0)
		var end=start+(Vector2(WIDTH,0) if horizontal else Vector2(0,h))
		draw_line(start,end,Color("b7f4ff99" if live else "ffb7f126"),v.width)
		if live:draw_line(start,end,WHITE,3.)
		else:draw_dashed_line(start,end,line,1.,9.)

func bullet(b):
	var p=at(b)
	var c=Color(b.color)
	var scale2=44./28. if b.get("split") else 1.
	var shape=b.get("shape","")
	if shape=="heart" or shape=="diamond":
		draw_set_transform(p,0.,Vector2.ONE*scale2)
		poly(heart if shape=="heart" else PackedVector2Array([Vector2(0,9),Vector2(5,0),Vector2(0,-9),Vector2(-5,0)]),c,INK,1.7)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(p,(b.r+2.75)*scale2,INK)
		draw_circle(p,(b.r+1.5)*scale2,c)
	draw_circle(p-Vector2(.5,1)*scale2,2.5*scale2,WHITE)
	if b.get("split"):arc(p,19.+sin(b.age*7)*2.,Color("ffe6ff"))

func shot(s):
	var p=at(s)
	var a=atan2(s.vy,s.vx)+PI*.5
	var kind=s.type
	var r=s.r
	if kind=="star":
		var v=Vector2.DOWN.rotated(a)
		poly([p+v.orthogonal()*4,p+v*32,p-v.orthogonal()*4],tone(accent,.38))
		star(p,9,Color("fff5b5"),5,t*4+a,Color("5086b4"))
	elif kind in ["nightmoon","nightstar","seed","promise"]:
		glow(p,r*1.8,accent)
		if kind=="nightmoon":
			draw_circle(p,r,Color("8663c5"))
			arc(p,r,WHITE,1.7)
			star(p,r*.7,Color("efd7ff"),4,t+a)
		else:star(p,r,Color("fff0db"),4 if kind=="promise" else 5,t*2+a,Color("fff0ff"))
	elif kind=="clock":
		arc(p,8,WHITE,1.5)
		draw_polyline(PackedVector2Array([p+Vector2.UP.rotated(a)*5,p,p+Vector2(5,2).rotated(a)]),WHITE,1.5)
	elif kind=="snow":star(p,13,Color("9decff"),6,t*4+a,WHITE)
	elif kind in ["dagger","lance","ice","glass","darkglass","timehand"]:
		draw_set_transform(p,a,Vector2(1.7,1.5) if kind=="darkglass" else (Vector2.ONE*r/12. if kind=="glass" else Vector2.ONE))
		if kind in ["dagger","lance"]:
			var spear=kind=="lance"
			var c=Color("ff9e63" if spear else "b397ff")
			var w=10 if spear else 4
			draw_rect(Rect2(-r,-20,r*2,60),tone(c,.23))
			poly([Vector2(0,-40 if spear else -19),Vector2(w,6),Vector2(0,26 if spear else 14),Vector2(-w,6)],c)
			draw_line(Vector2(0,-32 if spear else -14),Vector2(0,10),WHITE,2.)
		else:
			poly([Vector2(0,-23),Vector2(7,0),Vector2(0,15),Vector2(-7,0)],Color("9decff" if kind=="ice" else ("c56cff" if kind=="darkglass" else "ffbce9")),Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	elif kind=="moon":arc(p+Vector2.DOWN.rotated(a)*4,17,Color("e8d5ff"),4.,a+PI*1.14,a+PI*1.86)
	else:
		if kind=="fire":glow(p,20,Color("ff994d"))
		draw_set_transform(p,a+(.0 if kind=="fire" else .4),Vector2(.48,1.))
		draw_circle(Vector2.ZERO,10 if kind=="fire" else 12,Color("fff0ae"))
		if kind!="fire":arc(Vector2.ZERO,12,Color("d8aaf6"),1.3)
		draw_set_transform(Vector2.ZERO)

func enemy(e):
	var big=e.get("boss",false)
	var p=at(e)
	var i=int(e.image)
	if big:
		var edge=tone(color,.44)
		for r in [73.,83.]:arc(p,r,edge)
		for j in 8:star(p+Vector2.RIGHT.rotated(t*.15+j*PI*.25)*82.,5.,edge)
	var size=BOSS[i] if big else (125 if e.get("miniboss") else (84 if e.get("elite") else (32 if e.get("offspring") else 55)))
	var shift=(OFFSET[i]+sin(e.age*2)*6) if big else sin(e.age*5)*3
	var group="bosses" if big else ("sentinels" if e.get("miniboss") else "enemies")
	var lit=e.get("flash",0)>0.
	spr(art.get_tex(group,i),p+Vector2(0,shift),size,sin(e.age)*.025 if big else sin(e.age*2)*.08,.63 if lit else 1.)
	if e.get("spawnInvincible",0)>0.:arc(p,e.r+5,Color("fff4d5"),2.)
	if e.has("special"):
		var k=int(e.special)
		arc(p,31,color,2.)
		label(ceili(e.countdown) if k==2 else ["","Ⅲ","","✿","↔","◇"][k],p-Vector2(0,38),WHITE,13)
	for j in int(e.get("marks",0)):star(p+Vector2(-6+j*12,-30),4,Color("ffbedf"))
	if lit:glow(p,16,Color.WHITE)
	if e.get("elite"):
		draw_rect(Rect2(p-Vector2(26,40),Vector2(52,3)),Color("1c102b"))
		draw_rect(Rect2(p-Vector2(26,40),Vector2(maxf(0,e.hp/e.maxHp)*52,3)),color)

func pilot():
	var p=at(g.player)
	var edge=tone(accent,.3)
	draw_set_transform(p+Vector2(0,19),0.,Vector2(1.,.32))
	arc(Vector2.ZERO,25,edge,1.5)
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		var r=PackedVector2Array()
		for j in 12:
			var a=j/11.
			r.append(p+Vector2(14*side,10)*(1-a)*(1-a)+Vector2(23*side+sin(t*4)*7,37)*a*(1-a)*2+Vector2(side*9,59)*a*a)
		draw_polyline(r,edge,1.5,true)
	var inv=g.player.invincible>0
	var alpha=.58+sin(t*20)*.26 if inv and g.bombTime<=0 else 1.
	spr(art.flight_suit(g),p,112 if g.heroIndex==7 else 82,g.player.tilt,alpha)
	if inv:arc(p,36.+sin(t*5.)*2.,tone(accent,.6))
	draw_circle(p,g.player.radius,Color("11162a"))
	arc(p,g.player.radius,Color("fff8dc"),1.6)
	draw_circle(p,2.5,Color("b6f9ff"))

func effect(f):
	var q=clampf(f.age/maxf(.001,f.life),0.,1.)
	var c=Color(f.get("color","#ffe1a3"))
	if f.type in ["celestialWarning","eventWave"]:
		var span=f.get("corridor",62) if g.isAbyss else 62
		draw_rect(Rect2(f.gap-span,78,span*2,h-78),Color("ffe1a322"))
		for x in [f.gap-span,f.gap+span]:draw_dashed_line(Vector2(x,78),Vector2(x,h),c,2.,8.)
		for x in range(25,450,32):
			if absf(x-f.gap)>span:star(Vector2(x,h-24 if f.get("bottom") else 85),7,c)
		return
	var p=Vector2(f.get("x",0.),f.get("y",0.))
	var r=f.get("radius",30.)
	match f.type:
		"barrierBreak":
			for i in 6:
				var a=i*TAU/6.+q*.3
				arc(p,r*(1+q*.7),tone(Color("b8f8ff"),1-q),2.,a,a+.55)
		"teleport":
			arc(p,r*(1.4-q*.4),tone(c,.5+q*.5),2.)
			spr(art.get_tex("bloomFx",3),p,60,0.,.5)
		"detonation":
			draw_circle(p,r,Color("ff9f492b" if f.age<f.get("wait",.75) else "ffe6bc88"))
			arc(p,r,Color("ffd199"),2.)
		"chain":
			var pts=PackedVector2Array([p])
			for j in range(1,8):
				pts.append(p.lerp(Vector2(f.tx,f.ty),j/7.)+Vector2(0 if j==7 else sin(j*12+t*40)*12,0))
			draw_polyline(pts,tone(Color("88bbff"),1-q),7.,true)
			draw_polyline(pts,tone(Color("fffbdc"),1-q),2.,true)
		"slash":
			draw_set_transform(p-Vector2(0,r*.36),.3 if f.get("alternate") else -.3,Vector2(-1. if f.get("alternate") else 1.,.667))
			var span=r*(.45+q*.45)
			arc(Vector2.ZERO,span,tone(c,(1-q)*.85),(1-q)*17+2,PI*.95,PI*1.95)
			arc(Vector2.ZERO,span,tone(WHITE,(1-q)*.85),2.,PI*.95,PI*1.95)
			draw_set_transform(Vector2.ZERO)
		_:
			arc(p,r*(.2+q),tone(c,1-q),maxf(1.,(1-q)*5.))
			star(p,r*(1-q)*.5,tone(Color("fff1c9"),1-q),6,q)

func bloom():
	var p=at(g.player)
	var age=g.bombDuration-g.bombTime
	var k=g.heroIndex
	var remain=minf(1.,g.bombTime)
	var active=k!=8 or age<g.bombInvincibility
	if active:spr(art.get_tex("sigil"),p,240+minf(age,1.)*90,t*.35,.5*remain)
	if age<1.1:
		var q=age/1.1
		spr(art.flight_suit(g),Vector2(350.-q*80,h*.43),300+q*35,-.08,sin(PI*q)*.85)
		arc(p,30+q*500,tone(accent,1-q),5.*(1-q))
	if not active:return
	var line=tone(accent,.25)
	match int(k):
		0:
			for j in 10:
				var pt=Vector2(fposmod(j*67.+t*30,450.),fposmod(t*530.+j*133.,h+200.)-100.)
				draw_line(pt-Vector2(36,95),pt,line,2.)
				star(pt,12,Color("fff0b540"),5,t)
		1:
			for d in [-1,1]:spr(art.flight_suit(g),p+Vector2(52*d,-20+sin(t*8)*14),70,d*.22,.35)
		2:spr(art.get_tex("bloomFx",0),p-Vector2(0,145+sin(age*2)*20),390,0.,.9)
		4:
			for j in 6:
				var v=Vector2.DOWN.rotated(t*.5+j*TAU/6.)
				draw_line(p+v*20,p+v*180,line,2.)
				for d in [-1,1]:draw_line(p+v*100,p+v*70+v.orthogonal()*35*d,line,2.)
		5:
			arc(p,140,line,2.)
			for j in 12:star(p+Vector2.UP.rotated(j*PI/6.-t*.4)*140,9,line)
			draw_polyline(PackedVector2Array([p+Vector2(0,-120).rotated(-t*.4),p,p+Vector2(75,35).rotated(-t*.4)]),line,2.)
		_:
			for j in 8:
				var a=t*.5+j*PI*.25
				draw_set_transform(p+Vector2.DOWN.rotated(a)*48,a,Vector2(32./75.,1))
				arc(Vector2.ZERO,75,line,2.)
			draw_set_transform(Vector2.ZERO)
	var idx=[1,-1,-1,3,2,-1,-1,3,-1][int(k)]
	if idx>=0:spr(art.get_tex("bloomFx",idx),p-Vector2(0,70),270+sin(age*3)*12,t*.15,.5*remain)
	if k in [1,5,6,8]:spr(art.get_tex("sigil"),p-Vector2(0,90),300,-t*.25,.55*remain)
	draw_rect(Rect2(0,0,450,h),tone(accent,.1*remain))

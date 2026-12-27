extends Node2D
## Render-only hit, spell and motion layers. All timing comes from the current flight.
# The dark ground a declared card lays over the world, by backdrop.
const GROUND={"prism":"081026","rose":"1d0816","glass":"140a1d","garden":"0a180f","sea":"03122a","abyss":"0a0418","dawn":"171006","candy":"1c0b1d","gold":"181003","ember":"1a0604","earth":"130c05","clock":"060a1b","stars":"04061a"}
class Sheet extends Node2D:
	var brush
	func _draw():
		if brush:brush.call(self)
var view
var g:
	get:return view.g
var H=900.
var card=0.
var ray_fade=0.
var relief=0.
var broken=false
var declared=-1.
var bodies=[]
var bolts=[]
var last_total=0.
var streaks=[]
var layers=[]
var rim=GradientTexture2D.new()

func _ready():
	view=get_parent()
	for i in 22:streaks.append([dice(i+200.)*450.,dice(i+300.)*1300.,50.+dice(i+400.)*120.,700.+dice(i+500.)*900.,.6+dice(i+600.)*1.3])
	var add=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	var ember=ShaderMaterial.new()
	ember.shader=preload("res://view/ember.gdshader")
	var white=ShaderMaterial.new()
	white.shader=preload("res://view/silhouette.gdshader")
	var fire=ShaderMaterial.new()
	fire.shader=preload("res://view/fire_front.gdshader")
	# Equal Z preserves insertion order above Stage's actors and below the damage numbers.
	for row in [
		["rush",-6,add,rush],["field",-3,ember,spell_field],
		["white",0,white,silhouettes],["ember",0,ember,embers],
		["fire",0,fire,fire_front],["light",0,add,lights],
		["flower",0,null,flower],["radiance",0,add,radiance],
		["over",0,null,overlays],["foreground",0,null,view.foreground]
	]:
		var s=Sheet.new()
		s.name=row[0].capitalize()
		s.z_index=row[1]
		s.material=row[2]
		s.brush=row[3]
		add_child(s)
		layers.append(s)
	var fade=Gradient.new()
	fade.offsets=PackedFloat32Array([0.,.36,1.])
	fade.colors=PackedColorArray([Color(1.,.16,.31,0.),Color(1.,.16,.31,0.),Color(1.,.16,.31,1.)])
	rim.gradient=fade
	rim.fill=GradientTexture2D.FILL_RADIAL
	rim.fill_from=Vector2(.5,.5)
	rim.fill_to=Vector2(1.,.5)

static func dice(n):return fposmod(sin(n*127.1+311.7)*43758.5453,1.)
static func ease3(q):return 1.-pow(1.-clampf(q,0.,1.),3.)
static func lift(c,a):return Color(c).lerp(Color.WHITE,a)
static func tint(c,a):return Color(c,clampf(a,0.,1.))
func start(run):
	H=run.height
	card=0.
	ray_fade=0.
	relief=0.
	broken=false
	declared=-1.
	last_total=run.totalTime
	bodies.clear()
	bolts.clear()

func event(e):
	match e.type:
		"stage":
			card=0.
			broken=false
		"spellDeclare":declared=0.
		"spellBreak":
			broken=true

func spell_plate():
	var plates=view.get_node("SpellStage").plates
	return plates.get(g.spell.get("backdrop","prism"),plates.prism)

# The part of this frame that the simulation really moved: nothing in a hit stop, a crawl in slow motion.
func step(dt):
	var flow=clampf(g.totalTime-last_total,0.,dt) if view.quality else dt
	last_total=g.totalTime
	var b=g.boss
	var active=g.spell and b and b.hp>0 and g.phase=="boss"
	# Card time starts after the declaration. The earliest volley arrives at 0.30 s.
	var rays=active and view.quality and int(spell_plate()[0])==4
	ray_fade=smoothstep(.02,.30,b.cardTime) if rays else 0.
	card=clampf(card+(dt*1.5 if active else -dt*2.4),0.,1.)
	# The painted world shows at full strength behind a card, so that only the card's own dark
	# ground closes in and lifts again. While flying it is half way there.
	var clear=1. if card>0. or broken else .5*(1.-view.phase_light)
	relief=move_toward(relief,clear,dt*1.5) if view.quality else 0.
	if declared>=0.:
		declared+=dt
		if declared>1.4 or not b:declared=-1.
	return flow

func repaint():
	for s in layers:s.queue_redraw()

func jolt():
	var amp=minf(18.,g.cam.shake)
	if amp<=.05:return Vector2.ZERO
	var k=floorf(g.totalTime*60.)
	return -Vector2((dice(k)*2.-1.)*amp,(dice(k+7.3)*2.-1.)*amp*.65)

func body(tex,at,size,turn,e):
	if not view.quality:return 0.
	var a=minf(.28,e.flash*5.) if e.get("boss") else minf(.75,e.flash*11.)
	if a<=.01:return 0.
	bodies.append([tex,at,size,turn,a])
	return a

func spot(c,tex,at,size,col,turn=0.):
	if col.a<.01:return
	var dim=size if size is Vector2 else Vector2(size,size)
	c.draw_set_transform(at,turn,Vector2.ONE)
	c.draw_texture_rect(tex,Rect2(-dim*.5,dim),false,col)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func rush(c):
	if not g or not view.quality:return
	var pace=1. if g.phase in ["wave","intro"] else (.4 if g.phase=="boss" else .7)
	var a=(.05+.08*pace)*(1.-.66*card)
	for s in streaks:
		var y=fposmod(s[1]+g.totalTime*s[3]*pace,H+260.)-130.
		c.draw_rect(Rect2(s[0]-s[4]*.5,y,s[4],s[2]*(.4+pace)),Color(.875,.953,1.,a))

func spell_field(c):
	if not g or not view.quality:return
	var b=g.boss
	if not b or b.hp<=0:return
	var t=g.totalTime
	var hue=Color(g.stage.color)
	if card>0. and g.spell:
		var row=spell_plate()
		var rays=int(row[0])==4
		var art=view.lib.get_tex("spellFx",2) if rays else view.lib.get_tex("spellBackdrops",int(row[0]))
		var mid=view.xy(b)+Vector2.DOWN*40. if rays else view.xy(b)
		var strength=card*lerpf(1.,.08,ray_fade)
		spot(c,art,mid,float(row[4]),tint(Color(row[1]),(.42 if rays else .62)*strength),t*row[3])
		spot(c,art,mid,row[4]*.72,tint(Color(row[2]),.3*strength),-t*row[3]*1.4)
	if b.card<0:
		for i in 2:c.draw_arc(Vector2(b.x,b.y),73.+i*10.,0.,TAU,64,tint(hue,.45),1.,true)
		return
	var ready=1.
	if not b.started:ready=clampf(1.-(b.get("startAt",0.)-g.bossClock)/1.5,0.,1.)
	var size=270.*(1. if b.started else 1.+(1.-ease3(ready))*1.4)
	var a=minf(1.,(.38 if b.started else .85)*card+(0. if b.started else .2))
	a*=lerpf(1.,.60,ray_fade)
	var ring=view.lib.get_tex("spellFx",0)
	spot(c,ring,Vector2(b.x,b.y),size,tint(lift(hue,.35),a),t*.35)
	spot(c,ring,Vector2(b.x,b.y),size*.64,tint(lift(hue,.35),a*.5),-t*.45)
	spot(c,view.app.flare,Vector2(b.x,b.y),190.,tint(hue,.18+.06*sin(t*3.)))

func silhouettes(c):
	for b in bodies:spot(c,b[0],b[1],b[2],Color(1.,1.,1.,b[4]),b[3])
	bodies.clear()

# How much light each kind of shot carries: width, height along its flight, colour.
const GLOW={"star":[34.,34.],"dagger":[24.,60.,"d9c7ff",.4],"shadowknife":[24.,60.,"7a4fd0",.4],"fire":[34.,72.,"ff9a4d"],"wing":[34.,72.,"ff86a8"],"lance":[60.,165.,"ff8a4a"],"bud":[40.,40.,"ffd27a"],"petal":[27.,35.,"ffb8d8"],"ice":[32.,68.,"9decff"],"iceshard":[22.,37.,"9decff"],"snow":[52.,52.,"a5eaff"],"glass":[37.,56.,"ffbce9"],"darkglass":[52.,68.,"c56cff"],"clock":[37.,37.,"ffc4e3"],"timehand":[30.,73.,"bcd8ff"],"nightmoon":[110.,140.,"a87dff"],"nightstar":[40.,70.,"c48bff",.5],"seed":[90.,110.,"b678ff",.8],"promise":[42.,42.,"f8d8ec"]}
func shot_glow(c):
	for s in g.shots:
		var row=GLOW.get(s.type)
		if row==null:continue
		var turn=atan2(s.vy,s.vx)+PI*.5 if s.vx or s.vy else 0.
		spot(c,view.app.flare,Vector2(s.x,s.y),Vector2(row[0],row[1]),tint(Color(row[2]) if row.size()>2 else view.tint,(row[3] if row.size()>3 else .9)*.55),turn)

func wire_glow(c):
	# Follow the same bends as the white core, including the jump to the next target.
	for bolt in bolts:
		var b=bolt[0]
		var power=b.life/b.max
		var width=bolt[2]
		var hue=Color(b.color)
		c.draw_polyline(bolt[1],tint(hue,power*.16),width*2.4,true)
		c.draw_polyline(bolt[1],tint(hue,power*.24),width*1.58,true)
		c.draw_polyline(bolt[1],tint(hue,power*.4),width*.86,true)
		spot(c,view.app.flare,Vector2(b.tx,b.ty),66.,tint(Color(b.color),power))
	bolts.clear()
	# Trace each segment as the fifth star closes the constellation.
	for f in g.effects:
		if f.type!="starline" or not f.get("points"):continue
		var a=clampf((f.life-f.age)/.5,0.,1.)
		var n=f.points.size()-1
		var reach=clampf(f.age/.22,0.,1.)*n
		for i in n:
			var k=clampf(reach-i,0.,1.)
			if k<=0.:break
			var from=Vector2(f.points[i].x,f.points[i].y)
			var to=from.lerp(Vector2(f.points[i+1].x,f.points[i+1].y),k)
			c.draw_line(from,to,Color(.35,.78,1.,a*.4),14.,true)
			c.draw_line(from,to,tint(view.tint,a*.7),5.,true)
		for q in f.points:spot(c,view.app.flare,Vector2(q.x,q.y),82.,Color(.91,.99,1.,a*.9))

func warm(col):return col.r>.784 and col.b<col.r-.157 and col.g>.353

# The normal hurt burst and the counterattack share the same origin.
# Keep the painted central flame, but give the entire hit a single front.
func counter_hit(r):
	return g.kit==2 and g.player.lives>0 and r.radius==160 and r.color=="#ffffff"

func counter_core(b):
	return g.kit==2 and ((b.size==240 and b.color=="#ff9a55") or (b.size==90 and b.color==g.hero.color and g.player.lives>0))

func fire_front(c):
	if not g or not view.quality or g.kit!=2:return
	for r in g.fx.rings:
		if r.style!="counter":continue
		var radius=Vector2.ONE*r.radius
		c.draw_texture_rect(view.lib.get_tex("combatFx",0),Rect2(view.xy(r)-radius,radius*2.),false,Color(1.-r.life/r.max,0,0))

func cinders(c,r):
	var t=1.-r.life/r.max
	var center=view.xy(r)
	var front=r.radius*(1.-.91*pow(1.-minf(1.,t*2.15),2.3))
	var flash=1.-smoothstep(0.,.21,t)
	spot(c,view.lib.get_tex("spellFx",2),center,425.,tint(Color("ffbe64"),flash))
	spot(c,view.app.flare,center,Vector2(680.,57.),tint(Color("ffede3"),flash))
	var tex=view.lib.get_tex("combatFx",0)
	for i in 40:
		var n=dice(i+107.)
		var dir=Vector2.from_angle(i*TAU/40.+n*.12)
		var dist=front*(.52+.4*n)
		var at=center+dir*dist
		var a=smoothstep(.02,.3,t)*(1.-smoothstep(.36+n*.23,1.,t))
		spot(c,tex,at,Vector2(68.+108.*n,151.+126.*n),tint(Color("ff943d"),a*.78),dir.angle()+PI*.5+t*.22)
	for i in 94:
		var n=dice(i+37.)
		var dir=Vector2.from_angle(i*2.4)
		var u=clampf((t-.14*n)/(1.-.14*n),0.,1.)
		var at=center+dir*ease3(u)*r.radius*(.39+.6*dice(i+61.))-Vector2.DOWN*37.*u*u
		var end=at-dir*(5.+n*29.)*(1.-u)+Vector2.DOWN*7.*u
		var a=sin(PI*u)
		c.draw_line(end,at,tint(Color("ff7921"),a*.72),1.4+n*1.8,true)
		spot(c,view.app.flare,at,13.+n*12.,tint(Color("ffb735"),a))
		c.draw_line(at,at-dir*4.,tint(Color("fff7ce"),a),1.7,true)

# Glass chimes, paired echoes and opening buds use the colours of their shots.
func colored_ripple(c,r,q):
	var at=view.xy(r)
	var radius=r.radius*(.25+.75*ease3(q))
	var small=r.color=="#fff1c8"
	var hue=Color("ffac42") if small else Color("f565bc") if r.color=="#ffe6f6" else Color("d359e9")
	var width=1.5 if small else 2.6
	var a=1.-q
	for band in [[4.6,.065],[2.4,.14],[1.,.63]]:
		c.draw_arc(at,radius,0.,TAU,64,tint(hue,a*band[1]),maxf(.75,band[0]*width*a),true)
	var count=5 if small else 12
	for i in count:
		var dir=Vector2.from_angle(TAU*i/count+q*.23)
		var p=at+dir*radius
		spot(c,view.app.flare,p,11. if small else 27.,tint(hue,a*.86))
		view_star(c,p,2.5 if small else 4.5,tint(Color("ffe4ae") if i%2 else Color("ffb9ed"),a),dir.angle())

func embers(c):
	if not g or not view.quality:return
	shot_glow(c)
	wire_glow(c)
	var fire=view.lib.get_tex("combatFx",0)
	var wave=view.lib.get_tex("combatFx",2)
	for b in g.fx.blasts:
		if b.age<0 or counter_core(b):continue
		var q=b.age/b.life
		var col=Color(b.color)
		var at=Vector2(b.x,b.y)
		var span=b.size*(.6+1.6*ease3(q))*2.
		if not warm(col):spot(c,fire,at,b.size*(.5+.9*ease3(q/.5))*1.2,tint(col,1. if q<.3 else 1.-(q-.3)/.7),b.rot+q*.5)
		spot(c,wave,at,span,tint(lift(col,.4),(1.-q)*.8))
	for s in g.cancels:
		var near=18. if s.age<.28 else 12.
		spot(c,view.app.flare,Vector2(s.x,s.y),near*1.5,tint(Color("ffd86b") if s.value else Color("6d7690"),.9))

func lights(c):
	if not g or not view.quality:return
	var fire=view.lib.get_tex("combatFx",0)
	for b in g.fx.blasts:
		if b.age<0 or counter_core(b) and b.size<100.:continue
		var q=b.age/b.life
		var at=Vector2(b.x,b.y)
		if b.age<.07:spot(c,view.app.flare,at,b.size*1.4,tint(Color.WHITE,1.-b.age/.07))
		if warm(Color(b.color)):spot(c,fire,at,b.size*(.5+.9*ease3(q/.5))*1.2,tint(Color.WHITE,1. if q<.3 else 1.-(q-.3)/.7),b.rot+q*.5)
	for r in g.fx.rings:
		if r.style=="counter":
			cinders(c,r)
			continue
		if counter_hit(r):continue
		var q=1.-r.life/r.max
		if r.color in ["#f8dfef","#ffe6f6","#fff1c8"]:
			colored_ripple(c,r,q)
			continue
		c.draw_arc(Vector2(r.x,r.y),maxf(1.,r.radius*(.25+.75*ease3(q))),0.,TAU,clampi(int(r.radius*.6),24,96),tint(Color(r.color),(1.-q)*.9),maxf(.6,r.width*(1.-q)),true)
	for s in g.fx.sparks:
		var at=Vector2(s.x,s.y)
		var end=at-Vector2(s.vx,s.vy)*.032
		var a=clampf(s.life/s.max,0.,1.)
		c.draw_line(at,end,tint(Color(s.color),a),s.w*1.6,true)
		c.draw_line(at,end,tint(Color.WHITE,a),maxf(.6,s.w*.6))
	for s in g.cancels:view_star(c,Vector2(s.x,s.y),4.6,Color("fff6cf") if s.value else Color("8d95ab"),s.age*6.)
	if declared>=0. and g.boss:
		var q=declared/1.4
		c.draw_arc(Vector2(g.boss.x,g.boss.y),40.+q*400.,0.,TAU,96,tint(Color(g.stage.color),(1.-q)*.8),4.,true)

func view_star(c,at,r,col,turn):
	var pts=PackedVector2Array()
	for i in 8:pts.append(at+Vector2.from_angle(turn+i*PI*.25)*r*(.38 if i%2 else 1.))
	c.draw_colored_polygon(pts,col)

func flower(c):
	if not g or g.bombTime<=0 or g.bombKind!="hero" or g.kit!=3 or not g.bombState:return
	var t=g.bombElapsed
	var a=smoothstep(0.,.25,t)*smoothstep(0.,.38,g.bombTime)
	var center=Vector2(g.bombState.pillarX,H*.44)
	var size=158.*(.62+.38*ease3(t*1.8))*(1.+.022*sin(t*4.))
	# Fade the painted petals as one surface, above the target and its hit silhouette.
	spot(c,view.app.flare,center,size*2.,tint(Color("fff1bc"),.85*a))
	spot(c,view.lib.get_tex("bloomFx",3),center,size,Color(.98,1.,1.05,.98*a),.09*sin(t*1.7))

func radiance(c):
	if not g or g.bombTime<=0 or g.bombKind!="hero":return
	var t=g.bombElapsed
	if g.kit==3 and g.bombState:
		var center=Vector2(g.bombState.pillarX,H*.44)
		var a=smoothstep(0.,.25,t)*smoothstep(0.,.38,g.bombTime)
		var sun=Color("fff1af")
		var spark=view.lib.get_tex("combatFx",1)
		spot(c,spark,center,72.+18.*sin(t*5.),tint(Color.WHITE,a*.76))
		if not view.quality:return
		var r=81.*(.62+.38*ease3(t*1.8))
		spot(c,view.app.flare,center,76.,tint(sun,a*(.23+.12*sin(t*5.))))
		spot(c,view.lib.get_tex("combatFx",2),center,3.17*r,tint(sun,.83*a))
		for i in 4:
			var dir=Vector2.from_angle(i*PI*.5)
			var at=center+dir*(r+18.)
			spot(c,view.app.flare,at,Vector2(105.,5.),tint(sun,a),dir.angle())
			spot(c,spark,at,37.,tint(Color.WHITE,a))
		for i in 23:
			var u=fposmod(i*.617+t*(.4+.22*dice(i)),1.)
			var at=center+Vector2((dice(i+11.)-.5)*138.+sin(i+u*5.)*11.,82.-u*322.)
			var glow=a*sin(PI*u)
			spot(c,view.app.flare,at,Vector2(5.,29.),tint(sun,glow))
			spot(c,spark,at,11.+dice(i+9.)*19.,tint(Color.WHITE,glow))
	elif g.kit==0 and t>2.86:
		finale(c,t)

func finale(c,t):
	var at=Vector2(225.,H*.34)
	var charge=clampf((t-2.86)/.44,0.,1.)
	var age=maxf(0.,t-3.3)
	var wave=ease3(age/.54)
	var burst=exp(-absf(t-3.3)*12.)
	var power=charge*(1.-smoothstep(.01,.42,age))
	var ice=Color("8ce5ff")
	var spark=view.lib.get_tex("combatFx",1)
	spot(c,spark,at,64.+127.*charge+191.*burst,tint(Color.WHITE,power),.08*t)
	if not view.quality:return
	spot(c,view.lib.get_tex("combatFx",3),at,162.+82.*charge,tint(Color.WHITE,power*.8),-.25*t)
	spot(c,view.lib.get_tex("spellFx",2),at,226.+burst*320.+wave*474.,tint(ice,burst*.95),t*.12)
	if t<3.3:return
	var fade=1.-smoothstep(.04,.53,age)
	spot(c,view.app.flare,at,Vector2(1040.,32.+112.*burst),tint(Color.WHITE,fade))
	spot(c,view.app.flare,at,Vector2(47.+burst*39.,842.),tint(ice,fade))
	spot(c,view.lib.get_tex("combatFx",2),at,126.+wave*1160.,tint(ice,fade))
	for i in 32:
		var n=dice(i+73.)
		var dir=Vector2.from_angle(i*TAU/32.+n*.085)
		var p=at+dir*(33.+wave*(245.+n*139.))
		var tail=p-dir*(28.+106.*n)*(1.-wave*.63)
		spot(c,view.app.flare,(tail+p)*.5,Vector2(tail.distance_to(p)*2.2,13.+n*22.),tint(ice,fade),dir.angle())
		c.draw_line(tail,p,tint(Color.WHITE,fade),1.4+n*2.,true)
		spot(c,spark,p,45.+68.*n,tint(Color.WHITE,fade),dir.angle())

func overlays(c):
	if not g or not view.quality:return
	var shift=view.camera.position-Vector2(225.,H*.5)
	if g.cam.flash>0.:
		c.draw_rect(Rect2(shift.x-22.,shift.y-22.,494.,H+44.),tint(Color(g.cam.flashColor),minf(.85,g.cam.flash)))
	var low=.14+.1*sin(g.totalTime*5.) if g.player.lives<=1 and g.phase in ["wave","boss","warning"] else 0.
	var edge=maxf(low,view.hurt_flash*.7)
	if edge>0.:c.draw_texture_rect(rim,Rect2(shift.x-150.,shift.y-H*.17,750.,H*1.34),false,Color(1.,1.,1.,edge))

extends Node2D
## Impact layer. It paints what the web edition paints when something is hit, breaks or is declared.
## It reads the simulation and never writes to it. Every part can be switched off to compare.
const PARTS=[["hit","타격"],["blast","폭발과 번쩍임"],["boss","보스 연출"],["blade","루나의 칼"],["speed","속도감"],["sound","소리"]]
static var on={"hit":true,"blast":true,"boss":true,"blade":true,"speed":true,"sound":true}
const BACK=20.
const HALF=.84
# The dark ground a declared card lays over the world, by backdrop.
const GROUND={"prism":"081026","rose":"1d0816","glass":"140a1d","garden":"0a180f","sea":"03122a","abyss":"0a0418","dawn":"171006","candy":"1c0b1d","gold":"181003","ember":"1a0604","earth":"130c05","clock":"060a1b","stars":"04061a"}
class Sheet extends Node2D:
	var brush
	func _draw():
		if brush:brush.call(self)
var view
var g
var H=900.
var card=0.
var relief=0.
var broken=false
var declared=-1.
var cleared={}
var reach_glow=0.
var bodies=[]
var last_total=0.
var flow=0.
var cuts=JSON.parse_string(FileAccess.get_file_as_string("res://data/luna-cut.json"))
var sheet=load("res://art/feel/luna-cut.png")
var streaks=[]
var layers={}
var rim=GradientTexture2D.new()

func _ready():
	view=get_parent()
	for i in 22:streaks.append([dice(i+200.)*450.,dice(i+300.)*1300.,50.+dice(i+400.)*120.,700.+dice(i+500.)*900.,.6+dice(i+600.)*1.3])
	var add=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	var ember=ShaderMaterial.new()
	ember.shader=preload("res://view/feel_ember.gdshader")
	var white=ShaderMaterial.new()
	white.shader=preload("res://view/feel_white.gdshader")
	for row in [["rush",-6,add,rush],["field",-3,ember,spell_field],["white",0,white,silhouettes],["ember",0,ember,embers],["light",0,add,lights],["over",4,null,overlays]]:
		var s=Sheet.new()
		s.name=row[0].capitalize()
		s.z_index=row[1]
		s.material=row[2]
		s.brush=row[3]
		add_child(s)
		layers[row[0]]=s
	var fade=Gradient.new()
	fade.offsets=PackedFloat32Array([0.,.36,1.])
	fade.colors=PackedColorArray([Color(1.,.16,.31,0.),Color(1.,.16,.31,0.),Color(1.,.16,.31,1.)])
	rim.gradient=fade
	rim.fill=GradientTexture2D.FILL_RADIAL
	rim.fill_from=Vector2(.5,.5)
	rim.fill_to=Vector2(1.,.5)

static func has(part):return on[part]
static func dice(n):return fposmod(sin(n*127.1+311.7)*43758.5453,1.)
static func ease3(q):return 1.-pow(1.-clampf(q,0.,1.),3.)
static func lift(c,a):return Color(c).lerp(Color.WHITE,a)
static func tint(c,a):return Color(c,clampf(a,0.,1.))
func lit(part):return on[part] and view.quality

func start(run):
	g=run
	H=run.height
	card=0.
	relief=0.
	broken=false
	declared=-1.
	cleared={}
	reach_glow=0.
	last_total=run.totalTime
	bodies.clear()

func event(e):
	match e.type:
		"stage":
			card=0.
			broken=false
		"spellDeclare":declared=0.
		"spellBreak":
			cleared={"t":0.,"bonus":int(e.get("bonus",0)),"timeout":e.get("timeout",false)}
			broken=true

# The part of this frame that the simulation really moved: nothing in a hit stop, a crawl in slow motion.
func step(dt):
	flow=clampf(g.totalTime-last_total,0.,dt) if on.speed else dt
	last_total=g.totalTime
	var b=g.boss
	var active=g.spell and b and b.hp>0 and g.phase=="boss"
	card=clampf(card+(dt*1.5 if active else -dt*2.4),0.,1.)
	# The painted world shows at full strength behind a card, so that only the card's own dark
	# ground closes in and lifts again. While flying it is half way there.
	var clear=1. if on.boss and (card>0. or broken) else (.5*(1.-view.phase_light) if on.speed else 0.)
	relief=move_toward(relief,clear,dt*1.5)
	if declared>=0.:
		declared+=dt
		if declared>1.4 or not b:declared=-1.
	if cleared:
		cleared.t+=dt
		if cleared.t>1.6:cleared={}
	return flow

func repaint():
	for s in layers.values():s.queue_redraw()

func jolt():
	var amp=minf(18.,g.cam.shake)
	if amp<=.05:return Vector2.ZERO
	var k=floorf(g.totalTime*60.)
	return -Vector2((dice(k)*2.-1.)*amp,(dice(k+7.3)*2.-1.)*amp*.65)

func body(tex,at,size,turn,e):
	var a=minf(.28,e.flash*5.) if e.get("boss") else minf(.75,e.flash*11.)
	if a>.01:bodies.append([tex,at,size,turn,a])

func spot(c,tex,at,size,col,turn=0.):
	if col.a<.01:return
	var dim=size if size is Vector2 else Vector2(size,size)
	c.draw_set_transform(at,turn,Vector2.ONE)
	c.draw_texture_rect(tex,Rect2(-dim*.5,dim),false,col)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func rush(c):
	if not g or not lit("speed"):return
	var pace=1. if g.phase in ["wave","intro"] else (.4 if g.phase=="boss" else .7)
	var a=(.05+.08*pace)*(1.-.66*card)
	for s in streaks:
		var y=fposmod(s[1]+g.totalTime*s[3]*pace,H+260.)-130.
		c.draw_rect(Rect2(s[0]-s[4]*.5,y,s[4],s[2]*(.4+pace)),Color(.875,.953,1.,a))

func spell_field(c):
	if not g or not lit("boss"):return
	var b=g.boss
	if not b or b.hp<=0:return
	var t=g.totalTime
	var hue=Color(g.stage.color)
	if card>0. and g.spell:
		var row=view.get_node("SpellStage").plates
		row=row.get(g.spell.get("backdrop","prism"),row.prism)
		var rays=int(row[0])==4
		var art=view.lib.get_tex("spellFx",2) if rays else view.lib.get_tex("spellBackdrops",int(row[0]))
		var mid=Vector2(b.x,b.y+40.)
		spot(c,art,mid,float(row[4]),tint(Color(row[1]),(.42 if rays else .62)*card),t*row[3])
		spot(c,art,mid,row[4]*.72,tint(Color(row[2]),.3*card),-t*row[3]*1.4)
	if b.card<0:
		for i in 2:c.draw_arc(Vector2(b.x,b.y),73.+i*10.,0.,TAU,64,tint(hue,.45),1.,true)
		return
	var ready=1.
	if not b.started:ready=clampf(1.-(b.get("startAt",0.)-g.bossClock)/1.5,0.,1.)
	var size=270.*(1. if b.started else 1.+(1.-ease3(ready))*1.4)
	var a=minf(1.,(.38 if b.started else .85)*card+(0. if b.started else .2))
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

# Chain bolts and Lumi's joined stars are thin wires without this.
func wire_glow(c):
	for b in g.fx.beams:
		var a=b.life/b.max
		c.draw_line(Vector2(b.x,b.y),Vector2(b.tx,b.ty),tint(Color(b.color),a*.8),b.width*2.4,true)
		spot(c,view.app.flare,Vector2(b.tx,b.ty),66.,tint(Color(b.color),a))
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

func embers(c):
	if not g:return
	if lit("hit"):
		shot_glow(c)
		wire_glow(c)
	if not lit("blast"):return
	var fire=view.lib.get_tex("combatFx",0)
	var wave=view.lib.get_tex("combatFx",2)
	for b in g.fx.blasts:
		if b.age<0:continue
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
	if not g:return
	if lit("blast"):
		var fire=view.lib.get_tex("combatFx",0)
		for b in g.fx.blasts:
			if b.age<0:continue
			var q=b.age/b.life
			var at=Vector2(b.x,b.y)
			if b.age<.07:spot(c,view.app.flare,at,b.size*1.4,tint(Color.WHITE,1.-b.age/.07))
			if warm(Color(b.color)):spot(c,fire,at,b.size*(.5+.9*ease3(q/.5))*1.2,tint(Color.WHITE,1. if q<.3 else 1.-(q-.3)/.7),b.rot+q*.5)
		for r in g.fx.rings:
			var q=1.-r.life/r.max
			c.draw_arc(Vector2(r.x,r.y),maxf(1.,r.radius*(.25+.75*ease3(q))),0.,TAU,clampi(int(r.radius*.6),24,96),tint(Color(r.color),(1.-q)*.9),maxf(.6,r.width*(1.-q)),true)
		for s in g.fx.sparks:
			var at=Vector2(s.x,s.y)
			var end=at-Vector2(s.vx,s.vy)*.032
			var a=clampf(s.life/s.max,0.,1.)
			c.draw_line(at,end,tint(Color(s.color),a),s.w*1.6,true)
			c.draw_line(at,end,tint(Color.WHITE,a),maxf(.6,s.w*.6))
		for s in g.cancels:view_star(c,Vector2(s.x,s.y),4.6,Color("fff6cf") if s.value else Color("8d95ab"),s.age*6.)
	if on.blade:
		for f in g.effects:
			if f.type=="slash":slash(c,f,true)
			elif f.type=="wound":wound(c,f,true)
		if g.weapon=="melee" and g.phase in ["wave","boss"] and g.bombTime<=0:marks(c)
	if lit("boss") and declared>=0. and g.boss:
		var q=declared/1.4
		c.draw_arc(Vector2(g.boss.x,g.boss.y),40.+q*400.,0.,TAU,96,tint(Color(g.stage.color),(1.-q)*.8),4.,true)

func view_star(c,at,r,col,turn):
	var pts=PackedVector2Array()
	for i in 8:pts.append(at+Vector2.from_angle(turn+i*PI*.25)*r*(.38 if i%2 else 1.))
	c.draw_colored_polygon(pts,col)

# ---- Luna's cut. The pictures are baked so that their rim is exactly her reach.
func piece(c,o,radius,look,index,a,flip=1.):
	var rows=cuts.get(look)
	if a<=.01 or not rows or index>=rows.size():return
	var r=rows[index]
	c.draw_set_transform(o,0.,Vector2(flip,1.))
	c.draw_texture_rect_region(sheet,Rect2(r[4]*radius,r[5]*radius,r[6]*radius,r[7]*radius),Rect2(r[0],r[1],r[2],r[3]),Color(1.,1.,1.,minf(1.,a)))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func streak(c,a,b,width,power,glow,shade):
	var span=a.distance_to(b)
	if span<2. or width<=0. or power<=0.:return
	var r=cuts["streak" if glow else "streak-shade"][0]
	var w=span/.9
	var h=width*1.6
	c.draw_set_transform((a+b)*.5,(b-a).angle(),Vector2.ONE)
	c.draw_texture_rect_region(sheet,Rect2(-w*.5,-h*.5,w,h),Rect2(r[0],r[1],r[2],r[3]),Color(1.,1.,1.,minf(1.,power if glow else power*shade)))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

# Called twice: first the violet-black under the cut, then its light.
func slash(c,f,glow):
	var p=f.follow if f.get("follow") else f
	var heavy=int(f.beat)==2
	var out=clampf((f.age-.09)/(f.life-.09),0.,.999)
	var gone=1.-out*out*.6
	var i=int(f.age/.09*4.) if f.age<.09 else 3+int(out*6.)
	var at=Vector2(p.x,p.y)
	var o=at+Vector2(0.,BACK)
	var R=f.radius
	if f.get("shadow"):
		if glow:
			piece(c,o,R,"full-shadow",i,gone,-1.)
			piece(c,o,R,"thin",i,gone,-1.)
		else:
			var q=clampf(f.age/f.life,0.,1.)
			var dart=ease3(q*3.)
			var fade=clampf((1.-q)*2.2,0.,1.)
			for k in [3,2,1,0]:
				var s=maxf(0.,dart-k*.16)
				spot(c,view.actor_tex,at+Vector2(50.*s,-62.*s),82.,Color(.46,.29,.8,(.16 if k else .85)*fade),.22)
		return
	var flip=-1. if int(f.beat)==1 else 1.
	var look="full" if heavy else "thin"
	piece(c,o,R,look if glow else look+"-shade",i,gone*(1. if glow else (.7 if heavy else .55)),flip)
	if not heavy:return
	for side in [-1.,1.]:
		var age=f.age-(.01 if side>0. else .06)
		var open=ease3(age/.09)
		var shut=ease3((age-.12)/.16)
		if age<=0. or shut>=1.:continue
		var a=o+Vector2(-side*R*.42,-R*.2)
		var d=Vector2(side*R,-R*.58)
		streak(c,a+d*shut,a+d*open,40.*(1.-shut)+5.,1.,glow,.8)

func wound(c,f,glow):
	var age=f.age-f.get("delay",0.)
	var w=clampf(age/(f.life-f.get("delay",0.)),0.,1.)
	if age<0. or w>=1.:return
	var p=f.follow if f.get("follow") else f
	var at=Vector2(p.x,p.y)
	var span=f.radius*1.35
	var u=Vector2.from_angle(f.angle)
	streak(c,at+u*span*(-1.+2.*ease3((w-.35)/.65)),at+u*span*(-1.+2.*ease3(w*6.)),(34. if f.get("deep") else 26.)*(1.-w)+4.,1.-w*w,glow,.9)
	var turn=f.angle
	if f.get("deep") and not f.get("shadow"):
		turn+=1.25
		var v=Vector2.from_angle(turn)
		streak(c,at-v*span*.8,at+v*span*(-.8+1.6*ease3((w-.1)*5.)),13.*(1.-w)+2.,(1.-w)*.9,glow,.7)
	var r=cuts["shatter" if glow else "shatter-shade"][0]
	var size=f.radius*(1.1+1.2*ease3(w))
	var a=(1.-w*w)*(.6 if f.get("shadow") else 1.)*(1. if glow else .7)
	c.draw_set_transform(at,turn+w*.4,Vector2.ONE)
	c.draw_texture_rect_region(sheet,Rect2(-size*.5,-size*.5,size,size),Rect2(r[0],r[1],r[2],r[3]),Color(1.,1.,1.,a))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

# Three short marks on the rim of her reach, only while an enemy is close but not yet within it.
func marks(c):
	var p=g.player
	var R=g.meleeReach(g)
	var near=0.
	for e in g.enemies:
		if e.hp>0 and e.y<p.y:near=maxf(near,clampf(1.15-(Vector2(e.x-p.x,e.y-p.y-BACK).length()-e.r-R)/130.,0.,1.))
		if g.meleeTarget(g,e,R):
			near=0.
			break
	reach_glow+=(near-reach_glow)*.2
	if reach_glow<.02:return
	for m in [[-HALF+.1,.1],[0.,.07],[HALF-.1,.1]]:
		for w in [[6.,.3,"c7a4ff"],[2.,1.,"f3ebff"]]:
			c.draw_arc(Vector2(p.x,p.y+BACK),R-1.,m[0]-m[1]-PI*.5,m[0]+m[1]-PI*.5,10,tint(Color(w[2]),reach_glow*.8*w[1]),w[0],true)

# ---- on top of everything, never shaken
func overlays(c):
	if not g:return
	var shift=view.camera.position-Vector2(225.,H*.5)
	if on.boss and cleared:clear_words(c,shift)
	if lit("blast") and g.cam.flash>0.:
		c.draw_rect(Rect2(shift.x-22.,shift.y-22.,494.,H+44.),tint(Color(g.cam.flashColor),minf(.85,g.cam.flash)))
	if lit("blast"):
		var low=.14+.1*sin(g.totalTime*5.) if g.player.lives<=1 and g.phase in ["wave","boss","warning"] else 0.
		var edge=maxf(low,view.hurt_flash*.7)
		if edge>0.:c.draw_texture_rect(rim,Rect2(shift.x-150.,shift.y-H*.17,750.,H*1.34),false,Color(1.,1.,1.,edge))

func clear_words(c,shift):
	var q=cleared.t/1.6
	var perfect=cleared.bonus>0
	var pop=1.+.7*(1.-ease3(q/.1))
	var a=minf(1.,minf(q*14.,(1.-q)*3.))
	if a<=0.:return
	var font=view.app.ui.face(900)
	c.draw_set_transform_matrix(Transform2D(Vector2(pop,0.),Vector2(-.14*pop,pop),shift+Vector2(225.,H*.3-ease3(q)*16.)))
	var rows=[["시간 초과" if cleared.timeout else "페이즈 클리어",0.,22 if perfect else 28,"ffffff"]]
	if perfect:rows+=[["퍼펙트!",44.,44,"ffdc3d"],["+"+view.app.ui.number(cleared.bonus),74.,24,"ffffff"]]
	for r in rows:c.draw_string_outline(font,Vector2(-225.,r[1]),r[0],HORIZONTAL_ALIGNMENT_CENTER,450.,r[2],int(r[2]*.28),Color(Color("17307f"),a))
	for r in rows:c.draw_string(font,Vector2(-225.,r[1]),r[0],HORIZONTAL_ALIGNMENT_CENTER,450.,r[2],Color(Color(r[3]),a))
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

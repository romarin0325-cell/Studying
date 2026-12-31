extends Node2D
## A narrow proscenium above the road. All motion follows Field.clock.
## It never reads battle RNG, installs collision shapes or changes targets.
const D=preload("res://field/palette.gd")
const A=D.A
const Scenery=preload("res://core/scenery.gd")
const NAMES=Scenery.NAMES
const HINGE=preload("res://field/bough.gdshader")
const INKS={0:Color("8ebada"),3:Color("5baf81"),4:Color("398ec9"),5:Color("b6749a"),6:Color("637dc7"),7:Color("ce7557"),8:Color("b9a4de")}
var view
var world=0
var light=false
var morning=false
var still=false
var trim=false
var atlas
var sky:ShaderMaterial
var t=0.
var glints=[]
var shoal=[]
var veil
var ready_art=false

static func source(place):
	return Scenery.source(place)

func bind(arena,region):
	view=arena
	world=region.world
	morning=region.part==2
	light=arena.app.bright
	still=arena.app.reduced
	trim=arena.app.low or arena.initial_level>0
	if source(world).is_empty():return
	atlas=load(source(world))
	name="Canopy"
	z_index=-1
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if world==8 and not trim else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	veil=Sprite2D.new()
	veil.name="Bough"
	veil.texture=atlas
	veil.show_behind_parent=true
	veil.centered=false
	veil.scale=Vector2.ONE*.5
	veil.region_enabled=true
	veil.region_rect=Rect2(0,0,1440,240)
	veil.material=ShaderMaterial.new()
	sky=veil.material
	sky.shader=HINGE
	sky.set_shader_parameter("sdr",not arena.use_hdr_2d)
	var wind=Vector2(2.9,1.6) if world==0 else Vector2(1.2,1.1) if world in [3,4] else Vector2.ZERO
	sky.set_shader_parameter("amplitude",Vector2.ZERO if still or trim else wind)
	var grade=Vector3(1.58,1.31,1.12) if light else Vector3.ONE
	if morning:grade*=Vector3(1.28,1.04,.93)
	sky.set_shader_parameter("dawn",grade)
	add_child(veil)
	var limit=4 if trim else 14
	for i in limit:
		glints.append(Vector4(fmod(i*321.472+43.,602.),fmod(i*39.771+17.,74.),fmod(i*19.947,TAU),.71+.34*cos(i*37.778)))
	if world==4:
		for i in ([0.] if trim else [.61,0.]):
			var ray=preload("res://field/manta.gd").new()
			shoal.append(ray.bind(atlas,not arena.use_hdr_2d,i))
			add_child(ray)
	ready_art=true

func advance(at):
	if not ready_art:return
	if still and t!=0.:return
	t=1.94 if still else at
	if not trim and not still:sky.set_shader_parameter("clock",t)
	for ray in shoal:ray.swim(t)
	queue_redraw()

func _draw():
	if not ready_art:return
	match world:
		0:garden()
		3:grove()
		4:current()
		5:throne()
		6:storm()
		7:forge()
		8:creation()

func piece(source_rect:Rect2,position_:Vector2,size_:Vector2,pin:Vector2,rotation_:float,mod=Color.WHITE):
	draw_set_transform(position_,rotation_,size_)
	draw_texture_rect_region(atlas,Rect2(-pin,source_rect.size),Rect2(source_rect.position*2.,source_rect.size*2.),mod)
	draw_set_transform(Vector2.ZERO)

func gleam(p,span,hue):
	draw_texture_rect(A._light,A.center(p,span),false,hue)

func glint(p,radius,hue):
	gleam(p,radius*12.,Color(hue,hue.a*.62))
	draw_circle(p,radius,Color(1.54,1.39,1.12,hue.a),true,-1,true)
	if radius>1.32:D.star(self,p,radius*2.84,Color(1.63,1.56,1.18,hue.a*.83),.18)

func garden():
	# The wings fold independently about the body. Short upstrokes and
	# longer glides, with an idle dip instead of a vertical loop.
	for i in (1 if trim else 2):
		var a=t*.62+3.91*i
		var p=Vector2(457.-i*235.+53.*sin(a)+18.*cos(a*1.78),53.+12.*sin(1.74*a)+11.*cos(2.8*a))
		var width=.382 if i==0 else .231
		var lift=.5+.5*cos(t*10.+1.74*i)
		var flap=.5+.5*sin(t*18.+3.15*i+lift)
		var angle=.76*sin(a*2.05)-.19
		gleam(p,88.*width/.38,Color("9cdcff",.41))
		for j in [-1.,1.]:
			var span=clampf(.11+.88*flap+.15*j*sin(a*3.),.09,1.)
			piece(Rect2(6,143,53,60),p,Vector2(j*span,.93-.08*flap)*width,Vector2(3,32),angle+.46*(1.-span)*j,Color(1.41,1.35,1.52,.88))
		draw_line(p+Vector2.UP.rotated(angle)*11.*width,p+Vector2.DOWN.rotated(angle)*16.*width,Color("ffeabc"),1.92,true)
		glint(p,1.32,Color("9bdfff",.86))
	for i in (2 if trim else 6):
		var k=glints[i]
		var q=fposmod(t*.155*k.w+k.z,1.)
		var p=Vector2(121.+k.x*.81+q*31.+14*cos(q*6.+k.z),q*135.-14.)
		piece(Rect2(68,126,36,36),p,Vector2(.14+.24*absf(sin(t*2.+k.z)),.29),Vector2(17,18),k.z+3.*q,Color(1,.99,1.,sin(PI*q)))

func grove():
	for i in 5:
		var pivot=Vector2([156,249,452,521,630][i],-7)
		var s=[.62,.91,.53,.96,.71][i]
		var angle=.093*sin(1.27*t+.69*i)+.061*cos(1.92*t+.32*i)
		var p=pivot+Vector2.DOWN.rotated(angle)*72.*s
		var flutter=.905+.067*sin(t*5.+i*.72)+.028*sin(t*9.)
		gleam(p,118.*s,Color("ffad36",.30*flutter))
		piece(Rect2(5,136,35,111),pivot,Vector2.ONE*s,Vector2(17,3),angle,Color(1.18*flutter,1.,1.04))
		gleam(p-Vector2(2.4,2.)*s,23.*s,Color(2.76,2.35,.83,.37*flutter))
	for k in glints:
		var a=k.z+t*.57*k.w
		var spot=Vector2(81+k.x+13*sin(a*1.6),21.+k.y*.86+13.*cos(a*2.9))
		var flash=smoothstep(-.14,.85,sin(a*3.1))
		glint(spot,.66+flash*k.w,Color("bdff73",flash*.85))
	for i in (1 if trim else 4):
		var k=glints[i]
		var q=fposmod(t*.094*k.w+k.z,1.)
		var p=Vector2(126.+k.x*.74+q*50.+16*cos(q*9.+k.z),q*112.-3.)
		piece(Rect2(55,139,33,39),p,Vector2(.17+.29*absf(cos(t*1.4+k.z)),.47),Vector2(16,21),k.z+5.*q,Color(1,1,.77,sin(PI*q)))

func current():
	for k in glints:
		var q=fposmod(.139*k.w*t+k.z*.5,1.)
		var pos=Vector2(79.+k.x+6.*sin(6.15*q+k.z),108.-109.*q)
		piece(Rect2(69,166,30,30),pos,Vector2.ONE*(.11+.19*k.w),Vector2(15,15),.17,Color(1,1,1,.98*sin(PI*q)))
	for group in (1 if trim else 2):
		var x=fposmod(121.-26.*t+group*326.,730.)+17.
		var y=41.+34.*group+sin(t+group*1.5)*7.
		for j in 5:
			var p=Vector2(x+14.*j,y+11.*sin(j*12.87+t*.86)+j%2*13.)
			var opacity=smoothstep(16.,81.,p.x)*(1.-smoothstep(589.,693.,p.x))
			var s=.27+.071*cos(j*24.88)
			piece(Rect2(3,161,49,25),p,Vector2(-s*(.91+.2*sin(t*7.+j)),s),Vector2(25,13),-.08+.15*cos(t+.7*j),Color(.71,.93,1.,opacity*.81))


func throne():
	gleam(Vector2(360,54),221.,Color(1.26,.44,.18,.048+.039*sin(.91*t)))
	for i in 2:
		var base=Vector2(211.+298.*i,89.)
		var s=.83
		piece(Rect2(15,164,58,72),base,Vector2.ONE*s,Vector2(29,42),0.)
		for j in 3:
			var p=base+Vector2((j-1)*19,-29 if j==1 else -32)*s
			var h=t*6.17+3.64*i+j*1.48
			var stretch=.95+.08*cos(h)+.13*sin(1.7*h)
			gleam(p,78.,Color("ff943c",.14*stretch))
			piece(Rect2(89,153,20,29),p,Vector2(.69,.81*stretch),Vector2(10,25),sin(h)*.1,Color(1.07,.99,.98))
			gleam(p+Vector2.UP*6.,17.,Color(2.1,1.85,.68,.25*stretch))
	for k in glints:
		var progress=fposmod(.165*k.w*t+.22*k.z,1.)
		var theta=7.*progress+k.z
		var p=Vector2(42.+k.x+74.*progress+15.*cos(theta),-4.+progress*114.)
		var s=Vector2(.19+.33*absf(sin(theta)),.62)*k.w
		piece(Rect2(126,153,27,26),p,s,Vector2(13,11),theta*.72,Color(1.04,.92,.96,sin(PI*progress)))

func storm():
	# One distant flash at a time, a soft onset and a long blue afterglow.
	# Fixed in field space. No full-screen exposure changes.
	if still:return
	var beat=floori((t+2.51)/4.9)
	var age=fposmod(t+2.51,4.9)
	var focus=[.72,.46,1.18,1.49][beat%4]
	var flash=smoothstep(focus-.12,focus,age)*(1.-smoothstep(focus+.07,focus+.86,age))
	if flash>0.:
		var x=[336.,261.,385.,445.][beat%4]
		gleam(Vector2(x,11.),277.,Color(.53,.77,1.75,.42*flash))
		var w=beat%2
		piece(Rect2(220*w,132,220,118),Vector2(x,-6.),Vector2(.88,.91),Vector2(111,9+w*5),0.,Color(1.26,1.49,1.72,flash*flash*.74))
	for j in (1 if trim else 3):
		for k in glints:
			var cycle=fposmod(t*1.74*k.w+.22*k.z+.46*j,1.)
			var d=Vector2(-37.,113.)
			var p=Vector2(26.+fposmod(k.x+k.y+j*173.,692.),-6.)+d*cycle
			draw_line(p,p+d*(.065+.031*k.w),Color(.69,.85,1.21,.27*sin(PI*cycle)),1.05,true)

func forge():
	for i in 2:
		var base=Vector2(214.+293.*i,104.)
		for j in (2 if trim else 4):
			var age=fposmod(t*.34+j*.25+i*.11,1.)
			var drift=Vector2(22.*age+7.*sin(age*6.+i),-81.*age)
			piece(Rect2(330,140,104,104),base+drift,Vector2.ONE*(.32+.91*age),Vector2(52,52),age*3.,Color(1,1,1,.69*sin(PI*age)))
		var phase=t*3.83+i*5.73
		var heat=.92+.06*sin(phase)+.026*cos(phase*2.8)
		gleam(base+Vector2(0,-17),157.,Color(1.14,.43,.061,.15*heat))
		piece(Rect2(245,185,66,39),base+Vector2(0,6.8),Vector2.ONE*.78,Vector2(33,17),0.)
		for j in (3 if trim else 5):
			var theta=phase*1.7+j*1.78
			var dx=(j-1 if trim else j-2)*6.4
			var p=base+Vector2(dx,1.-absf(dx)*.063)
			var size_=Vector2(.65-.067*cos(theta),.87-absf(dx)*.03+.13*sin(theta)+.065*cos(theta*2.1))
			piece(Rect2(3+43*j,152,40,72),p,size_,Vector2(20,69),.18+.21*cos(.73*theta),Color(1.23,1.11,.86,.92))
		gleam(base+Vector2(0,-10),49.,Color(1.23,.78,.16,.26*heat))
		for k in glints:
			var u=fposmod(k.y*.038+.443*t*k.w+i*.468,1.)
			var p=base+Vector2(27.*u+13.*sin(k.y+7.*u)+16.*cos(k.z),-12.-u*97.)
			draw_line(p,p+Vector2(1.03*cos(k.y+u*4.),1.55+1.04*k.w),Color(1.42,.82,.32,.78*sin(PI*u)),.43+.97*k.w,true)
			if k.w>.78:gleam(p,12.,Color(.99,.37,.03,.28*sin(PI*u)))


func creation():
	var center=Vector2(360.,54.1+1.8*cos(t*1.2))
	var phase=t*.69
	var pitch=.21+.127*cos(phase)
	var s=.922
	piece(Rect2(7,134,114,114),center,Vector2.ONE*s,Vector2(57,57),phase*.143)
	var hoop=Rect2(140,151,108,61)
	var pivot=Vector2(54,6)
	var tilt=.61+.44*sin(.65*phase)
	# Split the orbital hoops so their near and far halves properly
	# occlude the sphere and one another.
	for side in [-1.,1.]:
		if side>0.:
			piece(Rect2(255,145,92,92),center,Vector2.ONE*.81,Vector2(46,46),-phase*.23)
			gleam(center,51.,Color(1.57,1.23,.47,.35))
		piece(hoop,center,Vector2(1.16,side*pitch*1.74),pivot,tilt,Color(1.19,1.17,1.05))
		piece(hoop,center,Vector2(1.28,side*(.68-pitch)),pivot,tilt-1.09)
	for i in (1 if trim else 3):
		var p=t*1.6+i*2.11
		var x=fposmod(t*49.+188.-i*77.,977.)-59.
		var size_=[.46,.29,.35][i]
		var stroke=p*(4.24-i*.174)+i*7.4
		var glide=smoothstep(.21,.82,cos(t*1.45+i*.47))
		var lift=1.-glide*.87
		var y=[45.,63.,41.][i]+11.*sin(.53*p)+3.5*cos(stroke-.94)*lift
		var dove=Vector2(x,y)
		var bearing=-.16*cos(.53*p)+.113*sin(stroke)*lift
		var fore=smoothstep(.18,.87,sin(stroke))
		for wing in [-1.,1.]:
			var k=size_*(1. if wing>0. else .84)
			var alpha=Color.WHITE if wing>0. else Color(.69,.71,1.,.91)
			var shoulder=dove+Vector2((1.-wing)*5.,0.).rotated(bearing)*k
			var a=-.79+.73*glide+.25*fore*lift+1.16*sin(stroke)*lift-.27*wing
			var b=-.39+.51*glide+1.52*sin(stroke-.68)*lift-.31*wing
			var wrist=shoulder+Vector2(-7.,-22.).rotated(bearing+a)*k
			piece(Rect2(496,149,55,43),wrist,Vector2.ONE*k,Vector2(44,38),bearing+b,alpha)
			piece(Rect2(452,161,40,41),shoulder,Vector2.ONE*k,Vector2(20,34),bearing+a,alpha)
			if wing<0.:
				piece(Rect2(357,165,73,29),dove,Vector2.ONE*size_,Vector2(36,15),bearing)
	for i in (2 if trim else 7):
		var k=glints[i]
		var u=fposmod(t*.113*k.w+k.z,1.)
		var a=sin(7.*u+k.z)
		var p=Vector2(61.+k.x+26.*a+14.*u,-3.+114.*u)
		piece(Rect2(591,158,41,48),p,Vector2(.23+.13*a,.4)*k.w,Vector2(18,28),a*.87+.231,Color(1.17,1.08,1.31,.95*sin(PI*u)))


extends Control
## The same stretch of sky that the party just defended. Lanterns use a
## local clock and a fixed procession, independent of summons and combat.
const D=preload("res://field/palette.gd")
const A=D.A
const Roof=preload("res://core/scenery.gd")
const AIR=preload("res://ui/ambience.gd")
var tint=Color("ffd69e")
var shade=Color("ca7138")
var clock=0.
var next=.0
var far=false
var still=false
var light=true
var cheap=false
var landmark=false
var shield=Rect2()
var sun
var foreground=[]

static func mount(page,layer,region):
	var won=page.r.won
	var day=page.bright
	var area=Rect2(Vector2.ZERO,layer.size)
	var source=A.scenery(region,day)
	var box=A.cover(source,area.size,Vector2(.5,.012))
	var grade=Color("ffffff") if won else Color("8cacd1")
	page.image(layer,box,area,grade)
	var cold=not won or page.r.abandoned
	if day:
		page.gradient(layer,area,[Color("d9edff18"),Color("cfedff51"),Color("adc9ebbe"),Color("597eaf63")],false,[0.,.24,.67,1.])
	else:
		var pigment=Color(region.color).darkened(.56)
		page.gradient(layer,area,[Color("111b41a9") if cold else Color("331a482f"),Color(pigment,.54),Color("060d20ce"),Color("0b132d93")],false,[.0,.26,.66,1.])
	# Preserve the ornaments of the region. Atlas cells beneath the canopy
	# are the flying creatures, cropped out of the fixed top strip.
	var path=Roof.source(region.world)
	if path:
		var ceiling=load(path)
		var h=clampf(area.size.x/6.,77.,area.size.y*.29)
		var mask=A.cut(ceiling,Rect2(0,0,1440,240))
		page.image(layer,mask,Rect2(0,-h*.02,area.size.x,h),Color(1.,1.,1.,.84 if won else .42))
	var stage=page.place(layer,load("res://ui/afterglow.gd").new(),area)
	stage.mouse_filter=MOUSE_FILTER_IGNORE
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.shield=Rect2(page.surface.position-layer.position,page.surface.size)
	stage.landmark=page.landmark
	stage.light=won
	stage.still=page.reduced
	stage.cheap=page.app.low
	stage.far=stage.shield.position.x>=165.
	stage.sun=A.icon("spark")
	if day:stage.shade=Color("a14f35")
	if not won:stage.tint=A.SKY
	stage.clock=4.1 if not page.motion else .0
	if won and stage.far and not stage.cheap:
		for i in 2:
			var paper=ColorRect.new()
			paper.mouse_filter=MOUSE_FILTER_IGNORE
			paper.material=ShaderMaterial.new()
			paper.material.shader=preload("res://ui/lantern.gdshader")
			paper.material.set_shader_parameter("sdr",not page.get_window().use_hdr_2d)
			stage.add_child(paper)
			stage.foreground.append(paper)
		stage.float_lights()
	stage.set_process(not stage.still)
	if not page.app.low and not cold:AIR.stars(layer,area,33 if page.wide else 19,stage.still,day)

func _process(dt):
	clock+=minf(dt,.081)
	if foreground:float_lights()
	if clock>=next:
		next=clock+(.046 if cheap else .025)
		queue_redraw()

func float_lights():
	for i in foreground.size():
		var item=foreground[i]
		var motion=travel(i)
		var r=motion.w
		var a=motion.z
		item.size=Vector2(3.,4.)*r
		item.pivot_offset=Vector2(1.5,1.6)*r
		item.position=Vector2(motion.x,motion.y)-item.pivot_offset
		item.rotation=.097*sin(.78*clock+4.4*i+.8)
		item.modulate.a=smoothstep(.01,.14,a)*(1.-smoothstep(.91,1.,a))*smoothstep(.05,.41,clock)
		var wind=sin(clock*1.64+3.63*i+.4)
		var roll=sin(clock*.81+3.87*i)*.266
		var energy=.927+.057*sin(2.3*clock+i*7.)+.021*cos(clock*11.+i)
		item.material.set_shader_parameter("pose",Vector4(roll,wind,.088+.135*a,energy))

func travel(i):
	var edge=shield.position.x
	var width=minf(edge,size.y*.61)
	var rise=fposmod(.61-i*.31+clock*(.021 if not i else .023),1.)
	var x=edge*.5+width*(.06 if not i else -.08)+sin(clock*.51+i*1.32)*width*.087
	return Vector4(x if not i else size.x-x,size.y*(1.18-1.35*rise),rise,clampf(width*.085,12.,34.))

func _draw():
	var span=size
	var edge=shield.position.x
	var high=shield.position.y
	var t=clock
	if light:
		var entry=smoothstep(.0,.59,t)
		for side in [0,1]:
			var x=shield.position.x if side==0 else shield.end.x
			D.glow(self,Vector2(x,shield.position.y+shield.size.y*.19),Vector2(263,span.y*.96),Color(tint,.27*entry),true)
		if not far:
			var ray=Vector2(span.x*.5,high+5.)
			D.glow(self,ray,Vector2(span.x*1.2,207),Color(tint,.35),true)
	else:
		if far:
			for i in 2:
				var pos=Vector2((edge*.54 if not i else span.x-edge*.54),span.y*.30)
				D.glow(self,pos,Vector2(187,303),Color(tint,.22),true)
		return
	if far:
		# The underpainting is a square in a wide view. Carry the eye up
		# the two piers at different depths, leaving the receipt untouched.
		var width=minf(edge,span.y*.61)
		for i in (7 if cheap else 14):
			var b=i%2==1
			var lane=fposmod(i*.374+.18,1.)
			var rise=fposmod(.73+i*.31227+t*(.022+i%3*.003),1.)
			var p=Vector2(edge*.5+(lane-.5)*width*.83+cos(t*.46+i*7.7)*9.,span.y*(1.13-rise*1.25))
			if b:p.x=span.x-p.x
			lantern(p,clampf(width*.042,8.,14.)*(.36+.41*fmod(i*.754,1.)),i,rise,.59)
		for i in 2:
			var state=travel(i)
			lantern(Vector2(state.x,state.y),state.w,i+22,state.z,1.)
	elif high>56.:
		for i in 5:
			var y=fposmod(t*.093+.15+i*.4102,1.)
			var x=(i+.46)*span.x*.2+sin(t*.76+i)*6.
			var p=Vector2(x,(1.-y)*(high+51.)-24.)
			lantern(p,8.5 if i%2 else 5.6,i,y,.87)
	if not still and t<4.:shower(t)

func lantern(center,r,i,rise,power):
	var glow=(.91+.08*sin(clock*2.3+i*7.)+.025*cos(clock*11.+i))
	var a=smoothstep(.01,.14,rise)*(1.-smoothstep(.91,1.,rise))*power
	a*=smoothstep(.05,.41,clock)
	if a<.012:return
	D.glow(self,center,r*8.,Color(shade,.56*a*glow),true)
	D.glow(self,center,r*5.7,Color(tint,.76*a*glow))
	if i>=22 and foreground:return
	var angle=sin(clock*.82+i*4.)*.113
	draw_set_transform(center,angle,Vector2.ONE*r)
	var side=Color(shade,a)
	var leaf=Color("ffc658",a)
	var body=Color("ffefa2",a)
	var flame=Color(1.72*glow,1.53*glow,1.05*glow,a)
	# Folded paper. The ridge travels sideways as the lantern turns.
	var crease=.32*sin(clock*.71+i*3.11)
	var ring=PackedVector2Array([Vector2(-.76,-1.04),Vector2(crease,-1.26),Vector2(.76,-1.04),Vector2(.94,-.51),Vector2(.62,.89),Vector2(crease*.77,1.08),Vector2(-.62,.89),Vector2(-.94,-.51)])
	draw_polygon(ring,PackedColorArray([side,leaf,side,leaf,body,flame,body,leaf]))
	draw_colored_polygon(PackedVector2Array([ring[1],ring[7],ring[6],ring[5]]),Color(shade,.21*a))
	for pair in [Vector2i(1,5),Vector2i(3,4),Vector2i(7,6)]:draw_line(ring[pair.x],ring[pair.y],Color(shade,.65*a),.048,true)
	draw_polyline(PackedVector2Array([ring[4],ring[5],ring[6]]),side,.109,true)
	draw_polyline(PackedVector2Array([ring[0],ring[1],ring[2]]),leaf,.081,true)
	draw_line(Vector2(0,1.04),Vector2(.09*sin(clock*2.+i),1.56),leaf,.061,true)
	draw_circle(Vector2(.09*sin(clock*2.+i),1.64),.076,flame)
	draw_set_transform(Vector2.ZERO)
	D.glow(self,center+Vector2(0,r*.22),r*2.,Color(flame,.78*a))
	if r>=11.:
		D.star(self,center+Vector2(0,r*.03),r*.53,flame,.25)
		D.draw_frame(self,sun,center+Vector2(.73,-.19)*r,r*.56,a*glow,clock*.47)

func shower(t):
	# A short impulse from either end of the prize frame. Ballistic chips
	# tumble edge-on and fall behind the paper rather than crossing text.
	var count=10 if cheap else 48 if landmark else 26
	for j in count:
		var i=float(j)
		var start=.09+fmod(i*.313,.43)+(.41 if j%5==3 else 0.)
		var v=t-start
		if v<=.0 or v>2.32:continue
		var side=-1. if j%2==1 else 1.
		var drift=.5+.5*cos(i*13.86)
		var source=Vector2(size.x*.5+side*shield.size.x*(.13+.32*drift),shield.position.y+8.)
		var from_top=clampf(shield.position.y,58.,213.)
		var speed=sqrt(2.*458.*from_top)*(.63+.64*fmod(i*.781,1.))
		var pt=source+Vector2(side*(19.+drift*113.)*v+sin(v*4.+i)*8.,-.98*speed*v+229.*v*v)
		if shield.grow(-6.).has_point(pt) or pt.y>size.y+8.:continue
		var alpha=smoothstep(.0,.16,v)*(1.-smoothstep(.96,2.29,v))
		var radius=(1.8+drift*4.)*(1. if far else .8)
		var ink=Color([tint,A.MILK,A.SKY,Color("ffbca5")][j%4],alpha)
		if j%3==0:
			D.star(self,pt,radius*1.3,ink,.31,4,i+v*4.)
		else:
			draw_set_transform(pt,i+v*2.7,Vector2(.15+.85*absf(sin(i+v*5.7)),1.))
			draw_colored_polygon(chip(radius),ink)
			draw_set_transform(Vector2.ZERO)

func chip(radius):
	return PackedVector2Array([Vector2(-.46,-.61)*radius,Vector2(.32,-1.11)*radius,Vector2(.42,.41)*radius,Vector2(-.42,1.29)*radius])


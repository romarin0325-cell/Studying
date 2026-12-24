extends Node2D
## Additive optical layer below collision cues. No game state writes or random draws.
var view
const TAU6=TAU/6.
func _ready():
	view=get_parent()
	material=ShaderMaterial.new()
	material.shader=preload("res://view/additive.gdshader")

func tint(c,a):
	return Color(c,clampf(a,0.,1.))

func light(at,w,h,c):
	if c.a<=.001 or w<1 or h<1:return
	draw_texture_rect(view.app.flare,Rect2(at-Vector2(w,h)*.5,Vector2(w,h)),false,c)

func line(a,b,c,width):
	if a.distance_squared_to(b)>.6:draw_line(a,b,c,width,true)

# Distinguish the last hit from the regular two motes of damage feedback.
# Draw in the additive pass, beneath enemy rounds and the collision core.
var strikes=[]
func impact(e,sim):
	if not view.quality:return
	if strikes.size()>=14:strikes.pop_front()
	var at=Vector2(e.x,e.y)
	var angle=at.angle_to_point(Vector2(sim.player.x,sim.player.y))+PI
	var scale0=clampf(e.size/18.,.89,1.35)
	if not e.boss and not e.elite and not e.miniboss:
		strikes.append([at,sim.realTime,angle,scale0,false])
	else:
		strikes.append([at,sim.realTime,angle,scale0*1.67,true])

func wedge(o,dir,a,b,c,thick,hue):
	if b-a<.72 or thick<.12 or hue.a<.015:return
	var u=dir.orthogonal()*thick
	var tip=o+dir*c
	draw_colored_polygon([o+dir*a,tip-u,o+dir*b,tip+u],hue)

func fragments(run):
	var now=run.realTime
	while strikes and now-strikes[0][1]>.56:strikes.pop_front()
	for mark in strikes:
		var at=mark[0]
		var dt=maxf(0.,now-mark[1])
		var size=mark[3]
		var large=mark[4]
		var duration=.54 if large else .335
		var t=dt/duration
		if t>=1.:continue
		var energy=pow(1.-t,2.)
		var metal=Color("ffcc6b") if large else view.tint.lerp(Color("ffe3af"),.44)
		var dir=Vector2.from_angle(mark[2])
		var w=1.-pow(1.-t,3.)
		var ray=dir.rotated(.41 if int(at.x)%2 else -.37)
		var flare=clampf(1.-t*3.1,0.,1.)*(.55 if view.feel.lit("blast") else 1.)
		if flare>.01:
			light(at,137*size,84*size,tint(metal,.74*flare))
			light(at,172*size,11*size,tint(Color("fff0c8"),.76*flare))
			wedge(at,ray,-20.*size,42.*size,4.,6.03*flare*size,tint(Color.WHITE,flare))
			wedge(at,ray.orthogonal(),-41.*size,34.*size,0.,4.21*flare*size,tint(Color("fff3d3"),flare))
		var r=(9.+w*39.)*size
		for j in 3:
			var a=mark[2]+j*TAU/3.+t*.73
			draw_arc(at,r,a,a+1.25*energy+.27,12,tint(metal,.81*energy),1.+1.74*energy,true)
		var n=12 if large else 7
		for j in n:
			var phase=sin(j*9.31+at.x*.261)
			var v=dir.rotated(j*TAU/n+.31*phase)
			var end=6.+size*(54.+phase*16.)*w
			var tail=end-minf(end,(23.+phase*13.)*size*(1.-t))
			var base=metal if j%3 else Color.WHITE
			wedge(at,v,tail,end,lerpf(tail,end,.63),size*(2.+phase*.92)*(1.-t),tint(base,(1.-t)*.96))

func launch_light(at,c):
	light(at,114,107,tint(c,.11))
	# The expanding launch ring prepares the same additive curve used by a cast.
	if view.clock<.58:
		var beat=clampf(view.clock/.58,0.,1.)
		var radius=21.+48.*(1.-pow(1.-beat,3.))
		draw_arc(at,radius,0,TAU,68,tint(c,.6*(1.-beat)),1.65,true)
		draw_arc(at,.93*radius,0,TAU,68,tint(c,.31*(1.-beat)),5.-3.*beat,true)
	# A short wake on take-off prepares additive strokes and triangles before
	# the first hit or cut-in. Keep the centre of the pilot clear.
	if view.clock<.62:
		var wake=1.-view.clock/.62
		for side in [-1.,1.]:
			var tip=at+Vector2(side*(20.+17.*wake),-4.)
			var axis=Vector2(side*.77,.64)
			wedge(tip,axis,-13.,31.,0.,2.75,tint(c,.4*wake))
			line(tip+Vector2(0,6),tip+axis*23.+Vector2(0,6),tint(c,.23*wake),1.3)

func _draw():
	var g=view.g
	if not view.quality:return
	if not g:
		if view.preparing:
			var origin=Vector2(225,view.H*.72)
			set_instance_shader_parameter("pilot",origin)
			set_instance_shader_parameter("face",Vector2(-999,-999))
			launch_light(origin,view.tint)
		return
	var t=g.totalTime
	var c=view.tint
	var at=view.xy(g.player)
	var h=g.height
	set_instance_shader_parameter("pilot",at)
	var face=Vector2(-999,-999)
	if g.boss:
		var row=view.lib.marks.bosses[int(g.boss.image)]
		face=view.xy(g.boss)+(Vector2(row.eyes[0],row.eyes[1])-Vector2(.5,.5))*row.size+Vector2(0,row.offsetY)
	set_instance_shader_parameter("face",face)
	fragments(g)
	launch_light(at,c)
	if g.player.muzzle>.01:
		light(at+Vector2(0,-28),84,47,tint(c,minf(.44,g.player.muzzle*2.4)))
	for f in ([] if view.feel.lit("blast") else g.fx.blasts):
		if f.age<0:continue
		var q=f.age/f.life
		var pos=view.xy(f)
		var b=Color(f.color)
		var size=f.size
		var power=pow(1-q,2.3)
		light(pos,size*2.08,size*1.82,tint(b,power*.38))
		if size>54. and q<.72:
			light(pos,size*(1.+q*2.),4+8*power,tint(b,power*.92))
			light(pos,7+5*power,size*1.15,tint(b,power*.45))
	for l in g.lasers:
		if l.age>l.warn and not l.harmless:
			var s=g.laserSegment(l)
			var k=g.laserHitWidth(l)
			var a=view.xy(s)
			var b=Vector2(s.tx,s.ty)
			var shade=Color(l.color)
			if k>2.:
				light(a,k*4.,k*4.,tint(shade,.46))
				line(a,b,tint(shade,.13),k*1.55)
				var dir=a.direction_to(b)
				var edge=dir.orthogonal()*k*.39
				for i in 5:
					var u=fposmod(i*.2+t*1.27,1.)
					var point=a.lerp(b,u)+edge*(1 if i%2==1 else -1)
					line(point-dir*42,point,tint(Color.WHITE,.67),1.85)
	if g.bombTime>0:
		var q=clampf(g.bombElapsed/g.bombDuration,0.,1.)
		var weight=sin(PI*q)*.12
		light(at,101,101,tint(c,.12+weight))
		for i in 13:
			var dir=Vector2.from_angle(i*2.4+.21*t)
			var seed2=fposmod(1.82*q+i*.442,1.)
			var a=at+dir*seed2*307.
			line(a,a+dir*(5.+27.*seed2),tint(c,weight*3.*(1.-seed2)),1.+1.4*abs(sin(i)))
	for f in g.effects:
		var k=f.age/f.life
		match f.type:
			"slashcut":
				var a=Vector2(f.x1,f.y1)
				var b=Vector2(f.x2,f.y2)
				line(a,b,tint(Color("dfabff"),.18*(1.-k)),35*(1.-k)+1)
			"infinity":
				var o=g.bombState
				if not o or not o.has("ax"):continue
				var p=Vector2(f.x,f.y)
				for i in 2:
					var last=Vector2(o.ax,o.ay) if i==0 else Vector2(o.bx,o.by)
					var v=Color("dc9aff") if i==0 else Color("ffe0a5")
					light(last,140,146,tint(v,.42))
					light(last,184,9,tint(v,.87))
			"pillar":
				var p=Vector2(f.x,0)
				light(p+Vector2(0,h*.5),222,h*2.2,tint(Color("ffdc82"),.23))
				for s in [-1,1]:
					var x=p+Vector2(59.5*s,0)
					line(x,x+Vector2(0,h),tint(Color("ffdf96"),.26),6.)
				for i in 11:
					var loc=Vector2(p.x-56+fposmod(77*i,112),h*fposmod(73*i*.071-k*1.8,1.))
					light(loc,5,57,Color(1.,.84,.62,.69))
			"meteor":
				var end=Vector2(f.x,f.y)+Vector2(130,-410)*(1.-k)
				light(end,124,115,Color(.73,.93,1.,.55))
				for i in 5:
					var a=end+Vector2(15*cos(i*2),i*31)
					line(a,a+Vector2(21,-67),tint(Color("8fcaff"),.5*(1.-k)),2.)
	if view.bloom_flash>.03:
		var power=view.bloom_flash
		var a=view.shock_center
		var r=366*(1.-power)
		light(a,490,380,tint(c,.17*power))
		light(a,640,12+27*power,tint(Color.WHITE,.39*power))
		if r>0.:
			draw_arc(a,r,0,TAU,93,tint(c,.58*power),1.65,true)
			draw_arc(a,r*.93,0,TAU,93,tint(c,.21*power),6*power+1.,true)
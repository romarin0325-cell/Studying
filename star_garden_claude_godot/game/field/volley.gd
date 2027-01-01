extends "res://field/brush.gd"
## Normal attacks and serialized, travelling finishers share one draw list.
const CARDINAL=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]
func _draw():
	if not field:return
	var s=field.s
	var count=s.shots.size()
	if not (count or field.actors.gathering or fx.traces or s.finishers or s.volleys):return
	if material is ShaderMaterial:material.set_shader_parameter("faces",field.actors.faces)
	for cue in field.actors.gathering:
		var glow=cue[2]
		mist(cue[0],24.+glow*19.,cue[1],glow*.53)
		spark(cue[0],7.*glow,PEARL,.75*glow,.29*glow,1.36)
	var density=clampf(1.08-count*.018-fx.traces.size()*.004,.48,1.)
	alpha_gain=density
	for shot in s.shots:
		var k=field.actors.shot_phase(shot,field.alpha)
		var hero=shot.hero
		var h=B.H[hero]
		var col=atlas.color[hero]
		var gain=1.+.075*(shot.rank-1)
		if h.shape in ["pulse","cross"]:
			spread(hero,D.unit_point(shot.origin),col,gain,k,0.)
			continue
		var v=atlas.specs[hero]
		var p=D.unit_point(shot.from)-Vector2(0,20)
		p=field.actors.launch_point(shot,p)
		var target=D.lane_point(shot.to)-Vector2(0,21)
		var enemy=field.actors.enemies.get(shot.target)
		if enemy:target=enemy.mid
		var angle=p.angle_to_point(target)
		var distance=p.distance_to(target)
		var span=clampf(distance,68.,h.range)
		var q=clampf(k*1.08,0.,1.)
		var power=clampf(1.6-k,.35,1.)
		var size=49.*gain
		var travel=v.motion
		var tex=atlas.shot(hero,shot.get("form"))
		var aim=axis(angle)
		var side=aim.orthogonal()
		var to=p.lerp(target,k)
		if travel=="bolt":
			var end=p.lerp(target,rise(q,0.,.84))
			bolt(p,end,shot.uid,clock,col,3.2*gain,power)
			spark(end,14.,PEARL,power)
			continue
		if h.shape=="beam":
			var end=p+aim*minf(h.range,span+42.)*rise(q,0.,.89)
			var tint=Library.JOKER.red if hero=="toffee_apple" else col
			var thick=h.radius*gain*(.34+.29*bell(q))
			if travel in ["contract","deathbolt"]:
				stroke(p,end,Color("452665"),thick*2.,.26*bell(q))
				for j in [-1,1]:
					var offset=side*j*thick
					ray(p+offset*.4,end+offset,tint,thick*.42,bell(k))
			elif travel=="candy":
				ray(p,end,tint,thick*1.2,power)
				for j in 5:
					var f=j/5.
					var b=p.lerp(end,f)+side*(7.*sin(TAU*f+clock*8.))
					D.star(self,b,5.,PEARL,.39,5,clock)
			elif travel=="ice_lance":
				for j in 4:glyph("shard",p.lerp(end,j*.25+.1),Vector2(31,14),FROST,angle+PI*.25,power)
			else:ray(p,end,col,thick,power*.58)
			stamp(tex,end,Vector2(size*1.54,size),angle+v.rot,power)
			continue
		if travel=="needle":
			comet(p,target,Vector2.ZERO,k,distance,110.,4.9,col,power)
			spark(to,14.,PEARL,power,angle+PI*.5,2.)
			continue
		var arc=Vector2.ZERO
		if travel in ["song","present","petals","spores","glass","stone","halo","falling_star","blackfire","clock","syringe","metamorphosis"]:
			arc.y=-minf(99.,distance*.18)
		elif travel in ["sunbeam","venomdrop","planet","leap","icicles"]:
			arc=side*minf(24.,distance*.23)
		if arc!=Vector2.ZERO:
			to+=arc*sin(PI*k)
			var tangent=(target-p)+arc*(PI*cos(k*PI))
			angle=tangent.angle()
			aim=tangent.normalized()
			side=aim.orthogonal()
		if travel=="cards":
			col=Library.JOKER[s.jokerColor]
			angle+=k*TAU*1.5
			glyph("ring",to,size*.99,col,-angle,power)
		if travel in ["spores","snow","song","stone","petals","planet","embers","sunbeam","clock","crystal"]:angle=k*PI*1.66
		if travel in ["ribbon","icicles","petals","leap","comets","snow","present","sunbeam","metamorphosis","ringshot"]:
			for j in (1 if low else 3):
				var u=k-(13.+j*14.)/maxf(distance,1.)
				if u<=0.:break
				var b=p.lerp(target,u)+arc*sin(u*PI)+side*sin(u*8.+j*.92)*3.6
				spark(b,4.5+j,col,power*.7)
		elif travel in ["royal_blade","daggers","falling_star","halo","mirror_shard"]:
			comet(p,target,arc,k,distance,93. if travel=="falling_star" else 70.,8.*gain,col,power)
			if travel=="daggers" and k*distance>9.:
				stamp(tex,to-aim*minf(18.,k*distance)+side*11,Vector2(size*.82,size*.71),angle,power*.65)
		else:
			mist(to,size*1.46,col,power*.5)
		if travel=="ringshot":ring(to,11.*gain,col,.92,1.7)
		if travel=="planet":ring(to,21.*gain,col,.92,1.7,.32,k*TAU)
		if travel=="syringe":comet(p,target,arc,k,distance,27.,3.,col,power)
		if travel=="sunbeam":
			glyph("sun",to,size*.89,col,-angle,power)
		elif travel=="claws":
			glyph("crescent",to,size*1.18,col,angle,power)
		var width=size*(1.42 if travel in ["daggers","ice_lance","royal_blade","dragon"] else .96)
		stamp(tex,to,Vector2(width,size),angle+v.rot,power)
	for e in fx.traces:trace(e)
	alpha_gain=1.
	for f in s.finishers:
		var k=ramp(f.total-f.life,0,f.total)
		var target=field.actors.enemies.get(f.target)
		var dest=target.mid if target else D.lane_point(f.to)-Vector2(0,19)
		var color=D.color(f.hero)
		if f.kind=="echo":
			var pos=D.unit_point(f.origin)
			var now=pos.lerp(dest,k*k)
			glyph("star",now,45.,color,clock,.8)
			ray(pos.lerp(dest,maxf(0.,k*k-.24)),now,color,6.,.54)
			continue
		if f.kind=="mirror":
			# 5초 동안 맞은 피해가 거울에 쌓인다. 차오른 만큼 밝아진다.
			var tint=Color("9d86ff")
			ring(dest,38.+6.*sin(clock*5.),tint,.9,3.)
			glyph("mirror",dest-Vector2(0,60.+4.*sin(clock*3.)),44.+20.*k,tint,.05*sin(clock*4.),1.)
		elif f.kind=="starfall":
			var q=dest+Vector2(210,-470)*(1.-k*k)
			for j in 5:spark(q+Vector2(210,-470).normalized()*(30.+j*30.),20.-j*3.,Color("ffcf3f"),.9)
			form(SPARK,q,Vector2(150,150),Color("ffcf3f"),1.,0.,0.,clock*4.)
			glyph("star",q,96.,Color("ffcf3f"),clock*5.,1.)
	for v in s.volleys:
		if v.kind=="gold_breath":breath(v)

# The live simulation supplies the leading edge. At impact, the same geometry
# continues as a fading wake. No new positions, hits or timers enter battle.
func spread(id,p,c,gain,q,wake):
	var fade=1.-smoothstep(0.,1.,wake)
	var amount=smoothstep(0.,.42,q)*fade*lerpf(.25,1.,alpha_gain)
	if amount*alpha_gain<=.004:return
	var travel=1. if q>=1. else 1.-pow(1.-q,1.42)
	if B.H[id].shape=="pulse":
		var radius=B.H[id].radius
		# The blade is the focus of Zeke's spin. Let the outline recede behind it.
		if id=="zeke":amount*=.86-.37*minf(1.,wake*2.)
		if id=="guardian":amount*=.72*(1.-.30*smoothstep(0.,.72,wake))
		var progress=rise(wake,0.,1.)
		var r=radius*(.09+.91*travel+.065*progress)
		var inner=radius*(.06+.52*travel+.37*progress)
		# Both rims and the gradient share one quad. A stack of pulses no longer
		# composites three separate glows over every face in the formation.
		form(RIPPLE,p,r*2.24,c,amount,clampf((2.9 if id=="guardian" else 3.8)*gain/r,.006,.31),inner/r)
		if id=="guardian":
			var n=3 if low else 6
			var tint=c.lightened(.35)
			var orbit=lerpf(inner,r,.64)
			for j in n:
				var a=j*TAU/n+.28*(q+wake)
				spark(p+axis(a)*orbit,5.5*gain,tint,.55*amount,a,1.26)
		elif id=="zeke":
			part("zeke-spin",mini(2,int(q*3)),p,r*1.30,amount*.62,(q+wake)*2.)
		elif id=="behemoth":part("effects-behemoth",2,p,r*1.66,amount*.70,(q+wake)*.6)
		return
	var reach=B.H[id].range
	var edge=Vector4(680.-p.x,722.-p.y,p.x-40.,p.y-126.)
	var width=(9.+6.*bell(q))*gain
	var rear=smoothstep(0.,.94,wake)*.87
	for i in 4:
		var finish=p+CARDINAL[i]*minf(reach,edge[i])*travel
		var start=p.lerp(finish,rear)
		ray(start,finish,c,width,.50*amount)
		stroke(start,finish,PEARL,3.2*gain,.62*amount)
		glyph("star",finish,24.*gain,c,(q+wake)*.42,.91*amount)
	part("ancient-cross",0,p,178.*travel,amount*.68,0.,c.lightened(.16))
	if id=="gold_dragon":part("gold-breath",0,p,126.*travel,amount*.69,(q+wake)*.73)

func trace(e):
	var k=clampf((clock-e.birth)/e.life,0.,1.)
	var alpha=(1.-k)*(1.-k)
	var pos=e.pos
	var hue=e.color
	match e.kind:
		"wake":
			spread(e.id,e.origin,hue,e.gain,1.,k)
		"chain":
			if e.id=="lightning_sage":bolt(e.origin,pos,e.seed,clock,hue,5.,alpha)
			else:ray(e.origin,pos,hue,5.,alpha)
			spark(pos,14.,hue,alpha)
		"impact":
			var angle=e.angle
			var hit=e.id
			if hit=="lightning_sage":
				bolt(pos-Vector2(0,80*alpha),pos,e.seed,clock,hue,4.,alpha)
				glyph("cracks",pos,93.*rise(k,0.,.5),hue,angle,alpha)
			elif hit=="luna":
				part("luna-blade",1 if k<.43 else 2,pos,141.,alpha,angle)
			elif hit=="cherry_prince":
				glyph("crescent",pos,e.size*1.5,BLUSH,angle,alpha)
			elif hit=="cinderella":
				part("ur-kit",11,pos,e.size,alpha,angle,hue)
			elif hit in ["guardian","behemoth","zeke"]:
				ring(pos,e.size*(.17+.43*rise(k,0.,1.)),hue,alpha*(.46 if hit=="guardian" else .64),3.*(1.-k),.62)
			elif hit in ["time_ruler","time_magician"]:glyph("gear",pos,e.size,hue,k*PI,alpha)
			elif hit=="galaxy_whale":part("orbit-sea",0,pos,e.size,alpha,angle+k)
			elif hit=="venom":glyph("lily",pos,e.size,hue,angle,alpha)
			elif hit=="gold_dragon":part("gold-breath",5,pos,e.size*.83,alpha*.68,angle)
			elif hit=="frost_witch":glyph("spikes",pos,e.size,FROST,0.,alpha)
			stamp(atlas.contact(hit,e.form),pos,e.size*(.45+.8*rise(k,0.,.69)),angle,alpha*(.40 if hit=="guardian" else .54 if hit=="gold_dragon" else .84))
			spray(pos,e.seed,k,5 if e.size>90 else 3,e.size*.67,hue,2.,14.,angle,4.)
		"fire":
			var dir=axis(e.angle)
			ray(pos,pos+dir*23.*k,hue,4.,alpha)
			spark(pos,10.*(1.+k),hue,alpha*.78,e.angle,1.35)
		"lock":
			ring(pos,32.-17.*rise(k,0.,1.),hue,alpha,2.)
			glyph("ring",pos,86.,hue,k*TAU,alpha)

# 움직임 줄이기에서도 낙하 지점을 가리킨다. 전장을 가로지르는 광선/큰 섬광은 생략한다.
func breath(v):
	if not reduced:return
	var target=D.lane_point(v.to)
	var k=ramp(v.total-v.life,0.,v.total)
	ring(target,float(v.radius),Color("ffb41f"),.55,2.5)
	if k>.46:
		stroke(target-Vector2(0,72),target,Color("ffe4a3"),5.,.45*smoothstep(.46,1.,k))

# Trace the same curve the projectile follows. Both sides use the same
# perpendicular so the strip never folds while approaching a nearby target.
# The gradient's central column gives a soft falloff in the transverse axis.
static var stripe_uv=PackedVector2Array([Vector2(.5,0.),Vector2(.5,1.),Vector2(.5,1.),Vector2(.5,0.)])
func comet(p:Vector2,target:Vector2,arc:Vector2,k:float,span:float,reach:float,w:float,c:Color,alpha:float):
	if k*span<1. or alpha*alpha_gain<.009:return
	var q=maxf(.0,k-reach/span)
	var n=1 if low or arc==Vector2.ZERO else 3
	var side=(target-p).normalized().orthogonal()
	var a=p.lerp(target,q)+arc*sin(PI*q)
	var gain=alpha*alpha_gain*smoothstep(0.,.27*reach,span*k)
	for i in n:
		var f=float(i)/n
		var g=float(i+1)/n
		var x=lerpf(q,k,g)
		var b=p.lerp(target,x)+arc*sin(PI*x)
		var a1=side*w*(.135+f)
		var b1=side*w*(.135+g)
		strip(a,b,a1*2.28,b1*2.28,Color(c,gain*.56*f),Color(c,gain*.56*g))
		strip(a,b,a1*.59,b1*.59,Color(c.lightened(.34),gain*.81*f),Color(c.lightened(.87),gain*.81*g))
		a=b

func strip(a:Vector2,b:Vector2,d:Vector2,e:Vector2,c1:Color,c2:Color):
	draw_primitive(PackedVector2Array([a-d,a+d,b+e,b-e]),PackedColorArray([c1,c1,c2,c2]),stripe_uv,A._dot)


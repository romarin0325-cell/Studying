extends "res://field/brush.gd"
## Normal attacks and serialized, travelling finishers share one draw list.
## Only the main attack silhouette is affected by the quality budget.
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
	alpha_gain=clampf(1.07-count*.019,.48,1.)
	for shot in s.shots:
		var k=field.actors.shot_phase(shot,field.alpha)
		var hero=shot.hero
		var h=B.H[hero]
		var v=atlas.specs[hero]
		var p=D.unit_point(shot.from)-Vector2(0,20)
		if h.shape not in ["pulse","cross"]:p=field.actors.launch_point(shot,p)
		var target=D.lane_point(shot.to)-Vector2(0,21)
		var enemy=field.actors.enemies.get(shot.target)
		if enemy:target=enemy.mid
		var angle=p.angle_to_point(target)
		var col=atlas.color[hero]
		var distance=p.distance_to(target)
		var span=clampf(distance,68.,h.range)
		var gain=1.+.075*(shot.rank-1)
		var q=clampf(k*1.08,0.,1.)
		var power=clampf(1.6-k,.35,1.)
		var size=49.*gain
		var travel=v.motion
		var tex=atlas.shot(hero,shot.get("form"))
		var aim=axis(angle)
		var side=aim.orthogonal()
		var to=p.lerp(target,k)
		if h.shape=="pulse":
			ground_attack(shot,p,target,hero,col,angle,gain,q)
			continue
		if h.shape=="cross":
			for i in 4:
				var d=axis(PI*i/2)
				var end=p+d*minf(h.range,680.)*rise(k,0.,.9)
				ray(p,end,col,22.*gain*bell(k),power*.59)
				var n=p+d*h.range*k
				glyph("star",n,26.*gain,col,angle,power)
			part("ancient-cross",0,p,222.*q,power,.0,col.lightened(.16))
			if hero=="gold_dragon":part("gold-breath",0,p,130.*q,power,q*TAU)
			continue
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
				var b=p.lerp(target,u)+arc*sin(u*PI)+side*sin(k*15.+j*1.4)*7.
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
	alpha_gain=1.
	for e in fx.traces:trace(e)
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
		var row={"royal":0,"starfall":1,"mirror":2}.get(f.kind,0)
		part("finishers",row*4,dest,100.+50.*bell(k),.9,k*PI)
		if f.kind=="mirror":glyph("mirror",dest,100.,VIOLET,-.2,1.)
		else:
			var start=dest+Vector2(165 if row==1 else -152,-292)
			var pos=start.lerp(dest,k*k)
			part("finishers",row*4+1,pos,Vector2(169,80),1.,start.angle_to_point(dest))
			ray(start.lerp(dest,maxf(0.,k*k-.27)),pos,color,13.,1.)
	for v in s.volleys:
		if v.kind=="gold_breath":breath(v)

func ground_attack(shot,p,dest,hero,c,angle,gain,q):
	var powr=bell(q,.0,1.12)
	var r=B.H[hero].radius*(.1+.9*q)
	if hero=="zeke":
		part("zeke-spin",mini(2,int(q*3)),p,r*1.48,powr,angle+q*2.)
		arc_cut(p,r,c,angle-3.,5.,q,powr,13.,.73)
		part("zeke-cone",0,p.lerp(dest,q*.51),r*1.26,powr*.88,angle)
	else:
		ring(p,r,c,powr,5.*gain,.88)
		if hero=="behemoth":
			part("effects-behemoth",2,p,r*1.66,powr*.83,q*.6)
		else:
			for j in 5:glyph("shard",p+axis(j*TAU/5.)*r,29.*gain,c,j*TAU/5.,powr)

func trace(e):
	var k=clampf((clock-e.birth)/e.life,0.,1.)
	var alpha=(1.-k)*(1.-k)
	var pos=e.pos
	var hue=e.color
	match e.kind:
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
				ring(pos,e.size*k,hue,alpha,5.*(1.-k),.49)
			elif hit in ["time_ruler","time_magician"]:glyph("gear",pos,e.size,hue,k*PI,alpha)
			elif hit=="galaxy_whale":part("orbit-sea",0,pos,e.size,alpha,angle+k)
			elif hit=="venom":glyph("lily",pos,e.size,hue,angle,alpha)
			elif hit=="gold_dragon":part("gold-breath",5,pos,e.size,alpha,angle)
			elif hit=="frost_witch":glyph("spikes",pos,e.size,FROST,0.,alpha)
			stamp(atlas.contact(hit,e.form),pos,e.size*(.45+.8*rise(k,0.,.69)),angle,alpha*.93)
			spray(pos,e.seed,k,5 if e.size>90 else 3,e.size*.67,hue,2.,14.,angle,4.)
		"fire":
			var dir=axis(e.angle)
			ray(pos,pos+dir*23.*k,hue,4.,alpha)
			spark(pos,13.*(1.+k),hue,alpha,e.angle,1.6)
		"lock":
			ring(pos,32.-17.*rise(k,0.,1.),hue,alpha,2.)
			glyph("ring",pos,86.,hue,k*TAU,alpha)

func breath(v):
	var from=D.unit_point(v.origin)-Vector2(0,37)
	var to=D.lane_point(v.to)-Vector2(0,24)
	var k=clampf(1.-float(v.life)/v.total,0.,1.)
	var p=from.lerp(to,rise(k*.82,0.,1.35))
	var angle=from.angle_to_point(to)
	var power=1.24 if v.opening else 1.
	var body=from.distance_to(p)
	part("gold-breath",4,from,184.*power,.8,k*TAU)
	ray(from,p,AMBER,64.*power,.88)
	if body>4:part("gold-breath",1,from.lerp(p,.5),Vector2(131*power,body),1.,angle+PI*.5)
	glyph("breath",p,169.*power,AMBER,angle,.85)
	spark(p,40.,BRIGHT,1.,angle)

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


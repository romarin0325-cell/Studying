extends Control
## Physical light pools under the feet and wind-driven spores behind the cast.
## All ambient motion is cosmetic. No simulation randomness is consumed here.
const A=preload("res://ui/art.gd")

static func dust(parent,rect:Rect2,count=52,day=false,speed=22):
	var emitter=GPUParticles2D.new()
	var mat=ParticleProcessMaterial.new()
	emitter.name="Pollen"
	emitter.texture=A._dot
	emitter.material=A._add
	emitter.amount=count
	emitter.lifetime=7.6
	emitter.preprocess=5.
	emitter.fixed_fps=30
	emitter.visibility_rect=Rect2(-rect.size,rect.size*2)
	emitter.position=rect.get_center()+Vector2(0,rect.size.y*.07)
	mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents=Vector3(rect.size.x*.5,rect.size.y*.5,0.)
	mat.particle_flag_disable_z=true
	mat.direction=Vector3(.4,-1,0.)
	mat.spread=42.
	mat.gravity=Vector3.ZERO
	mat.initial_velocity_min=speed*.4
	mat.initial_velocity_max=speed*1.4
	mat.tangential_accel_min=-3.5
	mat.tangential_accel_max=3.5
	mat.scale_min=.022
	mat.scale_max=.092
	var ramp=GradientTexture1D.new()
	ramp.gradient=Gradient.new()
	ramp.gradient.offsets=PackedFloat32Array([0,.18,.44,.67,1.])
	ramp.gradient.colors=PackedColorArray([Color(1,.86,.53,0),Color(1,.88,.42,.95),Color(.99,.89,.47,.48),Color(1,.95,.75,.87) if day else Color(.52,.88,1,.9),Color(.6,.96,1,0)])
	mat.color_ramp=ramp
	emitter.modulate=Color(1.75,1.65,1.68,.83)
	emitter.process_material=mat
	parent.add_child(emitter)
	return emitter

static func light_pool(parent,pos,radius,col,energy=.46):
	var l=PointLight2D.new()
	l.name="Candle"
	l.texture=A._light
	l.texture_scale=radius/128.
	l.position=pos
	l.color=col
	l.energy=energy
	l.shadow_enabled=false
	parent.add_child(l)
	return l

static func stars(parent,rect,count=28,still=false,day=false):
	var c=load("res://ui/ambience.gd").new()
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.name="DriftingStars"
	c.position=rect.position
	c.size=rect.size
	c.seed_sky(count,day)
	parent.add_child(c)
	c.set_process(not still)
	return c

var stars_xy=[]
var t=2.
var next=0.

func seed_sky(n,day):
	var gen=RandomNumberGenerator.new()
	gen.seed=87629
	for i in n:
		stars_xy.append([Vector2(gen.randf()*size.x,gen.randf()*size.y),gen.randf()*TAU,gen.randf_range(.39,1.4),gen.randf_range(1.,5.)*(2.5 if i%4==0 else 1.),A.GOLD if i%3 or day else A.SKY])
func _process(dt):
	t+=dt
	if t>=next:
		queue_redraw()
		next=t+1./48.
func _draw():
	for i in stars_xy.size():
		var pt=stars_xy[i]
		var a=pt[1]+t*pt[2]
		var fade=pow(absf(sin(a)),5)
		if fade<.015:continue
		var u=pt[0]+Vector2(sin(.41*a)*9.,cos(.65*a)*7.)
		var c=Color(pt[4],fade*.9)
		if i%4==0:
			draw_texture_rect(A._dot,A.center(u,pt[3]*3.),false,Color(c,.34*fade))
			A.ico(self,"spark",u,pt[3]*(.4+fade*.8),c)
		else:
			draw_circle(u,pt[3]*.34,c,true,-1,true)

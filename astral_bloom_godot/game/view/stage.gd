extends Node2D
## Flight renderer. Only the simulation advances bullets or decides impacts.
const WHITE=Color("fff9ed")
const GOLD=Color("ffda86")
const BLUE=Color("9aefff")
const PINK=Color("f8aeff")
const RED=Color("ff657b")
const DARK=Color("08132b")
const VIOLET=Color("ab87ff")
var app
var lib
var g
var clock=0.
var tint=BLUE
var zone_color=BLUE
var H=900.
var quality=true
var phase_light=0.
var hurt_flash=0.
var bloom_flash=0.
var shock_center=Vector2(225,190)
var flash_tween
var focus_samples=[]
var trail=[]
var lights={}
var camera
var motes
var font
var seed_time=0.
var last_hero=Vector2.ZERO
var actor_tex
var background_idx=-1
var intro=0.
var frozen=false
@onready var backdrop=$Panorama
@onready var lamp=$Corona
@onready var limited_gl=use_cpu_motes()
@onready var dust=make_dust()
var warm_light
var preparing=false
var pen:Node2D=self
var impact=preload("res://view/impact_layer.gd").new()

func _ready():add_child(impact)

# Old SwiftShader cannot link the GLES3 light array or the particle
# processing vertex shader. Preserve the depth layer and its time scale.
func use_cpu_motes():
	if OS.has_feature("editor") and OS.get_cmdline_user_args().has("legacy_gles"):return true
	var driver=RenderingServer.get_video_adapter_api_version().to_lower()
	return "swiftshader 4." in driver and "angle" not in driver

func make_dust():
	var d
	if limited_gl:
		lamp.enabled=false
		d=CPUParticles2D.new()
		d.direction=Vector2.DOWN
		d.gravity=Vector2(0,13)
		d.spread=11.
		d.initial_velocity_min=98.
		d.initial_velocity_max=231.
		d.emission_shape=CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		d.emission_rect_extents=Vector2(245,100)
		d.scale_amount_min=.012
		d.scale_amount_max=.044
	else:
		d=GPUParticles2D.new()
		d.visibility_rect=Rect2(-320,-240,640,1560)
	d.name="Stardust"
	d.z_index=-5
	d.amount=70
	d.lifetime=6.
	d.preprocess=6.
	add_child(d)
	return d

func add_pool():
	warm_light=Sprite2D.new()
	warm_light.z_index=-7
	warm_light.texture=app.flare
	warm_light.scale=Vector2.ONE*2.5
	warm_light.material=CanvasItemMaterial.new()
	warm_light.material.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	warm_light.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	add_child(warm_light)


func prime_surface(owner_app,height):
	preparing=true
	H=height
	app=owner_app
	lib=app.art
	backdrop.texture=app.sky.texture
	backdrop.position=Vector2(225.,H*.5)
	backdrop.scale=Vector2(494.,H+48.)/backdrop.texture.get_size()
	lamp.texture=app.flare
	quality=app.archive.prefs.effects
	lamp.position=Vector2(225.,H*.72)
	$Aura.queue_redraw()
	lamp.enabled=quality and not limited_gl
	prepare_motes()
	dust.emitting=quality

func prepare_motes():
	if dust.texture:return
	if limited_gl:
		add_pool()
	else:
		var pm=ParticleProcessMaterial.new()
		pm.particle_flag_disable_z=true
		pm.direction=Vector3(0,1,0)
		pm.gravity=Vector3(0,13,0)
		pm.spread=11.
		pm.initial_velocity_min=98.
		pm.initial_velocity_max=231.
		pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents=Vector3(245,100,.1)
		pm.scale_min=.012
		pm.scale_max=.044
		dust.process_material=pm
	dust.texture=app.flare
	dust.position=Vector2(225,-50)

func start(a,run):
	app=a
	lib=a.art
	font=app.ui.face(800)
	g=run
	camera=app.lens
	quality=app.archive.prefs.effects
	H=g.height
	tint=Color(g.hero.color)
	actor_tex=lib.flight_suit(g)
	trail.clear()
	focus_samples.clear()
	if flash_tween and flash_tween.is_valid():flash_tween.kill()
	shock_center=Vector2(225,190)
	bloom_flash=0.
	hurt_flash=0.
	clock=0.
	last_hero=xy(g.player)
	impact.start(g)
	lamp.texture=app.flare
	lamp.color=tint
	lamp.enabled=quality and not limited_gl
	if not lights:
		for group in ["combat-fx","spell-fx","spell-backdrops"]:
			lights[group]=[]
			for i in 4:lights[group].append(lib.fetch("res://art/lights/%s/%d.png"%[group,i]))
		prepare_motes()
	dust.emitting=quality
	refresh()

func refresh():
	background_idx=g.stageIndex
	$Passage.begin(background_idx)
	zone_color=Color(g.stage.color)
	var tex=lib.get_tex("worlds",g.stageIndex)
	backdrop.texture=tex
	backdrop.position=Vector2(225,H/2.)
	backdrop.scale=Vector2(494,H+48)/tex.get_size()
	backdrop.set_instance_shader_parameter("source_aspect",tex.get_width()/float(tex.get_height()))
	backdrop.set_instance_shader_parameter("aspect",494./(H+48.))
	backdrop.set_instance_shader_parameter("ink",zone_color)
	dust.modulate=fade(zone_color,.59)
	intro=1.
	$Aura.strikes.clear()
	phase_light=0.
	if g.challenge and g.stageIndex<6:lib.prepare_stage(g.stageIndex+1)

func event(e):
	if not g:return
	impact.event(e)
	match e.type:
		"hurt":hurt_flash=1.
		"kill":$Aura.impact(e,g)
		"bomb":
			if flash_tween and flash_tween.is_valid():flash_tween.kill()
			focus_samples.clear()
			shock_center=xy(g.player)
			bloom_flash=1.
		"stage":refresh()
		"spellBreak","bossDefeated":
			if flash_tween and flash_tween.is_valid():flash_tween.kill()
			shock_center=xy(g.boss) if g.boss else Vector2(225,165)
			var t=create_tween()
			flash_tween=t
			t.tween_property(self,"bloom_flash",.9,.045)
			t.tween_property(self,"bloom_flash",.0,.53).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	
func paint(dt):
	if not g:return
	if background_idx!=g.stageIndex:refresh()
	actor_tex=lib.flight_suit(g)
	quality=app.archive.prefs.effects
	var flow=impact.step(dt)
	clock+=flow
	dust.speed_scale=flow/dt if dt>0. else 1.
	var player=xy(g.player)
	if player.distance_to(last_hero)>3.5:trail.push_front([player,clock])
	while trail and clock-trail[-1][1]>.20:trail.pop_back()
	last_hero=player
	phase_light=move_toward(phase_light,1. if g.boss else 0.,dt*1.9)
	hurt_flash=max(0,hurt_flash-dt*2.4)
	bloom_flash=max(0,bloom_flash-dt*1.65)
	intro=max(0,intro-dt*1.15)
	var displacement=impact.jolt() if app.archive.prefs.shake else Vector2.ZERO
	camera.position=Vector2(225,H*.5)+displacement
	camera.force_update_scroll()
	lamp.position=player
	lamp.energy=.18+.11*sin(clock*4.5)+bloom_flash*.39
	lamp.enabled=quality and not limited_gl
	if warm_light:
		warm_light.position=player
		warm_light.visible=quality
		warm_light.self_modulate=Color(tint,lamp.energy*.155)
	var progress=clampf((g.time+0.1)/(g.stage.duration+3.),0.,1.)
	backdrop.set_instance_shader_parameter("travel",progress)
	$Passage.sail(flow,player)
	backdrop.set_instance_shader_parameter("hero_x",(player.x-225)/225)
	backdrop.set_instance_shader_parameter("tension",phase_light*(1.-impact.relief))
	backdrop.set_instance_shader_parameter("relief",impact.relief)
	backdrop.set_instance_shader_parameter("freeze",minf(1.,g.timeStop*3.))
	backdrop.set_instance_shader_parameter("pulse",g.cam.flash if quality else 0.)
	var optic=app.arena
	optic.set_instance_shader_parameter("enabled_fx",1. if quality else 0.)
	optic.set_instance_shader_parameter("impulse",bloom_flash if quality else 0.)
	optic.set_instance_shader_parameter("focus",shock_center/Vector2(450.,H))
	optic.set_instance_shader_parameter("hue",tint)
	optic.set_instance_shader_parameter("damage",hurt_flash)
	dust.emitting=quality
	dust.position=Vector2(225,-50)
	if g.bombTime>0 and g.kit==7 and g.bombState and g.bombState.has("ax"):
		var a=g.bombState
		focus_samples.push_front([Vector2(a.ax,a.ay),Vector2(a.bx,a.by),clock])
	while focus_samples and clock-focus_samples[-1][2]>.21:focus_samples.pop_back()
	$SpellStage.queue_redraw()
	$Ritual.queue_redraw()
	$Aura.queue_redraw()
	$Digits.queue_redraw()
	$Bullets.paint(g)
	$Sight.queue_redraw()
	queue_redraw()
	impact.repaint() # after this node, which hands it the bodies that were hit

func xy(o):return Vector2(o.x,o.y)
func fade(c,a):return Color(c,clampf(a,0,1))
func pic(tex,center,size,col=Color.WHITE,angle=0.):
	if not tex or col.a<.012:return
	var dim=Vector2.ONE*size if not size is Vector2 else size
	if dim.x<=0 or dim.y<=0:return
	if angle!=0.:
		pen.draw_set_transform(center,angle,Vector2.ONE)
		pen.draw_texture_rect(tex,Rect2(-dim*.5,dim),false,col)
		pen.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	else:pen.draw_texture_rect(tex,Rect2(center-dim*.5,dim),false,col)
func glow(at,r,c):
	if quality or r>=48:pic(app.flare,at,2*r,c)
func light(group,i,at,size,col=Color.WHITE,angle=0.):
	pic(lights[group][i],at,size,col,angle)
func ink(group,i,at,size,col=Color.WHITE,angle=0.):
	pic(lib.get_tex(group,i),at,size,col,angle)
func ring(at,r,c,w=1.5):
	if r>0:pen.draw_arc(at,r,0,TAU,clampi(int(r*.87),22,90),c,w,true)
func star(at,r,c,a=0.):
	var pts=PackedVector2Array()
	for i in 8:pts.append(at+Vector2.from_angle(a+i*PI*.25)*r*(.31 if i%2 else 1.))
	if r>0:pen.draw_colored_polygon(pts,c)
func ray(at,end,width,c,live=true):
	if at.distance_squared_to(end)<.1:return
	var w=max(.65,width)
	if quality:pen.draw_line(at,end,fade(c,c.a*.15),w*2.3,true)
	pen.draw_line(at,end,fade(c,c.a*.41),w*1.22,true)
	pen.draw_line(at,end,c,w*.80,true)
	if live:pen.draw_line(at,end,fade(WHITE,c.a*.95),w*.32,true)
func _draw():
	if not g:return
	if g.boss and not quality:
		var pos=xy(g.boss)
		light("spell-fx",0,pos,238+6*sin(clock*1.7),fade(zone_color,.65),-g.totalTime*.23)
		glow(pos,125,fade(zone_color,.23))
		for i in 3:
			var t=i*TAU/3.+g.totalTime*.49
			draw_arc(pos,94,t,t+1.32,28,fade(GOLD,.55),1.5,true)
			star(pos+Vector2.from_angle(t)*94,5.,WHITE,t)
	if g.cam.flash>.001 and not quality:
		draw_rect(Rect2(-22,-22,494,H+44),fade(Color(g.cam.flashColor),g.cam.flash*.09))
	for z in g.zones:
		var c=PINK if z.kind=="haven" else VIOLET
		glow(xy(z),z.r,fade(c,.3))
		ring(xy(z),z.r,fade(c,.64))
		ink("nightFx",0,xy(z),z.r*2.28,fade(Color.WHITE,.42),clock*.52)
	for ghost in g.fx.ghosts:
		pic(actor_tex if ghost.image=="player" else lib.get_tex("bosses",g.stageIndex),xy(ghost),ghost.size,fade(tint,ghost.alpha*ghost.life/ghost.max))
	for item in g.pickups:pickup(item)
	if not quality:
		for item in g.cancels:star(xy(item),5.8,GOLD,clock*2.)
	draw_traits()
	for shot in g.shots:missile(shot)
	if g.ws.get("beam") and g.ws.beam.on>0:
		var rod=g.ws.beam
		var a0=xy(g.player)+Vector2.UP*28
		ray(a0,Vector2(a0.x,0),rod.width,fade(GOLD.lerp(WHITE,rod.heat*.68),.77))
		if quality:
			for i in 12:
				var v=fposmod(i/12.+clock*1.64,1.)
				var p1=Vector2(a0.x+rod.width*.55*(1 if i%2 else -1),a0.y*(1.-v))
				draw_line(p1,p1+Vector2.UP*20,fade(WHITE,.78),1.7,true)
	for enemy in g.enemies:
		if enemy.hp>0 and enemy.age>=0:unit(enemy)
	for f in g.effects:effect(f)
	for beam in g.fx.beams:
		chain_arc(beam)
	bloom()
	if not quality:blasts()
	if quality:
		for item in g.particles:
			draw_circle(xy(item),item.r,fade(Color(item.color),item.life*1.3))
		for item in g.fx.debris:star(xy(item),item.size,fade(Color(item.color),item.life*2),item.rot)

# Shared brushes target this sheet only for its draw callback. Impacts and
# full-screen flashes have already been drawn, bullets and the core follow.
func foreground(sheet):
	if not g:return
	pen=sheet
	if g.boss and g.boss.card>=0:boss_meter(g.boss)
	for z in g.hazards:hazard(z)
	for f in g.effects:
		if f.type=="detonation":warning(xy(f),f.radius,f.age/f.get("wait",.75),RED)
	aim_sights()
	player()
	for l in g.lasers:laser(l)
	pen=self

func chain_arc(beam):
	var start=xy(beam)
	var end=Vector2(beam.tx,beam.ty)
	var span=start.distance_to(end)
	if span<1.:return
	var lead=beam.width<4.
	var power=clampf(beam.life/beam.max,0.,1.)
	var color=Color(beam.color).lerp(BLUE,.54)
	var width=(2.7 if lead else maxf(8.4,beam.width*1.08))*(.72+.28*power)
	var across=start.direction_to(end).orthogonal()
	var segments=clampi(roundi(span/21.),4,20)
	var points=PackedVector2Array([start])
	for i in range(1,segments):
		var noise=sin(beam.seed+i*2.38)+.43*cos(i*4.3+beam.seed)
		points.append(start.lerp(end,float(i)/segments)+across*noise*minf(7.,span*.059))
	points.append(end)
	if quality:
		impact.bolts.append([beam,points,width])
		draw_polyline(points,fade(BLUE,power*.18),width*2.3,true)
		if not lead:
			glow(end,36.,fade(BLUE,.77*power))
			star(end,15.*power,fade(WHITE,power),beam.seed)
			for i in range(2,segments,4):
				var branch=points[i]+across*signf(sin(beam.seed+i))*13.
				ray(points[i],branch.lerp(points[i+1],.45),2.3,fade(BLUE,power*.75))
	draw_polyline(points,fade(color,power*.79),width,true)
	draw_polyline(points,fade(WHITE,power),width*(.56 if beam.width>8. else .44),true)

func blasts():
	for item in g.fx.rings:
		if item.style=="counter":
			ring(xy(item),item.radius,fade(GOLD,item.life/item.max),3.)
			continue
		if impact.counter_hit(item):continue
		var f=item.life/item.max
		ring(xy(item),item.radius*(1-f*f),fade(Color(item.color),f*.75),max(.8,item.width*f))
	for blast in g.fx.blasts:
		if blast.age<0 or impact.counter_core(blast) and blast.size<100:continue
		var f=blast.age/blast.life
		var mid=xy(blast)
		var size=blast.size*(1.45-pow(1.-f,5))
		glow(mid,size*.78,fade(Color(blast.color),.46*(1-f)))
		light("combat-fx",0,mid,size,fade(Color.WHITE,pow(1.-f,1.6)),blast.rot)
		if f<.32:light("combat-fx",1,mid,size*1.32,fade(WHITE,1-f/.32),blast.rot)
	for s in g.fx.sparks:
		var at=xy(s)
		var length=Vector2(s.vx,s.vy)*.038
		draw_line(at,at+length,fade(Color(s.color),min(1.,s.life*6)),max(.7,s.w*.83),true)

func boss_meter(b):
	var at=xy(b)
	var f=clampf(b.hp/maxf(1.,b.maxHp),0.,1.)
	var edge=Vector2.UP.rotated(TAU*f)
	if f<=.001 and b.invuln>0:return
	ring(at,86.,fade(DARK,.92),7.5)
	if f<=.001:return
	var end=-PI*.5+TAU*f
	if quality:pen.draw_arc(at,86.,-PI*.5,end,100,fade(zone_color,.66),4.6,true)
	pen.draw_arc(at,86.,-PI*.5,end,100,zone_color.lerp(WHITE,.58),1.8,true)
	for i in 12:
		var n=Vector2.from_angle(i*TAU/12.)
		pen.draw_line(at+n*83.4,at+n*88,fade(WHITE,.78),1.,true)
	if f<.995:star(at+edge*86,5.6,WHITE,clock)
	var left=g.stageSpells.size()-b.card-1
	for k in left:star(at+Vector2((k-(left-1)*.5)*15,-96),5.1,zone_color.lerp(WHITE,.48),clock*.75)

func telegraph(e):
	return e.hp>0 and e.get("aimPoint")!=null and not e.get("diving") and e.get("telegraph",0)>0.

func aim_sights():
	for e in g.enemies:
		if e.get("kind")=="sniper" and e.hp>0 and e.age>=0 and e.fire<.62 and e.fire>0:
			pen.draw_dashed_line(xy(e),xy(g.player),fade(RED,.6),1.2,6.)
		if not telegraph(e):continue
		var a=xy(e)
		var b=xy(e.aimPoint)
		var d=1.-clampf(e.telegraph/.7,0.,1.)
		var color=RED.lerp(GOLD,d*.55)
		pen.draw_dashed_line(a,b,fade(DARK,.79),4.,9.,true,true)
		pen.draw_dashed_line(a,b,fade(color,.9),1.75,9.,true,true)
		pen.draw_line(a,a.lerp(b,d),fade(WHITE,.78),1.,true)
		ring(b,15.,DARK,4.)
		ring(b,15.,RED,2.)
		for i in 4:
			var u=Vector2.from_angle(TAU*i/4.+d*1.1)
			pen.draw_line(b+u*10,b+u*(22.+8.*(1.-d)),fade(WHITE,.92),1.65,true)

func return_mark():
	var state=g.passive
	if g.kit!=8 or g.phase not in ["wave","boss"]:return null
	if state.slide:return xy(state.slide.path.back())
	if state.rewindUsed or not state.trail:return null
	var point=xy(state.trail[0])
	if point.distance_to(xy(g.player))<10:return null
	return point

func draw_traits():
	var last=null
	for spark in g.passive.stars:
		var a=xy(spark)
		if last!=null:draw_dashed_line(last,a,fade(BLUE,.74),1.55,7.,true,true)
		glow(a,17,fade(BLUE,.73))
		star(a,7.2+sin(clock*6.+spark.x)*1.35,WHITE,clock*.58)
		last=a
	var mark=return_mark()
	if mark==null:return
	var tr=g.passive
	var pink=Color("ffacd9")
	var weight=.7+.15*sin(clock*4.)
	if tr.slide:
		var n=tr.slide.path.size()-1
		var k=minf(1.,tr.slide.age/.3)
		for i in range(1,6):
			var p=xy(tr.slide.path[roundi(maxf(0.,k-i*.07)*n)])
			pic(actor_tex,p,82,fade(pink,.34*(1.-i/6.)))
	else:pic(actor_tex,mark,82,fade(pink,.29*weight))
	for k in 4:
		var a=k*TAU/4.-clock*.82
		draw_arc(mark,24.,a,a+1.16,10,fade(pink,.86*weight),1.8,true)
	draw_line(mark,mark+Vector2(-6,-7),pink,1.6,true)
	draw_line(mark,mark+Vector2(0,-13),pink,1.5,true)
	if mark.distance_to(xy(g.player))>144:
		var u=mark.direction_to(xy(g.player))
		var end=mark+u*38
		for side in [-1,1]:draw_line(end,end+u*7+u.orthogonal()*side*4,pink,1.5,true)

func unit(e):
	var boss=e.get("boss",false)
	var mid=e.get("miniboss",false)
	var pos=xy(e)
	var r=e.r
	var draw_size=125. if mid else (32. if e.get("offspring") else (84. if e.get("elite") else maxf(48.,r*2.7)))
	var offset=(sin(e.age*5.)*2.4-e.get("hitPush",0)) if quality else 0.
	var presentation_x=0.
	if boss:
		var presentation=lib.marks.bosses[int(e.image)]
		draw_size=presentation.size
		offset=presentation.offsetY
		presentation_x=presentation.get("offsetX",0.)
	var beat=0. if quality else minf(1,e.flash*9.)
	var col=Color.WHITE.lerp(Color(1.27,1.17,1.25),beat*(.38 if boss else .84))
	var tex=lib.get_tex("bosses" if boss else ("sentinels" if mid else "enemies"),e.image)
	var turn=(sin(e.age)*.024 if quality else 0.) if boss or mid else clampf((pos.x-e.get("prevX",pos.x))*.031,-.28,.28)
	if e.get("elite") and not mid and not boss:
		ring(pos,r*1.18,fade(GOLD,.68))
		for i in 3:star(pos+Vector2.from_angle(clock+i*TAU/3.)*r*1.18,5,GOLD)
	if e.get("kind")=="diver":turn+=PI
	if e.get("kind")=="carrier":glow(pos,r*1.48,fade(GOLD,.4))
	if e.get("sleep",0)>0:
		col=Color(.77,.65,1.12)
		ink("dreamFx",3,pos+Vector2(r*.77,-r*.84),34,fade(WHITE,.88),.14*sin(clock*2))
	if e.get("slow",0)>0:col=col.lerp(Color(.45,.87,1),.36)
	if e.get("spawnInvincible",0)>0:col.a=.5
	if g.frostTime>0:col=col.lerp(Color(.55,.86,1.18),.42)
	var canvas_pos=pos+Vector2(presentation_x,offset)
	if quality:
		draw_size=Vector2(draw_size,draw_size*(1.-minf(.1,e.get("hitPush",0)*.014)))
		if e.flash>0:
			var flash=impact.body(tex,canvas_pos,draw_size,turn,e)
			# Reserve headroom for the existing white flash without clipping pale costumes.
			if boss and impact.ray_fade>0.:col=col.darkened(flash*impact.ray_fade)
	pic(tex,canvas_pos+Vector2(0,3),draw_size,Color(.025,.045,.11,.6),turn)
	pic(tex,canvas_pos,draw_size,col,turn)
	if beat>0:glow(pos+Vector2(0,r*.47),r*.58,fade(WHITE,.36*beat))
	if not boss and (mid or e.get("elite") or e.hp<e.maxHp*.90):
		var w=88 if mid else r*1.69
		var a=pos+Vector2(-w*.5,-r*1.22)
		draw_rect(Rect2(a-Vector2(1,1),Vector2(w+2,5)),fade(DARK,.86))
		draw_rect(Rect2(a,Vector2(w*e.hp/e.maxHp,3)),GOLD if mid else RED)

func pickup(it):
	var at=xy(it)
	if it.type=="score":
		star(at,9,DARK,.08)
		star(at,7.4,GOLD,.08)
		draw_circle(at,2,WHITE)
		return
	var c=BLUE if it.type=="power" else RED
	glow(at,21,fade(c,.68))
	var outline=PackedVector2Array()
	for k in 6:outline.append(at+Vector2.from_angle(PI/3.*k-PI*.5)*13)
	draw_colored_polygon(outline,DARK)
	outline.append(outline[0])
	draw_polyline(outline,c,1.9,true)
	for s in [-1,1]:
		var point=at+Vector2(11*s,-1)
		draw_line(point,point+Vector2(5*s,-4),fade(c,.92),1.7,true)
	if it.type=="power":
		draw_string(font,at-Vector2(10,-5),"P",HORIZONTAL_ALIGNMENT_CENTER,20,14,WHITE)
	else:
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(at-axis*4.8,at+axis*4.8,WHITE,2.8,true)

func missile(s):
	var at=xy(s)
	var dir=Vector2(s.vx,s.vy).normalized()
	var a=dir.angle()+PI/2
	var c=Color(s.get("trail",s.get("spark",g.hero.color))) if s.get("trail",s.get("spark",null)) is String else tint
	var r=s.r
	if s.get("frozen"):c=PINK
	match s.type:
		"star","promise":
			if s.type=="promise":c=Color("f8a8fb") if s.vx<0 else GOLD
			draw_line(at-dir*24,at,fade(c,.44),2.5,true)
			glow(at,13,fade(c,.82))
			star(at,8,c,a+.13)
			star(at,5,WHITE,a+.13)
		"moon","crescent","dagger","shadowknife":
			if s.type=="dagger" or s.type=="shadowknife":
				var hue=Color("cb9dfc") if s.type=="dagger" else Color("9362f5")
				ink("lunaFx",1,at-dir*17,Vector2(71,42),Color.WHITE,a-PI/2)
				glow(at,19,fade(hue,.61))
				ink("heroFx",0,at,51,Color(1.2,1.15,1.35),a)
				draw_line(at+dir*12,at-dir*3,fade(WHITE,.95),1.45,true)
			else:
				var span=72 if s.type=="moon" else 44
				glow(at,span*.5,Color(.67,.39,.97,.28))
				ink("lunaFx",2,at,span,Color(1.46,1.35,1.52),a)
				draw_arc(at,span*.39,a-2.47,a-.67,20,Color("e2cbff"),1.65,true)
		"fire","lance","wing":
			var end=at-dir*(72 if s.type=="lance" else 28)
			var hue=Color("ff8c4d") if s.type!="wing" else Color("ff88ab")
			var perp=dir.orthogonal()*(6. if s.type=="lance" else 3.3)
			if perp.length()>.1:
				draw_colored_polygon([end,at+perp-dir*5,at+dir*8,at-perp-dir*5],fade(hue,.92))
			glow(at,21,fade(hue,.47))
			ray(end,at,6 if s.type=="lance" else 3.25,hue)
			light("combat-fx",1,at,28 if s.type!="lance" else 52,GOLD,a)
		"bud","petal":
			if s.type=="bud":
				glow(at,23,fade(GOLD,.51))
				ink("bloomFx",3,at,31,WHITE,clock*4)
			else:
				draw_line(at-dir*8,at,Color("ffb2cb"),4.,true)
				draw_circle(at,1.8,WHITE)
		"ice","iceshard","glass","timehand","darkglass":
			var w=6.5 if s.type in ["ice","darkglass"] else 3.8
			var u=dir.orthogonal()
			if s.type=="timehand" or s.type=="darkglass":c=PINK
			else:c=BLUE if s.type!="glass" else Color("c6d5ff")
			if dir!=Vector2.ZERO:
				draw_colored_polygon([at+dir*12,at+u*w,at-dir*17,at-u*w],fade(c,.75))
				draw_colored_polygon([at+dir*12,at+u*w*.76,at-dir*9],WHITE)
			else:
				star(at,11,c,a+clock)
				ring(at,13,fade(c,.6))
		"snow","clock":
			glow(at,r*1.7,fade(tint,.41))
			if s.type=="snow":ink("bloomFx",2,at,r*2.9,WHITE,s.age*3)
			else:ink("sigil",0,at,r*2.9,WHITE,-s.age*3)
		"nightmoon","nightstar","seed":
			var i={"nightmoon":3,"nightstar":1,"seed":0}[s.type]
			ink("dreamFx",i,at,58 if i==3 else 37,WHITE,a)
		_:
			ray(at-dir*8,at,r*.72,c)

func bloom():
	if g.bombTime<=0:return
	var t=g.bombElapsed
	var f=t/g.bombDuration
	var b=g.bombState
	var pos=xy(g.player)
	if g.bombKind=="holyflame":
		var weight=clampf(f*10,0,1)*clampf((1.-f)*3.,0.,1.)
		var rise=1.-pow(1.-minf(1.,f*3.),3.)
		var origin=xy(g.bombOrigin)
		var center=origin+Vector2(0,-113.-rise*111)
		glow(center,291,fade(GOLD,.55*weight))
		ink("holyFlame",0,center,203+rise*236,fade(WHITE,.92*weight))
		if t<1.35:
			for e in g.enemies:
				if e.hp>0 and e.age>=0:
					var place=xy(e)+Vector2(0,-27)
					ink("holyFlame",0,place,76.+rise*65.,fade(WHITE,.66*weight),sin(e.x)*.08)
		return
	if g.bombKind=="corona":
		var c=Vector2(225,H*.4)
		var s=sin(f*PI)
		glow(c,370,fade(GOLD,.44*s))
		ink("bloomFx",1,c,227+f*400,fade(WHITE,.935*s),f*.21)
		for i in 3:ring(c,max(1.,(f-.12*i)*940),fade(GOLD,.8*(1-f)),3.)
		return
	if not b:return
	match g.kit:
		1:
			ink("heroFx",2,pos,242,fade(Color.WHITE,.72*clampf((1.-f)*4.,0.,1.)),t*3.12)
		2:
			var a=Vector2(225,b.get("bandY",H+80))
			var strength=clampf((1.56-t)*2.6,0.,1.)
			if strength>0:
				ink("bloomFx",0,a,503,fade(WHITE,.94*strength))
				light("combat-fx",1,a,234,fade(WHITE,strength),clock)
		4:
			for i in 20:
				var v=Vector2(fmod(132.*i+t*32,450),fmod(79.*i+230*t,H))
				ink("bloomFx",2,v,25+12*sin(i),fade(Color.WHITE,.37),t*(i%3+1))
		5:
			var a=Vector2(225,min(260,H*.3))
			ink("sigil",0,a,307,fade(Color.WHITE,.45*(1.-f*f)),t*.38)
			for i in 12:
				var v=Vector2.from_angle((i-3)*PI/6.)
				star(a+v*142,9,GOLD if t>.55+i*.24 else BLUE,PI*.25)
			barrier_hand(a,Vector2.from_angle(f*TAU-PI/2)*122,GOLD)
		6:
			if not quality:ink("nightFx",1,Vector2(225,189),191,fade(WHITE,sin(PI*f)*.62),.14*sin(t))
		7:
			if b.has("ax"):
				for j in focus_samples.size():
					var pair=focus_samples[j]
					var strength=max(0,1-(clock-pair[2])/.21)
					for side in 2:glow(pair[side],30*strength,fade(PINK if side==0 else GOLD,.29*strength))
				for a in [Vector2(b.ax,b.ay),Vector2(b.bx,b.by)]:
					glow(a,70,fade(PINK,.75))
					light("combat-fx",1,a,116,WHITE,t*2.)
					ring(a,58,fade(PINK,.6))
		8:
			var open=1.-clampf(t*.55,0.,1.)
			ink("sigil",0,pos,142+open*181,fade(PINK,.14+.43*open),-t*.39)
			for i in 12:
				var a=(i/12.-.25)*TAU
				var v=pos+Vector2.from_angle(a)*58.
				if i/12.<1.-f:star(v,3.2,fade(PINK,.89),a)

func barrier_hand(a,b,c):
	draw_line(a,a+b,c,2.7,true)
	star(a+b,9,WHITE,b.angle())

func effect(f):
	var t=clampf(f.age/f.life,0,1)
	var c=Color(f.get("color","#ffffff"))
	var at=Vector2(f.get("x",0),f.get("y",0))
	if f.get("follow"):at=xy(f.follow)
	var radius=f.get("radius",70.)
	match f.type:
		"slashline","slashcut":
			var a=Vector2(f.x1,f.y1)
			var b=Vector2(f.x2,f.y2)
			if f.type=="slashline":draw_line(a,b,fade(PINK,.75),1.45,true)
			else:
				ink("lunaFx",1,a.lerp(b,.5),Vector2(a.distance_to(b)*1.32,117),fade(WHITE,1-t),a.angle_to_point(b))
				ray(a,b,8*(1-t),fade(c,1-t))
		"slash":
			var b=at+Vector2.DOWN*20
			var angle=(1.-t)*(.8 if f.beat==1 else -.8)
			var scale2=radius*(1.93 if f.beat==2 else 1.7)
			ink("lunaFx",0,b+Vector2.UP.rotated(angle)*radius*.24,scale2,fade(WHITE,1.-t*t),angle)
			draw_arc(b,radius,-PI*.5-.84,-PI*.5+.84,42,fade(PINK,(1-t)*.7),3,true)
		"flare","windup","scar","wound":
			ink("heroFx",1 if f.type=="flare" else 2,at,radius*(1.1+t),fade(WHITE,1.-t),t)
			light("combat-fx",1,at,radius*2,fade(c,1-t),.71)
		"ward","barrierBreak","charge","clockmark","teleport":
			var size=radius*2.25*(1.-t*.7 if f.type=="charge" else 1.)
			if f.type=="clockmark":ink("sigil",0,at,size,fade(WHITE,.73),-t*2)
			else:light("spell-fx",0,at,size,fade(c,.83),t*1.37)
			if f.type=="charge":glow(at,radius*.54,fade(c,t*.85))
		"starline","constellation","rewind":
			var pts=f.get("points",f.get("path",[]))
			var previous=null
			var n=0
			for item in pts:
				var a=xy(item)
				if previous!=null:ray(previous,a,2.9 if f.type!="rewind" else 5.,fade(c,1.-t*t))
				if f.type!="rewind":
					light("combat-fx",1,a,44,fade(WHITE,1-t),t*2.)
					if f.type=="constellation":ring(a,15+7*sin(clock*5+n),fade(c,.65))
				previous=a
				n+=1
		"meteor":
			var end=at+Vector2(130,-410)*(1.-t)
			ray(end,end+Vector2(75,-230),8,fade(BLUE,.74))
			light("combat-fx",1,end,97,WHITE)
		"eclipse":
			var origin=xy(g.player)
			var strength=1. if g.timeStop>0 else (1.-t)
			ink("heroFx",3,origin,231+21*sin(f.age*2.6),fade(WHITE,strength),-t*.55)
			for i in 3:
				var u=Vector2.from_angle(i*TAU/3.+clock*.75)
				star(origin+u*68,6.+sin(t*PI)*4,fade(PINK,strength),u.angle())
		"darkcinder":
			for i in 3:
				var a=198.*maxf(.04,(t-.065*i))
				ring(at,a,fade(Color("341745") if i==1 else PINK,.82*(1.-t)),4.8-i)
			ink("heroFx",2,at,383*(.7+t*.4),fade(PINK,1.-t),-t*3.)
		"pillar":
			for side in [-1.,1.]:
				var edge=at.x+side*60.
				draw_line(Vector2(edge,0),Vector2(edge,H),fade(WHITE,.75),2.,true)
				draw_line(Vector2(edge+6*side,0),Vector2(edge+6*side,H),fade(GOLD,.57),1.,true)
				for i in 8:
					var u=fposmod((i+.5)/8.-t*.49,1.)
					star(Vector2(edge+side*3.,H*u),4.5+2.*sin(t*18.+i),fade(WHITE,.85),0.)
		"blizzard":
			ink("bloomFx",2,at,571,fade(Color.WHITE,.40*sin(t*PI)),t*1.24)
		"infinity":
			var pts=PackedVector2Array()
			for i in 101:
				var u=TAU*i/100.
				pts.append(at+Vector2(165*cos(u),165*sin(u)*cos(u))/(1.+pow(sin(u),2)))
			if quality:
				draw_polyline(pts,fade(VIOLET,.24),10.,true)
				for i in range(0,100,5):
					var k=(i+int(t*100.))%100
					star(pts[k],3.8,fade(GOLD if k<50 else PINK,.87),PI*.25)
			draw_polyline(pts,fade(PINK,.87),3.4,true)
			draw_polyline(pts,fade(WHITE,.76),1.4,true)
		"dreampulse","dreamfinale":
			if f.type=="dreamfinale":
				var open=1.-pow(1.-t,3.)
				glow(at,245+open*109,fade(PINK,.44*(1.-t)))
				ink("nightFx",3,at,255+open*398,fade(WHITE,1.-t*t),t*.25)
				for i in 16:
					var a=i*TAU/16.+t*.31
					var p=at+Vector2.from_angle(a)*(96.+(137.+i%2*62.)*open)
					star(p,6.+3*sin(i),fade(GOLD,1.-t*t),a)
			else:ink("nightFx",0,at,radius*2.4*(.5+t),fade(WHITE,1-t))

func player():
	var p=g.player
	var at=xy(p)
	var drift=sin(clock*3.8)*1.6
	var angle=clampf(p.tilt,-.25,.25)*.89
	var w=112 if g.kit==7 else 82
	if g.weapon=="melee" and g.ws.get("rest",0)>0:angle+=[.34,-.34,.5][(int(g.ws.beat)+2)%3]*p.recoil
	if g.weapon=="melee" and g.bombTime<=0 and g.phase in ["wave","boss"]:
		var o=at+Vector2(0,20)
		var reach=g.meleeReach(g)
		pen.draw_arc(o,reach,-PI/2-.84,-PI/2+.84,40,fade(PINK,.4),1.2,true)
		for dir in [-1,1]:
			var v=Vector2.UP.rotated(.84*dir)
			pen.draw_dashed_line(o+v*42,o+v*reach,fade(PINK,.27),1.,9.)
	if g.weapon=="orbit" and (g.bombTime<=0 or not g.usesHeroBomb):
		for center in g.orbitCenters():
			ink("sigil",0,xy(center),85,fade(WHITE,.95),clock)
			ring(xy(center),52,fade(PINK,.39))
	if g.ws.get("beam") and g.ws.beam.on>0:
		var beam=g.ws.beam
		var a=at+Vector2.UP*28
		ink("heroFx",1,a,82+14*beam.heat,WHITE)
	if quality:
		for i in range(0,trail.size(),3):
			var v=trail[i]
			pic(actor_tex,v[0],w,fade(tint,.18*max(0.,1.-(clock-v[1])*5)),angle)
	for i in 2:
		var side=1 if i==0 else -1
		if ("leaf" if i==0 else "mirror") in g.artifacts:
			var spot=at+Vector2(side*44,-20+drift)
			ink("companions" if i==0 else "darkFairy",3 if i==0 else 0,spot,43)
		glow(at+Vector2(side*10,16),19,fade(tint,.64))
	if g.passive.get("aura",0)>2:
		var radius=g.passive.aura
		if quality:
			pen.draw_circle(at,radius,fade(BLUE,.075))
			ring(at,radius-1.,fade(BLUE,.21),5.)
		ring(at,radius,fade(BLUE,.68),1.9)
		for k in 6:
			var a=TAU*k/6.+clock*.35
			var u=Vector2.from_angle(a)
			var next=at+u*radius
			pen.draw_arc(at,radius-3,a+.1,a+.87,18,fade(BLUE,.36),1.75,true)
			if quality:glow(next,13.,fade(BLUE,.74))
			for s in [-1.,1.]:pen.draw_line(next+u*6+u.orthogonal()*4*s,next,WHITE,1.75,true)
			pen.draw_line(next-u*4,next+u*9,WHITE,1.5,true)
	if p.barrier:
		glow(at,57,fade(BLUE,.35))
		ring(at,42,fade(BLUE,.9),2)
		light("spell-fx",0,at,105,fade(BLUE,.7),clock*.86)
	if p.invincible>0:
		for k in 3:
			var t=clock*3.2+k*TAU/3.
			pen.draw_arc(at,35,t,t+1.35,17,fade(WHITE,.64),1.55,true)
	var center=at+Vector2(0,drift+p.recoil*1.9)
	var opacity=.78+.16*sin(clock*17.) if p.invincible>0. and g.bombTime<=0. and quality else 1.
	pic(actor_tex,center+Vector2(0,2),w*1.04,fade(DARK,.75*opacity),angle)
	pic(actor_tex,center,w,fade(Color.WHITE,opacity),angle)
	if p.muzzle>0:light("combat-fx",1,at+Vector2(0,-29),26+p.muzzle*130,fade(tint,.85),clock)

func warning(at,r,f,c):
	if f<0 or f>1:return
	pen.draw_circle(at,r,fade(c,.11+.05*sin(clock*19.)))
	ring(at,r,fade(RED,.96),2.4)
	pen.draw_arc(at,r*.91,-PI/2,-PI/2+TAU*clampf(f,.001,1.),62,WHITE,2.5,true)
	light("spell-fx",1,at,r*2.05,fade(WHITE,.61),-clock*.61)
	for i in 4:
		var u=Vector2.from_angle(i*PI*.5+clock*.6)
		pen.draw_line(at+u*r*.69,at+u*r*.99,RED,2.,true)

func hazard(h):
	var f=h.age/h.warn
	if f>1 and h.age>h.warn+h.get("activeDuration",.85):return
	var col=Color(h.color)
	if h.kind in ["circle","targetBlast"]:
		if f<=1:warning(xy(h),h.radius,f,RED)
		else:
			pen.draw_circle(xy(h),h.radius,fade(col,.52))
			ring(xy(h),h.radius,WHITE,2.25)
		return
	var r=Rect2()
	if h.kind=="rect":r=Rect2(h.x,h.y,h.w,h.h)
	elif h.axis=="horizontal":r=Rect2(-10,h.x-h.width*.5,470,h.width)
	else:r=Rect2(h.x-h.width*.5,-10,h.width,H+20)
	if f<=1:
		pen.draw_rect(r,fade(RED,.12+.06*sin(clock*22.)))
		pen.draw_rect(r,RED,false,1.6,true)
		var sz=r.size*Vector2(f,1) if r.size.x>r.size.y else r.size*Vector2(1,f)
		pen.draw_rect(Rect2(r.get_center()-sz*.5,sz),fade(RED,.18))
		if r.size.x>r.size.y:
			pen.draw_dashed_line(r.position,r.position+Vector2(r.size.x,0),WHITE,1.,10.)
		else:pen.draw_dashed_line(r.position,r.position+Vector2(0,r.size.y),WHITE,1.,10.)
	else:
		pen.draw_rect(r,fade(col,.69))
		pen.draw_rect(r,WHITE,false,2.2,true)
		if r.size.y>r.size.x:ray(Vector2(r.get_center().x,r.position.y),Vector2(r.get_center().x,r.end.y),r.size.x*.45,fade(col,.64))

func laser(l):
	var seg=g.laserSegment(l)
	var a=xy(seg)
	var b=Vector2(seg.tx,seg.ty)
	var c=Color(l.color)
	var w=g.laserHitWidth(l)
	if l.age<=l.warn:
		var k=l.age/l.warn
		pen.draw_line(a,b,fade(RED,.22),l.width*.84,true)
		pen.draw_dashed_line(a,b,fade(GOLD,.92),1.6,10.)
		pen.draw_line(a,a.lerp(b,k),fade(RED,.79),2.1,true)
		ring(a,7+18*(1-k),WHITE,1.6)
		star(a,7+k*6,RED,clock*2)
	elif w>0:
		if l.harmless:
			pen.draw_line(a,b,fade(c,.35),2.,true)
			return
		pen.draw_line(a,b,fade(DARK,.87),w*1.08,true)
		ray(a,b,w*.89,fade(c,.93))
		var transverse=(b-a).normalized().orthogonal()*w*.42
		for side in [-1,1]:
			pen.draw_line(a+transverse*side,b+transverse*side,WHITE,1.2,true)
		light("combat-fx",1,a,52,c,clock)

extends Control
## Entrance, approach and end marks share a presentation clock. This layer is
## transparent to every pointer. The camera, enemies and UI remain independent.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Curtain=preload("res://ui/curtain.gdshader")
const Meridian=preload("res://ui/meridian.gdshader")
const Gild=preload("res://ui/gild.gdshader")

var scene
var px=1.
var chapter
var arrival
var iris
var warning
var boss_icon
var message
var omen_name=""
var current=""
var end_block
var ink
var medal
var rays
var span
var coast
var kind
var shown={}
var time=0.
var victory=false
var perfect=false
var level=""
var shade
var modal=false
var narrative

func bind(host):
	scene=host
	chapter=B.chapter_for(scene.s)
	level=chapter.name if scene.s.mode=="main" else scene.mode_name(scene.s.mode,scene.s.side)
	px=size.x/430.
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	visible=false
	if scene.reduced:return self
	if scene.app.complete_wait>=0.:
		conclude(scene.s.phase=="victory",scene.app.OUTCOME-scene.app.complete_wait)
	elif scene.app.entry_delay>.18:
		entrance()
	return self

func start(new_state):
	current=new_state
	visible=true
	set_process(true)
	time=0.

func stop():
	if is_instance_valid(arrival):arrival.visible=false
	if is_instance_valid(warning):warning.visible=false
	visible=false
	set_process(false)
	current=""

func entrance():
	start("arrival")
	arrival=scene.layer(self,Rect2(Vector2.ZERO,size))
	var sw=scene.s
	var resume_=sw.time>.01
	var frame=scene.block(arrival,Rect2(Vector2.ZERO,size),Color.WHITE)
	iris=ShaderMaterial.new()
	iris.shader=Curtain
	iris.set_shader_parameter("extent",size)
	frame.material=iris
	var mid=size*.5
	var w=size.x
	var heading=preload("res://core/battle_layout.gd").heading(w)
	var header=("STAGE   %02d"%(sw.chapter+1)) if sw.mode=="main" else B.C.TIERS[sw.tier].name
	if resume_:header="이어하기   ·   %d 웨이브"%sw.wave
	message=scene.layer(arrival,Rect2(0,mid.y-120*px,w,240*px))
	message.pivot_offset=message.size*.5
	scene.haze(message,w*.5,120*px,w,244*px,Color("8addee42"))
	scene.gradient(message,Rect2(0,72*px,w,112*px),[Color("03132c00"),Color("041c32da"),Color("030d24db"),Color("041c32da"),Color("03132c00")],true,[0.,.18,.5,.82,1.])
	scene.icon(message,"adventure",w*.5,59*px,66*px)
	scene.txt(message,header,Rect2(w*.2,91*px,w*.6,24*px),heading.overline,A.GOLD,735,1,"roman" if not resume_ and sw.mode=="main" else "body",1,2)
	scene.txt(message,level,Rect2(w*.12,113*px,w*.76,50*px),heading.name,A.MILK,775,1,"title",2,heading.tracking)
	for i in [-1.,1.]:
		var x=w*.5+83.*px*i
		var color=Color(A.GOLD,.76)
		var clear=Color(A.GOLD,0.)
		scene.gradient(message,Rect2(x-60*px,74*px,120*px,1.1*px),[color,clear] if i>0 else [clear,color],true)
		scene.glint(message,w*.5+41*px*i,74*px,11*px,A.GOLD)
	scene.rule(message,w*.5-136*px,173*px,272*px,A.GOLD)
	_sample_entry()

func _sample_entry():
	var t=time
	var leave=smoothstep(.32,.665,t)
	var appear=1.-pow(1.-minf(1.,t*6.25),3.)
	var ease=0. if scene.field.curtained else smoothstep(.075,.563,t)
	iris.set_shader_parameter("lift",ease)
	message.modulate.a=(1.-leave)*clampf(appear*1.78,0.,1.)
	message.scale=Vector2.ONE*(.85+.14*appear+.045*t+.13*leave)
	message.position.y=size.y*.5-120*px+((1.-appear)*15.-22.*leave)*px
	if t>.67:stop()

func incoming(n):
	var s=scene.s
	if scene.reduced or current=="conclude" or shown.has(n) or s.telegraph:return
	shown[n]=true
	if s.mode=="monthly" and n==1:return
	if current=="arrival":return
	var id=B.coming_boss(s,n)
	var info=B.C.BOSSES[id]
	start("alert")
	if is_instance_valid(warning):warning.queue_free()
	warning=scene.layer(self,Rect2(0,0,size.x,88*px))
	var w=size.x
	var cw=scene.s.mode=="monthly"
	var x=w*(.27 if cw else .19)
	var band=Rect2(x,6.*px,w-x,59.*px)
	scene.gradient(warning,band,[Color("19051a00"),Color("391126ec"),Color("711f3de3"),Color("1f0a1bf5")],true,[0.,.23,.5,1.])
	scene.haze(warning,w*.72,33*px,w*.68,63*px,Color("e045573e"))
	for y in [band.position.y,band.end.y]:
		scene.gradient(warning,Rect2(x,y,w-x,1.3*px),[Color("ff536000"),Color("ffa58e"),Color("ff657c")],true)
	var tx=x+111*px
	var tw=w-tx-25*px
	scene.txt(warning,"보스 출현 임박" if not cw else "다음 보스",Rect2(tx,11*px,tw,18*px),roundi(px*13),Color("ffcfb2"),750,0,"body",1,1)
	scene.txt(warning,info.name,Rect2(tx,28*px,tw,33*px),roundi(px*22),A.MILK,770,0,"title",1)
	scene.icon(warning,"boss",w-23*px,36.*px,26.*px)
	scene.haze(warning,x+61.*px,42*px,117*px,79*px,Color(info.color,.42))
	boss_icon=scene.art(warning,A.boss(id),Rect2(x+24*px,1*px,76*px,76*px))
	boss_icon.pivot_offset=boss_icon.size*Vector2(.5,.78)
	omen_name=info.name
	_sample_alert()

func _sample_alert():
	var t=time
	if scene.s.telegraph or scene.end_state or t>1.19:
		stop()
		return
	var ease=1.-pow(maxf(0.,1.-t*4.48),3.)
	var fade=smoothstep(.92,1.19,t)
	var level_=1. if scene.omen.idle else 0.
	warning.modulate.a=level_*(1.-fade)*minf(1.,t*11.4)
	warning.position.x=px*((1.-ease)*121.+11.-17.*t)
	warning.position.y=px*(-31.*fade-3.)
	boss_icon.scale=Vector2.ONE*(1.12-.18*ease+.057*t)

func conclude(win,age=.0):
	if scene.reduced:return
	stop()
	start("conclude")
	time=age
	victory=win
	var regular=scene.s.mode=="main"
	perfect=regular and win and scene.s.stats.leaks==0
	kind=("perfect" if perfect else "victory" if regular else "conquest") if win else "defeat" if regular else "resolve"
	end_block=scene.layer(self,Rect2(Vector2.ZERO,size))
	shade=scene.block(end_block,Rect2(Vector2.ZERO,size),Color.WHITE)
	rays=ShaderMaterial.new()
	rays.shader=Meridian
	rays.set_shader_parameter("extent",size)
	rays.set_shader_parameter("victory",win)
	rays.set_shader_parameter("perfect",perfect)
	shade.material=rays
	coast=scene.layer(end_block,Rect2(Vector2.ZERO,size))
	var title=A.icon(kind)
	span=Vector2(size.x*.91,size.x*.91*title.get_height()/float(title.get_width()))
	var center=size*.5
	medal=scene.image(coast,title,A.center(center,span))
	ink=ShaderMaterial.new()
	ink.shader=Gild
	ink.set_shader_parameter("t",-1.)
	medal.material=ink
	narrative=scene.layer(coast,Rect2(0,center.y+span.y*.575,size.x,36*px))
	scene.gradient(narrative,Rect2(Vector2(0,-2),narrative.size+Vector2(0,4)),[Color("050e2100"),Color("03152bb8"),Color("061530bd"),Color("03152bb8"),Color("050e2100")],true,[0.,.31,.5,.69,1.])
	var detail=("스테이지 %02d   ·   "%(scene.s.chapter+1)+level) if regular else level+"   ·   %d웨이브"%scene.b.cleared_rounds()
	scene.txt(narrative,detail,Rect2(Vector2.ZERO,narrative.size),roundi(17*px),A.MILK if win else A.ICE,675,1,"body",2,1)
	_sample_outcome()

func _sample_outcome():
	var t=time
	end_block.visible=t>=0.
	if t<0.:return
	if not scene.app.end_sounded:
		scene.app.end_sounded=true
		scene.app.cue("victory" if victory else "defeat")
	rays.set_shader_parameter("age",t)
	var emerge=clampf((t-.051)*4.48,.0,1.)
	var k=1.-pow(1.-emerge,3.)
	var scale_:float
	if victory:
		scale_=1.4-.41*k+.022*sin(t*3.2)
	else:
		scale_=.94+.07*k-.02*minf(t,1.6)
	medal.scale=Vector2.ONE*scale_
	medal.modulate.a=smoothstep(.0,.59,emerge)
	var pos=size*.5
	medal.position=pos-span*.5+Vector2(0,px*((11. if victory else -28.)*(1.-k)-7.*sin(PI*.63*t)))
	if victory:
		ink.set_shader_parameter("t",lerpf(-.31,1.24,smoothstep(.22,.92,t)))
		ink.set_shader_parameter("flare",.44*pow(sin(emerge*PI),2.))
	narrative.modulate.a=smoothstep(.21,.46,t)
	narrative.position.y=pos.y+span.y*.49+(14.-16.*narrative.modulate.a)*px
	queue_redraw()

func _process(dt):
	if not scene or scene.dormant or scene.app.suspended or scene.app.paused or scene.app.stack:return
	time+=minf(dt,.1)
	match current:
		"arrival":_sample_entry()
		"alert":_sample_alert()
		"conclude":_sample_outcome()

func _draw():
	if current!="conclude" or scene.app.low:return
	var t=time
	var mid=size*.5
	# The same drawn star remains a small folded petal on a loss.
	for i in (59 if perfect else 39 if victory else 23):
		var u=clampf((t-.074-fmod(i*.113,.38))*.99,0.,1.)
		if u<.002 or u>.997:continue
		var angle=2.399963*i
		var dir=Vector2.from_angle(angle)
		var q=1.-pow(1.-u,3.31)
		var dx=mid+dir*Vector2(1.,.8)*px*((34.+(i*73)%241)*q+58.)
		if victory:
			dx.y-=px*(58.*u+37.*sin(u*PI))
			dx.y+=px*70.*u*u
		else:
			dx=mid+Vector2(dir.x*195.,dir.y*151.+u*116.)*px
		var tint=(A.MINT if i%3==0 and perfect else A.GOLD if i%2 else A.MILK) if victory else Color("e09aaf")
		var f=pow(sin(u*PI),.65)
		var n=(3.6+(i*71)%9)*px*f
		var c=A.tint(tint,minf(.88,f),1.71 if victory else .94)
		D.star(self,dx,n,c,.25,4,angle+t*.41)
		if i%3==0:D.glow(self,dx,n*5.,Color(c,.39*f))

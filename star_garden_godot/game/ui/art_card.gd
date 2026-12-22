extends "res://ui/plate.gd"
## Ultimate command. The portrait remains legible through charge, spent,
## active and absent states. An empty slot costs nothing to inspect.
const D=preload("res://field/palette.gd")
const B=D.B
const READY=Color("ffe293")
const ON=Color("7ff4eb")
const DIM=Color("99adcd")
const LABEL=Color("091934ed")
var fight
var id=""
var hero
var face
var index=0
var tone
var title
var cost
var rank=0
var ready_now=false
var timer=""
var ratio=0.
var active=0.
var spent=false
var pulse_time=0.
var flash_good=false
var live=true
var timer_bar=false
var signature
var actual_id=""

func bind(host,i):
	fight=host
	index=i
	id=fight.s.deck[index]
	hero=B.H[id]
	tone=Color(hero.color)
	face=A.thumb(id)
	title=hero.skill.name
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	configure("skill_"+id,"none",fight.release_skill.bind(id),fight.app)
	button_down.connect(fight.hold_start.bind(id))
	button_up.connect(fight.hold_cancel.bind(id))
	mouse_exited.connect(fight.hold_cancel.bind(id))
	focus_mode=Control.FOCUS_ALL
	sound=""
	refresh()
	return self

func refresh():
	var b=fight.b
	var s=b.s
	var u=b.best_unit(id)
	var lock=b.cast_lock(id)
	var wait=lock if lock and lock.kind not in ["spent","evolution"] else b.active_skill(id)
	var before=ready_now
	var needed=b.skill_cost(id)
	title=B.F.RUMI_DREAM.name if b.rumi_dream(u) else b.skill_name(id)
	ratio=clampf(s.gauge/float(needed),0.,1.)
	cost=fight.skill_price(id).replace("  ·  ","+")
	rank=0
	for ally in s.board:
		if ally and ally.hero==id:rank=maxi(rank,ally.rank)
	live=not app.paused and s.phase=="combat" and not fight.end_state
	spent=lock and lock.kind=="spent"
	active=clampf(wait.remaining/float(wait.total),0.,1.) if wait else 0.
	timer="%.1f초"%wait.remaining if wait else "사용" if spent else ""
	ready_now=ratio>=1. and s.gold>=hero.skill.get("goldCost",0) and u!=null and not lock and live
	if not before and ready_now and signature!=null:pulse(true)
	var sig=[floori(ratio*80.),cost,title,rank,ready_now,timer,spent,live]
	if sig!=signature:
		signature=sig
		queue_redraw()

func pulse(positive=true):
	pulse_time=.48 if positive else .23
	flash_good=positive
	queue_redraw()

func _process(delta):
	if not is_instance_valid(fight) or fight.dormant or not is_visible_in_tree():return
	if pulse_time>0.:
		pulse_time=maxf(0.,pulse_time-delta)
		queue_redraw()
	if button_pressed or ready_now and not app.reduced or light>.01:queue_redraw()

func _draw():
	if not fight or not is_inside_tree():return
	var wide=fight.wide
	var w=size.x
	var h=size.y
	var loaded=rank>0
	var day=fight.bright
	var t=fight.field.clock if not app.reduced else .0
	var shine=(.52+.48*sin(t*3.71+index*.32)) if ready_now else 0.
	var power=pulse_time/(.48 if flash_good else .23)
	var awake=power if flash_good else 0.
	var rim=READY if ready_now else ON if active>0 else Color("647ca2") if loaded else Color("344963")
	var top=tone.darkened(.57).lerp(Color("172c49"),.45)
	var bottom=Color("0e1c36")
	if ready_now:top=top.lerp(Color("805439"),.32)
	if not loaded:top=bottom
	if day:
		top=Color("fffefa") if loaded else Color("dae5ed")
		bottom=Color("ffecba") if ready_now else Color("e7f2ff") if loaded else Color("b8c8d3")
		rim=Color("ca8023") if ready_now else Day.GREEN if active>0 else Color("7196b7") if loaded else Color("8eabba")
	if power and not flash_good:rim=rim.lerp(Color("ff706a"),power)
	var glow=.14*light+.18*awake
	top=top.lightened(glow)
	bottom=bottom.lightened(glow*.55)
	var rect=Rect2(.9,.9,w-1.8,h-1.8)
	var bevel=10. if wide else 8.
	var poly=D.octagon(rect.get_center(),rect.size*.5,bevel)
	var body=PackedColorArray([top,top,top,bottom,bottom,bottom,bottom,top])
	draw_polygon(poly,body)
	var middle=Vector2(minf(64.,h*.71),h*.47) if wide else Vector2(w*.5,(h-16)*.51+2)
	var fw=minf(98.,h*1.08) if wide else minf(w-8,h-15)
	var dye=Color.WHITE if ready_now else Color("dce3f5") if loaded else Color("7788a7")
	if day and loaded:dye=Color.WHITE
	var glow_base=.31+.25*shine if loaded else .07
	D.glow(self,middle,Vector2(fw*1.5,fw*1.24),Color(tone,glow_base+.13*awake))
	if wide:
		var end=middle.x+fw*.53+9
		for j in 3:
			draw_line(Vector2(end+4*j,h*.10),Vector2(end-22.+4*j,h*.9),Color(rim,.38 if j==1 else .16),2. if j==1 else .9,true)
		var n=minf(fw,h-1)
		draw_texture_rect(face,A.center(middle,n),false,dye)
		var start=end+13
		var sw=w-start-(91 if cost.length()>4 else 62)
		A.draw_label(self,hero.name,Vector2(start,h*.323),15,Day.text(tone.lightened(.46)) if day and loaded else Day.SLATE if day else tone.lightened(.28) if loaded else DIM,625 if day else 600,"body",0,0 if day else 1,sw)
		var text_px=20
		var max_w=w-start-18
		while text_px>13 and A.measure(title,text_px,805)>max_w:text_px-=1
		A.draw_label(self,title,Vector2(start,h*.645),text_px,Day.PIGMENT if day and loaded else Day.SLATE if day else A.MILK if loaded else DIM,805,"body",0,0 if day else 1,max_w)
		var cw=A.measure(cost,16,730)+18
		A.ico(self,"star",Vector2(w-cw-7,h*.334),17.,Day.BRONZE if day and ready_now else Day.SLATE if day else rim if ready_now else A.QUIET)
		A.draw_label(self,cost,Vector2(w-15.,h*.334),16,Day.BRONZE if day and ready_now else Day.SLATE if day else READY if ready_now else A.QUIET,730,"body",2)
		A.draw_label(self,index+1,Vector2(15,h-19),12,Day.SLATE if day else DIM,750,"body",1,0 if day else 2)
	else:
		draw_texture_rect(face,A.center(middle,fw),false,dye)
		var cy=h-15.
		var cy_dim=Vector2(w-8,19)
		var strip=D.octagon(Vector2(w*.5,cy),cy_dim*.5,4.)
		draw_colored_polygon(strip,Color("164368") if day and loaded else Color("465970") if day else Color("07152aa9") if loaded else Color("0b1a30aa"))
		var n=14 if cost.length()<5 else 12
		var cw=A.measure(cost,n,760)
		A.ico(self,"star",Vector2((w-cw)*.5-5,cy-.5),14.,READY if ready_now else DIM)
		A.draw_label(self,cost,Vector2(w*.5+9.,cy),n,READY if ready_now else A.ICE if loaded or day else DIM,760)
	var edge=1.8 if ready_now else 1.15
	draw_polyline(D.outline(poly),Color(rim.lightened(.41*light),.95 if ready_now or active else .76),edge,true)
	if loaded:
		var point=Vector2(18 if wide else 15,14 if wide else 11)
		var q=D.octagon(point,Vector2(16 if wide else 13.5,10. if wide else 9.),4.)
		draw_colored_polygon(q,LABEL)
		draw_polyline(D.outline(q),Color(rim,.83),1.,true)
		A.ico(self,"star",point-Vector2(5,0),12. if wide else 10.,A.GOLD)
		A.draw_label(self,rank,point+Vector2(6,0),14 if wide else 12,A.MILK,810)
	var floor_y=h-3.7
	var x=(w-18.)*(active if active>0 else ratio if loaded else 0.)
	if x>1.:
		var bar=ON if active>0 else READY if ready_now else Color("82c6f2")
		if day:bar=Color("118a8e") if active>0 else Color("e68720") if ready_now else Day.BLUE
		draw_rect(Rect2(9.,floor_y-1,x,3.),bar)
		if ready_now:
			var at=Vector2(10.+(w-20.)*fposmod(t*.53-index*.06,1.),floor_y)
			D.glow(self,at,Vector2(w*.52,14),Color(READY,.35+.33*shine))
			A.ico(self,"spark",at,10.,Color("ffffee"))
			var pt=Vector2(w-9.,9)
			D.glow(self,pt,30.,Color(READY,.54*shine))
			A.ico(self,"spark",pt,12.+shine*4.,READY)
	if timer:
		var v=Vector2(middle.x,h-16 if wide else h-33)
		var q=D.octagon(v,Vector2(25,10.),4.)
		draw_colored_polygon(q,Color("0a263bee"))
		A.draw_label(self,timer,v,14 if wide else 13,ON if not spent else DIM,825,"body",1,1)
	if button_pressed and fight.held==id:
		var d=clampf(1.-fight.preview_delay/.38,0.,1.)
		draw_arc(middle,fw*.49,-PI*.5,-PI*.5+TAU*d,38,Color("fff6be"),3.,true)

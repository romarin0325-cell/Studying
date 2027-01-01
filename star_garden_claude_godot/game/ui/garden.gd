extends "res://ui/shell.gd"
const Matte=preload("res://ui/plant.gdshader")
# 화분 입구의 높이(그림 한 칸 기준). 이 위쪽만 바람에 흔들린다.
const BRIM={"rose":.56,"spring":.52,"seed":.50,"crit":.55,"critDamage":.62,"stardust":.66}
const Dew=preload("res://ui/watering.gd")
const Seal=preload("res://ui/progress_seal.gd")
const Feather=preload("res://ui/feather.gdshader")
var selected="rose"
var dawn=false
var ids=[]
var room:Rect2
var glass
var cut
var crop
var sky_
var garden_keys={}
var unlocked=0
var sets={}
var notices_=[]
var ready_ids=[]
var new_dot
var fields
var tray
var missions:Rect2
var basket:Rect2
var timer
var pickups
var slots={}
var prize=0
var last_collect=0
var grow_control
var garden_stats
var price_text
var lamp
var hold=.0
var holding=false
var repeated=false
var growing=false
var ui
var shine
var shining_pot
var stream
var readout={}
var level_flash
var rise
var burst_time=.0
var has_jump=false
var body_

func build():
	unlocked=P.unlock_stage(p)
	dawn=vm.get("tab","dream")=="dawn"
	ids=P.G.GARDENS[1 if dawn else 0].beds.duplicate()
	selected=vm.get("selected",ids[0])
	if not selected in ids:selected=ids[0]
	ids.sort_custom(func(a,b):return P.G.BED_UI[a].order<P.G.BED_UI[b].order)
	crop="garden-beds-dawn" if dawn else "garden-beds"
	sky_=A.greenhouse(wide,bright,dawn)
	block(self,screen,Color("342942") if dawn else Color("8ab4c6") if bright else Color("091d37"))
	var w=minf(inside.size.x,1580. if wide else 685.)
	var x=(W-w)*.5
	var smallgap=9. if not wide else 16.
	var top=head_h+5
	var foot=bottom-17.
	var h=foot-top
	if wide:
		var side=clampf(w*.395,463,610)
		var gap=clampf(.026*w,16,48)
		room=Rect2(x,top,w-side-gap,h)
		x+=room.size.x+gap
		var gap2=clampf(h*.041,14,37)
		var fh=clampf(h*.431,198,299)
		var dh=clampf(h*.37,200,260)
		missions=Rect2(x,top+(h-fh-dh-gap2)*.5,side,dh)
		basket=Rect2(x,missions.end.y+gap2,side,fh)
	else:
		var dh=clampf(.219*h,146.,179.)
		var fh=clampf(.217*h,149.,207.)
		room=Rect2(x,top,w,h-dh-fh-smallgap*2)
		missions=Rect2(x,room.end.y+smallgap,w,dh)
		basket=Rect2(x,missions.end.y+smallgap,w,fh)
	draw_greenhouse()
	if wide:
		if missions.position.y-top>36:
			var gap=missions.position.y-top
			var head=missions.position.y-gap*.58
			txt(self,"정원 소식",Rect2(missions.position.x,head-19,missions.size.x,36),24,A.AZURE if bright else CREAM,700,MID,"title",1 if not bright else 0)
			for right in [false,true]:
				rule(self,missions.position.x+missions.size.x*(.038 if not right else .679),head,missions.size.x*.283,A.AZURE if bright else WHEAT)
	fields=layer(self,room)
	show_tabs()
	make_pots()
	update_garden()
	set_services()
	shell()
	if vm.has("flash") and not reduced:
		var who=vm.flash
		vm.erase("flash")
		if who in ["basket","dispatch"]:
			var mid=basket.get_center() if who=="basket" else missions.get_center()
			sparkle(self,mid,GOLD,1.55)

func draw_greenhouse():
	var dw=clampf(room.size.x*1.148,room.size.x+22.,maxf(room.size.x+22.,room.size.y*1.73))
	var dh=dw*1290./720.
	var ground=room.position.y+room.size.y*(.49 if small else .517 if not wide else .54)
	if tall and not wide:ground=minf(room.end.y-151,ground+16)
	cut=ground
	var x=room.get_center().x
	var glass_bg
	if wide:glass_bg=staged(self,sky_,screen,.655,Vector2(W*.5,ground+room.size.y*.085),H*1.17)
	else:
		cover(self,sky_,screen,Vector2(.48,.54),Color(.6,.56,.78,.42 if dawn else .73))
		glass_bg=image(self,A.texture(sky_),Rect2(x-dw*.5,ground-.632*dh,dw,dh))
		glass_bg.material=ShaderMaterial.new()
		glass_bg.material.shader=Feather
		glass_bg.material.set_shader_parameter("side",.049)
	var shade=Color("ebe0e1") if dawn and bright else Color("120f25") if dawn else Color("e1f3ff") if bright else Color("07152b")
	gradient(self,screen,[Color(shade,.39 if wide else .61),Color(shade,.0),Color(shade,.0),Color(shade,.91),Color(shade,.99)],false,[0.,.169,clampf((ground-31.)/H,.18,.58),minf(.956,(room.end.y+21)/H),1.])
	if wide:gradient(self,Rect2(room.end.x-100,0,W-room.end.x+100,H),[Color(shade,.0),Color(shade,.81),Color(shade,.72)],true,[.0,.273,1.])
	if not reduced and not app.low:
		Air.dust(self,Rect2(room.position,Vector2(room.size.x,ground-room.position.y)),58 if wide else 37,bright,16)
		var layer_=Air.stars(self,Rect2(room.position,room.size*Vector2(1.,.56)),22,false,bright)
	if not bright and not app.low:Air.light_pool(self,Vector2(x,ground),dw*.53,Color("ffa868") if dawn else Color("61cbd9"),.24)
	if vm.get("flip",false):
		vm.erase("flip")
		if not reduced:pulse_in(glass_bg,.0,Vector2(.0,-18.),.46)

func show_tabs():
	var w=minf(room.size.x-16.,450. if wide else 349.)
	var x=(room.size.x-w)*.5
	var h=53. if wide else 44.
	var b=plate(fields,Rect2(x-5.,-2,w+10,h+8),"veil",{"corner":-11.})
	garden_keys=tabs(fields,Rect2(x,2,w,h),{"dream":"꿈의 온실","dawn":"새벽 온실"},"dawn" if dawn else "dream",change,20 if wide else 17,"tab_",[] if P.bed_open("crit",unlocked) else ["dawn"])
	new_dot=dot(garden_keys.dawn,garden_keys.dawn.size.x-4.,3.,13)
	new_dot.visible=P.bed_open("crit",unlocked) and P.G.GARDENS[1].beds.all(func(id):return p.beds[id]==0)

func change(tab):
	if dawn==(tab=="dawn"):return
	vm.tab=tab
	vm.flip=true
	vm.erase("selected")
	app.cue("page")
	refresh()

func make_pots():
	var w=room.size.x
	var h=room.size.y
	var info_h=clampf(.209*h,81.,121. if wide else 98.)
	var stats_y=h-info_h
	var hh=clampf(.144*h,50.,69.)
	var label_y=stats_y-hh-9.
	if h>423:label_y-=minf(37.,(h-423.)*.19)
	var gap=8. if wide else 3.
	var span=(w-2*gap)/3.
	var highest=69. if wide else 54.
	for i in ids.size():
		var id=ids[i]
		var meta=P.G.BED_UI[id]
		var open=P.bed_open(id,unlocked)
		var col=Color(meta.color)
		var cx=i*(span+gap)+span*.5
		var oy=minf(label_y-(25. if wide else 23.),cut-room.position.y+(0. if i==1 else .056*h))
		var n=minf(span*1.11,oy-highest+11.)
		var pos=Vector2(cx,oy-n*.454)
		var d=Rect2(cx-span*.5,highest-2,span,label_y+hh-highest+3)
		var node=click(fields,d,"bed_"+id,choose.bind(id))
		node.no_zoom=true
		var mid=pos-d.position
		var inner=layer(node,Rect2(Vector2.ZERO,d.size))
		var pool=Vector2(mid.x,oy-d.position.y-n*.027)
		image(inner,A._light,A.center(pool+Vector2(0,n*.051),Vector2(n*1.26,n*.328)),Color("3f5a8a88") if bright else Color("01091ae4"))
		var base=block(inner,A.center(pool,Vector2(n*1.04,n*.281)),Color.WHITE)
		base.material=ShaderMaterial.new()
		base.material.shader=preload("res://ui/pedestal.gdshader")
		base.material.set_shader_parameter("metal",col)
		base.material.set_shader_parameter("warmth",1. if dawn else .0)
		base.material.set_shader_parameter("still",reduced)
		base.material.set_shader_parameter("day",1. if bright else 0.)
		var glow=haze(inner,mid.x,mid.y,n*1.29,n*1.18,Color(col,.59),1.31,true)
		var mist=haze(inner,pool.x,pool.y,n*1.16,n*.16,Color(col,.38),1.13)
		image(inner,A._light,A.center(pool+Vector2(0,n*.012),Vector2(n*.86,n*.17)),Color("24407f70") if bright else Color("01091a99"))
		var sprite=image(inner,bed_art(id),A.center(mid,n))
		sprite.pivot_offset=Vector2(n*.5,n*.93)
		sprite.material=ShaderMaterial.new()
		sprite.material.shader=Matte
		var look={"extent":n,"brim":BRIM[id],"phase":i*2.1,"asleep":not open,"still":reduced,"light":col}
		for key in look:sprite.material.set_shader_parameter(key,look[key])
		var sy=label_y-d.position.y
		var lvl=tag(node,Rect2(span*.5-33,sy-(23 if wide else 20),66,25 if wide else 22),"",col,15,true)
		var ready=dot(node,span*.5+28,sy-18,12)
		var lock=plate(node,A.center(mid,40. if wide else 33.),"float")
		icon(lock,"lock",lock.size.x*.5,lock.size.y*.5,lock.size.x*.58,WHITE)
		lock.visible=not open
		lvl.visible=open
		var box=plate(node,Rect2(0,sy,span,hh),"veil",{"corner":-7})
		var name_=txt(box,meta.name,Rect2(3,4,span-6,hh*.46),19 if wide else 16,WHITE,770)
		var value=txt(box,"",Rect2(4,hh*.49,span-8,hh*.45),16 if wide else 14,MUTE,660)
		node.move_child(lvl,-1)
		node.move_child(ready,-1)
		sets[id]={"node":node,"sprite":sprite,"glow":glow,"mist":mist,"ready":ready,"lvl":lvl,"h":inner,"title":name_,"value":value,"box":box,"open":open,"base":base,"n":n,"pos":pos,"color":col}
		if not reduced:
			pulse_in(inner,.059*i,Vector2(0.,6.),.34)
			if open:
				var wink=glint(node,mid.x+n*.247,mid.y-n*.247,19,col,1.+i*.29)
				wink.modulate.a=.81
				var tw=mist.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
				tw.tween_property(mist,"scale:x",.75,1.2+i*.31)
				tw.tween_property(mist,"scale:x",1.,1.2+i*.31)
	var info=plate(fields,Rect2(0,stats_y,w,info_h),"panel",{"corner":-10.,"inlay":0.})
	var btn_w=minf(w*.444,238.)
	var btn_x=w-btn_w-12
	ui=info
	garden_stats=layer(info,Rect2(0,0,btn_x,info_h))
	grow_control=click(info,Rect2(btn_x,10,btn_w,info_h-20),"water",tap_bed,"gold")
	grow_control.button_down.connect(start_hold)
	grow_control.button_up.connect(end_hold)
	grow_control.mouse_exited.connect(exit_grow)
	grow_control.focus_exited.connect(exit_grow)
	grow_control.sound=""
	tray=layer(grow_control,Rect2(Vector2.ZERO,grow_control.size))

func bed_stage(id):
	var lv=p.beds[id]
	var b=P.T.beds[id]
	return 3 if lv>=b.knee2 else 2 if lv>=b.knee else 1 if lv>=ceili(b.knee*.35) else 0

func bed_art(id):
	return A.frame(crop,P.G.BED_UI[id].row*4+bed_stage(id),2.)

func stat(id,lv):
	var value=P.bed_effect(id,lv)
	match id:
		"spring":return str(value)
		"seed":return "+%d"%int(value)
		"rose","stardust":return "+%d%%"%roundi(value*100)
	return _compact(value*100)+"%"

func choose(id):
	selected=id
	vm.selected=id
	update_garden()
	var plant=sets[id]
	if not reduced and plant.open:
		sparkle(fields,plant.pos,plant.color,.85)
		if not growing:
			var tw=plant.sprite.create_tween()
			tw.tween_property(plant.sprite,"scale",Vector2.ONE*1.064,.113)
			tw.tween_property(plant.sprite,"scale",Vector2.ONE,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func update_garden(watered=false):
	if new_dot.visible and dawn and ids.any(func(id):return p.beds[id]!=0):new_dot.visible=false
	for id in sets:
		var obj=sets[id]
		var meta=P.G.BED_UI[id]
		var open=obj.open
		var bright_=id==selected
		var col=obj.color
		var lv=p.beds[id]
		# 별가루가 줄면 다른 화분의 구매 가능 여부도 달라진다. 그림과 글자는 바뀐 화분만 갱신한다.
		obj.ready.visible=open and p.dust>=P.bed_cost(id,lv)
		if watered and not bright_:continue
		var step=bed_stage(id)
		if obj.get("step",-1)!=step:
			obj.step=step
			obj.sprite.texture=bed_art(id)
		obj.glow.visible=bright_ and open
		obj.mist.visible=open
		obj.lvl.get_child(0).text="Lv. %d"%lv
		obj.sprite.modulate=Color(1.,1.,1.,1. if open else .73)
		obj.h.pivot_offset=Vector2(obj.node.size.x*.5,obj.node.size.y*.65)
		obj.h.scale=Vector2.ONE*(1. if bright_ else .912)
		obj.base.modulate.a=1. if open else .77
		obj.base.material.set_shader_parameter("active",1. if bright_ else .0)
		# 좁은 화면에서는 이름표에 다 들어가지 않는다. 전체 이름은 바로 아래 칸에 있다.
		var label=(meta.effect if wide else meta.effect.trim_prefix("모든 동료 "))+" "+stat(id,lv) if open else "스테이지 %d"%P.T.beds[id].unlock
		obj.value.text=label
		var n=16 if wide else 14
		while n>12 and A.measure(label,n,660)>obj.value.size.x-2:n-=1
		obj.value.add_theme_font_size_override("font_size",n)
		if watered:continue
		if sunlit:obj.box.restyle("active" if bright_ else "veil",{"corner":-7.,"trim":col})
		else:obj.box.restyle("active" if bright_ else "veil",{"corner":-7.,"trim":col if bright_ else Color(col,.42),"high":Color(col.darkened(.68),.96) if bright_ else Color("11233fea")})
		# 고른 화분의 이름표는 낮에는 남색, 밤에는 밝은 하늘색이다. 글자색은 바탕 밝기에 맞춘다.
		obj.title.add_theme_color_override("font_color",Day.ink(obj.box,CREAM))
		obj.value.add_theme_color_override("font_color",Day.ink(obj.box,WHITE if bright_ else MUTE))
	update_growth()

func clear(parent):
	for child in parent.get_children():
		child.hide()
		child.queue_free()

func update_growth():
	var item=sets[selected]
	var lv=p.beds[selected]
	var cost=P.bed_cost(selected,lv)
	var data=P.G.BED_UI[selected]
	var ready=item.ready.visible
	# 공통 프레임과 수치 노드는 선택 또는 잠금·구매 상태가 변할 때만 교체한다.
	var reuse=item.open and readout.get("id","")==selected and readout.ready==ready
	if not reuse:
		clear(garden_stats)
		clear(tray)
		readout={"id":selected if item.open else "","ready":ready}
	var c=item.color
	var w=garden_stats.size.x
	var h=garden_stats.size.y
	var left=21 if wide else 14
	var k=stat(selected,lv) if item.open else ""
	var tw=clampf(A.measure(k,26,740)+6.,48.,w*.399)
	var value=fmt(cost)
	var width=clampf(A.measure(value,18 if wide else 16,750)+6.,31.,tray.size.x-56.)
	var x=(tray.size.x-25.-width)*.5
	if reuse:
		readout.before.text=k
		readout.before.size.x=tw
		readout.arrow.position.x=left+tw+7.-8.5
		readout.after.text=stat(selected,lv+1)
		readout.after.position.x=left+tw+25
		readout.after.size.x=w-left-tw-30
		if ready:
			readout.pill.position.x=x-7.
			readout.pill.size.x=width+36.
		readout.dust.position.x=x
		readout.cost.position.x=x+25.
		readout.cost.size.x=width
		readout.cost.text=value
		return
	if sunlit:ui.restyle("panel",{"trim":c,"corner":-10.,"inlay":.0})
	else:ui.restyle("panel",{"trim":Color(c,.82),"corner":-10.,"inlay":.0,"high":Color(c.lerp(DEEP,.84),.98)})
	txt(garden_stats,data.effect,Rect2(left,6,w-left-6,h*.35),20 if wide else 16,CREAM,670,LEFT)
	if wide and item.open:txt(garden_stats,"길게 누르면 연속 강화",Rect2(w*.5,h*.46,w*.5-14.,h*.40),15,MUTE,660,RIGHT)
	if item.open:
		readout.before=txt(garden_stats,k,Rect2(left,h*.393,tw,h*.459),27 if wide else 23,WHITE,745,LEFT)
		readout.arrow=icon(garden_stats,"next",left+tw+7,h*.615,17,MUTE)
		readout.after=txt(garden_stats,stat(selected,lv+1),Rect2(left+tw+25,h*.393,w-left-tw-30,h*.459),29 if wide else 24,AQUA,775,LEFT)
	else:
		txt(garden_stats,"잠겨 있는 화단입니다.",Rect2(left,h*.404,w-left-6,h*.432),19,SKY,700,LEFT)
	w=tray.size.x
	h=tray.size.y
	grow_control.restyle("gold" if ready else "off")
	if item.open:
		txt(tray,"물 주기",Rect2(6,2,w-12,h*.49),23 if wide else 19,INK if ready else WHITE,800)
		# 별가루 그림은 레몬색 면에 묻히므로 값표를 흰 바탕에 올린다.
		if ready:readout.pill=plate(tray,Rect2(x-7.,h*.685-13.,width+36.,26.),"tag",{"fill":Color.WHITE,"tone":true,"corner":13.,"lean":0.})
		readout.dust=icon(tray,"dust",x+10.5,h*.685,21)
		readout.cost=txt(tray,value,Rect2(x+25,h*.486,width,h*.39),18 if wide else 16,INK if ready else ROSE,750)
	else:
		icon(tray,"lock",w*.5,h*.266,22,MUTE)
		txt(tray,"스테이지 %d"%P.T.beds[selected].unlock,Rect2(3,h*.46,w-6,h*.41),17,MUTE,680)
	grow_control.disabled=not ready

func start_hold():
	holding=true
	hold=.0
	repeated=false

func end_hold():
	holding=false

func exit_grow():
	# Losing keyboard focus or dragging outside cancels the repeat.
	if holding:
		# A drag back over the button must not turn a cancelled press into a tap.
		repeated=true
		end_hold()

func tap_bed():
	if repeated:return
	grow()

func _process(dt):
	if not holding:return
	if not app.allows(grow_control) or not grow_control.button_pressed or not grow_control.is_visible_in_tree() or grow_control.disabled or not get_window().has_focus() and app.clock_override<0:
		end_hold()
		return
	hold+=minf(.15,dt)
	if hold>=(.15 if repeated else .42):
		hold=.0
		repeated=true
		if not grow():end_hold()

func grow():
	if not sets[selected].ready.visible:return false
	var old=bed_stage(selected)
	var receipt=act("bed",{"id":selected})
	if not receipt.ok:return false
	update_garden(true)
	update_alerts()
	var stage_changed=bed_stage(selected)!=old
	var item=sets[selected]
	app.cue("flower" if stage_changed else "water")
	if not reduced:
		animate_water(item,stage_changed,receipt.level)
	if not item.ready.visible:
		end_hold()
		grow_control.scale=Vector2.ONE
		grow_control.light=0.
	return true


func animate_water(item,stage_changed,level):
	var sprite=item.sprite
	if shine and shine.is_valid():shine.kill()
	if is_instance_valid(shining_pot) and shining_pot!=sprite:
		shining_pot.scale=Vector2.ONE
		shining_pot.material.set_shader_parameter("wet",.0)
	shining_pot=sprite
	# 연타 도중 크기를 강제로 되돌리지 않는다. 눌린 자리에서 다음 작은 반동으로 잇는다.
	var k=1. if stage_changed else .50 if repeated else .76
	shine=sprite.create_tween().set_parallel()
	shine.tween_property(sprite,"scale",Vector2(1.+.06*k,1.-.076*k),.047)
	shine.tween_property(sprite,"scale",Vector2(1.-.04*k,1.+.116*k),.078).set_delay(.047).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	shine.tween_property(sprite,"scale",Vector2.ONE,.18).set_delay(.125).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var wet=sprite.material.get_shader_parameter("wet")
	if wet==null:wet=.0
	shine.tween_method(func(v):sprite.material.set_shader_parameter("wet",v),wet,.66,.065)
	shine.tween_method(func(v):sprite.material.set_shader_parameter("wet",v),.66,.0,.24).set_delay(.065)
	if not is_instance_valid(stream):
		stream=Dew.new()
		fields.add_child(stream)
	stream.pour(item.pos,item.n,item.color,stage_changed)
	if stage_changed:sparkle(fields,item.pos,item.color,1.86)
	if repeated and not stage_changed:return
	if rise and rise.is_valid():rise.kill()
	if not is_instance_valid(level_flash):
		level_flash=txt(fields,"",Rect2(0,0,132,44),21,GOLD,830,MID,"body",2)
	level_flash.text="Lv. %d"%level
	level_flash.add_theme_font_size_override("font_size",28 if stage_changed else 21)
	level_flash.position=item.pos-Vector2(66,item.n*.23+22.)
	level_flash.modulate.a=1.
	rise=level_flash.create_tween().set_parallel()
	rise.tween_property(level_flash,"position:y",level_flash.position.y-37.,.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(level_flash,"modulate:a",.0,.23).set_delay(.35)

func set_services():
	if body_:
		body_.hide()
		body_.queue_free()
	slots.clear()
	body_=layer(self,screen)
	dispatch_panel()
	basket_panel()
	update_alerts()

func dispatch_entry(slot):
	for d in p.dispatches:
		if d.slot==slot:return d
	return {}

func dispatch_panel():
	var w=missions.size.x
	var h=missions.size.y
	var node=plate(body_,missions,"plate",{"corner":9.})
	node.set_meta("action","dispatch_panel")
	var count=P.dispatch_slots(unlocked) if feature("dispatch") else 0
	var hh=clampf(h*.302,52.,61.)
	txt(node,"파견",Rect2(16,1,62,hh),24 if wide else 21,CREAM,745,LEFT,"title")
	if count:txt(node,"%d / %d 파견 중"%[p.dispatches.size(),count],Rect2(73 if wide else 66,2,120,hh),16 if wide else 15,MUTE,680,LEFT)
	icbtn(node,Rect2(w-51,hh*.5-23,46,46),"dispatch_info","info",show_sheet.bind("dispatch_info"),"none",22,WHITE)
	ready_ids.clear()
	for d in p.dispatches:
		if d.end<=now:ready_ids.append(d.slot)
	if ready_ids.size()>1:
		btn(node,Rect2(w-187,hh*.5-23,132,46),"get_all","모두 받기",collect_all,"gold",16,"gift")
	elif P.HAS_STUDY and p.dispatches.any(func(d):return d.end>now):
		var done=p.daily.day==P.calendar(now).day and p.daily.accel
		var b=btn(node,Rect2(w-190,hh*.5-22,134,44),"accel","가속 사용 완료" if done else "퀴즈로 가속",show_sheet.bind("quiz",{"mode":"accel"}),"off" if done else "teal",16,"time")
		b.disabled=done
	elif p.dispatches.size()<count:
		txt(node,"소요 시간 %d시간"%P.T.dispatchHours,Rect2(w-218,2,161,hh),15,MUTE,630,RIGHT)
	var gap=8. if wide else 6.
	var pad=14. if wide else 10.
	var sw=(w-2.*pad-3.*gap)/4.
	var sh=h-hh-pad
	for slot in 4:
		var item=dispatch_entry(slot)
		var open=slot<count
		var end=not item.is_empty() and item.end<=now
		var n=clampf(sh-33.,39.,sw-10)
		var r=Rect2(pad+slot*(sw+gap),hh,sw,sh)
		var b=click(node,r,"dispatch_"+str(slot),handle_slot.bind(slot),"active" if end else "jade" if open else "dark",{"corner":-7.})
		var cy=(sh-23)*.5
		var center=Vector2(sw*.5,cy)
		var status=""
		var tone=WHITE
		var seal
		if item:
			var color=A.GRADE[P.H[item.hero].rarity]
			seal=place(b,Seal.new(),A.center(center,n)).assign(ratio(item),GOLD if end else color,"",bright)
			art(b,A.thumb(item.hero),A.center(center,n*.76))
			status="받기!" if end else duration(item.end-now)
			tone=GOLD if end else WHITE
			if end:dot(b,sw*.81,9.,11)
		elif open:
			tone=AQUA
			var holder=plate(b,A.center(center,n*.8),"float",{"trim":Color(tone,.41)})
			icon(b,"plus",center.x,center.y,clampf(n*.47,22.,41.),tone)
			status="보내기"
		else:
			tone=MUTE
			icon(b,"lock",center.x,center.y,clampf(n*.36,21.,35.),tone)
			status="스테이지 %d"%maxi(P.G.DISPATCH_UNLOCK_STAGES[slot],0 if p.ftue.legacy else P.G.UNLOCKS.dispatch)
		var l=txt(b,status,Rect2(4,sh-30,sw-8,26),17 if wide else 14,tone,730 if open else 565)
		if item and not end:slots[slot]={"label":l,"seal":seal,"item":item}

func ratio(d):
	return clampf(float(now-d.start)/maxf(d.end-d.start,1.),0.,1.)

func handle_slot(slot):
	var d=dispatch_entry(slot)
	if not d:
		var unlock=maxi(P.G.DISPATCH_UNLOCK_STAGES[slot],0 if p.ftue.legacy else P.G.UNLOCKS.dispatch)
		if not feature("dispatch") or slot>=P.dispatch_slots(unlocked):
			note("스테이지 %d 클리어 시 해금됩니다."%unlock)
			return
		show_sheet("dispatch",{"slot":slot})
	elif d.end<=now:collect([slot])
	else:
		note("%s   ·   %s 후 귀환\n별가루 %s   ·   꿈의결정 %s"%[P.H[d.hero].name,duration(d.end-now),fmt(P.dispatch_dust(d.get("dust",0),p.beds,unlocked)),fmt(d.reward)])

func collect_all():
	collect(ready_ids.duplicate())

func collect(list_):
	var dust=0
	var dreams=0
	var heroes=[]
	for slot in list_:
		var d=dispatch_entry(slot)
		if not d:continue
		var r=act("claimDispatch",{"slot":slot})
		if not r.ok:break
		heroes.append(d.hero)
		dust+=r.dust
		dreams+=r.reward
	if heroes:
		# A returned parcel can make the selected bed affordable immediately.
		set_services()
		update_garden()
		show_sheet("receipt",{"heroes":heroes,"dust":dust,"dreams":dreams})
		app.cue("harvest")

func basket_panel():
	pickups=P.basket_state(p,now)
	var ids_=P.G.GIFT_IDS
	var w=basket.size.x
	var h=basket.size.y
	var gift=ids_[pickups.next]
	var n=clampf(.364*h,49.,97.)
	var pad=16. if wide else 10.
	var c=Color(P.G.GIFTS[gift].color)
	var node=plate(body_,basket,"plate",{"corner":9.})
	node.set_meta("action","basket_panel")
	var bw=clampf(w*.23,91.,144.)
	var hi=clampf(h*.292,45.,72.)
	var top_h=h*.416
	var line_y=top_h+minf(.196*h,57.)
	haze(node,pad+n*.5,top_h*.57,n*1.57,n*1.32,Color(c,.48))
	art(node,A.frame("gifts",pickups.next),A.center(Vector2(pad+n*.5,top_h*.57),n))
	var x=pad+n+9
	var tw=w-x-bw-pad*2
	txt(node,"선물 바구니",Rect2(x,top_h*.12,tw*.715,top_h*.486),24 if wide else 20,CREAM,710,LEFT,"title")
	txt(node,"%d / %d"%[pickups.ready,P.T.basketMax],Rect2(x+tw*.73,top_h*.12,tw*.27,top_h*.486),17 if wide else 15,c,700,LEFT)
	timer=txt(node,basket_timer(),Rect2(x,top_h*.525,tw+6,top_h*.461),17 if wide else 14,WHITE,635,LEFT)
	var b=btn(node,Rect2(w-pad-bw,top_h*.57-hi*.5,bw,hi),"basket","받기",collect_basket,"gold" if pickups.ready else "off",21 if wide else 17)
	b.disabled=pickups.ready==0
	b.modulate.a=.75 if b.disabled and not sunlit else 1.
	var sw=(w-2*pad)/P.T.basketMax
	var sy=(top_h+line_y)*.5+5
	var n_=clampf(line_y-top_h-2,23.,43.)
	for i in P.T.basketMax:
		var cx=pad+(i+.5)*sw
		var next=(pickups.next+i)%ids_.size()
		if i<pickups.ready:
			haze(node,cx,sy,n_*1.5,n_,Color(Color(P.G.GIFTS[ids_[next]].color),.52))
			art(node,A.frame("gifts",next),A.center(Vector2(cx,sy),n_))
		else:
			plate(node,A.center(Vector2(cx,sy),Vector2(sw-5.,n_*.849)),"dark",{"corner":-4.,"trim":Color("baa3dc40")})
			# 빈칸에는 다음에 올 선물을 흐리게 비춘다.
			var soon=art(node,A.frame("gifts",next),A.center(Vector2(cx,sy),n_*.70))
			soon.modulate=Color(.62,.70,.92,.42 if i==pickups.ready else .24)
		if i==pickups.ready:
			meter(node,Rect2(cx-sw*.42,sy+n_*.351,sw*.84,3),1.-float(pickups.nextIn)/P.basket_ms(),GOLD)
	rule(node,pad,line_y+13,w-pad*2,Color("b89cc7"))
	var cy=(line_y+13+h)*.5
	var link_w=clampf(w*.38,141.,199.)
	var gw=(w-link_w-pad*2-4)/3.
	var pn=clampf(gw*.448,29.,48.)
	for i in ids_.size():
		var left=pad+gw*i
		var symbol=A.frame("gifts",i)
		art(node,symbol,A.center(Vector2(left+pn*.5,cy),pn))
		txt(node,str(p.gifts[ids_[i]]),Rect2(left+pn+3,cy-18,gw-pn-3,36),18 if wide else 15,CREAM,725,LEFT)
	var link=click(node,Rect2(w-pad-link_w,cy-23,link_w,46),"gift_home",app.go.bind("home",{"gift":true}))
	txt(link,"파트너에게 주기",Rect2(3,0,link_w-23,46),18 if wide else 16,GOLD,725,RIGHT)
	icon(link,"next",link_w-8,23,18,GOLD)

func basket_timer():
	return "바구니가 가득 찼습니다" if pickups.full else "다음 선물   "+duration(pickups.nextIn)

func collect_basket():
	var r=act("basket")
	if not r.ok:return
	var totals={}
	for id in r.gifts:totals[id]=totals.get(id,0)+1
	var labels=[]
	for id in totals:
		var i=P.G.GIFT_IDS.find(id)
		var g=P.G.GIFTS[id]
		labels.append("%s +%d"%[g.name,totals[id]])
		if not reduced:sparkle(self,basket.position+Vector2(36+i*(basket.size.x*.185),basket.size.y-31),Color(g.color),1.2)
	app.cue("harvest")
	note("   ·   ".join(labels))
	set_services()

func second():
	super.second()
	if not body_:return
	var b=P.basket_state(p,now)
	if b.ready!=pickups.ready or slots.values().any(func(v):return v.item.end<=now):
		set_services()
		return
	pickups=b
	if timer:timer.text=basket_timer()
	for slot in slots.values():
		slot.label.text=duration(slot.item.end-now)
		slot.seal.rate=ratio(slot.item)
		slot.seal.queue_redraw()

func uncovered():
	set_services()
	update_garden()

func leaving():
	end_hold()


func _notification(what):
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:exit_grow()

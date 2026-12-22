extends "res://ui/page.gd"
## A bounded, spring-settled gallery. Motion follows a touch or mouse directly,
## while keyboard and wheel travel one card per step. Hover never opens a picture.
const Air=preload("res://ui/ambience.gd")
const StarChart=preload("res://ui/constellation.gd")
var items
var book
var at=0
var count=0
var panes=[]
var seals=[]
var dots=[]
var stage
var column=0.
var card_h=.0
var pitch=0.
var mid=Vector2.ZERO
var value=.0
var motion
var pointer=-2
var start=Vector2.ZERO
var drag_value=.0
var tap_at=0
var travelled=.0
var last=Vector2.ZERO
var vel=.0
var event_time=0
var notice
var hint
var left_key
var right_key
var passed=false
var quiet=false

func build():
	items=P.G.CONSTELLATIONS
	count=items.size()
	book=p.study.library
	at=clampi(vm.get("index",book.index),0,count-1)
	value=float(at)
	var lit=book.stars
	var possible=0
	for k in items:
		if k.id in book.unlocked:lit+=k.stars.size()
		possible+=k.stars.size()
	cover(self,"event-twin",screen,Vector2(.38,.2))
	gradient(self,screen,[Color("030a1be6"),Color("03163164"),Color("03102cb9"),Color("02091af2")],false,[0.,.31,.67,1.])
	Air.stars(self,screen,112 if wide else 60,reduced or app.low)
	var top=24 if wide else 16
	icbtn(self,Rect2(margin,top,48,48),"header","back",go_back,"float",21)
	icbtn(self,Rect2(W-margin-48,top,48,48),"album","image",app.go.bind("collection",{"tab":"album"},true),"float",22)
	var x=W*.5
	ribbon_text(self,"STAR   GALLERY" if P.PUBLIC else "STAR   LIBRARY",x-125,top-2,250,GOLD,13)
	txt(self,"별의 회랑" if P.PUBLIC else "별의 서재",Rect2(x-135,top+17,270,45),32,CREAM,730,MID,"title",1)
	var t=top+73
	var w=minf(358.,W-2*margin)
	var panel=plate(self,Rect2(x-w*.5,t,w,44),"veil",{"corner":22.})
	var line_=w*.5
	icon(panel,"image",line_*.28,22,25,GOLD)
	txt(panel,"그림  %d / %d"%[book.unlocked.size(),count],Rect2(line_*.4,0,line_*.57,44),16,WHITE,725)
	block(panel,Rect2(line_,9,1,26),Color(WHEAT,.66))
	icon(panel,"star",line_+line_*.22,22,26)
	txt(panel,"%d / %d"%[lit,possible],Rect2(line_+line_*.36,0,line_*.47,44),17,GOLD,735)
	var top_y=t+65
	var bottom_y=H-(129 if wide or tall else 109)-(35 if P.HAS_STUDY else 0)
	stage=layer(self,Rect2(0,top_y,W,bottom_y-top_y))
	mid=stage.size*.5
	card_h=minf(815.,stage.size.y-5.)
	column=minf(W*.826,card_h*.82)
	if wide:column=minf(W*.45,card_h*.98)
	pitch=column+clampf(column*.067,19.,34.)
	for i in count:card(i)
	var dot_gap=minf(60.,(W-margin*2-10.)/count)
	for i in count:
		var center=x+(i-(count-1)*.5)*dot_gap
		var b=click(self,Rect2(center-dot_gap*.5,bottom_y+10,dot_gap,46),"star_"+str(i),select.bind(i))
		var visual=layer(b,Rect2(Vector2.ZERO,b.size))
		dots.append(visual)
		var finished=items[i].id in book.unlocked
		var dot_=plate(visual,A.center(Vector2(dot_gap*.5,23),25 if finished else 14),"tag",{"corner":14.,"trim":GOLD if finished else MUTE})
		if finished:icon(visual,"star",dot_gap*.5,23,21)
		elif i==book.index:icon(visual,"spark",dot_gap*.5,23,27,GOLD)
	var y=stage.position.y+mid.y
	var dx=minf(W*.5-22,column*.5+25.)
	left_key=icbtn(self,Rect2(x-dx-22,y-27,46,55),"prev","prev",step.bind(-1),"float",22,GOLD)
	right_key=icbtn(self,Rect2(x+dx-24,y-27,46,55),"next","next",step.bind(1),"float",22,GOLD)
	hint=txt(self,"",Rect2(10,bottom_y+62,W-20,32),16,MUTE,650)
	if P.HAS_STUDY:
		hint.hide()
		var strip=minf(625.,W-2.*margin)
		var cell=(strip-14.)/3.
		var group=layer(self,Rect2(x-strip*.5,bottom_y+64,strip,54))
		for i in 3:
			var id=["concept","term","wrong"][i]
			var label=["강의","용어","오답 노트"][i]
			var button=btn(group,Rect2((cell+7.)*i,0,cell,53),"read_"+id,label,show_sheet.bind("study",{"kind":id}),"teal" if i==0 else "button",18)
			if i==2 and p.study.wrong and book.day!=P.calendar(now).day and book.index<count:dot(button,cell-8,7,11)
	place_cards(value)
	if vm.has("stamp"):stamp()
	elif not vm.get("visited",false):
		pulse_in(stage,.0,Vector2(0,21),.4)
	vm.visited=true

func state_of(i):
	return "open" if items[i].id in book.unlocked else "current" if book.index==i else "veiled"

func card(i):
	var item=items[i]
	var state=state_of(i)
	var active=state=="current"
	var unlocked=state=="open"
	var hue=GOLD if unlocked else SKY if active else MUTE
	var w=column
	var h=card_h
	var frame=plate(stage,Rect2(0,0,w,h),"panel",{"high":Color("1f4064") if active else Color("352849") if unlocked else Color("111e44"),"low":Color("071327"),"trim":hue,"inlay":7.,"corner":-20.,"edge":1.6})
	frame.name="Painting_%02d"%i
	frame.set_meta("action","painting_"+str(i))
	frame.pivot_offset=Vector2(w,h)*.5
	panes.append(frame)
	seals.append(null)
	var pad=15.
	var bottom=clampf(h*.32,156.,191.)
	var art_h=h-bottom-pad
	var zone=layer(frame,Rect2(pad,pad,w-2*pad,art_h),true)
	var area=Rect2(Vector2.ZERO,zone.size)
	var center=zone.size*.5
	var left=pad+11
	var title_y=art_h+pad+10
	var full_width=w-left*2.
	if unlocked:
		var tex=A.texture("library-"+item.id)
		cover(zone,tex,area,Vector2(.5,.54),Color(.38,.39,.59,.88))
		gradient(zone,area,[Color("14152b75"),Color("07163164")])
		art(zone,tex,area)
		var seal=plate(frame,Rect2(w-102,24,74,66),"ring",{"high":Color("773f52"),"low":Color("562842"),"trim":GOLD})
		seal.pivot_offset=seal.size*.5
		seal.rotation=.11
		icon(seal,"check",37,21,29,GOLD)
		txt(seal,"완성",Rect2(0,31,74,23),15,CREAM,720)
		seals[i]=seal
	else:
		cover(zone,"event-twin",area,Vector2(.07,.12),Color(.56,.72,.92,.82))
		gradient(zone,area,[Color("0c193052"),Color("030d265c"),Color("030929cb")])
		haze(zone,center.x,center.y,w*1.52,w*1.29,Color("519ee54d"))
		if active:
			var sky_frame=Rect2(0,0,area.size.x,area.size.y-32)
			if sky_frame.size.y>w*1.19:
				sky_frame.position.y=(sky_frame.size.y-w*1.19)*.5
				sky_frame.size.y=w*1.19
			place(zone,StarChart.new(),sky_frame).arrange(item,book.stars,reduced)
			txt(zone,"%d  /  %d"%[book.stars,item.stars.size()],Rect2(0,area.size.y-57,area.size.x,43),26,GOLD,790,MID,"roman",2)
		else:
			Air.stars(zone,area,25,true)
			var n=minf(area.size.x,area.size.y)*.38
			var halo=place(zone,preload("res://ui/astrolabe.gd").new(),A.center(center,n*1.4))
			halo.set_ring(MUTE,i,true,1.,.53)
			icon(zone,"lock",center.x,center.y,n*.57,Color(MUTE,.96))
	for x in [pad,w-pad]:
		glint(frame,x,pad+art_h,13,hue)
	line(frame,pad,pad+art_h,w-2.*pad,Color(hue,.7))
	var number="No. %02d"%(i+1)+("   ·   "+item.name if unlocked else "")
	txt(frame,number,Rect2(left,title_y,full_width,25),15,hue,665)
	txt(frame,item.title if unlocked else item.name if active else "???",Rect2(left,title_y+30,full_width,39),26,CREAM,765,MID,"title",1)
	if unlocked:
		var span=full_width-5
		var quote="“"+item.line+"”"
		para(frame,A.compose(quote,span,16,635,"title"),left+2,title_y+78,span,16,CREAM,635,MID,4,"title")
	elif active:
		var step_=minf(full_width/item.stars.size(),25.)
		for j in item.stars.size():
			var point=Vector2(w*.5+(j-(item.stars.size()-1.)*.5)*step_,title_y+83)
			icon(frame,"star",point.x,point.y,step_*.85,Color.WHITE if j<book.stars else Color(.51,.73,.98,.51))
		txt(frame,"스테이지를 이기면 별이 하나 켜져요" if P.PUBLIC else "오늘의 별을 밝혔어요" if book.day==P.calendar(now).day else "오답 복습으로 하루에 별 하나",Rect2(left,title_y+102,full_width,28),16,WHITE,595)
	else:
		txt(frame,"앞의 별자리를 완성하면 열려요",Rect2(left,title_y+82,full_width,28),16,MUTE,595)

func place_cards(scroll_at):
	value=scroll_at
	for i in count:
		var diff=i-value
		var pane=panes[i]
		pane.visible=absf(diff)*pitch<W*.5+column
		if not pane.visible:continue
		var f=minf(1.,absf(diff))
		pane.scale=Vector2.ONE*(1.-.123*f)
		pane.rotation=.024*clampf(diff,-1.,1.)
		pane.modulate=Color.WHITE.lerp(Color(.9,.94,.98,.94),f)
		pane.position=mid-pane.pivot_offset+Vector2(diff*pitch,19.*f)
		pane.z_index=0
	var current=clampi(roundi(value),0,count-1)
	for j in count:
		var dot_=dots[j]
		dot_.pivot_offset=dot_.size*.5
		dot_.scale=Vector2.ONE*(1.31 if j==current else 1.)
		dot_.modulate=Color.WHITE if j==current else Color(.81,.83,.92,.66)
	left_key.visible=current>0
	right_key.visible=current<count-1
	var unlocked=state_of(current)=="open"
	hint.text="그림을 누르면 크게 볼 수 있어요" if unlocked else "왼쪽과 오른쪽으로 넘겨 보세요" if not wide else "방향키로 넘기기   ·   Enter로 감상하기"

func select(i,auto_=false):
	if not auto_:passed=true
	if motion:motion.kill()
	pointer=-2
	at=clampi(i,0,count-1)
	vm.index=at
	if reduced or absf(float(at)-value)<.001:place_cards(float(at))
	else:
		motion=create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		motion.tween_method(place_cards,value,float(at),clampf(.26+.049*absf(float(at)-value),.27,.54))
	app.cue("page")

func step(dir):select(at+dir)

func visit(i):
	if i!=at:
		select(i)
	elif state_of(i)=="open":
		show_sheet("artwork",{"id":items[i].id})
	elif P.HAS_STUDY and state_of(i)=="current":show_sheet("study",{"kind":"wrong"})
	elif state_of(i)=="current":note("메인 스테이지를 클리어하고 별을 모아 주세요.")
	else:note("앞의 별자리를 완성하면 열립니다.")

func stamp():
	var key=vm.stamp
	vm.erase("stamp")
	if items[at].id!=key or not seals[at]:return
	var seal=seals[at]
	var tw=seal.create_tween()
	if not reduced:
		seal.scale=Vector2.ONE*1.98
		seal.modulate.a=.05
		tw.tween_interval(.16)
		tw.tween_property(seal,"scale",Vector2.ONE,.29).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(seal,"modulate:a",1.,.16)
		tw.tween_callback(func():sparkle(seal,seal.size*.5,GOLD,1.6))
	tw.tween_interval(1.36)
	tw.tween_callback(func():
		if not passed and app.top()==self and at+1<count:select(at+1,true))

func _input(event):
	if app.top()!=self or not is_visible_in_tree() or app.blocked:return
	if app.guide and app.guide.active:return
	if event.device==InputEvent.DEVICE_ID_EMULATION:return
	var mouse=event is InputEventMouseButton or event is InputEventMouseMotion
	var touch=event is InputEventScreenTouch or event is InputEventScreenDrag
	if not (mouse or touch):return
	var idx=event.index if touch else -1
	var pt=event.position-global_position
	var press=event is InputEventMouseButton or event is InputEventScreenTouch
	var hit=stage.get_rect().has_point(pt)
	if press and event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if hit and event.pressed:
				step(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
				get_viewport().set_input_as_handled()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:return
	if press and event.pressed:
		if not hit or pointer!=-2:return
		for b in [left_key,right_key]:
			if b.visible and b.get_rect().has_point(pt):return
		if motion:motion.kill()
		start=pt
		last=pt
		pointer=idx
		drag_value=value
		tap_at=Time.get_ticks_msec()
		event_time=tap_at
		vel=.0
		travelled=.0
		passed=true
	elif pointer==idx:
		if press:
			pointer=-2
			if travelled<12.:
				var i=roundi(value+(pt.x-mid.x)/pitch)
				if i>=0 and i<count:visit(i)
			else:
				var age=Time.get_ticks_msec()-event_time
				var nudge=clampf(-vel*119./pitch,-.81,.81) if age<111 else .0
				if absf(nudge)<.1 and absf(value-drag_value)>.21:nudge=signf(value-drag_value)*.32
				select(roundi(value+nudge))
		else:
			travelled=maxf(travelled,pt.distance_to(start))
			var ms=Time.get_ticks_msec()
			vel=lerpf(vel,(pt.x-last.x)/maxf(1.,ms-event_time),.42)
			last=pt
			event_time=ms
			if travelled>=6.:
				var v=drag_value-(pt.x-start.x)/pitch
				var bound=clampf(v,0.,count-1.)
				place_cards(bound+clampf((v-bound)*.24,-.25,.25))
	else:return
	get_viewport().set_input_as_handled()

func go_back():app.go("home")
func hotkey(event):
	match event.keycode:
		KEY_LEFT:step(-1)
		KEY_RIGHT:step(1)
		KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:visit(at)
		_:return false
	return true

func uncovered():
	pointer=-2
	if motion:motion.kill()
	place_cards(float(at))

func _notification(what):
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and pointer!=-2:
		pointer=-2
		if is_instance_valid(stage):select(at)

extends "res://ui/shell.gd"
## A bounded, spring-settled gallery. Motion follows a touch or mouse directly,
## while keyboard and wheel travel one card per step. Hover never opens a picture.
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
	var fog=Color("f4faff") if bright else Color("141d48")
	block(self,screen,fog)
	cutout(self,"library-wide" if wide else "hall-library",screen,0.,0.,Vector2(.5,.42),{"dusk":0. if bright else 1.,"wash":Color(fog,.55),"wash_axis":Vector2(0.,1.),"wash_from":.35,"wash_to":1.05})
	header()
	var x=W*.5
	var t=head_h+(16. if wide else 12.)
	# 세로 화면에서는 오른쪽 앨범 단추 자리를 비켜 놓는다.
	var free=W-2*margin if wide else W-12.-46.-10.-margin
	var w=minf(330.,free)
	var panel=plate(self,Rect2(x-w*.5 if wide else margin+(free-w)*.5,t,w,42),"light",{"corner":9.,"lean":0.})
	var half=w*.5
	icon(panel,"image",26,21,21)
	txt(panel,"완성",Rect2(44,0,50,42),15,WHITE,760,LEFT)
	txt(panel,"%d / %d"%[book.unlocked.size(),count],Rect2(half-76,0,64,42),17,SKY,850,RIGHT,"num")
	block(panel,Rect2(half,11,1,20),Color("d5e0ee") if bright else Color("4b5b97"))
	icon(panel,"star",half+24,21,20)
	txt(panel,"모은 별",Rect2(half+41,0,60,42),15,WHITE,760,LEFT)
	txt(panel,"%d / %d"%[lit,possible],Rect2(w-90,0,76,42),17,SKY,850,RIGHT,"num")
	icbtn(self,Rect2(W-(edge if wide else 12.)-46,t-2,46,46),"album","collection",app.go.bind("collection",{"tab":"album"},true),"float",21)
	var top_y=t+56
	var bottom_y=H-(112 if wide or tall else 96)-(35 if P.HAS_STUDY else 0)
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
		var dot_=plate(visual,A.center(Vector2(dot_gap*.5,23),26 if finished else 13),"active" if finished else "off",{"corner":13.,"lean":0.,"drop":Color.TRANSPARENT} if finished else {"corner":13.,"lean":0.,"drop":Color.TRANSPARENT,"fill":Color("b4c4da") if bright else Color("7f92d4")})
		if finished:image(visual,A.icon("star"),A.center(Vector2(dot_gap*.5,23),17),Color("ffdb3c"))
		elif i==book.index:dot_.restyle("teal",{"corner":13.,"lean":0.,"facet":0.})
	var y=stage.position.y+mid.y
	var dx=minf(W*.5-22,column*.5+25.)
	left_key=icbtn(self,Rect2(x-dx-22,y-27,46,55),"prev","prev",step.bind(-1),"float",22)
	right_key=icbtn(self,Rect2(x+dx-24,y-27,46,55),"next","next",step.bind(1),"float",22)
	hint=txt(self,"",Rect2(10,bottom_y+56,W-20,30),15,WHITE,680)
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
	var w=column
	var h=card_h
	var frame=plate(stage,Rect2(0,0,w,h),"panel",{"corner":14.,"lean":0.,"depth":6.,"soft":18.})
	frame.name="Painting_%02d"%i
	frame.set_meta("action","painting_"+str(i))
	frame.pivot_offset=Vector2(w,h)*.5
	panes.append(frame)
	seals.append(null)
	var pad=12.
	var bottom=clampf(h*.29,146.,180.)
	var art_h=h-bottom-pad
	var area=Rect2(pad,pad,w-2*pad,art_h)
	var left=pad+10
	var title_y=art_h+pad+12
	var full_width=w-left*2.
	if unlocked:
		var tex=A.texture("library-"+item.id)
		cutout(frame,tex,area,0.,8.,Vector2(.5,.42))
		var seal=plate(frame,Rect2(w-84,20,62,28),"gold",{"lean":10.,"corner":4.})
		seal.pivot_offset=seal.size*.5
		txt(seal,"완성",Rect2(0,0,62,28),14,INK,850)
		seals[i]=seal
	else:
		# 별자리는 밤하늘 위에 그린다. 아직 차례가 아닌 그림은 빈 액자로 둔다.
		var zone=plate(frame,area,"royal" if active else "dark",{"lean":0.,"corner":8.,"facet":.05,"drop":Color.TRANSPARENT,"fill":[Color("3c56b0"),Color("202f74")] if active else ([Color("e8f0f9"),Color("dbe6f3")] if bright else [Color("222d66"),Color("1b2553")])})
		if active:
			# 별을 켤수록 가려진 그림이 밤하늘 너머로 조금씩 드러난다.
			var part=float(book.stars)/item.stars.size()
			cutout(zone,A.texture("library-"+item.id),Rect2(Vector2.ZERO,area.size),0.,8.,Vector2(.5,.42),{"gray":1.-.7*part,"wash":Color("22347e",lerpf(.86,.50,part)),"wash_from":-2.,"wash_to":-1.})
			var sky_frame=Rect2(0,0,area.size.x,area.size.y)
			if sky_frame.size.y>w*1.19:
				sky_frame.position.y=(sky_frame.size.y-w*1.19)*.5
				sky_frame.size.y=w*1.19
			place(zone,StarChart.new(),sky_frame).arrange(item,book.stars,reduced,true,false,.80)
		else:
			var n=minf(area.size.x,area.size.y)*.30
			var halo_=place(zone,preload("res://ui/astrolabe.gd").new(),A.center(area.size*.5,n*1.5))
			halo_.set_ring(MUTE,i,true,1.,.53)
			icon(zone,"lock",area.size.x*.5,area.size.y*.5,n*.46,Color("a9b9d2") if bright else Color("6476b5"))
	var number="No. %02d"%(i+1)+("   ·   "+item.name if unlocked else "")
	txt(frame,number,Rect2(left,title_y-1.,full_width,22),16,SKY if unlocked or not bright else Day.INK2,800,LEFT)
	var heading=item.title if unlocked else item.name if active else "???"
	var px=23
	while px>16 and A.measure(heading,px,850,"title")>full_width-8.:px-=1
	marker(frame,left-3.,title_y+22.+px*.92,A.measure(heading,px,850,"title")+12.,px*.34,null if unlocked or active else Color("dbe5f1") if bright else Color("4a5ca6"))
	txt(frame,heading,Rect2(left,title_y+20,full_width,px*1.42),px,WHITE if unlocked or active else Day.INK2 if bright else Color("cdd8f8"),850,LEFT,"title")
	var text_y=title_y+30.+px*1.4
	if unlocked:
		var quote="“"+item.line+"”"
		para(frame,A.compose(quote,full_width-2,15,620),left,text_y,full_width,15,WHITE,620,LEFT,4)
	elif active:
		var tally="%d / %d"%[book.stars,item.stars.size()]
		var tally_w=A.measure(tally,18,900,"num")+10.
		var step_=minf((full_width-tally_w-8.)/item.stars.size(),25.)
		txt(frame,tally,Rect2(left+full_width-tally_w,text_y-4.,tally_w,26),18,SKY,900,RIGHT,"num")
		for j in item.stars.size():
			image(frame,A.icon("star"),A.center(Vector2(left+(j+.5)*step_,text_y+9.),step_*.86),Color("ffc21f") if j<book.stars else Color("cbd8e8") if bright else Color("4b5b97"))
		para(frame,"스테이지를 클리어할 때마다 별이 하나씩 켜집니다." if P.PUBLIC else "오늘의 별을 밝혔습니다." if book.day==P.calendar(now).day else "오답을 복습하면 하루에 별 하나가 켜집니다.",left,text_y+25,full_width,14,MUTE,620,LEFT,4)
	else:
		para(frame,"이전 별자리 완성 시 해금",left,text_y,full_width,15,CREAM,740,LEFT,4)

func place_cards(scroll_at):
	value=scroll_at
	for i in count:
		var diff=i-value
		var pane=panes[i]
		pane.visible=absf(diff)*pitch<W*.5+column
		if not pane.visible:continue
		var f=minf(1.,absf(diff))
		pane.scale=Vector2.ONE*(1.-.123*f)
		pane.rotation=0.
		pane.modulate=Color.WHITE.lerp(Color(.93,.95,.98,.96),f)
		pane.position=mid-pane.pivot_offset+Vector2(diff*pitch,19.*f)
		pane.z_index=0
	var current=clampi(roundi(value),0,count-1)
	for j in count:
		var dot_=dots[j]
		dot_.pivot_offset=dot_.size*.5
		dot_.scale=Vector2.ONE*(1.31 if j==current else 1.)
		dot_.modulate.a=1. if j==current else .82
	left_key.visible=current>0
	right_key.visible=current<count-1
	var unlocked=state_of(current)=="open"
	hint.text="그림을 누르면 크게 볼 수 있습니다" if unlocked else "옆으로 넘겨 다른 그림 보기" if not wide else "방향키로 넘기기   ·   Enter로 감상하기"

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
	elif state_of(i)=="current":note("메인 스테이지를 클리어하면 별이 켜집니다.")
	else:note("이전 별자리를 완성하면 해금됩니다.")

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

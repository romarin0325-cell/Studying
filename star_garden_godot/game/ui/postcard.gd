extends "res://ui/page.gd"
## Reopen the latest party while the settlement is still in memory. A web
## receipt contains no party. Never infer a past roster from the current one.
const Ink=preload("res://ui/postcard_ink.gd")
const Figure=preload("res://ui/figure.gd")
const Stamp=preload("res://ui/atlas_plate.gd")
const Air=preload("res://ui/ambience.gd")
var day=false
var historical=false
var party=[]
var actors={}
var stations=[]
var targets=[]
var breath
var chrome
var focus_label
var details
var plain
var festival
var busy=false
var row=false
var span=0.
var base_y=0.
var leader=""
var frame_top=0.

func build():
	day=vm.stage==P.C.MAIN_STAGES
	var record=vm.get("result",{})
	historical=not record.is_empty()
	if not vm.has("arrangement"):
		var group=record.deck.duplicate() if historical else p.deck.duplicate()
		if historical:
			var high=-1.
			for id in group:
				var amount=record.byHero.get(id,0.)
				if amount>high:
					high=amount
					leader=id
			if high>0.:
				group.erase(leader)
				group.insert(2,leader)
				vm.mvp=leader
		vm.arrangement=group
	party=vm.arrangement
	leader=vm.get("mvp","")
	row=W>H*.84
	span=minf(H*1.68,W*.949) if row else minf(H*.74,W*.95)
	base_y=H*(.689 if row else .745)
	frame_top=maxf(16.,minf(W,H)*.033)
	var center=Vector2(W*.5,base_y-(span*.015 if row else H*.064))
	backdrop()
	festival=place(self,Ink.new(),screen).prepare(false,day,reduced,center,span,0)
	decorate()
	positions()
	for i in [0,4,1,3,2]:
		var id=party[i]
		var bounds=stations[i]
		var actor=Figure.new().configure(self,id,bounds,reduced)
		actor.t=i*.613
		actor.sway=-1. if i>2 else 1.
		actor.clearance=bounds.size.y*(.133 if not row else .2)
		actors[id]=actor
		if not vm.get("seen",false):pulse_in(actor,.14+(2-abs(2-i))*.097,Vector2(0,14.),.41)
	breath=place(self,Ink.new(),screen).prepare(true,day,reduced,center,span,18 if app.low else 49 if wide else 31)
	chrome=layer(self,screen)
	controls()
	plain=click(self,screen,"exit_photo",set_clean.bind(false))
	plain.no_zoom=true
	set_clean(vm.get("clean",false))
	update_caption()
	if not vm.get("seen",false) and not reduced:
		var entrance=create_tween()
		entrance.tween_interval(.68)
		entrance.tween_callback(salute.bind(false))
	vm.seen=true

func backdrop():
	var base=Color("e2cdab") if day else Color("121934")
	block(self,outer,base)
	var key=("bright-garden" if day else "garden") if row else ("bright-summon-altar" if day else "summon-altar")
	cover(self,key,outer,Vector2(.5,.032) if row else Vector2(.5,.46))
	if row:
		gradient(self,outer,[Color("a95636a6") if day else Color("01163ba3"),Color("34132100"),Color("e6bd8388") if day else Color("1c2c55ac")],false,[.0,.37,1.])
	if not row:
		haze(self,W*.5,H*.45,W*1.3,H*.68,Color("ffd1a330") if day else Color("847ed256"),1.,true)
	Air.stars(self,Rect2(0,0,W,H*.75),32 if wide else 17,reduced,day)

func decorate():
	# A tiny impression of the actual last chart of this part.
	var stamp_size=clampf(minf(W,H)*.146,51.,92.)
	var top=frame_top+6.
	var at=Vector2(W*.5,top+stamp_size*.5)
	var box=A.center(at,stamp_size)
	var pale=Color("593421") if day else CREAM
	var part=P.C.PARTS[1 if day else 0]
	var trim=Color("8e4a26") if day else GOLD
	var text_y=top+stamp_size+7.
	if row:
		text_y=H*.061+10.
		at.x=W*.5-clampf(W*.191,154.,258.)
		at.y=text_y+29.
		box=A.center(at,stamp_size)
	place(self,Stamp.new(),box).mount((vm.stage-1)/P.C.CHAPTER_STAGES,day,reduced,true)
	if not row:
		for k in [-1,1]:
			var px=W*.5+k*(stamp_size*.5+58.)
			rule(self,px-41.,at.y,82,trim)
			glint(self,px,at.y,11.,trim,1.14)
	var label=part.name+" 완주"
	var sw=minf(W*(.34 if row else .93),389.)
	var cap=Rect2((W-sw)*.5,text_y-3.,sw,47)
	if day:
		image(self,A._light,A.center(cap.get_center(),Vector2(sw*1.8,165.)),Color("fffaefcd"))
	txt(self,label,cap,37 if wide else 31,pale,720,MID,"title",0 if day else 2)
	txt(self,"STAGE   %02d    –    %02d"%[part.first,part.last],Rect2(cap.position.x,cap.end.y-3,sw,28),16 if wide else 14,trim,735,MID,"roman",0 if day else 2,2)

func positions():
	var x=W*.5-span*.5
	if row:
		for i in 5:
			var d=abs(2-i)
			var pos=Vector2(x+(i+.5)*.2*span,base_y-span*.018*d)
			var w=span*(.241-.009*d)
			var h=minf(H*(.392-d*.026),span*(.322-.017*d))
			stations.append(Rect2(pos-Vector2(w*.5,h),Vector2(w,h)))
			targets.append(Rect2(pos-Vector2(span*.098,h),Vector2(span*.196,h)))
		return
	for i in 5:
		var front=i in [1,2,3]
		var pos=Vector2(x+span*[.286,.181,.50,.819,.714][i],base_y+H*[-.174,-.009,.018,-.009,-.174][i])
		var w=span*(.384 if i==2 else .342)
		var h=minf(H*(.242 if front else .21),span*(.52 if front else .47))
		stations.append(Rect2(pos-Vector2(w*.5,h),Vector2(w,h)))
		var hit=Rect2(pos-Vector2(span*.155,h*.93),Vector2(span*.31,h))
		if not front:hit.size.y=minf(hit.size.y,H*.138)
		targets.append(hit)

func controls():
	var px=frame_top+4.
	var kit=icbtn(chrome,Rect2(px,px,52,52),"view","eye",set_clean.bind(true),"float",25)
	kit.accessibility_name="글자와 조작 버튼 숨기기"
	kit.set_meta("mouse_hint",true)
	icbtn(chrome,Rect2(W-52-px,px,52,52),"close","close",close_sheet,"float",24)
	for i in [0,4,1,3,2]:
		var touch=click(chrome,targets[i],"pose_%d"%i,promote.bind(i))
		touch.sound=""
		touch.no_zoom=true
	var foot_h=minf(H*.238,180.)
	var btm=Rect2(-app.origin.x,H-foot_h,outer.size.x,foot_h+outer.end.y-H)
	gradient(chrome,btm,[Color("06132800"),Color("091227bf"),Color("071329f9")],false,[0.,.36,1.])
	var mid=W*.5
	var place_y=H-frame_top-58.
	var w=minf(W*.86,540.)
	var c=Rect2(mid-w*.5,place_y-66,w,32)
	focus_label=txt(chrome,"",c,21,CREAM,750,MID,"title",2)
	details=txt(chrome,"",Rect2(mid-w*.5,place_y-34,w,26),16,WHITE,670,MID,"body",1)
	var greeting=btn(chrome,Rect2(mid-w*.5,place_y,w*.477,51),"greet_all","함께 인사" if not reduced else "다음 동료",salute.bind(true),"royal",18,"spark")
	greeting.sound=""
	btn(chrome,Rect2(mid-w*.5+w*.5,place_y,w*.5,51),"no_ui","사진만 보기",set_clean.bind(true),"gold",18,"eye")

func update_caption():
	var id=party[2]
	var name_=P.H[id].name
	if historical:
		var r=vm.result
		var percent=roundi(100.*r.byHero.get(id,0.)/maxf(1.,r.damage))
		var status="퍼펙트" if r.perfect else "남은 코어 %d"%maxi(0,r.core)
		focus_label.text=("MVP   " if id==leader else "")+name_+"   ·   기여 피해  %d%%"%percent
		details.text="출전 동료   ·   %s   ·   %s"%[duration(r.seconds*1000),status]
	else:
		focus_label.text="현재 편성   ·   "+name_
		details.text="동료를 누르면 가운데로 와요."

func set_clean(state):
	vm.clean=state
	plain.visible=state
	chrome.visible=not state

func back():
	if plain.visible:
		set_clean(false)
		return true
	return false

func hotkey(event):
	if event.keycode==KEY_H:
		set_clean(not plain.visible)
		return true
	if event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:
		promote(event.keycode-KEY_1)
		return true
	return false

func salute(manual=true):
	if busy or not is_inside_tree() or not is_visible_in_tree():return
	if reduced:
		if manual:
			var next=vm.get("next_pose",0)
			promote([3,4,1,0][next])
			vm.next_pose=(next+1)%4
		return
	if manual:app.cue("greet")
	festival.wind=1.
	for i in 5:
		var n=actors[party[i]]
		var delay=abs(2-i)*.086
		n.create_tween().tween_callback(n.hop).set_delay(delay)

func promote(slot):
	if busy:return
	if slot==2:
		if not reduced:
			actors[party[2]].hop()
			festival.wind=1.
		return
	var selected=actors[party[slot]]
	var prior=actors[party[2]]
	var neighbors=[prior,selected]
	party[slot]=party[2]
	party[2]=selected.figure_key
	update_caption()
	for i in [0,4,1,3,2]:
		move_child(actors[party[i]],breath.get_index()-1)
	if reduced:
		restation(prior,slot)
		restation(selected,2)
		return
	busy=true
	app.cue("tap")
	var swap=create_tween().set_parallel()
	var a=stations[slot]
	var b=stations[2]
	for i in 2:
		var n=neighbors[i]
		var begin=n.position
		var end=a if i==0 else b
		var final_fit=A.fit(Rect2(Vector2.ZERO,end.size),A.box(A.region.figures[n.figure_key]).size)
		var scale_to=Vector2.ONE*(final_fit.size.x/n.sprite.size.x)
		var dest=end.position+(end.size-n.size*scale_to)*Vector2(.5,1.)
		swap.tween_method(travel.bind(n,begin,dest,scale_to,i==1),0.,1.,.456)
	swap.chain().tween_callback(arrived.bind(prior,selected,slot))

func restation(actor,slot):
	var station=stations[slot]
	actor.position=station.position
	actor.size=station.size
	actor.scale=Vector2.ONE
	actor.set_art(actor.figure_key)
	actor.clearance=actor.size.y*.155

func arrived(previous,current,slot):
	restation(previous,slot)
	restation(current,2)
	current.hop()
	festival.wind=1.
	busy=false

func travel(t,n,from,to,factor,up):
	var q=smoothstep(.0,1.,t)
	var offset=sin(t*PI)
	n.position=from.lerp(to,q)-Vector2(0.,offset*span*(.065 if up else -.014))
	n.scale=Vector2.ONE.lerp(factor,q)*(1.+offset*(.084 if up else -.092))


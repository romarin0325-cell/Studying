extends "res://ui/shell.gd"
const Votive=preload("res://ui/votive.gd")
const Seal=preload("res://ui/progress_seal.gd")
const Score=preload("res://field/score.gd")
const BANNERS={"normal":"일반","season":"수호자","relic":"유물"}
var banner="normal"
var available={}
var helper
var featured
var when
var period
var now_hint
var figure
var field
var tone
var border
var relic=false
var opened=false
var locked=false
var free=false
var pic_size
var feet=Vector2.ZERO
var width=.0
var first=false
var display
var action_box
var tag_row
var left_x
var actor_area
var pane=Rect2()
var cost=0
var blocked=false
var active_day
var price
var color_key
var target

func build():
	available={"normal":"일반"}
	for b in ["season","relic"]:
		if feature(b):available[b]=BANNERS[b]
	banner=vm.get("banner","normal")
	if not banner in available:banner="normal"
	vm.banner=banner
	when=P.calendar(now)
	active_day=when.day
	relic=banner=="relic"
	featured="broken_clock" if relic else when.guardian if banner=="season" else when.pickup
	display=P.R[featured] if relic else P.H[featured]
	tone=Color(display.color)
	border=LILAC if relic else SKY if banner=="season" else GOLD
	period=when.periods.guardian if banner=="season" else when.periods.pickup
	opened=P.late_open(P.unlock_stage(p))
	locked=not opened and featured in P.C.LATE_COMPANIONS
	first=(banner=="normal" and not p.firstTen) or (banner=="season" and not p.get("guardianTen",false))
	cost=P.T.relicDrawCost if relic else P.T.heroDrawCost
	free=is_free(banner)
	var screen_w=minf(1468.,W-2*edge)
	width=minf(552.,screen_w*.455) if wide else minf(W-2.*edge,655.)
	left_x=(W-screen_w)*.5 if wide else (W-width)*.5
	var h=95 if wide else 92 if tall else 79
	action_box=Rect2(left_x,bottom-h-(39 if wide else 26 if tall else 19),width,h)
	tag_row=not relic and (not opened or app.session.get("late",false))
	var y=action_box.position.y-(65. if wide else 57.) if tag_row else action_box.position.y-15.
	pane=Rect2(left_x+width+13.,head_h-8.,W-left_x-width-13.,bottom-head_h+9.) if wide else Rect2(0,head_h-8.,W,y-head_h-45.)
	if relic:
		if wide:
			var cx=left_x+screen_w*.708
			feet=Vector2(cx,bottom-76.)
			pic_size=minf(screen_w*.435,feet.y-head_h-63)
		else:
			feet=Vector2(W*.5,y-150.)
			pic_size=minf(width*.94,feet.y-head_h-(60. if available.size()>1 else 2.)-24.)
	elif wide:
		# 전투에서 쓰는 모습은 이름 옆 빈자리에 세운다. 큰 그림 위에 겹치면 같은 옷끼리 섞여 둘 다 안 보인다.
		feet.y=y-216.
		pic_size=clampf(feet.y-head_h-128.,150.,232.)
		feet.x=left_x+width-pic_size*.5+34.
	else:
		pic_size=clampf(pane.size.y*.30,120.,176.)
		feet=Vector2(W-edge-pic_size*.44,y-119.)
	actor_area=Rect2(feet.x-pic_size*.5,feet.y-pic_size,pic_size,pic_size)
	landscape()
	draw_stage()
	var start=head_h+(13 if wide else 6)
	if available.size()>1:
		var tab=tabs(self,Rect2(left_x,start,width,54 if wide else 56),available,banner,switch,19 if wide else 17,"banner_")
		for key in tab:
			if is_free(key) or (key=="season" and not p.get("guardianTen",false)):dot(tab[key],tab[key].size.x-18,13,12)
		start+=68 if wide else 67
	if wide:copy_wide(start,y)
	else:copy_mobile(start,y)
	if tag_row:latest()
	action_buttons()
	shell()
	var last_=vm.get("parting")
	vm.erase("parting")
	if vm.has("shift"):
		var shift_=vm.shift
		vm.erase("shift")
		if not reduced:transition(shift_,last_)
	elif is_instance_valid(last_):last_.queue_free()

func landscape():
	var dusk=0. if bright else 1.
	var fog=Color("f4faff") if bright else Color("182250")
	if wide:skyfield(self,screen)
	else:block(self,screen,fog)
	field=layer(self,screen)
	if relic:
		if wide:
			slanted_edge(pane.position.x+4.)
			staged(field,"hall-relic",Rect2(pane.position.x+4.,pane.position.y-7.,pane.size.x+190.,pane.size.y+14.),.768,feet,maxf(H*1.24,pane.size.x*1.8),9.,{"dusk":dusk})
		else:staged(field,"hall-relic",screen,.768,feet,maxf(H*1.06,W*1.5),0.,{"dusk":dusk,"wash":Color(fog,.96),"wash_axis":Vector2(0,1),"wash_from":.50,"wash_to":.71})
		return
	# 동료의 상반신 그림이 화면의 주인공이다. 왼쪽 끝은 단추와 같은 각도로 기운다.
	if wide:
		var lean_=pane.size.y*SLOPE
		slanted_edge(pane.position.x)
		cutout(field,A.bust(featured,pane.size,2.12,Vector2(.60+LEAD.get(featured,0.),.40)),pane,0.,0.,Vector2(.5,.5),{"slash":-lean_,"wash":Color("16224f") if bright else Color("0c1236"),"wash_axis":Vector2(.10,1.),"wash_from":.80,"wash_to":1.36})
	else:
		# 안개는 이름이 놓이는 왼쪽 아래로 기울여 짙게 한다. 흰 옷이나 검은 옷 위에서도 글자가 묻히지 않는다.
		cutout(field,A.bust(featured,pane.size,1.92,Vector2(.5,.46)),pane,0.,0.,Vector2(.5,.5),{"wash":fog,"wash_axis":Vector2(-.30,1.),"wash_from":.56,"wash_to":.86})

# 치켜든 손끝이 빗금에 걸려 잘리는 동료는 그만큼 오른쪽으로 옮긴다.
const LEAD={"rumi":.06}
func slanted_edge(x):
	var h=pane.size.y+14.
	for part in [[-19.,A.AQUA],[-10.,Color.WHITE if bright else Color("202c62")]]:
		plate(field,Rect2(x+part[0],pane.position.y-7.,W-x+200.,h),"tag",{"fill":part[1],"lean":SLOPE*50.,"corner":0.,"facet":0.,"steep":true,"drop":Color.TRANSPARENT})

func draw_stage():
	if relic:
		figure=art(field,A.frame(display.atlas,display.icon),Rect2(actor_area.position+Vector2(pic_size*.17,pic_size*.13),Vector2.ONE*pic_size*.66))
		if not reduced:
			var dy=figure.position.y
			var loop=figure.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			loop.tween_property(figure,"position:y",dy+8.,2.07)
			loop.tween_property(figure,"position:y",dy,2.07)
	else:
		# 전투에서 쓰는 모습은 그림 앞에 작게 세운다.
		var w=pic_size*1.02
		var orb=Rect2(feet.x-w*.5,feet.y-.81*w,w,w)
		place(field,Votive.new(),orb).adorn(tone,border,false,bright,reduced or app.low)
		figure=Doll.new().configure(field,featured,actor_area,reduced)
		place(field,Votive.new(),orb).adorn(tone,border,true,bright,reduced or app.low)
	target=click(self,actor_area.grow(6) if relic else pane,"featured",inspect)
	target.no_zoom=true

func inspect():
	if not blocked:show_sheet("relic" if relic else "hero",{"id":featured})

func display_name():
	return "유물 소환" if relic else display.name

static func share(count) -> String:
	return ("%.1f"%(50.+50./count)).trim_suffix(".0")+"%"

func headline():
	return "유물" if relic else "수호자 소환" if banner=="season" else "지금 픽업"

func detail():
	if relic:return "소환 단계가 오를수록 희귀 유물의 등장 확률이 증가합니다."
	if locked:return "스테이지 %d 클리어 시 합류합니다."%P.C.LATE_UNLOCK_STAGE
	# 소환 한 번에 이 동료가 나올 확률을 먼저 적는다. UR 안에서의 비율만 적으면 실제보다 높아 보인다.
	var odds="등장 확률 "+percent(P.distribution(p,banner,now).get(featured,0.))
	if banner=="season":return odds+"   ·   수호자 소환에서만 획득"
	# 절반은 픽업이 확정되고 나머지 절반에도 픽업이 섞여 있다. 두 경우를 더한 비율이다.
	return odds+"   ·   UR 획득 시 "+share(P.hero_pool("UR",opened).size())

static func percent(ratio,digits=2):
	var s=("%."+str(digits)+"f")%(ratio*100.)
	while "." in s and s.ends_with("0"):s=s.left(-1)
	return s.trim_suffix(".")+"%"

## 필살기 이름과 닿는 범위. 전투 카드와 같은 말, 같은 색을 쓴다.
func ultimate_card(box,lines=2):
	var skill=display.skill
	var card=click(self,box,"more",inspect,"light",{"corner":9.,"lean":0.})
	var h=26. if wide else 23.
	var px=14 if wide else 13
	var x=14. if wide else 11.
	var y=12. if lines>0 else (box.size.y-h)*.5
	x+=pin(card,x,y,"필살기",Color("2c4590"),px,true,h)+(10. if wide else 8.)
	var reach=Score.reach_of(skill.type)
	var tag_=reach[0]
	var tag_w=A.measure(tag_,px,820)+18.
	var name_px=20 if wide else 16
	var room=box.size.x-x-tag_w-(44. if wide else 34.)
	while name_px>13 and A.measure(skill.name,name_px,840)>room:name_px-=1
	txt(card,skill.name,Rect2(x,y-3,room+6.,h+6.),name_px,WHITE,840,LEFT)
	pin(card,box.size.x-(34. if wide else 27.),y,tag_,reach[1],px,true,h,RIGHT)
	icon(card,"next",box.size.x-(17. if wide else 14.),y+h*.5,14,MUTE)
	if lines>0:
		para(card,short_text(skill_words(),box.size.x-30.,16,560,lines),14,y+h+8.,box.size.x-28.,16,MUTE,560,LEFT,4)
	return card

func skill_words():
	return replace_tokens(display.skill.text,P.Battle.scaled_tokens(featured,1.).skill)

# 다음 차례를 미리 알려 준다. 꿈의결정을 아껴 둘지 정할 수 있다.
func coming():
	var then=P.calendar(int(period.end)+1000)
	var id=then.guardian if banner=="season" else then.pickup
	if id==featured or not P.H.has(id):return
	var label="다음 수호자" if banner=="season" else "다음 픽업"
	var name_=P.H[id].name
	var tw=maxf(A.measure(label,13,740),A.measure(name_,18,840))
	var w=tw+96.
	var b=click(self,Rect2(W-left_x-w,bottom-86.,w,62),"coming",show_sheet.bind("hero",{"id":id}),"light",{"corner":9.})
	portrait(b,id,40.,31.,50)
	txt(b,label,Rect2(74,10,tw+6.,18),13,SKY,760,LEFT)
	txt(b,name_,Rect2(74,28,tw+8.,26),18,WHITE,840,LEFT)

func copy_wide(top,end):
	var tools_y=end-80
	var y=top+8.
	if relic:
		pin(self,left_x+3,y,headline(),SKY,15,true,28)
		y+=36.
		txt(self,display_name(),Rect2(left_x-2,y,width,84),62,WHITE,900,LEFT,"title")
		y+=88.
		para(self,A.compose(detail(),width-10.,18,620),left_x+4,y,width-7,18,MUTE,620,LEFT,4)
		y+=46.
		if tools_y-y>120.:relic_shelf(Rect2(left_x,y,width,minf(150.,tools_y-y-18.)))
	else:
		var cw=pin(self,left_x+3,y,headline(),GOLD if banner=="normal" else SKY,15,true,28)
		badge(self,display.rarity,left_x+cw+16.,y-1.,52)
		now_hint=txt(self,countdown(),Rect2(left_x+width-220,y,216,28),17,SKY,800,RIGHT)
		icon(self,"time",left_x+width-A.measure(countdown(),17,800)-18.,y+14.,17,SKY)
		y+=35.
		var free_w=feet.x-pic_size*.44-left_x-4.
		var px=72
		while px>40 and A.measure(display.name,px,900,"title")>free_w:px-=2
		txt(self,display.name,Rect2(left_x-3,y,width+10.,px*1.34),px,WHITE,900,LEFT,"title")
		y+=px*1.34-2.
		var tw=A.measure(display.title,20,780)
		txt(self,display.title,Rect2(left_x+3,y,width-7,30),20,WHITE,780,LEFT)
		if tw+A.measure(display.role,17,760)+17.>free_w:
			y+=27.
			tw=-14.
		txt(self,display.role,Rect2(left_x+tw+17.,y,free_w,30),17,SKY,760,LEFT)
		y+=36.
		txt(self,detail(),Rect2(left_x+3,y,width-7,26),16,MUTE,640,LEFT)
		y+=36.
		var room=tools_y-y-14.
		var rows_=short_text(skill_words(),width-30.,16,560,2).count("\n")+1
		var card_h=clampf(room,46.,62.+rows_*24.)
		var line_=P.lines.JOIN_LINES.get(featured,"")
		if line_ and room>card_h+42.:
			var wrapped=A.compose("“"+line_+"”",free_w,19,680)
			var rows=wrapped.count("\n")+1
			if room>card_h+14.+29.*rows:
				para(self,wrapped,left_x+3,y,width-12,19,WHITE,680,LEFT,5)
		ultimate_card(Rect2(left_x,tools_y-14.-card_h,width,card_h),rows_ if card_h>=61.+rows_*24. else 1 if card_h>84. else 0)
		coming()
	chip(Rect2(left_x,tools_y,width*.54-8,70))
	var w=(width*.46-9.)/2.
	for i in 2:tool_button(i,Rect2(left_x+width*.54+i*(w+9),tools_y,w,70))
	if relic:
		var role="대표 유물 · "+display.name
		var w_info=clampf(A.measure(role,17,720)+83,200.,340.)
		btn(self,Rect2(feet.x-w_info*.5,feet.y+14,w_info,44),"more",role,inspect,"button",17,"info")

# 유물 소환에서 만날 수 있는 UR 유물 몇 점.
func relic_shelf(box):
	var ids=P.R.keys().filter(func(id):return P.R[id].rarity=="UR")
	ids.erase(featured)
	ids.push_front(featured)
	var n=mini(5 if wide else 4,ids.size())
	var gap=9.
	var w=(box.size.x-gap*(n-1))/n
	var h=minf(box.size.y,w*1.22)
	for i in n:
		var id=ids[i]
		var b=click(self,Rect2(box.position.x+i*(w+gap),box.position.y,w,h),"shelf_"+id,show_sheet.bind("relic",{"id":id}),"light",{"corner":9.,"lean":0.})
		var m=minf(w*.74,h-32.)
		art(b,A.frame(P.R[id].atlas,P.R[id].icon),Rect2((w-m)*.5,6,m,m))
		var name_=P.R[id].name
		var px=14
		while px>12 and A.measure(name_,px,740)>w-8.:px-=1
		txt(b,name_,Rect2(3,h-28,w-6,24),px,WHITE,740)

func copy_mobile(top,end):
	var y=end-51.
	chip(Rect2(left_x,y,150 if not relic else 168,50))
	var tx=left_x+width-111.
	if relic:btn(self,Rect2(left_x+width-119,y,119,50),"more","유물 효과",inspect,"button",15,"info")
	else:
		for i in 2:tool_button(i,Rect2(tx+i*58.,y,53,50))
	if relic:
		for i in 2:tool_button(i,Rect2(left_x+width-55,top+8+i*62,55,55))
		var at=y-92.
		var px=36
		pin(self,left_x+3,at-28.,headline(),SKY,13,true,23)
		txt(self,display_name(),Rect2(left_x-1,at-4.,width,px*1.34),px,WHITE,900,LEFT,"title")
		txt(self,detail(),Rect2(left_x+2,at+46.,width,24),14,WHITE,650,LEFT)
		return
	y-=54.
	ultimate_card(Rect2(left_x,y,width,45),0)
	# 이름은 그림이 안개로 풀리는 자리에 크게 놓는다.
	var room=feet.x-pic_size*.5-left_x-4.
	var px=48
	while px>30 and A.measure(display.name,px,900,"title")>room:px-=2
	y-=23.
	txt(self,detail(),Rect2(left_x+2,y,room+6.,20),13,MUTE,680,LEFT,"body",0,0,true)
	y-=23.
	txt(self,display.title,Rect2(left_x+2,y,room+10.,23),15,WHITE,740,LEFT)
	var at_=A.measure(display.title,15,740)+13.
	if at_+A.measure(display.role,14,760)<room+4.:txt(self,display.role,Rect2(left_x+2.+at_,y,room+10.-at_,23),14,SKY,760,LEFT)
	y-=px*1.26-1.
	txt(self,display.name,Rect2(left_x-2,y,room+18.,px*1.34),px,WHITE,900,LEFT,"title")
	y-=22.
	var cw=pin(self,left_x+2,y,headline(),GOLD if banner=="normal" else SKY,13,true,23)
	badge(self,display.rarity,left_x+cw+11.,y-1.,42)
	var tw=A.measure(countdown(),13,780)+32.
	var clock=plate(self,Rect2(left_x+width-tw-2.,top+7.,tw,27),"caption",{"corner":6.,"lean":9.})
	icon(clock,"time",13,13.5,14,SKY)
	now_hint=txt(clock,countdown(),Rect2(23,0,tw-24,27),13,WHITE,780,LEFT)

func tool_button(i,r):
	var key="rates" if i==0 else "history"
	var text="확률" if i==0 else "기록"
	var b=click(self,r,key,show_sheet.bind(key,{"banner":banner}),"light",{"corner":9.})
	var dim=r.size
	icon(b,"info" if i==0 else "history",dim.x*.5,dim.y*.35,25 if wide else 20)
	txt(b,text,Rect2(4,dim.y*.56,dim.x-8,dim.y*.36),15 if wide else 13,WHITE,760)

func chip(r):
	var n=p.relicDraws if relic else p.pity[banner]
	var tier=P.relic_tier(n) if relic else 0
	var base=P.relic_threshold(tier) if relic else 0
	var cap=P.relic_threshold(tier+1) if relic else P.T.pity[banner]
	var full=n>=cap
	var ratio=float(n-base)/maxi(1,cap-base)
	var b=click(self,r,"pity",show_sheet.bind("rates" if relic else "pity",{"banner":banner}),"gold" if full else "light",{"corner":9.,"lean":0.})
	var radius=48. if wide else 36.
	var offset=13. if wide else 8.
	var x=offset+radius+11.
	var h=r.size.y
	var label="유물 단계" if relic else "교환 가능" if full else "교환"
	var value="%s회 남음"%fmt(cap-n) if relic else "%d / %d"%[mini(n,cap),cap]
	place(b,Seal.new(),Rect2(offset,(h-radius)*.5,radius,radius)).assign(ratio,LILAC if relic else SKY,str(tier) if relic else "",bright)
	txt(b,label,Rect2(x,h*.12,r.size.x-x-7,h*.36),15 if wide else 13,WHITE if full else MUTE,720,LEFT)
	txt(b,value,Rect2(x,h*.44,r.size.x-x-7,h*.46),20 if wide else 16,WHITE,850,LEFT,"num" if not relic else "body")
	if wide or x+A.measure(value,16,850)<r.size.x-30.:icon(b,"next",r.size.x-(22 if wide else 16),h*.5,17 if wide else 14)

func latest():
	var n=P.C.LATE_COMPANIONS.filter(func(id):return not id in P.hidden).size()
	var message="신규 동료 %d명 소환 중"%n if opened else "스테이지 %d 클리어 후 신규 동료 %d명 합류"%[P.C.LATE_UNLOCK_STAGE,n]
	var r=Rect2(action_box.position-Vector2(0,54 if wide else 49),Vector2(width,43 if wide else 40))
	btn(self,r,"late",message,show_sheet.bind("late",{"teaser":not opened}),"royal" if opened else "light",16 if wide else 14,"star" if opened else "lock",null,{"lean":0.,"corner":9.})

func action_buttons():
	var x=action_box.position.x
	var y=action_box.position.y
	var w=(width-11)*.425
	var h=action_box.size.y
	var single=click(self,Rect2(x,y,w,h),"draw_one",draw_items.bind(1),"teal" if free else "button")
	var ten=click(self,Rect2(x+w+4,y,width-w-4,h),"first_ten" if first else "draw_ten",draw_items.bind(10),"gold")
	var tw=ten.size.x
	txt(single,"무료 소환" if free else "1회 소환",Rect2(6,h*.13,w-12,h*.36),22 if wide else 19,WHITE,850,MID,"title")
	if free:txt(single,"오늘 1회",Rect2(6,h*.53,w-12,h*.30),15,WHITE,700)
	else:cost_icon(single,w,h*.67,cost,false)
	txt(ten,"첫 만남 10회" if first else "10회 소환",Rect2(8,h*.05,tw-16,h*.36),23 if wide else 20,INK,900,MID,"title")
	if first:txt(ten,"무료",Rect2(4,h*.38,tw-8,h*.26),17,INK,820)
	else:cost_icon(ten,tw,h*.53,cost*10,true)
	txt(ten,"SR 이상 1명 확정" if first else "10% 확률로 10회 추가" if P.PUBLIC else "퀴즈 정답 시 보너스 기회" if relic else "퀴즈 정답 시 UR 확률 2배",Rect2(4,h*.67,tw-8,h*.24),14 if wide else 13,INK,720)
	if p.dreams<cost*10 and not first:ten.sound=""

func cost_icon(parent,w,y,val,gold):
	var text=fmt(val)
	var n=18 if wide else 16
	var col=ROSE if p.dreams<val else INK if gold else WHITE
	var tw=A.measure(text,n,850,"num")
	var left=(w-30-tw)*.5
	icon(parent,"dream",left+11,y,21)
	txt(parent,text,Rect2(left+26,y-13,tw+6,26),n,col,850,LEFT,"num")

func is_free(key):
	var d=today()
	return not d.free if key=="normal" else not d.relicFree and feature(key) if key=="relic" else false

func countdown():
	return duration(period.end-now)+" 남음"

func second():
	super.second()
	if not app.stack and (P.calendar(now).day!=active_day or outdated()):
		refresh()
		return
	if now_hint:now_hint.text=countdown()

# 표시 중인 픽업이 지금 회차가 아닌지. 기기 시계를 되돌린 경우도 함께 본다.
func outdated():
	return not relic and (now<period.start or now>=period.end)

func switch(key):
	if key==banner:return
	vm.shift=1 if BANNERS.keys().find(key)>BANNERS.keys().find(banner) else -1
	vm.banner=key
	app.cue("page")
	if not reduced and is_instance_valid(field):
		# 새 화면이 그려질 때까지 이전 그림을 들고 간다. 흰 화면이 끼어들지 않는다.
		field.process_mode=Node.PROCESS_MODE_DISABLED
		remove_child(field)
		vm.parting=field
	refresh()

func transition(dir,last_=null):
	if is_instance_valid(last_):
		add_child(last_)
		move_child(last_,field.get_index())
		var away=create_tween().set_parallel()
		away.tween_property(last_,"position:x",-dir*96.,.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		away.tween_property(last_,"modulate:a",0.,.20).set_delay(.20)
		away.chain().tween_callback(last_.queue_free)
	var hold=field.create_tween().set_parallel()
	field.modulate.a=0.
	field.position.x=dir*144
	hold.tween_property(field,"modulate:a",1.,.24).set_delay(.04)
	hold.tween_property(field,"position:x",0.,.53).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var wipe=plate(self,Rect2(dir*W*1.3,head_h-8,W*.8,bottom-head_h+16),"tag",{"fill":Color(1.,1.,1.,.55) if bright else Color("3d56b066"),"lean":10.,"corner":0.,"facet":0.,"steep":true})
	move_child(wipe,field.get_index()+1)
	var tween=wipe.create_tween()
	tween.tween_property(wipe,"position:x",-W*1.3*dir,.46).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(wipe.queue_free)

func draw_items(n,from_result=false,quiz_done=false,boost=false):
	if blocked:return false
	if outdated() or P.calendar(now).day!=active_day:
		if from_result:app.close()
		else:refresh()
		note("픽업이 바뀌었습니다. 새 픽업을 확인한 뒤 소환해 주세요.")
		return false
	var start=P.relic_tier(p.relicDraws) if relic else 0
	var starter=n==10 and first and not from_result
	if n==10 and P.HAS_STUDY and not quiz_done and not starter and p.dreams>=cost*10:
		app.open("quiz",{"mode":"gacha","banner":banner},from_result)
		return true
	blocked=true
	var order={"banner":banner,"count":n,"free":n==1 and is_free(banner),"first":starter}
	if not relic:order.period=period.id
	if quiz_done:order.boost=boost
	var r=act("draw",order)
	if not r.ok:
		blocked=false
		return false
	if not relic:app.session.late=false
	if starter and banner=="normal" and P.ftue_next(p)=="firstTen":act("ftue",{"done":"firstTen"})
	var after=P.relic_tier(p.relicDraws) if relic else 0
	r.tier_up=[start,after] if after>start else []
	r.banner=banner
	if starter:r.label="첫 만남 10회   ·   신규 %d종"%r["items"].filter(func(item):return item.fresh).size()
	refresh()
	app.open("reveal",r,from_result)
	return true

func uncovered():
	if not app.stack:refresh()

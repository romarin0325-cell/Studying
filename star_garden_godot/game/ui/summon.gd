extends "res://ui/shell.gd"
const Votive=preload("res://ui/votive.gd")
const Seal=preload("res://ui/progress_seal.gd")
const Fade=preload("res://ui/feather.gdshader")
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
var landing
var tone
var border
var relic=false
var opened=false
var locked=false
var free=false
var showcase
var pic_size
var feet=Vector2.ZERO
var width=.0
var first=false
var display
var action_box
var tag_row
var left_x
var actor_area
var hero_frame
var cost=0
var blocked=false
var active_day
var mobile_y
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
	if wide:
		var cx=left_x+screen_w*.708
		feet=Vector2(cx,bottom-76.)
		pic_size=minf(screen_w*.435,feet.y-head_h-63)
		actor_area=Rect2(cx-pic_size*.5,feet.y-pic_size,pic_size,pic_size)
	else:
		var header_h=head_h+(60. if available.size()>1 else 2.)
		mobile_y=header_h
		var t=header_h+(125. if small else 137.)
		feet=Vector2(W*.5,y-(28. if small else 39.))
		pic_size=minf(width*.978,feet.y-t- (13. if featured in ["cinderella","galaxy_whale","time_ruler"] else 0.))
		actor_area=Rect2(feet.x-pic_size*.5,feet.y-pic_size,pic_size,pic_size)
	landscape()
	draw_stage()
	var start=head_h+(13 if wide else 6)
	if available.size()>1:
		var tab=tabs(self,Rect2(left_x,start,width,54 if wide else 48),available,banner,switch,19 if wide else 17,"banner_")
		for key in tab:
			if is_free(key) or (key=="season" and not p.get("guardianTen",false)):dot(tab[key],tab[key].size.x-10,10,12)
		start+=68 if wide else 59
	if wide:copy_wide(start,y)
	else:copy_mobile(start,y)
	if tag_row:latest()
	action_buttons()
	shell()
	if vm.has("shift"):
		var shift_=vm.shift
		vm.erase("shift")
		if not reduced:transition(shift_)

func landscape():
	var shade=Color("091831") if not bright else Color("e6f3ff")
	block(self,screen,shade)
	var key="bright-summon-altar" if bright else "summon-altar"
	var tex=A.texture(key)
	var ratio=float(tex.get_width())/tex.get_height()
	var height=maxf(H*1.12,feet.y/.656)
	if wide:
		cover(self,"bright-lobby" if bright else "event-oath",screen,Vector2(.14,.44),Color(1.,1.,1.,.83 if bright else .67))
		height=maxf(H*1.23,minf(W*.78,1566.))
	else:height=maxf(height,minf(1.28*H,width/ratio))
	var w=height*ratio
	var background=image(self,tex,Rect2(feet.x-w*.5,feet.y-height*.682,w,height))
	if wide or w<W:
		background.material=ShaderMaterial.new()
		background.material.shader=Fade
		background.material.set_shader_parameter("side",.143 if wide else .081)
		background.material.set_shader_parameter("foot",.11)
	if wide:
		gradient(self,screen,[Color(shade,.92),Color(shade,.81),Color(shade,.12),Color(shade,0.),Color(shade,.1)],true,[0.,.28,.49,.72,1.])
		gradient(self,screen,[Color(shade,.47),Color(shade,0.),Color(shade,0.),Color(shade,.87)],false,[0.,.23,.78,1.])
	else:
		# The moon can pass directly behind the offer when a banner is unlocked.
		# Anchor the clear area to the last line, independent of the device height.
		var base=mobile_y+114.
		var fade=maxf(67.,minf(138.,actor_area.position.y-base+73.))
		if not bright:
			gradient(self,Rect2(0,0,W,base+fade),[Color(shade,.93),Color(shade,.82),Color(shade,.848),Color(shade,0.)],false,[0.,mobile_y/(base+fade),base/(base+fade),1.])
		else:gradient(self,screen,[Color(shade,.91),Color(shade,.59),Color(shade,0.)],false,[0.,.22,.44])
		gradient(self,Rect2(0,feet.y-44,W,H-feet.y+44),[Color(shade,0.),Color(shade,.86),shade],false,[0.,.39,1.])
	if not reduced and not app.low:
		Air.dust(self,screen,79 if wide else 46,bright)
	Air.stars(self,Rect2(0,0,W,bottom),42,reduced,bright)

func draw_stage():
	field=layer(self,screen)
	var w=pic_size*.97
	var orb=Rect2(feet.x-w*.5,feet.y-.81*w,w,w)
	place(field,Votive.new(),orb).adorn(tone,border,false,bright,reduced or app.low)
	var shift=pic_size*.124 if relic else 0.
	if relic:
		var halo=place(field,preload("res://ui/astrolabe.gd").new(),A.center(actor_area.get_center(),pic_size*.81))
		halo.set_ring(border,2.,reduced)
		figure=art(field,A.frame(display.atlas,display.icon),actor_area.grow(-pic_size*.19))
		if not reduced:
			var dy=figure.position.y
			var loop=figure.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			loop.tween_property(figure,"position:y",dy+9.,2.07)
			loop.tween_property(figure,"position:y",dy,2.07)
	else:
		figure=Doll.new().configure(field,featured,actor_area,reduced)
	place(field,Votive.new(),orb).adorn(tone,border,true,bright,reduced or app.low)
	if not app.low and not bright:Air.light_pool(field,feet-Vector2(0,w*.162),w*.77,tone,.23)
	target=click(self,actor_area.grow(6),"featured",inspect)
	target.no_zoom=true

func inspect():
	if not blocked:show_sheet("relic" if relic else "hero",{"id":featured})

func display_name():
	return "유물 소환" if relic else display.name

func headline():
	return "유물" if relic else "수호자 소환" if banner=="season" else "지금 픽업"

func detail():
	if relic:return "소환 단계가 오를수록 희귀 유물을 만날 확률이 올라요."
	if locked:return "스테이지 %d 클리어 후 합류해요."%P.C.LATE_UNLOCK_STAGE
	if banner=="season":return "이번 수호자는 수호자 소환에서만 만나요."
	return "UR 등장 시 50%는 픽업 동료가 확정돼요."

func copy_wide(top,end):
	var span=end-top
	var name_y=top+clampf(span*.065,14.,68.)
	var color=A.AZURE if bright else CREAM
	var faint=Color("344b71") if bright else WHITE
	var heading=Color("664c27") if bright else border
	tag(self,Rect2(left_x,name_y,147,36),headline(),border,18,true)
	if not relic:
		now_hint=txt(self,countdown(),Rect2(left_x+164,name_y,width-164,37),19,color,690,LEFT)
	var name_=txt(self,display_name(),Rect2(left_x+1,name_y+42,width-5,90),61,color,770,LEFT,"title",0 if bright else 2)
	var y=name_y+137
	if not relic:
		txt(self,display.title,Rect2(left_x+6,y,width-7,33),22,heading,640,LEFT,"title")
		y+=44
	txt(self,detail(),Rect2(left_x+6,y,width-7,38),20,faint,620,LEFT)
	if not relic:
		var line_=P.lines.JOIN_LINES.get(featured,"")
		if line_ and end-y>185:
			var wrapped=A.compose("“"+line_+"”",width-35,21,630,"title")
			if wrapped.count("\n")<2 and end-y>169.+36.*wrapped.count("\n"):para(self,wrapped,left_x+7,y+49,width-35,21,color,630,LEFT,8,"title")
	var tools_y=end-92
	chip(Rect2(left_x,tools_y,width*.54-8,78))
	var w=(width*.46-9.)/2.
	for i in 2:tool_button(i,Rect2(left_x+width*.54+i*(w+9),tools_y,w,78))
	var role="대표 유물 · "+display.name if relic else display.role
	var w_info=clampf(A.measure(role,18,685)+83,210.,340.)
	var info=btn(self,Rect2(feet.x-w_info*.5,feet.y+10,w_info,47),"more",role,inspect,"veil",18,"info",CREAM)

func copy_mobile(top,end):
	var x=left_x+4
	var ink_=A.AZURE if bright else CREAM
	var tool_w=59.
	var w=width-tool_w-22
	tag(self,Rect2(x,top+1,105,29),headline(),border,15,true)
	if not relic:
		if not bright:gradient(self,Rect2(x+96,top-6,w-86,44),[Color("07163200"),Color("07163299"),Color("07163200")],true,[0.,.31,1.])
		now_hint=txt(self,countdown(),Rect2(x+117,top+2,w-117,27),15,ink_,680,LEFT,"body",0 if bright else 1)
	txt(self,display_name(),Rect2(x,top+32,w-1,51),37 if not small else 33,ink_,740,LEFT,"title",0 if bright else 2)
	txt(self,detail(),Rect2(x+1,top+80,w-1,26),16,ink_,650,LEFT,"body",0 if bright else 2)
	for i in 2:tool_button(i,Rect2(x+width-tool_w-6,top+1+i*68,tool_w,60))
	var box=Rect2(left_x+1,end-54,146 if not relic else 168,55)
	chip(box)
	var text="유물 효과" if relic else "동료 정보"
	btn(self,Rect2(left_x+width-119,end-50,118,50),"more",text,inspect,"light" if bright else "veil",15,"info",A.AZURE if bright else WHITE)

func tool_button(i,r):
	var key="rates" if i==0 else "history"
	var text="확률" if i==0 else "기록"
	var b=click(self,r,key,show_sheet.bind(key,{"banner":banner}),"light" if bright else "veil",{"corner":-7.,"trim":Color(WHEAT,.76)})
	var dim=r.size
	var ink_=A.AZURE if bright else CREAM
	icon(b,"info" if i==0 else "history",dim.x*.5,dim.y*.323,30 if wide else 22,ink_)
	txt(b,text,Rect2(4,dim.y*.51,dim.x-8,dim.y*.42),17 if wide else 14,ink_,660)

func chip(r):
	var n=p.relicDraws if relic else p.pity[banner]
	var tier=P.relic_tier(n) if relic else 0
	var base=P.relic_threshold(tier) if relic else 0
	var cap=P.relic_threshold(tier+1) if relic else P.T.pity[banner]
	var full=n>=cap
	var ratio=float(n-base)/maxi(1,cap-base)
	var b=click(self,r,"pity",show_sheet.bind("rates" if relic else "pity",{"banner":banner}),"royal" if full else "veil",{"corner":-9.,"trim":Color(border,.72),"inlay":3. if full else 0.})
	var radius=62. if wide else 46.
	var offset=16. if wide else 7.
	var x=offset+radius+11.
	var h=r.size.y
	var label="유물 단계" if relic else "교환 가능" if full else "교환"
	var value="%s회 남음"%fmt(cap-n) if relic else "%d / %d"%[mini(n,cap),cap]
	place(b,Seal.new(),Rect2(offset,(h-radius)*.5,radius,radius)).assign(ratio,border,str(tier) if relic else "")
	txt(b,label,Rect2(x,6 if not wide else 11,r.size.x-x-7,h*.37),17 if wide else 14,GOLD if full else MUTE if bright else Color("cedeef"),650,LEFT)
	txt(b,value,Rect2(x,h*.45,r.size.x-x-7,h*.44),21 if wide else 16,CREAM,745,LEFT)
	if wide:icon(b,"next",r.size.x-24,h*.5,19,border)

func latest():
	var n=P.C.LATE_COMPANIONS.filter(func(id):return not id in P.hidden).size()
	var message="신규 동료 %d명 소환 중"%n if opened else "스테이지 %d 클리어 후 신규 동료 %d명 합류"%[P.C.LATE_UNLOCK_STAGE,n]
	var r=Rect2(action_box.position-Vector2(0,56 if wide else 51),Vector2(width,45 if wide else 42))
	btn(self,r,"late",message,show_sheet.bind("late",{"teaser":not opened}),"jade" if opened else "dark",17 if wide else 15,"star" if opened else "lock",GOLD if opened else WHITE)

func action_buttons():
	var x=action_box.position.x
	var y=action_box.position.y
	var w=(width-11)*.425
	var h=action_box.size.y
	var single=click(self,Rect2(x,y,w,h),"draw_one",draw_items.bind(1),"teal" if free else "button")
	var ten=click(self,Rect2(x+w+11,y,width-w-11,h),"first_ten" if first else "draw_ten",draw_items.bind(10),"gold")
	var tw=ten.size.x
	txt(single,"무료 소환" if free else "1회 소환",Rect2(6,h*.127,w-12,h*.36),23 if wide else 20,Color.WHITE,790)
	if free:txt(single,"오늘 1회",Rect2(6,h*.528,w-12,h*.31),17,AQUA,655)
	else:cost_icon(single,w,h*.65,cost,false)
	txt(ten,"첫 만남 10회" if first else "10회 소환",Rect2(8,h*.028,tw-16,h*.369),24 if wide else 21,INK,845)
	if first:txt(ten,"무료",Rect2(4,h*.37,tw-8,h*.26),18,Color("563007"),790)
	else:cost_icon(ten,tw,h*.51,cost*10,true)
	txt(ten,"SR 이상 1명 확정" if first else "행운의 보너스 10%" if P.PUBLIC else "퀴즈 정답 시 보너스 기회" if relic else "퀴즈 정답 시 UR 확률 2배",Rect2(4,h*.653,tw-8,h*.24),15,Color("472006"),680)
	if p.dreams<cost*10 and not first:ten.sound=""

func cost_icon(parent,w,y,val,gold):
	var text=fmt(val)
	var n=18 if wide else 16
	var col=(Color("8d233b") if gold else ROSE) if p.dreams<val else INK if gold else WHITE
	var tw=A.measure(text,n,740)
	var left=(w-30-tw)*.5
	if gold:plate(parent,Rect2(left-9,y-12,tw+47,24),"light",{"high":Color("fff6d699"),"low":Color("f2cc8d66"),"trim":Color("00000000"),"corner":14.})
	icon(parent,"dream",left+11,y,22)
	txt(parent,text,Rect2(left+25,y-13,tw+4,26),n,col,740)

func is_free(key):
	var d=today()
	return not d.free if key=="normal" else not d.relicFree and feature(key) if key=="relic" else false

func countdown():
	return duration(period.end-now)+" 후 교대"

func second():
	super.second()
	if not app.stack and (P.calendar(now).day!=active_day or now>=period.end and not relic):
		refresh()
		return
	if now_hint:now_hint.text=countdown()

func switch(key):
	if key==banner:return
	vm.shift=1 if BANNERS.keys().find(key)>BANNERS.keys().find(banner) else -1
	vm.banner=key
	app.cue("page")
	refresh()

func transition(dir):
	var hold=field.create_tween().set_parallel()
	field.modulate.a=0.
	field.position.x=dir*144
	hold.tween_property(field,"modulate:a",1.,.31).set_delay(.19)
	hold.tween_property(field,"position:x",0.,.53).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var wipe=gradient(self,Rect2(dir*W,0,W*.93,H),[Color(border,.0),Color(border,.18),Color(border,.53),Color(border,.0)],true,[0.,.49,.67,1.])
	var tween=wipe.create_tween()
	tween.tween_property(wipe,"position:x",-W*dir,.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(wipe.queue_free)

func draw_items(n,from_result=false,quiz_done=false,boost=false):
	if blocked:return false
	if not relic and now>=period.end or P.calendar(now).day!=active_day:
		if from_result:app.close()
		else:refresh()
		note("소환 기간이 바뀌었어요. 대상을 확인해 주세요.")
		return false
	var start=P.relic_tier(p.relicDraws) if relic else 0
	var starter=n==10 and first and not from_result
	if n==10 and P.HAS_STUDY and not quiz_done and not starter and p.dreams>=cost*10:
		app.open("quiz",{"mode":"gacha","banner":banner},from_result)
		return true
	blocked=true
	var order={"banner":banner,"count":n,"free":n==1 and is_free(banner),"first":starter}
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

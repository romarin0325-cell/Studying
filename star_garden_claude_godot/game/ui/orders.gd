extends "res://ui/pilot.gd"
## 전투 조작부. 위쪽 정보, 웨이브와 보스 띠, 별빛 게이지, 필살기 카드, 아래 단추를 만든다.
const RoundBar=preload("res://ui/rounds.gd")
const Card=preload("res://ui/art_card.gd")
const Alarm=preload("res://ui/alarm.gd")
const Pins=preload("res://field/pins.gd")
var orders:Rect2
var row:Rect2
var drawer
var last_unit=[]
var strip
var strip_hotspot
var danger
var stage_label
const CALLS={
	"seal":"붉은 가로줄에서 대피하세요",
	"starlust":"필살기로 별빛을 소모하세요",
	"stun1":"붉은 칸에서 대피하세요",
	"warp":"감속·기절·빙결로 막으세요",
	"storm":"붉은 칸에서 대피하세요",
	"thunder":"토르를 기절·빙결시키면 취소",
	"shuffle":"동료들의 자리가 뒤섞입니다",
	"judgement":"붉은 칸에서 대피하세요"
}
const TITLES={"seal":"가로줄 기절","starlust":"사랑의 시험","stun1":"기절 예고","warp":"공간 붕괴","storm":"신벌의 낙뢰","thunder":"천둥 기둥","shuffle":"투신의 난무","judgement":"천벌"}
var stiff
var hud_age=0.
var prev_gold=-1
var prev_hp=-1
var hp_pulse
var gold_pulse
var pause_overlay
var pause_shade
# 화면 왼쪽 끝에서 조작부까지. 전장보다 넓을 수 있다.
var lane=Rect2()
var rate_btn
var go_btn
var auto_btn
var go_ok=null
var forecast={}
var income_tip
var income_age=0.
var income_key=""

func build_orders(header,slot,units,dock,gauge):
	orders=slot
	row=units
	ranks(header)
	strip_hotspot=click(self,orders,"boss_status",show_intel)
	strip_hotspot.no_zoom=true
	strip=place(strip_hotspot,RoundBar.new(),Rect2(Vector2.ZERO,orders.size)).bind(self)
	controls.mana=place(self,preload("res://ui/mana.gd").new(),gauge).bind(self)
	# 기운 카드끼리 옆선이 나란하도록 가로로 놓을 때는 양끝을 기울기만큼 들인다.
	var gap=clampf(row.size.y*.017,6.,12.) if wide else 6.
	var inset=0. if wide else roundf(row.size.y*.07)
	var span=row.size.x-inset*2.
	var step=(row.size.y+gap)/5. if wide else (span+gap)/5.
	var side=roundf((step-gap)*.09)
	for i in 5:
		var r=Rect2(row.position+Vector2(side,step*i),Vector2(row.size.x-side*2.,step-gap)) if wide else Rect2(row.position+Vector2(inset+step*i,0),Vector2(step-gap,row.size.y))
		var node=Card.new()
		place(self,node,r)
		cards[s.deck[i]]=node.bind(self,i)
	bottom(dock)
	notices()
	controls_ready()

func over_orders(at):
	return is_instance_valid(strip_hotspot) and strip_hotspot.get_global_rect().has_point(at)

func show_intel():
	if input_allowed():app.open("intel",{"boss":strip.main})

func part_name():
	if s.mode!="main":return {"weekly":"동료 선택전","monthly":"보스가 코어에 닿으면 종료","oath":"완주한 기록만 점수 인정","twin":"두 부대로 방어"}[s.mode]
	var cycle=s.chapter/B.C.CHAPTER_STAGES
	for part in B.C.PARTS:
		if cycle<part.chapterAt+part.chapters.size():return "%d장 %s"%[cycle+1,part.chapters[cycle-part.chapterAt]]
	return ""

func ranks(rect):
	var base=layer(self,rect)
	var w=rect.size.x
	var h=rect.size.y
	var high=roundf(h*.53)
	var low=h-high-roundf(h*.07)
	# 왼쪽 위: 스테이지. 세로 화면에서는 화면 끝에 붙는다.
	var bleed=rect.position.x+30. if not wide and not app.tablet_board else 0.
	var pause_w=roundf(high*1.18)
	var rate_w=roundf(high*1.42)
	var right=w-pause_w-rate_w-6.
	stage_label=plate(base,Rect2(-bleed,0,right-10.+bleed,high),"royal",{"lean":10.,"corner":4.,"facet":0.})
	plate(base,Rect2(right-9.,0,9.,high),"tag",{"fill":A.AQUA,"lean":10.,"corner":1.5})
	var main=s.mode=="main"
	var x=bleed+(4. if bleed else 14.)
	var name_=B.chapter_for(s).name if main else mode_name(s.mode,s.side)
	var law=B.trail_rules.get(s.get("rule",""),{})
	var current=main and law and s.rule in ["empire","temple","ruins","canyon"]
	if current:name_=law.name
	var lead_px=14
	var lead_w=ceilf(A.measure("STAGE",lead_px,850,"slant",1))+3. if main else 46.
	if main:
		txt(stage_label,"STAGE",Rect2(x,high*.21-8.,lead_w,16),lead_px,GOLD,850,LEFT,"slant",0,1)
		txt(stage_label,"%02d"%(s.chapter+1),Rect2(x-1.,high*.67-15.,44,30),roundf(high*.53),WHITE,900,LEFT,"num")
	else:
		txt(stage_label,"난이도",Rect2(x,high*.25-8.,46,16),12.5,GOLD,820,LEFT)
		txt(stage_label,B.C.TIERS[s.tier].name,Rect2(x,high*.66-13.,48,26),roundf(high*.38),WHITE,850,LEFT,"title")
	x+=maxf(48.,lead_w+3.)
	plate(stage_label,Rect2(x,high*.20,2.,high*.60),"tag",{"fill":Color(1,1,1,.38),"lean":14.,"corner":0.})
	x+=11.
	var room=stage_label.size.x-x-12.
	# 글자 칸이 줄 높이보다 낮으면 글자가 아래로 밀린다. 두 줄 모두 가운데 높이를 정해 놓는다.
	controls.stage_name=txt(stage_label,name_,Rect2(x,high*.335-14.,room,28),roundf(clampf(high*.44,17.,22.)),WHITE,840,LEFT,"title")
	var line=Rect2(x,high*.755-9.,room,18)
	controls.sub=layer(stage_label,line)
	var inset=0.
	if law:
		# 장 규칙 표식은 동료를 고른 동안에도 남는다.
		inset=18.
		icon(stage_label,"rule-"+s.rule,line.position.x+7.,line.position.y+9.,13,Color(law.color).lerp(Color.WHITE,.35))
		var note=law.short if current else law.name
		if current and s.rule=="ruins" and A.measure(note,13,740)>room-inset:
			note="각성 중 필살기 · 전원 %s초 기절"%str(law.stun)
		txt(controls.sub,note,Rect2(inset,0,room-inset,18),12.5,WHITE,740,LEFT)
	else:txt(controls.sub,part_name(),Rect2(0,0,room,18),12,SKY,700,LEFT)
	# 동료 정보 칸이 웨이브 띠를 덮는 동안에는 이 줄이 웨이브와 남은 적을, 보스가 나와 있으면 보스의 남은 생명력을 알려 준다.
	controls.wave_note=txt(stage_label,"",Rect2(line.position+Vector2(inset,0.),line.size-Vector2(inset,0.)),12.5,GOLD,820,LEFT)
	controls.wave_note.visible=false
	controls.foe_bar=meter(stage_label,Rect2(line.position.x,high-6.,room-6.,4.5),0.,A.CORAL,Color(1,1,1,.34))
	controls.note_y=controls.wave_note.position.y
	controls.name_y=controls.stage_name.position.y
	controls.foe_bar.get_parent().visible=false
	rate_btn=click(base,Rect2(right,0,rate_w,high),"speed",change_speed,"button")
	controls.rate_icon=icon(rate_btn,"fast",rate_w*.32,high*.5,high*.40,WHITE)
	controls.rate=txt(rate_btn,"",Rect2(rate_w*.46,0,rate_w*.46,high),roundf(high*.46),WHITE,900,MID,"num")
	var pause_btn=click(base,Rect2(right+rate_w+6.,0,pause_w,high),"pause",pause,"button")
	controls.pause=icon(pause_btn,"pause",pause_w*.5,high*.5,high*.48,WHITE)
	# 둘째 줄: 생명력, 골드와 웨이브 종료 보상, 시간
	var y=high+h*.07
	var hp_w=roundf(clampf(w*.175,68.,84.))
	var time_w=roundf(clampf(w*.225,90.,106.))
	var px=roundf(clampf(low*.60,17.,22.))
	var chip={"lean":10.,"corner":4.,"depth":1.,"soft":3.}
	controls.hp_plate=plate(base,Rect2(0,y,hp_w,low),"plate",chip)
	icon(controls.hp_plate,"heart",hp_w*.27,low*.5,low*.62)
	controls.hp=txt(controls.hp_plate,"",Rect2(hp_w*.42,0,hp_w*.52,low),px,WHITE,880,MID,"num")
	controls.hp.pivot_offset=controls.hp.size*.5
	var purse=click(base,Rect2(hp_w+5.,y,w-hp_w-time_w-10.,low),"wave_gold",tell_income,"plate",chip)
	icon(purse,"coin",low*.62,low*.5,low*.66)
	var gx=low*1.04
	var gain_w=minf(132.,purse.size.x-gx-58.)
	controls.gold=txt(purse,"",Rect2(gx,0,purse.size.x-gain_w-gx-4.,low),px,WHITE,880,LEFT,"num")
	controls.gold.pivot_offset=Vector2(17,low*.5)
	var gain=plate(purse,Rect2(purse.size.x-gain_w-3.,3.,gain_w,low-6.),"tag",{"fill":Color("d8f7ec") if bright else Color("1b5a63"),"tone":bright,"lean":10.,"corner":3.})
	var cap_w=A.measure("웨이브 종료",12,740)+3.
	txt(gain,"웨이브 종료",Rect2(8,0,cap_w,low-6.),12,WHITE,740,LEFT)
	controls.income=txt(gain,"",Rect2(cap_w+9.,0,gain_w-cap_w-15.,low-6.),minf(px,18.),AQUA,900,RIGHT,"num")
	var watch=plate(base,Rect2(w-time_w,y,time_w,low),"plate",chip)
	icon(watch,"time",low*.56,low*.5,low*.50,MUTE)
	controls.time=txt(watch,"",Rect2(low*.80,0,time_w-low*.80-5.,low),minf(px,17.),WHITE,820,MID,"num",0,0,false)

func bottom(rect):
	var x=rect.position.x
	var y=rect.position.y
	var h=rect.size.y
	var w=rect.size.x
	var gap=7.
	var tw=floorf(w*.232)
	var sw=w-2.*tw-gap*2.
	var keys=wide and not app.budget.mobile
	go_btn=click(self,Rect2(x,y,sw,h),"summon_battle",summon_unit,"gold")
	go_btn.sound=""
	icon(go_btn,"plus",h*.52,h*.5,h*.46,WHITE)
	controls.go=txt(go_btn,"동료 소환",Rect2(h*.86,0,sw-h*.86-84.,h),roundf(clampf(h*.36,19.,23.)),WHITE,860,LEFT,"title")
	var tag_=plate(go_btn,Rect2(sw-84.,h*.20,74.,h*.60),"royal",{"lean":10.,"corner":3.,"drop":Color.TRANSPARENT,"facet":0.})
	controls.coin=icon(tag_,"coin",17.,h*.30,h*.36)
	controls.free=txt(tag_,"",Rect2(3,0,68,h*.60),roundf(clampf(h*.28,14.,17.)),WHITE,880,MID,"num")
	controls.price=txt(tag_,"",Rect2(26,0,44,h*.60),roundf(clampf(h*.34,17.,21.)),WHITE,900,MID,"num")
	var r=Rect2(x+sw+gap,y,tw,h)
	var drill=click(self,r,"training",train,"button")
	icon(drill,"up",tw*.27,h*.5,minf(h*.44,tw*.28),WHITE)
	txt(drill,"훈련",Rect2(tw*.42,h*.14,tw*.50,h*.42),roundf(clampf(h*.32,16.,19.)),WHITE,840)
	# 훈련 창을 열지 않아도 지금 할 수 있는지 안다: 편성 가운데 가장 싼 훈련 비용.
	controls.drill=drill
	controls.drill_coin=icon(drill,"coin",tw*.555,h*.69,13)
	controls.drill_cost=txt(drill,"",Rect2(tw*.555+8.,h*.53,tw*.36,h*.32),14,MUTE,880,LEFT,"num")
	controls.drill_done=txt(drill,"",Rect2(tw*.42,h*.53,tw*.50,h*.32),12,MUTE,820)
	auto_btn=click(self,Rect2(x+w-tw,y,tw,h),"auto",toggle_auto,"button")
	controls.auto_icon=icon(auto_btn,"auto",tw*.27,h*.5,minf(h*.46,tw*.30),WHITE)
	controls.auto_title=txt(auto_btn,"자동",Rect2(tw*.42,h*.14,tw*.50,h*.42),roundf(clampf(h*.32,16.,19.)),WHITE,840)
	controls.auto=txt(auto_btn,"",Rect2(tw*.42,h*.53,tw*.50,h*.32),14,WHITE,860,MID,"slant")
	if keys:
		for item in [[go_btn,"S"],[drill,"T"],[auto_btn,"A"]]:
			var cap=plate(item[0],Rect2(11,h-22,20,17),"tag",{"corner":3.,"lean":0.})
			caps[item[0]]=[cap,txt(cap,item[1],Rect2(0,0,20,17),14,WHITE,820)]
			cap_tone(item[0])
const NAVY_CAP=Color("1b2a56")
var caps={}

## 글쇠 표시는 단추 색이 바뀔 때 함께 바꾼다. 밤에도 켜진 자동은 밝은 판이고, 골드가 모자란 소환은 어두운 판이다.
func cap_tone(button):
	if not caps.has(button):return
	var pale=Day.on(button)
	caps[button][0].restyle("tag",{"fill":Color(NAVY_CAP,.14) if pale else Color(0.,0.,0.,.30),"tone":pale,"corner":3.,"lean":0.})
	caps[button][1].add_theme_color_override("font_color",Day.ink(caps[button][0],WHITE))

const AQUA_LINE=Color("27c3de")

func least_training():
	var least=0
	for id in s.deck:
		if s.upgrades[id]<b.train_cap():
			var cost=b.upgrade_cost(id)
			if not least or cost<least:least=cost
	return least

func drill_price(gold,least):
	var cap=b.train_cap()
	var sig=[least,gold>=least,cap]
	if controls.get("drill_sig")==sig:return
	controls.drill_sig=sig
	controls.drill_cost.visible=least>0
	controls.drill_coin.visible=least>0
	controls.drill_done.visible=least==0
	controls.drill_done.text="완료" if cap else "제한"
	controls.drill_cost.text=str(least)
	controls.drill_cost.add_theme_color_override("font_color",Day.ink(controls.drill,AQUA if sig[1] else MUTE))

func notices():
	var high=clampf(area.size.x*.095,38.,58.)
	danger=place(self,Alarm.new(),Rect2(lane.position,Vector2(lane.size.x,high))).bind(self)
	stiff=plate(self,Rect2(area.position+Vector2(10,8),Vector2(118,28)),"royal",{"lean":10.,"corner":4.})
	icon(stiff,"swap",18,14,17,WHITE)
	controls.stiff=txt(stiff,"",Rect2(30,0,82,28),14,WHITE,800,LEFT)
	stiff.visible=false
	if s.get("rule","") in ["ruins","canyon"] and b.has_method("rule_status"):
		var span=clampf(area.size.x*.72,274.,355.)
		var box=Rect2(area.get_center().x-span*.5,area.end.y-29.,span,26.)
		var chip=plate(self,box,"royal",{"lean":6.,"corner":5.,"facet":0.,"drop":Color.TRANSPARENT})
		Day.mark(chip,false)
		controls.hazard=chip
		controls.hazard_text=txt(chip,"",Rect2(5,0,span-10.,25),14,WHITE,800)
		controls.hazard_bar=block(chip,Rect2(6,23,span-12.,3),GOLD)
	pause_overlay=layer(self,lane)
	pause_overlay.visible=false

func controls_ready():
	pause_overlay.mouse_filter=MOUSE_FILTER_STOP
	Day.mark(pause_overlay,false)
	var dim=lane.size
	pause_shade=null
	var plank=get("desk")
	if is_instance_valid(plank):
		# 가로 화면에서는 조작판 뒤까지 어둡게 덮어 판의 기운 옆선에 틈이 남지 않게 한다.
		pause_shade=block(self,outer,Color("101b46e2"))
		pause_shade.visible=pause_overlay.visible
		move_child(pause_shade,plank.get_index())
	else:block(pause_overlay,Rect2(Vector2.ZERO,dim),Color("101b46e2"))
	var mid=dim*.5
	var bw=minf(270.,dim.x-60.)
	var top=mid.y-34.
	txt(pause_overlay,"PAUSE",Rect2(0,top-88.,dim.x,18),13,SKY,850,MID,"slant",0,3)
	var tw=A.measure("일시 정지",32,860,"title")
	marker(pause_overlay,mid.x-tw*.5-5.,top-38.,tw+12.,12.)
	txt(pause_overlay,"일시 정지",Rect2(0,top-70.,dim.x,46),32,WHITE,860,MID,"title")
	btn(pause_overlay,Rect2(mid.x-bw*.5,top+6.,bw,58),"resume","계속하기",pause,"gold",21,"play",INK)
	var half=(bw-10.)*.5
	btn(pause_overlay,Rect2(mid.x-bw*.5,top+76.,half,50),"settings","설정",open_settings,"button",17,"settings")
	btn(pause_overlay,Rect2(mid.x+5.,top+76.,half,50),"leave","나가기",leave,"button",17,"leave")
	var law=B.trail_rules.get(s.get("rule",""),{})
	if not law or dim.y<330.:return
	# 멈춘 김에 이 장의 규칙을 다시 읽을 수 있게 한다.
	var span=minf(330.,dim.x-36.)
	var lines=A.compose(law.short,span-70.,14,650)
	var card=plate(pause_overlay,Rect2(mid.x-span*.5,top+146.,span,60),"tag",{"fill":Color("1f2c63"),"corner":6.,"lean":8.,"drop":Color.TRANSPARENT})
	Day.mark(card,false)
	var tile=plate(card,Rect2(0,0,52,60),"tag",{"fill":Color(law.color),"corner":6.,"lean":8.,"drop":Color.TRANSPARENT})
	icon(tile,"rule-"+s.rule,26,30,28,INK if s.rule in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
	txt(card,law.name,Rect2(64,8,span-80,22),16,WHITE,820,LEFT)
	txt(card,lines,Rect2(63,31,span-78,20),14,SKY,650,LEFT)

func quick_flash(n,prior,increase):
	if reduced or prior<0:return null
	if is_instance_valid(increase) and increase.is_valid():increase.kill()
	n.scale=Vector2(1.19,1.18)
	var tw=n.create_tween()
	tw.tween_property(n,"scale",Vector2.ONE,.31).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw

## 이번 웨이브가 끝나면 받을 골드의 내역. 골드 칸을 누르면 잠깐 보인다.
func tell_income(fresh=true):
	income_key=str(forecast)
	if is_instance_valid(income_tip):
		close_income()
		return
	var rows=[["기본 보상",forecast.base]]
	if forecast.dividend or "queen" in s.deck:rows.append(["크림슨 퀸 배당 (최대 %d)"%B.F.QUEEN_CAP,forecast.dividend])
	if forecast.edict:rows.append(["붉은 조공",forecast.edict])
	if forecast.feather:rows.append([P.R.feather.name if P.R.has("feather") else "깃털",forecast.feather])
	if forecast.crown:rows.append([P.R.royal_crown.name if P.R.has("royal_crown") else "왕관",forecast.crown])
	var purse=find_child("wave_gold",true,false)
	var at=purse.global_position-global_position
	var w=246.
	var x=clampf(at.x,8.,W-w-8.)
	var y=at.y+purse.size.y+7.
	income_tip=plate(self,Rect2(x,y,w,38.+rows.size()*24.+8.),"panel",{"corner":8.})
	txt(income_tip,"웨이브 종료 보상",Rect2(14,8,130,24),14,MUTE,760,LEFT)
	txt(income_tip,"+%d"%forecast.total,Rect2(w-100,6,86,28),20,AQUA,900,RIGHT,"num")
	line(income_tip,12,35,w-24)
	var yy=39.
	for r in rows:
		txt(income_tip,r[0],Rect2(14,yy,w-80,24),14,WHITE,660,LEFT)
		txt(income_tip,"+%d"%r[1],Rect2(w-70,yy,56,24),15,WHITE,820,RIGHT,"num")
		yy+=24.
	income_age=0.
	if fresh:pulse_in(income_tip,0.,Vector2(0,-6),.10)

func close_income():
	if is_instance_valid(income_tip):income_tip.queue_free()
	income_tip=null

func update_hud():
	if not b or dormant or not strip:return
	if app.paused:
		cancel_preview()
		close_income()
	var hp=s.health
	var price=b.summon_cost()
	var costs=[price]
	for id in s.deck:costs.append(P.H[id].skill.get("goldCost",0))
	var least=least_training()
	costs.append(least)
	var gold=s.gold if end_state else field.effects.shown_gold(costs)
	if prev_gold!=gold:
		controls.gold.text=fmt(gold)
		if prev_gold<gold:gold_pulse=quick_flash(controls.gold,prev_gold,gold_pulse)
		prev_gold=gold
	if prev_hp!=hp:
		controls.hp.text=str(hp)
		hp_pulse=quick_flash(controls.hp,prev_hp,hp_pulse)
		var weak=hp*3<=b.max_health()
		if weak!=controls.get("weak",false):
			controls.weak=weak
			controls.hp_plate.restyle("danger" if weak else "plate",{"lean":10.,"corner":4.,"depth":1.,"soft":3.,"facet":0.})
			controls.hp.add_theme_color_override("font_color",Color.WHITE if weak else Day.ink(controls.hp_plate,WHITE))
		prev_hp=hp
	forecast=b.wave_forecast()
	var gain="+%d"%forecast.total
	if controls.income.text!=gain:controls.income.text=gain
	if is_instance_valid(income_tip) and income_key!=str(forecast):
		var age=income_age
		close_income()
		tell_income(false)
		income_age=age
	var time=duration(s.time*1000.)
	if time.begins_with("00:"):time=time.substr(3)
	controls.time.text=time
	var fast=app.speed>1
	if controls.get("fast")!=fast:
		controls.fast=fast
		rate_btn.restyle("teal" if fast else "button")
		var c=Day.ink(rate_btn,WHITE)
		controls.rate.add_theme_color_override("font_color",c)
		controls.rate_icon.modulate=c
	controls.rate.text="×%d"%app.speed
	controls.pause.texture=A.icon("play" if app.paused else "pause")
	var enough=gold>=price
	controls.price.text=str(price)
	controls.free.text="무료 %d회"%maxi(1,s.freeSummons)
	controls.free.visible=price==0
	controls.price.visible=price>0
	controls.coin.visible=price>0
	if go_ok!=enough and not end_state:
		go_ok=enough
		go_btn.restyle("gold" if enough else "off")
		cap_tone(go_btn)
		controls.go.add_theme_color_override("font_color",INK if enough else Color("4a5a80") if bright else Color("a9b7e0"))
		controls.price.add_theme_color_override("font_color",Color.WHITE if enough else Color("ffc2d0"))
	drill_price(gold,least)
	var running=p.settings.auto and not app.auto_held
	if controls.get("running")!=running:
		controls.running=running
		auto_btn.restyle("teal" if running else "button")
		cap_tone(auto_btn)
		var c=Day.ink(auto_btn,WHITE)
		controls.auto.text="ON" if running else "OFF"
		controls.auto_icon.modulate=c
		controls.auto_title.add_theme_color_override("font_color",c)
		controls.auto.add_theme_color_override("font_color",c if running else Day.ink(auto_btn,MUTE))
	controls.mana.set_level(s)
	strip.refresh()
	for card in cards.values():card.refresh()
	inspect()
	var covered=not strip_hotspot.visible
	controls.wave_note.visible=covered
	controls.sub.visible=not covered
	var facing=covered and strip.live
	controls.foe_bar.get_parent().visible=facing
	# 보스의 생명력 막대가 들어갈 자리를 두 줄을 조금 올려 만든다.
	var lift=2.5 if facing else 0.
	controls.wave_note.position.y=controls.note_y-lift
	controls.stage_name.position.y=controls.name_y-lift-(.5 if covered else 0.)
	if facing:refill(controls.foe_bar,float(strip.foe.hp)/strip.foe.maxHp)
	if covered:
		# 긴 것부터 놓아 보고 줄에 들어가는 첫 문장을 쓴다.
		var raid=s.mode=="monthly"
		var round_="%s %d/%d · "%["보스" if raid else "웨이브",s.wave,strip.total]
		var lines_=[round_+"보스 %d웨이브 · "%strip.next_boss+strip.state] if strip.next_boss>s.wave and not raid else []
		lines_.append(round_+strip.state)
		if facing:
			var who_="%s %s"%[B.C.BOSSES[strip.main].name,strip.caption]
			lines_=[round_+who_+" · "+strip.state,who_+" · "+strip.state,who_]
		var note_=lines_[-1]
		for one in lines_:
			if A.measure(one,12,820)<=controls.wave_note.size.x:
				note_=one
				break
		controls.wave_note.text=note_
		controls.wave_note.add_theme_font_size_override("font_size",13 if A.measure(note_,13,850)<controls.wave_note.size.x else 12)
	show_alarm()
	if is_instance_valid(income_tip):
		income_age+=hud_age
		if income_age>3.6 or end_state:close_income()
	pause_overlay.visible=app.paused and not app.write_failed
	if is_instance_valid(pause_shade):pause_shade.visible=pause_overlay.visible
	hud_age=0.

func show_rule_alarm():
	if not controls.has("hazard"):return
	var state=field.climate.status
	var chip=controls.hazard
	chip.visible=not end_state and state and state.phase!="inactive"
	if not chip.visible:return
	var label=controls.hazard_text
	var seconds="%.1f초"%(ceilf(state.remaining*10.)*.1)
	var danger_=state.active or state.warning
	var line="중앙 십자 낙뢰" if state.id=="canyon" else "유적 각성"
	if state.active:
		line="각성 중 · 필살기 사용 시 아군 기절"
		if next_cast and b.rule_cast_warning(next_cast):line="각성 중 · 예약 필살기 대기"
	elif state.warning:
		line="낙뢰 예고 · 십자 5칸 대피" if state.id=="canyon" else "각성 예고 · 필살기 주의"
	label.text=line+"  "+seconds
	var color=Color("ffaeb9") if state.active else GOLD if state.warning else SKY
	label.add_theme_color_override("font_color",color)
	controls.hazard_bar.visible=danger_
	controls.hazard_bar.color=color
	controls.hazard_bar.size.x=(chip.size.x-12.)*clampf(state.remaining/maxf(.01,state.total),0.,1.)

func show_alarm():
	show_rule_alarm()
	var alert=s.telegraph
	var wait=b.move_wait() if s.oathMods.get("moveCooldown",0) else 0.
	stiff.visible=wait>0. and not end_state and not alert
	if stiff.visible:controls.stiff.text="이동 %.1f초"%wait
	if end_state or not alert:
		danger.dismiss()
		return
	var remaining=maxf(0.,alert.ends-s.time)
	var glance=strip.glance
	var clear=alert.pattern in RoundBar.Tactics.AREA and glance.safe and glance.line!=""
	var call_=CALLS.get(alert.pattern,alert.text)
	if clear:call_="보호막으로 막아 냅니다" if glance.protected else "마지막 동료는 소멸하지 않습니다" if glance.last else "모두 대피 완료"
	danger.call_out(TITLES.get(alert.pattern,alert.text.get_slice(" · ",0)),call_,remaining,alert.total,clear)

## 선택을 바꿔도 두 값의 시작점과 글자 크기를 고정한다. 쉼표를 포함한 여섯 자리까지 예약한다.
func unit_stats(parent,x,y,room,flame,power,speed_):
	var px=16 if room>=220. else 14 if room>=190. else 13
	var label_px=12
	var power_w=ceilf(A.measure("888,888",px,900,"num"))+5.
	var speed_w=ceilf(A.measure("88.88초",px,900,"num"))+4.
	var left=42. if room>=220. else 36.
	var mid=left+power_w+clampf(room-left-power_w-speed_w-32.,2. if room<190. else 4.,15.)
	txt(parent,"장판" if flame else "공격력",Rect2(x,y,left,20),label_px,MUTE,700,LEFT)
	txt(parent,power,Rect2(x+left,y,power_w,20),px,WHITE,880,LEFT,"num",0,0,false)
	txt(parent,"간격",Rect2(x+mid,y,28,20),label_px,MUTE,700,LEFT)
	txt(parent,speed_,Rect2(x+mid+28.,y,speed_w,20),px,WHITE,880,LEFT,"num",0,0,false)

func inspect():
	if not strip:return
	var u=s.board[selected] if selected>=0 else null
	if not u:
		field.selected=-1
		selected=-1
		strip_hotspot.visible=true
		if is_instance_valid(drawer):drawer.hide()
		last_unit.clear()
		shown_uid=-1
		return
	var h=B.unit_hero(u)
	var id=u.hero
	var caster=b.best_unit(id)
	var detail_stat=b.combat_stats(u,selected,true)
	var tr=b.personal_trait(u,selected)
	var flame=id=="flame_sage"
	var bonus=tr.get("label","")
	if flame:
		bonus="불바닥 초당 %s · 반경 %d"%[fmt(roundi(detail_stat.damage*tr.zoneDamageMultiplier*.44)),roundi(detail_stat.radius)]
	elif id=="lightning_sage":
		bonus="%d명 연결 · 공격력 +%d%% · 연쇄 %d%%"%[tr.size,roundi(100.*(tr.damageMultiplier-1.)),roundi(tr.chainRatio*100.)]
	elif id=="queen":
		bonus="웨이브 종료 +%dG · 퀸 합계 %d/%dG"%[b.queen_income(u.rank,s.wave,b.training("queen")),b.dividend(),B.F.QUEEN_CAP]
	var active=tr.get("active",false) or id=="queen"
	var who=caster.rank if caster else 0
	var me=caster and caster.uid==u.uid
	var charge=b.charging(u)
	var power=fmt(roundi(detail_stat.damage*(tr.zoneDamageMultiplier if flame else 1.)))
	var speed_="%.2f초"%detail_stat.interval
	var tx=skill_price(id)
	var ready=cards[id].ready_now if id in cards else not b.cast_problem(id)
	var sig=[u.uid,u.rank,b.unit_form(u),charge,me,who,h.name,u.priority,power,speed_,s.upgrades[id],active,bonus,tx,ready]
	if sig==last_unit:return
	var different=last_unit.is_empty() or last_unit[0]!=u.uid
	last_unit=sig
	shown_uid=u.uid
	if is_instance_valid(drawer):
		drawer.hide()
		drawer.queue_free()
	strip_hotspot.visible=false
	drawer=plate(self,orders,"plate",{"corner":7.,"edge":1.4,"trim":AQUA_LINE})
	var w=drawer.size.x
	var hh=drawer.size.y
	var foot=roundf(clampf(hh*.335,34.,42.))
	var head=hh-foot-6.
	# 16:9 화면은 칸이 낮다. 특성이 켜진 동료는 줄을 조여 특성까지 보이고, 아니면 역할 줄을 빼고 단추를 키운다.
	var low_strip=head<=62.
	var snug=low_strip and bonus
	if low_strip and not bonus:foot=roundf(clampf(hh-54.,34.,42.))
	var pw=roundf(clampf(hh*.86,84.,112.))
	# 얼굴
	var tilt=7.
	var tint_=A.tints(h.rarity) if h.has("rarity") else A.tints("UR")
	plate(drawer,Rect2(-2,3,pw,hh-6.),"tag",{"fill":tint_,"lean":tilt,"steep":true,"corner":4.})
	var form=b.unit_form(u)
	var face=A.figure(form) if form and form!=id else A.thumb(id)
	cutout(drawer,face,Rect2(-2,3,pw,hh-6.),tilt,4.,Vector2(.5,.32))
	var pill=plate(drawer,Rect2(3,hh-27.,46,21),"royal",{"lean":10.,"corner":3.,"drop":Color.TRANSPARENT,"facet":0.})
	icon(pill,"star",15,10.5,15,GOLD)
	txt(pill,u.rank,Rect2(22,0,20,21),16,WHITE,900,MID,"num")
	var x=pw+7.
	var name_=h.name if form!="trauma" else "트라우마"
	var right=w-90.
	var top=1. if snug else 4.
	txt(drawer,name_,Rect2(x,top,right-x-36.,24),19,WHITE,850,LEFT,"title")
	badge(drawer,h.get("rarity","UR"),minf(right-32.,x+A.measure(name_,19,850,"title")+8.),top+4.,32)
	# 수치
	var yy=24. if snug else 28.
	unit_stats(drawer,x-1.,yy,w-88.-(x-1.),flame,power,speed_)
	if s.upgrades[id]>0:
		# 훈련 단계는 성급과 같은 그림 안에 둔다. 훈련 전후로 수치가 밀리지 않는다.
		var level=plate(drawer,Rect2(5,5,54,20),"royal",{"corner":4.,"lean":6.})
		txt(level,"훈련 +%d"%s.upgrades[id],Rect2(1,0,52,20),12,AQUA,800)
	if snug or not low_strip:
		var by=yy+(18. if snug else 20.)
		# 칸 위에 뜨는 특성 표식과 같은 그림을 앞에 붙여 무슨 표식인지 알게 한다.
		var seal=17. if tr.get("active",false) else 0.
		if seal:art(drawer,Pins.bonus().tex,Rect2(x-2.,by+2.,15,15))
		txt(drawer,bonus if bonus else h.role,Rect2(x-2.+seal,by,w-x-10.-seal,19),13,AQUA if active else MUTE,740,LEFT)
	icbtn(drawer,Rect2(w-84,3,38,38),"unit_info","info",detail,"tab",22,WHITE)
	icbtn(drawer,Rect2(w-44,3,38,38),"deselect","close",pick.bind(-1),"tab",20)
	# 아래 단추 셋
	var y=hh-foot-4.
	x-=5.
	var span=w-x-6.
	var cost_w=roundf(clampf(span*.27,82.,112.))
	var skill_w=span-cost_w*2.-10.
	var entry=click(drawer,Rect2(x,y,skill_w,foot),"skill_info",detail.bind(true),"button")
	var sn=B.F.RUMI_DREAM.name if b.rumi_dream(caster) else b.skill_name(id)
	# 누르면 설명 창이 열린다. 카드 탭과 설명 창 안의 '바로 사용'만 시전 입력이다.
	var title=sn+" · 정보"
	if A.measure(title,13,860)>skill_w-12.:title="필살기 정보"
	txt(entry,title,Rect2(5,foot*.31-11.,skill_w-10,22),14,WHITE,830)
	var indicator="전체 변신" if id=="miracle_larva" else "%d성 시전"%who if who else "대기"
	var skill_fee="별빛 "+tx.replace("  ·  "," · ")
	if A.measure(skill_fee+" · "+indicator,12,730)<=skill_w-10.:skill_fee+=" · "+indicator
	txt(entry,skill_fee,Rect2(5,foot*.72-9.,skill_w-10,18),12,AQUA if ready else MUTE,700)
	var target="경로 위" if flame else AIM.get(u.priority,"무작위")
	var targeted=B.targeting_locked(id)
	var a=click(drawer,Rect2(x+skill_w+5.,y,cost_w,foot),"target",null if targeted else switch_target,"off" if targeted else "button")
	icon(a,"target",18,foot*.5,16,MUTE if targeted else WHITE)
	txt(a,target,Rect2(28,0,cost_w-35,foot),14,MUTE if targeted else WHITE,780)
	var price=roundi(6.*pow(1.7,u.rank-1))
	var back=click(drawer,Rect2(w-6.-cost_w,y,cost_w,foot),"sell",null if charge else refund,"off" if charge else "button")
	if charge:txt(back,"충전 중",Rect2(4,0,cost_w-8,foot),14,MUTE,780)
	else:
		# 돌려받는 것이 골드라는 걸 그림으로 보인다.
		var gain="+%d"%price
		var word_w=A.measure("회수",14,780)+2.
		var num_w=A.measure(gain,15,880,"num")+3.
		if word_w+num_w+19.<=cost_w-22.:
			var sx=roundf((cost_w-word_w-num_w-19.)*.5)
			txt(back,"회수",Rect2(sx,0,word_w,foot),14,WHITE,780,LEFT)
			icon(back,"coin",sx+word_w+9.,foot*.5,16)
			txt(back,gain,Rect2(sx+word_w+18.,0,num_w,foot),15,WHITE,880,LEFT,"num")
		else:
			# 좁은 단추는 두 줄로 나눈다.
			var sx=roundf((cost_w-num_w-17.)*.5)
			var thin=foot<38.
			txt(back,"회수",Rect2(4,foot*(.25 if thin else .29)-9.,cost_w-8.,18),11 if thin else 12,WHITE,760)
			icon(back,"coin",sx+7.,foot*(.72 if thin else .69),14 if thin else 15)
			txt(back,gain,Rect2(sx+16.,foot*(.72 if thin else .69)-11.,num_w,22),14 if thin else 15,WHITE,880,LEFT,"num")
	if different and not placing and not inspect_due:pulse_in(drawer,0.,Vector2(0,3),.08)

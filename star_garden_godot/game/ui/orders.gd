extends "res://ui/pilot.gd"
const RoundBar=preload("res://ui/rounds.gd")
const Card=preload("res://ui/art_card.gd")
var orders:Rect2
var row:Rect2
var drawer
var last_unit=[]
var strip
var strip_hotspot
var danger
var threat_text
var danger_clock
var danger_icon
var danger_title
var danger_bar
var header_rect
var stage_label
const CALLS={
	"seal":"빛나는 가로줄을 비우세요",
	"starlust":"별빛이 차면 필살기를 쓰세요",
	"stun1":"빛나는 칸을 비우세요",
	"warp":"적이 길의 15%만큼 전진",
	"storm":"낙뢰가 떨어질 칸을 비우세요",
	"thunder":"토르를 기절시키거나 얼리세요",
	"shuffle":"동료들의 위치가 뒤섞입니다",
	"judgement":"빛나는 칸을 비우세요"
}
var buffs=[]
var hud_age=0.
var prev_gold=-1
var prev_hp=-1
var hp_pulse
var gold_pulse
var pause_overlay
var rate_btn
var go_btn
var auto_btn

func build_orders(header,slot,units,dock):
	orders=slot
	row=units
	ranks(header)
	strip_hotspot=click(self,orders,"boss_status",show_intel)
	strip_hotspot.no_zoom=true
	strip=place(strip_hotspot,RoundBar.new(),Rect2(Vector2.ZERO,orders.size)).bind(self)
	var gap=clampf(row.size.y*.016,6.,12.) if wide else 6.
	var step=(row.size.y+gap)/5. if wide else (row.size.x+gap)/5.
	for i in 5:
		var r=Rect2(row.position+Vector2(0,step*i),Vector2(row.size.x,step-gap)) if wide else Rect2(row.position+Vector2(step*i,0),Vector2(step-gap,row.size.y))
		var node=Card.new()
		place(self,node,r)
		cards[s.deck[i]]=node.bind(self,i)
	bottom(dock)
	notices()
	controls_ready()

func show_intel():
	if input_allowed():app.open("intel",{"boss":strip.main})

func ranks(rect):
	var base=layer(self,rect)
	var w=rect.size.x
	var h=rect.size.y
	var n=clampf(h*.46,46.,49.)
	var dim=clampf(h*.49,42.,55.)
	var pad=7.
	var top=(h-35.)*.5
	var left=dim+14.
	stage_label=layer(base,Rect2(Vector2.ZERO,rect.size))
	var badge_=plate(stage_label,A.center(Vector2(pad+dim*.5,top),dim),"caption",{"corner":-10.,"inlay":3.,"trim":GOLD})
	var chapter=B.chapter_for(s)
	var main=s.mode=="main"
	var name_=chapter.name if main else mode_name(s.mode,s.side)+"  ·  "+B.C.TIERS[s.tier].name
	var stage="%02d"%(s.chapter+1) if main else {"weekly":"유성","monthly":"만월","oath":"서약","twin":"쌍성"}[s.mode]
	txt(badge_,"STAGE" if main else "EVENT",Rect2(4,dim*.08,dim-8,dim*.26),10 if dim<49 else 11,GOLD,720,MID,"roman")
	txt(badge_,stage,Rect2(1,dim*.35,dim-2,dim*.55),minf(24.,dim*.46) if main else 17,CREAM,860)
	var start=w-pad-n*3.-30.
	header_rect=Rect2(rect.position.x+4,rect.position.y-2,start-11,top*2.+1)
	txt(stage_label,name_,Rect2(left,top-25,start-left-6,28),21 if wide else 20,CREAM,800,LEFT,"title",2)
	controls.wave=txt(stage_label,"",Rect2(left,top+2,start-left-4,24),14,MUTE,600,LEFT)
	rate_btn=click(base,Rect2(start,top-n*.5,n+18,n),"speed",change_speed,"active")
	icon(rate_btn,"fast",15,n*.5,17,GOLD)
	controls.rate=txt(rate_btn,"",Rect2(22,0,n-5,n),18,GOLD,800)
	var pause_btn=click(base,A.center(Vector2(w-pad-n*1.5-6,top),n),"pause",pause,"plate")
	controls.pause=icon(pause_btn,"pause",n*.5,n*.5,20,CREAM)
	icbtn(base,A.center(Vector2(w-pad-n*.5,top),n),"leave","leave",leave,"plate",20)
	var tray=plate(base,Rect2(4,h-34,w-8,34),"dark",{"trim":Color("e8c78645"),"corner":-6.})
	var y=17.
	icon(tray,"heart",21,y,20)
	controls.hp=txt(tray,"",Rect2(34,0,32,34),17,ROSE,840,LEFT)
	icon(tray,"coin",72,y,20)
	controls.gold=txt(tray,"",Rect2(86,0,46,34),16,GOLD,830,LEFT)
	controls.hp.pivot_offset=Vector2(12,y)
	controls.gold.pivot_offset=Vector2(17,y)
	var clock_x=tray.size.x-83.
	line(tray,clock_x,y-8.,1.,Color("6e8298a9"),16.)
	txt(tray,"/"+str(s.gaugeMax),Rect2(clock_x-41,0,34,34),13,MUTE,560,LEFT)
	controls.energy=txt(tray,"",Rect2(clock_x-77,0,34,34),16,SKY,840,RIGHT)
	controls.stopwatch=icon(tray,"time",clock_x+17,y,15,MUTE)
	controls.time=txt(tray,"",Rect2(clock_x+4.,0,73,34),14,MUTE,660,RIGHT)
	icon(tray,"star",141,y,21,SKY)
	controls.mana=place(tray,preload("res://ui/mana.gd").new(),Rect2(157,y-4,clock_x-240.,8)).bind(self)

func bottom(rect):
	var x=rect.position.x
	var y=rect.position.y
	var h=rect.size.y
	var w=rect.size.x
	var tw=floorf(w*.235)
	var sw=w-2.*tw-16.
	go_btn=click(self,Rect2(x,y,sw,h),"summon_battle",summon_unit,"gold")
	go_btn.sound=""
	icon(go_btn,"plus",25,h*.5-1,24,INK)
	txt(go_btn,"동료 소환",Rect2(39,-1,sw-99,h),19,INK,830,LEFT)
	controls.price=txt(go_btn,"",Rect2(sw-67,-1,54,h),17,INK,790,RIGHT)
	var r=Rect2(x+sw+8,y,tw,h)
	btn(self,r,"training","훈련",train,"button",18,"up")
	auto_btn=click(self,Rect2(x+w-tw,y,tw,h),"auto",toggle_auto,"teal")
	icon(auto_btn,"auto",tw*.264,h*.5-1,minf(26.,tw*.27),WHITE)
	txt(auto_btn,"자동",Rect2(tw*.40,h*.5-23,tw*.50,23),17,WHITE,750)
	controls.auto=txt(auto_btn,"",Rect2(tw*.40,h*.5,tw*.50,19),14,AQUA,790)

func notices():
	danger=plate(self,header_rect,"danger",{"corner":-8.,"high":Color("873046"),"low":Color("40172d")})
	danger.visible=false
	var w=danger.size.x
	var h=danger.size.y
	danger_icon=icon(danger,"boss",19,h*.28,21)
	danger_title=txt(danger,"",Rect2(33,0,w-94,h*.52),16,CREAM,850,LEFT)
	danger_clock=txt(danger,"",Rect2(w-66,0,54,h*.52),16,GOLD,870,RIGHT)
	threat_text=txt(danger,"",Rect2(11,h*.45,w-22,h*.48),15,WHITE,650,LEFT)
	danger_bar=block(danger,Rect2(9,h-4,w-18,2),GOLD)
	var n=clampf(area.size.x*.083,34.,50.)
	for j in 6:
		var pos=Vector2(area.end.x-10.-n*.5-j*(n+6),area.position.y+n*.5+7)
		var chip=plate(self,A.center(pos,n),"float")
		var face=image(chip,A.icon("swap"),Rect2(4,4,n-8,n-8))
		var num=plate(chip,Rect2(n*.50,n*.52,n*.62,n*.52),"tag",{"corner":8.})
		var count=txt(num,"",Rect2(Vector2.ZERO,num.size),14,GOLD,800)
		var bar=ProgressBar.new()
		bar.show_percentage=false
		bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
		var fill=StyleBoxFlat.new()
		fill.bg_color=AQUA
		bar.add_theme_stylebox_override("fill",fill)
		place(chip,bar,Rect2(6,n-5,n*.45,3))
		buffs.append({"base":chip,"face":face,"count":count,"bar":bar,"key":""})
		chip.visible=false
	pause_overlay=click(self,area,"resume",null)
	pause_overlay.visible=false

func controls_ready():
	pause_overlay.configure("resume","none",pause,app)
	pause_overlay.no_zoom=true
	Day.mark(pause_overlay,false)
	var dim=area.size
	block(pause_overlay,Rect2(Vector2.ZERO,dim),Color("061327a6"))
	var center=dim*.5
	var pos=center.y
	var x=center.x
	plate(pause_overlay,A.center(center,Vector2(229,116)),"caption",{"trim":GOLD,"inlay":5.})
	icon(pause_overlay,"play",x-62,pos-14,31,GOLD)
	txt(pause_overlay,"일시정지",Rect2(x-50,pos-38,139,48),26,CREAM,800,MID,"title")
	txt(pause_overlay,"터치하면 전투가 이어집니다",Rect2(x-108,pos+12,216,25),15,MUTE,620)
	pause_overlay.visible=false

func quick_flash(n,prior,increase):
	if reduced or prior<0:return null
	if is_instance_valid(increase) and increase.is_valid():increase.kill()
	n.scale=Vector2(1.19,1.18)
	var tw=n.create_tween()
	tw.tween_property(n,"scale",Vector2.ONE,.31).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw

func update_hud():
	if not b or dormant or not strip:return
	if app.paused:cancel_preview()
	var hp=s.health
	var price=b.summon_cost()
	var costs=[price]
	for id in s.deck:costs.append(P.H[id].skill.get("goldCost",0))
	var gold=s.gold if end_state else field.effects.shown_gold(costs)
	if prev_gold!=gold:
		controls.gold.text=fmt(gold)
		if prev_gold<gold:gold_pulse=quick_flash(controls.gold,prev_gold,gold_pulse)
		prev_gold=gold
	if prev_hp!=hp:
		controls.hp.text=str(hp)
		hp_pulse=quick_flash(controls.hp,prev_hp,hp_pulse)
		prev_hp=hp
	var time=duration(s.time*1000.)
	controls.stopwatch.visible=time.begins_with("00:")
	controls.time.text=time.substr(3) if controls.stopwatch.visible else time
	if controls.stopwatch.visible:
		controls.time.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		controls.time.position.x=controls.stopwatch.position.x+16.
		controls.time.size.x=54.
	else:
		controls.time.position.x=controls.stopwatch.position.x-5.
		controls.time.size.x=73.
		controls.time.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	controls.rate.text="%d×"%app.speed
	controls.price.text=("%d G"%price if price else "무료")
	controls.pause.texture=A.icon("play" if app.paused else "pause")
	var running=p.settings.auto and not app.auto_held
	var on="ON" if running else "OFF"
	if controls.auto.text!=on:
		controls.auto.text=on
		controls.auto.add_theme_color_override("font_color",AQUA if running else Color("cbe1f8"))
		auto_btn.restyle("teal" if running else "sky" if sunlit else "button")
	if not end_state:go_btn.modulate=Color("b9bbc3") if gold<price else Color.WHITE
	controls.energy.text=str(floori(s.gauge))
	controls.mana.set_level(s)
	var monthly=s.mode=="monthly"
	var current=mini(s.wave,strip.total)
	var wave_info=("보스" if monthly else "웨이브")+"  %d / %d"%[current,strip.total]
	if monthly:wave_info+="  ·  코어 닿으면 종료" if wide else " · 코어 방어"
	elif s.wave%3==0:wave_info+="   ·   보스 웨이브"
	controls.wave.text=wave_info
	var pixels=14
	while A.measure(wave_info,pixels,600)>controls.wave.size.x and pixels>11:pixels-=1
	controls.wave.add_theme_font_size_override("font_size",pixels)
	strip.refresh()
	for card in cards.values():card.refresh()
	inspect()
	show_buffs()
	pause_overlay.visible=app.paused and not app.write_failed
	hud_age=0.

func show_buffs():
	if end_state:
		stage_label.show()
		danger.hide()
		for item in buffs:item.base.hide()
		return
	var alerts=s.telegraph
	danger.visible=alerts!=null
	stage_label.visible=not danger.visible
	if alerts:
		var remaining=maxf(0.,alerts.ends-s.time)
		danger_clock.text="%.1f초"%(ceilf(remaining*10.-.000001)*.1)
		danger_bar.size.x=(danger.size.x-18.)*clampf(remaining/alerts.total,0.,1.)
		var glance=strip.glance
		var clear=alerts.pattern in RoundBar.Tactics.AREA and glance.safe and glance.line!=""
		if clear and danger.style!="jade":
			danger.restyle("jade",{"trim":Color("6ae2c4"),"corner":-8.})
			danger_icon.texture=A.icon("check")
			danger_icon.modulate=A.MINT
		elif not clear and danger.style!="danger":
			danger.restyle("danger",{"corner":-8.,"high":Color("873046"),"low":Color("40172d")})
			danger_icon.texture=A.icon("boss")
			danger_icon.modulate=Color.WHITE
		danger_bar.color=A.MINT if clear else ROSE if remaining<=1. else GOLD
		var title_=alerts.text.get_slice(" · ",0)
		if alerts.pattern=="seal" and not " · " in alerts.text:title_="가로줄 기절"
		var short_call=CALLS.get(alerts.pattern,alerts.text)
		if clear:short_call="모두 안전  ·  이대로 유지" if not glance.protected else "현재 보호 중  ·  무효"
		elif not strip_hotspot.visible and alerts.pattern in RoundBar.Tactics.AREA and glance.line:
			short_call=glance.line
		if danger_title.text!=title_ or short_call!=threat_text.text:
			danger_title.text=title_
			var head_px=16
			while head_px>11 and A.measure(title_,head_px,850)>danger_title.size.x-2:head_px-=1
			danger_title.add_theme_font_size_override("font_size",head_px)
			threat_text.text=short_call
			var px=16 if wide else 15
			while px>11 and A.measure(threat_text.text,px,650)>threat_text.size.x:px-=1
			threat_text.add_theme_font_size_override("font_size",px)
		if not danger.get_meta("shown",false):
			danger.set_meta("shown",true)
			pulse_in(danger,0.,Vector2(-9,0),.10)
	elif danger.get_meta("shown",false):
		danger.set_meta("shown",false)
	var slot=0
	for id in s.deck+["stiff"]:
		var wait=b.active_skill(id) if id!="stiff" else ({"remaining":b.move_wait(),"total":s.oathMods.moveCooldown} if b.move_wait()>0 else null)
		if not wait:continue
		var stack=buffs[slot]
		var n=stack.base.size.x
		stack.base.position.x=area.end.x-10.-n-slot*(n+6)
		stack.base.position.y=area.position.y+7.
		stack.base.visible=true
		if stack.key!=id:
			stack.face.texture=A.thumb(id) if id!="stiff" else A.icon("swap")
			stack.key=id
		stack.count.text=str(ceili(wait.remaining))
		stack.count.add_theme_color_override("font_color",ROSE if wait.remaining<2. else GOLD)
		stack.bar.value=100.*wait.remaining/maxf(wait.total,.001)
		slot+=1
	for i in range(slot,buffs.size()):buffs[i].base.visible=false

func inspect():
	if not strip:return
	var u=s.board[selected] if selected>=0 else null
	if not u:
		field.selected=-1
		selected=-1
		strip_hotspot.visible=true
		if is_instance_valid(drawer):drawer.hide()
		last_unit.clear()
		return
	var h=B.unit_hero(u)
	var id=u.hero
	var caster=b.best_unit(id)
	var detail_stat=b.combat_stats(u,selected,true)
	var tr=b.personal_trait(u,selected)
	var flame=id=="flame_sage"
	var bonus=tr.get("label","")
	if flame:
		bonus="경로 화염장  ·  초당 %.1f  ·  반경 %.1f"%[detail_stat.damage*tr.zoneDamageMultiplier*.44,detail_stat.radius]
	elif id=="lightning_sage":
		bonus="%d연결  ·  공격력 +%d%%  ·  체인 %d%%"%[tr.size,roundi(100.*(tr.damageMultiplier-1.)),roundi(tr.chainRatio*100.)]
	var active=tr.get("active",false)
	var who=caster.rank if caster else 0
	var me=caster and caster.uid==u.uid
	var charge=b.charging(u)
	var power=("%.1f"%(detail_stat.damage*tr.zoneDamageMultiplier)) if flame else fmt(detail_stat.damage)
	var speed_="%.2f초"%detail_stat.interval
	var tx=skill_price(id)
	var ready=s.gauge>=b.skill_cost(id) and s.gold>=h.skill.get("goldCost",0) and not b.cast_lock(id)
	var sig=[u.uid,u.rank,b.unit_form(u),charge,me,who,h.name,u.priority,power,speed_,s.upgrades[id],active,bonus,tx,ready]
	if sig==last_unit:return
	var different=last_unit.is_empty() or last_unit[0]!=u.uid
	last_unit=sig
	if is_instance_valid(drawer):
		drawer.hide()
		drawer.queue_free()
	strip_hotspot.visible=false
	drawer=plate(self,orders,"plate",{"corner":-9.,"trim":Color(h.color),"inlay":3.})
	var w=drawer.size.x
	var hh=drawer.size.y
	var head=clampf(hh*.55,62.,84.)
	var n=head-9
	var rect=Rect2(9,6,n,n)
	var form=b.unit_form(u)
	if form and form!=id:art(drawer,A.figure(form),rect)
	else:image(drawer,A.thumb(id),rect)
	var x=rect.end.x+8
	var name_=h.name if form!="trauma" else "트라우마"
	txt(drawer,name_,Rect2(x,4,w-x-141,22),18,CREAM,840,LEFT)
	icon(drawer,"star",w-137,15,15,GOLD)
	txt(drawer,u.rank,Rect2(w-128,5,24,21),16,GOLD,810,LEFT)
	var result=("장판 " if flame else "공격력 ")+power+"   ·   "+speed_
	if s.upgrades[id]>0:result+="   ·   훈련 %d"%s.upgrades[id]
	txt(drawer,result,Rect2(x,4+head*.31,w-x-108,20),14,WHITE,640,LEFT)
	txt(drawer,bonus if bonus else h.role,Rect2(x,4+head*.61,w-x-109,20),14,AQUA if active else MUTE,590,LEFT)
	icbtn(drawer,Rect2(w-102,4,44,44),"unit_info","info",detail,"float",21,SKY)
	icbtn(drawer,Rect2(w-52,4,44,44),"deselect","close",pick.bind(-1),"float",18)
	var y=head+3.
	var remain=hh-y-6
	var cost_w=clampf(w*.263,93.,127.)
	var skill_w=w-cost_w*2.-27.
	var entry=click(drawer,Rect2(8,y,skill_w,remain),"skill_info",detail.bind(true),"active" if ready else "button")
	var sn=B.F.RUMI_DREAM.name if b.rumi_dream(caster) else b.skill_name(id)
	txt(entry,sn,Rect2(5,remain*.23-10,skill_w-10,22),15,CREAM,765)
	var indicator="전체 우화" if id=="miracle_larva" else "직접 시전" if me else "%d성 시전"%who if who else "대기"
	txt(entry,tx+"   ·   "+indicator,Rect2(4,remain*.70-9,skill_w-8,18),13,GOLD if ready else SKY,680)
	icon(entry,"star",16,remain*.70,12,SKY)
	var target="경로 위" if flame else AIM.get(u.priority,"무작위")
	var targeted=B.targeting_locked(id)
	var a=click(drawer,Rect2(14+skill_w,y,cost_w,remain),"target",null if targeted else switch_target,"dark" if targeted else "button")
	icon(a,"target",18,remain*.5,18,MUTE if targeted else WHITE)
	txt(a,target,Rect2(27,0,cost_w-34,remain),16,MUTE if targeted else WHITE,670)
	var price=roundi(6.*pow(1.7,u.rank-1))
	btn(drawer,Rect2(w-8-cost_w,y,cost_w,remain),"sell","차지 중" if charge else "회수 +%dG"%price,null if charge else refund,"off" if charge else "dark",15,"",MUTE if charge else GOLD)
	if different and not placing and not inspect_due:pulse_in(drawer,0.,Vector2(0,3),.08)

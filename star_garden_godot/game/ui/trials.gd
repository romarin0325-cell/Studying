extends "res://ui/page.gd"
const Air=preload("res://ui/ambience.gd")
const B=P.Battle
var stage
var mode
var tier
var opened
var period
var total
var round_
var event_mode
var dye
var summary
var wrap
var bw
var y=0.
var bottom
var met
var anchor
var doors={}
var team_ready=false

func build():
	stage=get_parent()
	mode=page_id
	position=Vector2.ZERO
	mouse_filter=MOUSE_FILTER_IGNORE
	event_mode=mode in ["oath","twin"]
	var x=stage.space.position.x
	var top=stage.start_y+3.
	var w=stage.space.size.x
	var h=stage.space.end.y-top
	dye={"oath":GOLD,"twin":LILAC,"monthly":SKY,"weekly":AQUA}[mode]
	total=B.last_wave(mode)
	met=P.met_bosses(p)
	opened=p.cleared>=P.C.TIERS.easy.unlock
	tier=stage.tier
	if tier not in P.C.TIER_IDS or p.cleared<P.C.TIERS[tier].unlock:
		tier="easy"
		stage.tier=tier
		app.session.tier=tier
	period=P.period("event" if event_mode else "rush" if mode=="monthly" else "draft",now)
	stage.event_boundary=mini(stage.event_boundary,period.end)
	summary=P.weekly_state(p,now) if mode=="weekly" else P.twin_state(p,now) if mode=="twin" else P.oath_state(p,now) if mode=="oath" else P.current_record(p,now)
	var footer=79 if event_mode else 69
	if wide:
		var span=clampf(w*.47,507.,661.)
		var left=w-span-19.
		panel_art(Rect2(x,top,left,h))
		var right=Rect2(x+left+19,top,span,h)
		plate(self,right,"panel")
		bottom=Rect2(right.position.x+20,right.end.y-footer-10,span-40,footer)
		wrap=scroll(self,Rect2(right.position.x+20,top+15,span-40,h-footer-30),"trials_"+mode)
		bw=span-40
		y=6
	else:
		var rect=Rect2(x,top,w,h-footer)
		wrap=scroll(self,rect,"trials_"+mode)
		bw=w
		var high=clampf(h*.31,138.,209.)
		panel_art(Rect2(0,0,bw,high))
		y=high+12
		bottom=Rect2(x,top+h-footer+3,bw,footer)
	if wide:section("도전 난이도")
	tier_bar()
	match mode:
		"weekly":meteor()
		"monthly":full_moon()
		"oath":contract()
		"twin":duet()
	extent(wrap,y+8)
	action()

func panel_art(rect):
	var w=rect.size.x
	var h=rect.size.y
	var root=self if wide else wrap
	var base=plate(root,rect,"panel",{"high":Color("162847"),"low":Color("071627"),"trim":dye,"inlay":0.,"corner":-9.})
	base.set_meta("action","challenge_art")
	Day.mark(base,false)
	var key="event-oath" if mode in ["oath","monthly"] else "event-twin"
	var zone=Rect2(6,6,w-12,h-12)
	cover(base,key,zone,Vector2(.81,.5))
	gradient(base,zone,[Color("071628f2"),Color("09204012")],true)
	gradient(base,zone,[Color("051a307a"),Color("07152e02"),Color("061729db")],false,[.0,.38,1.])
	if wide:
		var img=layer(base,zone,true)
		if not reduced and not app.low:Air.dust(img,Rect2(Vector2.ZERO,zone.size),58,mode=="oath")
		Air.stars(img,Rect2(Vector2.ZERO,zone.size),38,reduced)
	var pad=29. if wide else 16.
	var cy=46 if wide else 30
	var hours=(period.end-period.start)/P.HOUR
	var window="%d시간마다 %s"%[hours,"교대" if event_mode else "초기화"]
	tag(base,Rect2(pad,cy-13,134,26),window,dye,14)
	var stamp=plate(base,Rect2(w-197,cy-14,133,28),"tag",{"high":Color("0c233eea"),"low":Color("081933ed"),"trim":Color(dye,.65),"corner":14.})
	var text=txt(stamp,duration(period.end-now)+" 남음",Rect2(2,0,129,28),16,CREAM,750,MID,"body",1)
	stage.clock_nodes.append([text,period.end," 남음"])
	icbtn(base,Rect2(w-57,cy-22,44,44),"rules","info",show_sheet.bind("rules",{"mode":mode,"tier":tier}),"float",22,CREAM)
	var desc={"weekly":"두 후보 중 한 명씩 뽑아 %d웨이브를 돌파하세요."%total,"monthly":"보스 %d연전   ·   코어에 닿으면 종료"%total,
		"oath":"서약을 고르고 %d웨이브를 지켜 점수를 남기세요."%total,"twin":"은빛과 금빛 두 길을 서로 다른 두 부대로 지키세요."}[mode]
	var left_h=147 if wide else 81
	var title_y=h-left_h-(26 if not wide else 59)
	txt(base,mode_name(mode),Rect2(pad,title_y,w-2*pad,61 if wide else 42),39 if wide else 28,CREAM,740,LEFT,"title",3)
	var sub_y=title_y+(73 if wide else 44)
	txt(base,desc,Rect2(pad,sub_y,w-2*pad,29),19 if wide else 16,A.ICE,600,LEFT,"body",2)
	if wide:
		var marker="시즌  %d"%P.season(now).index if event_mode else "도전 횟수 무제한" if mode=="monthly" else "회차당 %d번 입장"%P.E.WEEKLY_ENTRIES
		tag(base,Rect2(pad,h-70,161,31),marker,dye,16)
		if mode in ["monthly","weekly"]:
			var bosses=6 if mode=="weekly" else 9
			var n=clampf(minf(w*.33,h*.32),116.,258.)
			var id=B.monthly_boss(1,met) if mode=="monthly" else B.weekly_boss(P.weekly_stage(p,now)-1,3,met)
			var pt=Vector2(w*.68,h*.415)
			haze(base,pt.x,pt.y,n*1.71,n*1.82,Color(dye,.46))
			var enemy=image(base,A.boss(id),A.center(pt,n*1.42))
			pulse_in(enemy,.08,Vector2(15,12),.30)

func section(text,right=""):
	txt(wrap,text,Rect2(4,y,bw*.65,31),19,CREAM,740,LEFT,"body",1)
	if right:txt(wrap,right,Rect2(bw*.53,y,bw*.46,31),16,dye,680,RIGHT,"body",1)
	y+=38

func tier_bar():
	var step=(bw+7.)/3.
	var height=72 if wide else 61.
	for i in 3:
		var k=P.C.TIER_IDS[i]
		var spec=P.C.TIERS[k]
		var live=p.cleared>=spec.unlock
		var active=tier==k
		var w=step-7.
		var badge_=click(wrap,Rect2(step*i,y,w,height),"tier_"+k,choose.bind(k),"active" if active and live else "plate" if live else "dark")
		txt(badge_,spec.name,Rect2(4,5,w-8,height*.45),20 if wide else 17,GOLD if active else CREAM if live else MUTE,740)
		var line_="기본 %d점"%P.E.OATH_TIER_BASE[k] if mode=="oath" else "보상 ×%s"%str(spec.reward).trim_suffix(".0")
		if not live:
			icon(badge_,"lock",w*.5-34,height*.73,15,MUTE)
			line_="   %d 클리어"%spec.unlock
		txt(badge_,line_,Rect2(4,height*.529,w-8,height*.38),15 if wide else 14,dye if live else MUTE,610)
	y+=height+14

func choose(k):
	if p.cleared<P.C.TIERS[k].unlock:
		note("스테이지 %d 클리어 후 열려요."%P.C.TIERS[k].unlock)
		return
	app.session.tier=k
	app.refresh(stage)

func route(ids):
	var step=bw/ids.size()
	var n=minf(step-6,77. if wide else 63.)
	var r=plate(wrap,Rect2(0,y,bw,n+47),"dark")
	for i in ids.size():
		var cx=(i+.5)*step
		var key=ids[i]
		var point=Vector2(cx,n*.5+6)
		image(r,A.boss(key),A.center(point,n))
		var w=" %d "%(3*(i+1))
		tag(r,Rect2(cx-step*.42,n*.71,25,18),w,dye,12,true)
		var name_=P.C.BOSSES[key].name.replace("저주받은 ","저주 ")
		txt(r,name_,Rect2(cx-step*.5+1,n+13,step-2,24),14,CREAM,640)
	y+=n+62

func meteor():
	var ids=[]
	for i in total/3:ids.append(B.weekly_boss(P.weekly_stage(p,now)-1,(i+1)*3,met))
	section("보스 등장 순서","남은 입장  %d / %d"%[summary.left,P.E.WEEKLY_ENTRIES])
	route(ids)
	var running=p.active and p.active.mode=="weekly"
	var paid=summary.best.reward if summary.best else 0
	var full=P.weekly_reward(p.active.tier if running else tier,total,true)
	stats(summary.best,paid,full,"이번 회차 최고",0)
	if wide:explain("보유하지 않은 동료도 고를 수 있습니다. 기록이 오르면 그만큼의 꿈의결정을 더 받아요.")

func full_moon():
	var paid=P.monthly_paid(p,now)
	var due=P.monthly_due(p,now)
	section("만월의 기록","무제한 입장")
	stats(summary,paid,P.monthly_reward({"round":total,"tier":tier}),"이번 만월 최고",due)
	if summary:
		var line_="기록 당시 편성   ·   "+P.calendar(summary.at).day
		section(line_)
		five(wrap,Rect2(0,y,bw,76),summary.deck,null,"history_",true)
		y+=86
	if p.monthlyLifetime:
		var all=p.monthlyLifetime
		explain("역대 최고   %s   ·   %d보스   ·   %s 피해"%[P.C.TIERS[all.get("tier","easy")].name,all.round,fmt(all.damage)])
	else:explain("제한 시간은 없어요. 보스가 코어에 닿을 때까지 쓰러뜨린 수와 총 피해를 기록해요.")

func explain(value):
	var desc=para(wrap,value,10,y,bw-20,16,CREAM,555,LEFT,4)
	desc.add_theme_constant_override("shadow_outline_size",2)
	desc.add_theme_color_override("font_shadow_color",Color("0a1a31"))
	y+=desc.size.y+11

func stats(record,paid,full,label,due=0):
	var box=plate(wrap,Rect2(0,y,bw,94),"plate")
	var name_=label+("   ·   "+P.C.TIERS[record.get("tier","easy")].name if record else "")
	txt(box,name_,Rect2(15,12,bw*.53-15,27),16,MUTE,665,LEFT)
	txt(box,"%d / %d"%[record.round,total] if record else "기록 없음",Rect2(15,41,bw*.48,38),23,CREAM,815,LEFT)
	if due:
		btn(box,Rect2(bw*.54,20,bw*.46-12,53),"claim_month","%s 받기"%fmt(due),claim,"gold",17,"dream")
	else:
		var more="받음   ·   완주 시 +%s"%fmt(full-paid) if paid and paid<full else "받은 보상" if paid else "완주 보상"
		txt(box,more,Rect2(bw*.48,13,bw*.52-15,26),15,MUTE,610,RIGHT)
		var amount="수령 완료" if paid==P.SAFE_INT else fmt(paid if paid else full)
		icon(box,"dream",bw-30-A.measure(amount,21,770),60,26)
		txt(box,amount,Rect2(bw*.54,43,bw*.46-16,34),21,GOLD,770,RIGHT)
	y+=108

func claim():
	if p.active:
		show_sheet("active")
		return
	if summary:
		var r=act("claimMonthly",{"token":summary.token})
		if r.ok:
			note(r.message)
			app.refresh(stage)

func next_reward(score,paid,goal,unit):
	var bands=P.E.OATH_BANDS if mode=="oath" else P.E.TWIN_BANDS
	var n=bands.size()
	var height=83 if wide else 68
	var rect=plate(wrap,Rect2(0,y,bw,height),"dark")
	var max_=bands.back().get("score",bands.back().get("total"))
	var length=bw-48
	var step=length/(n-1)
	var last=0
	var next_target="모두 받음"
	var next_gain=0
	var cy=height*.63
	for j in n:
		var row=bands[j]
		var at=row.get("score",row.get("total"))
		var local=Vector2(24+j*step,cy)
		var reached=at<=score
		var highlight=at<=goal or reached
		var c=AQUA if j<paid else GOLD if highlight else MUTE
		if j<n-1:
			block(rect,Rect2(local.x+9,cy-1,step-18,2),Color(c,.54))
		if j==paid:
			next_gain=row.reward if mode=="oath" else P.twin_band_reward(tier,j)
			next_target="%d%s  달성 시   +%s"%[at,unit,fmt(next_gain)]
		if highlight:haze(rect,local.x,local.y,38,38,Color(c,.41))
		icon(rect,"check" if j<paid else "star",local.x,cy,17,c)
		txt(rect,str(at),Rect2(local.x-18,cy+5,36,17),12,c,720)
		last=at
	txt(rect,"보상 구간",Rect2(13,5,bw*.4,22),15,WHITE,680,LEFT)
	txt(rect,next_target,Rect2(bw*.33,5,bw*.67-13,22),15,GOLD,680,RIGHT)
	y+=height+9.

func contract():
	var st=summary
	var best=st.best.score if st.best else 0
	var ids=P.event_lineup(mode,P.season(now).index,met)
	section("시즌 보스","%d웨이브"%total)
	route(ids)
	var target=P.oath_score(tier,app.session.get("oaths",[]))
	next_reward(best,st.paid,target,"점")
	var note_="%d점   ·   %s   ·   서약 %d개"%[best,P.C.TIERS[st.best.tier].name,st.best.oaths.size()] if st.best else "기록 없음"
	section("시즌 최고",note_)

func duet():
	var teams=summary.party
	team_ready=P.twin_party_problem(p,teams).is_empty()
	var history=summary.records[tier]
	var best=summary.best[tier]
	var credit=P.twin_credit(summary.best,tier)
	var from=""
	for higher in P.C.TIER_IDS.slice(P.C.TIER_IDS.find(tier)+1):
		var extra=summary.best[higher]
		if extra and extra.total==credit and (not best or best.total<credit):
			from="   ·   "+P.C.TIERS[higher].name
			break
	var sum_=0
	var gap=7.
	var w=(bw-gap)*.5
	var h=221 if wide else 207.
	for i in 2:
		var side=P.E.TWIN_SIDES[i]
		var other=P.E.TWIN_SIDES[1-i]
		var party=teams[side]
		var clash=P.twin_overlap(p,now,tier,side)
		var rec=history[side]
		sum_+=rec.round if rec else 0
		var col=SKY if i==0 else GOLD
		var box=plate(wrap,Rect2(i*(w+gap),y,w,h),"plate",{"trim":Color(col,.82),"corner":-11.})
		icon(box,"moon" if i==0 else "sun",23,23,29)
		txt(box,P.E.TWIN_SIDE[side].name,Rect2(43,8,w-53,29),19,col,770,LEFT,"title")
		var bosses=P.event_lineup(mode,P.season(now).index,met,side)
		var label=[]
		for key in bosses:label.append(P.C.BOSSES[key].name)
		txt(box,"  ·  ".join(label),Rect2(8,43,w-16,22),14,WHITE,620)
		var top=68
		if party.deck:
			var step=(w-19.)/5
			var locks=P.twin_locks(p,now,tier,side)
			for j in party.deck.size():
				var id=party.deck[j]
				var badge_=portrait(box,id,10+step*(j+.5),top+step*.5,step-2)
				if clash and id in locks.heroes:icon(badge_,"lock",step*.5,step*.62,21,ROSE)
		else:
			btn(box,Rect2(10,top,w-20,45),"fill_"+side,"편성 전",prepare.bind(""),"dark",15,"plus")
		var goal=h-84.
		var text="입장 시 "+P.E.TWIN_SIDE[other].short+" 기록 비움" if clash else "%s / %d 웨이브"%[str(rec.round) if rec else "—",total]
		txt(box,text,Rect2(6,goal,w-12,27),15,ROSE if clash else col,750)
		var enter=team_ready and opened and not p.active
		btn(box,Rect2(10,h-54,w-20,44),"enter_"+side,"입장",prepare.bind(side) if enter else null,"teal" if enter and not i else "gold" if enter else "off",17,"play",null if enter else MUTE)
	y+=h+10
	next_reward(credit,summary.paid[tier],sum_,"")
	section("지금 합계   %d / %d"%[sum_,total*2],"시즌 최고  %d"%credit+from)

func action():
	var labels={"weekly":P.C.TIERS[tier].name+" 드래프트 시작","monthly":P.C.TIERS[tier].name+" 도전","oath":"서약 고르기","twin":"편성 바꾸기" if team_ready else "두 편성 짜기"}
	var label=labels[mode]
	var enabled=true
	if p.active:label="진행 중인 원정 이어하기"
	elif not opened:
		label="스테이지 %d 클리어 후 개방"%P.C.TIERS.easy.unlock
		enabled=false
	elif mode=="weekly" and summary.left<1:
		label="다음 회차에 열려요"
		enabled=false
	var box=Rect2(bottom.position+Vector2(0,5),Vector2(bottom.size.x,bottom.size.y-(28 if event_mode else 13)))
	btn(self,box,"prepare_mode",label,prepare.bind("") if enabled else null,"gold" if enabled else "off",19,"play" if enabled else "lock").disabled=not enabled
	if event_mode:
		var name_="쌍성 원정" if mode=="oath" else "별빛 서약"
		txt(self,"다음 이벤트   ·   "+name_,Rect2(bottom.position.x,box.end.y+2,bottom.size.x,18),14,CREAM,630,MID,"body",1)

func prepare(side):
	if p.active:
		show_sheet("active")
		return
	if now>=period.end:
		app.refresh(stage)
		app.toast("도전 회차가 바뀌었어요. 다시 확인해 주세요.")
		return
	var args={"mode":mode,"tier":tier,"side":side}
	if mode=="twin":show_sheet("twin_prepare" if side else "twin_party",args)
	elif mode=="oath":show_sheet("oath_prepare",args)
	else:show_sheet("prepare",args)


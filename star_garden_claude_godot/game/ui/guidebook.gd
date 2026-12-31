extends "res://ui/sheet.gd"
const Air=preload("res://ui/ambience.gd")
var end_at=0
var counter
var mode=""
var tier="easy"
var record

func build():
	mode=vm.get("mode","")
	tier=vm.get("tier",app.session.get("tier","easy"))
	match page_id:
		"rules":rules()
		"part":part()
		"glossary":glossary()
		"records":records()

func second():
	if end_at>0 and is_visible_in_tree():
		if end_at<=now:
			if mode in ["oath","twin"]:vm.mode=P.active_event(now,p.eventFlip)
			refresh()
		else:counter.text=duration(end_at-now)+" 남음"

func timer(kind):
	end_at=P.period(kind,now).end
	counter=txt(body,duration(end_at-now)+" 남음",Rect2(bw*.45,y,bw*.55,35),17,GOLD,700,RIGHT)
	icon(body,"time",14,y+18,22,SKY)
	txt(body,"이번 "+("이벤트" if kind=="event" else "드래프트" if kind=="draft" else "만월"),Rect2(32,y,bw*.42,35),17,SKY,670,LEFT)
	y+=48

func bullet(title,value):
	var label=txt(body,title,Rect2(22,y,bw-27,27),17,CREAM,735,LEFT)
	glint(body,7,y+13,14,GOLD)
	y+=32
	var desc=para(body,value,23,y,bw-29,16,WHITE,490,LEFT,4)
	y+=desc.size.y+18

func rules():
	var name_=mode_name(mode)
	var tier_info=P.C.TIERS[tier]
	frame(name_,"도전 규칙",594,846,{"icon":"help"})
	timer("draft" if mode=="weekly" else "rush" if mode=="monthly" else "event")
	match mode:
		"weekly":
			bullet("입장과 동료","%s %d회 도전할 수 있습니다. 두 후보 중 한 명씩 다섯 번 선택하며, 보유하지 않은 동료도 등장합니다. 중단해도 같은 입장으로 이어서 진행할 수 있습니다."%[P.rotation("draft"),P.E.WEEKLY_ENTRIES])
			bullet("집중 전술과 별빛 전술","집중 전술은 공격력 5%, 별빛 전술은 시작 별빛 4를 더합니다. 다섯 번의 선택에 따라 효과가 누적됩니다.")
			bullet("보스와 웨이브","3웨이브마다 보스가 나옵니다. 지금까지 메인에서 만난 보스 %d종 중에서 정해집니다. 코어 생명력이 0이 되면 종료되며, 통과한 웨이브를 기록합니다."%P.met_bosses(p))
			bullet("기록 보상","회차 최고 기록의 보상을 즉시 지급합니다. 기록을 갱신하면 늘어난 만큼 더 지급합니다. %s 완주 보상은 꿈의결정 %s개입니다."%[tier_info.name,fmt(P.weekly_reward(tier,P.C.CHALLENGE_WAVES,true))])
		"monthly":
			bullet("만월의 보스","보스를 연달아 상대합니다. 제한 시간은 없으며, 코어가 피해를 입으면 종료됩니다.")
			bullet("최고 기록","이번 만월 기록은 보상이 큰 순서로 결정됩니다. 보상이 같거나 역대 최고 기록을 비교할 때는 난이도, 격파한 보스 수, 총 피해 순서로 비교합니다.")
			bullet("기록 보상","%s 완주 보상은 꿈의결정 %s개입니다. 기록을 갱신하면 늘어난 만큼 더 지급하며, %s 이번 만월 기록이 초기화됩니다."%[tier_info.name,fmt(P.monthly_reward({"tier":tier,"round":P.C.CHALLENGE_WAVES})),P.rotation("rush")])
			moon_record()
		"oath":
			bullet("서약 조합","편성·운영·배치·압박 서약을 자유롭게 조합할 수 있습니다. 함께 선택할 수 없는 서약은 교체됩니다. 총 %d웨이브이며 3웨이브마다 보스가 등장합니다."%P.E.OATH_WAVES)
			var base=P.E.OATH_TIER_BASE
			bullet("완주 점수","완주한 기록만 인정됩니다. 기본 점수는 쉬움 %d점, 어려움 %d점, 심연 %d점이며 선택한 서약의 점수를 더합니다."%[base.easy,base.hard,base.abyss])
			bullet("구간 보상","시즌 최고 기록이 보상 구간에 도달하면 즉시 지급됩니다. 다음 별빛 서약이 열리면 시즌 기록이 새로 시작되며, 역대 최고 기록은 유지됩니다.")
			bands()
		"twin":
			bullet("두 별길","두 별길에 서로 다른 동료와 유물을 편성합니다. 각 별길은 %d웨이브이며 3웨이브마다 보스가 등장합니다. 적의 능력치는 난이도별 메인 구간을 따릅니다."%P.E.TWIN_WAVES)
			bullet("기록 교체","두 별길의 최근 기록을 합산합니다. 반대쪽 기록과 겹치는 동료나 유물로 도전하면 반대쪽 기록이 초기화됩니다. 시즌 최고 합계와 받은 보상은 유지됩니다.")
			bullet("구간 보상","난이도별로 구간마다 한 번씩 지급됩니다. 높은 난이도의 기록은 낮은 난이도에도 인정됩니다. 다음 쌍성 원정이 열리면 시즌 기록이 새로 시작됩니다.")
			bands()
	divider()
	prose("어려움은 스테이지 %d, 심연은 스테이지 %d 클리어 시 해금됩니다."%[P.C.TIERS.hard.unlock,P.C.TIERS.abyss.unlock],MUTE,15)
	primary()
	end()

func bands():
	var list_=P.E.OATH_BANDS if mode=="oath" else P.E.TWIN_BANDS
	section("구간별 꿈의결정","시즌" if mode=="oath" else P.C.TIERS[tier].name)
	var w=(bw-7)*.5
	for i in list_.size():
		var b=plate(body,Rect2((i%2)*(w+7),y+i/2*51,w,45),"dark")
		var text=str(list_[i].score)+"점" if mode=="oath" else str(list_[i].total)+"웨이브"
		txt(b,text,Rect2(11,0,w*.51-9,45),16,CREAM,650,LEFT)
		icon(b,"dream",w*.59,22,19)
		txt(b,fmt(list_[i].reward if mode=="oath" else P.twin_band_reward(tier,i)),Rect2(w*.65,0,w*.35-11,45),16,SKY,710,RIGHT)
	y+=ceili(list_.size()*.5)*51.

func part():
	var data=P.C.PARTS[vm.get("part",2)-1]
	frame(data.name,"제%d부"%data.id,594,699,{"icon":"sun"})
	var area=layer(body,Rect2(0,y,bw,bw*.58),true)
	cutout(area,"map-3",Rect2(Vector2.ZERO,area.size),0.,9.,Vector2(.5,.4),{"dusk":0. if bright else 1.})
	var strip=plate(area,Rect2(-20,area.size.y-52,minf(bw*.72,250.),36),"royal",{"lean":12.,"corner":0.,"drop":Color.TRANSPARENT})
	txt(strip,"스테이지 %d – %d"%[data.first,data.last],Rect2(36,0,200,36),19,CREAM,850,LEFT,"title")
	y+=area.size.y+22.
	prose("새로운 동료와 새벽 온실이 해금됩니다.",WHITE,18)
	space()
	var remain=data.first-1-p.cleared
	section("다음 별길까지","%d개 남음"%maxi(0,remain))
	meter(body,Rect2(0,y,bw,9),minf(1.,float(p.cleared)/(data.first-1)),GOLD)
	y+=23
	prose("스테이지 %d 클리어 시 해금됩니다."%(data.first-1))
	primary()
	end()

func glossary():
	var title=vm.get("title","상태 효과")
	frame(title,"전투 안내",562,829,{"icon":"aura"})
	if vm.get("text"):
		var line_=rich(body,vm.text,6,y,bw-12,18,CREAM,680)
		y+=line_.size.y+8
		divider()
		section("상태 효과")
	var entries=P.glossary.STATUS.duplicate()
	var focus=vm.get("focus","")
	var prompt=vm.get("text","")
	entries.sort_custom(func(a,b):
		var x=2 if a.id==focus else 1 if prompt.contains(a.name) else 0
		var z=2 if b.id==focus else 1 if prompt.contains(b.name) else 0
		return x>z)
	for item in entries:
		var on=item.id==focus or prompt.contains(item.name)
		var row=plate(body,Rect2(0,y,bw,89),"velvet" if on else "plate")
		var c=ROSE if item.side=="적" else AQUA
		var chip=maxf(46.,A.measure(item.side,14,800)+18.)
		tag(row,Rect2(13,12,chip,25),item.side,c,14,true)
		txt(row,item.name,Rect2(chip+25.,8,bw-chip-41.,31),18,CREAM,740,LEFT)
		var desc=para(row,item.text,14,46,bw-28,16,WHITE,645)
		var bottom=desc.position.y+desc.size.y
		if item.rule:
			var detail=para(row,item.rule,14,bottom+5,bw-28,15,MUTE,490)
			bottom=detail.position.y+detail.size.y
		row.size.y=bottom+14
		y+=row.size.y+8
	primary("돌아가기")
	end()

func moon_record():
	record=P.current_record(p,now)
	var due=P.monthly_due(p,now)
	var paid=P.monthly_paid(p,now)
	var all=p.monthlyLifetime
	section("이번 만월 최고",P.C.TIERS[record.get("tier","easy")].name if record else "")
	var label="%d / %d 보스 격파"%[record.round,P.C.CHALLENGE_WAVES] if record else "기록이 없습니다."
	var box=plate(body,Rect2(0,y,bw,90),"velvet")
	icon(box,"moon",45,46,58)
	txt(box,label,Rect2(86,12,bw-97,33),22,CREAM,750,LEFT)
	var paid_text="수령 완료" if paid>=P.SAFE_INT else "수령한 꿈의결정  "+fmt(paid)
	txt(box,paid_text,Rect2(87,50,bw-98,24),15,GOLD,640,LEFT)
	y+=102
	if record:
		var key="피해 기록 없음" if record.token.begins_with("legacy-") else "총 피해  "+fmt(record.damage)
		prose("%s   ·   %s 편성"%[key,P.calendar(record.at).day],MUTE,15)
		five(body,Rect2(0,y,bw,82),record.deck,null,"best_",true)
		y+=95
	if due>0:row_button("claim_month","남은 꿈의결정 %s 받기"%fmt(due),claim,"gold","dream")
	if all:
		prose("역대 최고   ·   %s %d보스   ·   피해 %s"%[P.C.TIERS[all.get("tier","easy")].name,all.round,fmt(all.damage)],CREAM,16)
		prose(P.calendar(all.at).day,MUTE,15)

func claim():
	if p.active:show_sheet("active")
	elif record:
		var r=act("claimMonthly",{"token":record.token})
		if r.ok:
			refresh()
			app.refresh(app.base)
			note(r.message)

func records():
	frame("모험 기록","최근 결과",602,866,{"icon":"history"})
	if app.last_result and p.results and app.last_result.at==p.results[0].at:
		row_button("review","마지막 전투 상세 보기",show_sheet.bind("result",{"result":app.last_result,"review":true}),"royal","award")
	for part_info in P.C.PARTS:
		var final_stage=part_info.last
		if p.cleared<final_stage:continue
		var last=app.last_result
		var is_last=last and last.mode=="main" and last.stage==final_stage and last.won and p.results and last.at==p.results[0].at
		var context={"stage":final_stage,"result":last if is_last else {}}
		var team_name="직전 전투" if is_last else "현재 편성"
		row_button("photo_%d"%final_stage,part_info.name+" 기념사진   ·   "+team_name,show_sheet.bind("postcard",context),"plate","eye")
	timer("rush")
	moon_record()
	divider()
	section("최근 전투","최대 30회")
	if not p.results:prose("전투 기록이 없습니다.")
	for i in p.results.size():
		var t=p.results[i]
		var label="스테이지 %02d"%t.stage if t.mode=="main" else mode_name(t.mode,t.get("side",""))+"   ·   "+P.C.TIERS[t.get("tier","easy")].name
		var result_text="퍼펙트" if t.get("perfect") else "클리어" if t.won and t.mode=="main" else "완주" if t.won else "%d웨이브"%t.round
		var c=GOLD if t.won else MUTE
		var box=plate(body,Rect2(0,y,bw,68),"plate")
		icon(box,"crown" if t.get("perfect") else "award" if t.won else "adventure",31,34,41)
		txt(box,label,Rect2(62,8,bw-172,27),18,WHITE,730,LEFT)
		txt(box,P.calendar(t.at).day+"   ·   "+result_text,Rect2(62,34,bw-155,24),15,c,590,LEFT)
		icon(box,"dream",bw-83,34,24)
		txt(box,"+"+fmt(t.reward),Rect2(bw-72,12,58,44),16,SKY,730,RIGHT)
		y+=77
	primary()
	end()

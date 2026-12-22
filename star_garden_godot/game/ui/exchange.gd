extends "res://ui/sheet.gd"
const Seal=preload("res://ui/progress_seal.gd")
var banner
var relic
var moment
var until
var guardian
var clock_label
var opened=false
var special_ids=[]
var table
var coverage
var label
var n
var cap
var chosen
var available
var tiers
var target=""
var pool=[]
var spotlight=false

func build():
	banner=vm.get("banner","normal")
	relic=banner=="relic"
	guardian=banner=="season"
	moment=P.calendar(now)
	until=moment.periods.guardian.end if guardian else moment.periods.pickup.end
	opened=P.late_open(P.unlock_stage(p))
	special_ids=P.C.LATE_COMPANIONS.filter(func(id):return not id in P.hidden)
	table=P.R if relic else P.H
	match page_id:
		"history":history()
		"pity":pity()
		"rates":rates()
		"late":late()

func second():
	if clock_label and app.top()==self:
		if now>=until:
			vm.erase("chosen")
			refresh()
			if app.base.page_id=="summon":app.refresh(app.base)
			note("소환 대상이 교대했어요.")
		else:clock_label.text=duration(until-now)+" 후 교대"

func stamp():
	clock_label=txt(body,duration(until-now)+" 후 교대",Rect2(0,y,bw,32),16,GOLD,690,RIGHT)
	txt(body,"현재 수호자" if guardian else "현재 픽업",Rect2(1,y,bw*.41,32),17,WHITE,645,LEFT)
	y+=42

func history():
	frame("소환 기록","최근 50회",567,844,{"icon":"history"})
	if not p.history:
		icon(body,"summon",bw*.5,90,100)
		y=175
		prose("아직 소환 기록이 없어요.",MUTE,18,MID,600,33)
	var last_day=""
	for i in p.history.size():
		var h=p.history[i]
		var is_relic=h.id in P.R
		var name_="유물" if is_relic else "수호자" if h.banner=="season" else "일반"
		var at=P.calendar(h.at).day
		var info=P.R[h.id] if is_relic else P.H[h.id]
		if at!=last_day:
			section(at)
			last_day=at
		var c=click(body,Rect2(0,y,bw,69),"history_"+str(i),show_sheet.bind("relic" if is_relic else "hero",{"id":h.id}),"plate")
		if is_relic:art(c,A.thumb(h.id,"relics"),Rect2(8,5,59,59))
		else:portrait(c,h.id,39,34.5,53)
		var info_=name_+"   ·   "+kst_time(h.at)
		if h.get("pity"):info_+="   ·   교환"
		elif h.get("bonus"):info_+="   ·   행운"
		elif h.get("first"):info_+="   ·   첫 만남"
		txt(c,info.name,Rect2(76,9,bw-212,26),17,CREAM,700,LEFT)
		txt(c,info_,Rect2(76,35,bw-140,23),14,MUTE,575,LEFT)
		txt(c,"신규" if h.fresh else "강화 재료",Rect2(bw-142,10,73,24),14,AQUA if h.fresh else MUTE,630,RIGHT)
		badge(c,info.rarity,bw-54,21,42)
		y+=77
	primary()
	end()

func pity():
	n=p.pity[banner]
	cap=P.T.pity[banner]
	var feature_id=moment.guardian if guardian else moment.pickup
	pool=[feature_id]
	if not guardian:
		for id in P.hero_pool("UR",opened):
			if id!=feature_id:pool.append(id)
	chosen=vm.get("chosen",feature_id)
	if not chosen in pool:chosen=feature_id
	var locked=not opened and chosen in P.C.LATE_COMPANIONS
	available=n>=cap and not locked
	frame("동료 교환","수호자 소환" if guardian else "일반 소환",606,826,{"icon":"star"})
	stamp()
	var summary=plate(body,Rect2(0,y,bw,92),"velvet")
	place(summary,Seal.new(),Rect2(14,12,68,68)).assign(float(n)/cap,GOLD)
	txt(summary,"%d  /  %d"%[n,cap],Rect2(96,11,bw-111,34),24,GOLD,795,LEFT)
	txt(summary,"UR이 나와도 교환 횟수는 유지돼요.",Rect2(96,45,bw-106,29),15,CREAM,555,LEFT)
	y+=104.
	prose("꿈의결정을 써서 소환할 때마다 1이 쌓입니다. %d를 모으면 %s."%[cap,"현재 수호자와 교환할 수 있어요" if guardian else "원하는 UR 동료 한 명과 교환할 수 있어요"],WHITE,16)
	var cols=clampi(int(bw/117),3,5)
	var gap=8.
	var w=(bw-(cols-1)*gap)/cols if not guardian else minf(247.,bw*.65)
	var h=w+50 if not guardian else w+31
	for i in pool.size():
		var key=pool[i]
		var owned=p.heroes[key].owned
		var is_chosen=chosen==key
		var x=(bw-w)*.5 if guardian else i%cols*(w+gap)
		var rect=Rect2(x,y+i/cols*(h+gap),w,h)
		var pick=click(body,rect,"exchange_"+key,choose.bind(key),"royal" if is_chosen else "plate",{"trim":GOLD if is_chosen else Color(WHEAT,.43),"edge":2. if is_chosen else 1.})
		if guardian:art(pick,A.figure(key),Rect2(10,10,w-20,w-38))
		else:art(pick,A.thumb(key),Rect2(8,5,w-16,w-12))
		if i==0:tag(pick,Rect2(6,7,57,22),"수호자" if guardian else "픽업",GOLD,14,true)
		if is_chosen:
			var disc=plate(pick,Rect2(w-33,5,29,29),"ring")
			icon(disc,"check",14,14,21,GOLD)
		txt(pick,P.H[key].name,Rect2(6,h-57,w-12,26),16,CREAM,745)
		txt(pick,"보유 +%d"%p.heroes[key].enhance if owned else "미보유",Rect2(4,h-32,w-8,23),14,SKY if owned else MUTE,605)
	y+=ceili(float(pool.size())/cols)*(h+gap)
	var message="스테이지 %d 클리어 후 교환"%P.C.LATE_UNLOCK_STAGE if locked else P.H[chosen].name+" 데려오기" if available else "%d회 더 소환하면 교환할 수 있어요"%(cap-n)
	var c=primary(message,obtain,"claim_pity","gold" if available else "off","star" if available else "lock",18)
	if not available:press_once(c)
	end()

func choose(key):
	if chosen==key:return
	vm.chosen=key
	refresh()

func obtain():
	if now>=until:
		second()
		return
	var r=act("pityClaim",{"banner":banner,"id":chosen})
	if not r.ok:return
	app.session.late=false
	if app.base.page_id=="summon":app.refresh(app.base)
	app.open("reveal",{"banner":banner,"items":[r.item],"cost":0,"exchange":true},true)

func rates():
	target=moment.guardian if guardian else moment.pickup
	var tier=P.relic_tier(p.relicDraws)
	var title="유물 %d단계"%tier if relic else "수호자" if guardian else "일반"
	frame("소환 확률",title,666,842,{"icon":"info"})
	coverage=P.distribution(p,banner,now)
	tiers=P.relic_tier_rates(tier) if relic else P.T.heroRates
	if relic:ladder(tier)
	else:
		stamp()
		var info=P.H[target]
		var warm=coverage.has(target)
		var header=click(body,Rect2(0,y,bw,83),"rate_feature",show_sheet.bind("hero",{"id":target}),"royal")
		portrait(header,target,46,42,63)
		txt(header,info.name,Rect2(90,11,bw-211,30),19,CREAM,705,LEFT)
		txt(header,"스테이지 %d 이후"%P.C.LATE_UNLOCK_STAGE if not warm else percent(coverage[target]),Rect2(bw-139,11,121,30),18,GOLD,735,RIGHT)
		var pool_=P.hero_pool("UR",opened)
		var chance=P.T.heroRates[3]*(.5 if warm else 1.)/pool_.size()
		txt(header,"그 외 UR %d종   ·   각각 %s"%[pool_.size()-(0 if guardian else 1),percent(chance)],Rect2(90,45,bw-104,24),15,MUTE,630,LEFT)
		y+=96
		for i in 4:
			var grade=P.C.RARITIES[i]
			badge(body,grade,5,y+4,40)
			txt(body,P.C.RARITY[grade].name,Rect2(60,y,bw-189,33),17,WHITE,630,LEFT)
			txt(body,percent(tiers[i]),Rect2(bw-155,y,151,33),18,A.GRADE[grade],750,RIGHT)
			y+=39
		divider()
		if guardian:
			prose("UR이 나오면 절반은 이번 수호자가 확정됩니다. 수호자는 %s 교대해요."%P.rotation("guardian") if warm else "현재 수호자를 만날 수 없어 UR은 일반 동료만 나옵니다.",CREAM,16)
		else:prose("UR이 나오면 절반은 픽업 동료입니다. 나머지 절반은 픽업을 포함한 UR %d종 중에서 균등하게 정해져요. 픽업은 %s 교대합니다."%[pool_.size(),P.rotation("pickup")],CREAM,16)
		prose("꿈의결정을 쓰는 소환 %d회마다 %s. 교대 후에도 횟수가 이어집니다."%[P.T.pity[banner],"현재 수호자와 교환할 수 있어요" if guardian else "일반 UR 한 명을 골라 교환할 수 있어요"])
		if not (p.get("guardianTen",false) if guardian else p.firstTen):prose("첫 만남은 10회 무료예요. 처음 9회 동안 SR 또는 UR이 나오지 않으면 마지막 한 번은 두 등급의 비율에 맞춰 뽑습니다.",GOLD,15)
		row_button("late","신규 동료 %d명"%special_ids.size()+("   ·   현재 등장" if opened else "   ·   스테이지 %d 이후"%P.C.LATE_UNLOCK_STAGE),show_sheet.bind("late",{"teaser":not opened,"banner":banner}),"tab","people",16)
	prose("꿈의결정으로 10회 소환하면 10% 확률로 보너스 10회를 더 받아요. 중복 획득분은 강화 재료가 됩니다." if P.PUBLIC else ("별빛 퀴즈 정답 시 유물 등급별 확률은 그대로이며, 10% 확률로 10회를 더 소환합니다." if relic else "별빛 퀴즈를 맞히면 이번 10회 소환의 UR 확률이 2배가 됩니다. 10% 확률로 10회를 더 소환합니다."),WHITE,16)
	divider()
	var on=vm.get("list",false)
	var title_="대상별 확률   ·   %d종"%coverage.size()
	row_button("all_rates",title_,toggle,"jade","minus" if on else "plus")
	if on:
		for grade in ["UR","SR","R","C"]:
			for id in coverage:
				if table[id].rarity!=grade:continue
				var row=click(body,Rect2(0,y,bw,57),"rate_"+id,show_sheet.bind("relic" if relic else "hero",{"id":id}),"dark")
				if relic:art(row,A.thumb(id,"relics"),Rect2(6,4,53,49))
				else:portrait(row,id,31,29,44)
				badge(row,grade,64,17,38)
				txt(row,table[id].name,Rect2(112,0,bw-226,57),16,CREAM,670,LEFT)
				txt(row,percent(coverage[id]),Rect2(bw-127,0,114,57),16,A.GRADE[grade],660,RIGHT)
				y+=64
		prose("현재 1회 기준입니다. 소수점 반올림으로 합계가 다를 수 있어요.",MUTE,14)
	primary()
	end()

func toggle():
	vm.list=not vm.get("list",false)
	refresh()

func percent(ratio):
	var s="%.5f"%(ratio*100.)
	while s.ends_with("0"):s=s.left(-1)
	return s.trim_suffix(".")+"%"

func ladder(tier):
	var next_at=P.relic_threshold(tier+1)
	var from_=P.relic_threshold(tier)
	var n_=p.relicDraws
	var t_width=bw*.291
	var column=(bw-t_width)*.25
	section("누적 소환",fmt(n_)+"회")
	for i in 4:
		badge(body,P.C.RARITIES[i],t_width+(i+.5)*column-19,y,38)
	y+=35
	for j in range(5 if tier>=2*P.T.relicProbabilityHalf else 4):
		var current=tier+j
		var rates_=P.relic_tier_rates(current) if j<4 else P.relic_rates_at(1.)
		var row=plate(body,Rect2(0,y,bw,65),"active" if j==0 else "dark")
		var name_="%d단계"%current if j<4 else "한계"
		var note_="지금" if j==0 else "%d회 남음"%(next_at-n_) if j==1 else "누적 %s회"%fmt(P.relic_threshold(current)) if j<4 else "∞"
		txt(row,name_,Rect2(11,7,t_width-17,25),16,GOLD if j==0 else CREAM,715,LEFT)
		txt(row,note_,Rect2(11,32,t_width-16,23),14,MUTE,565,LEFT)
		for i in 4:
			var value_="%.3f%%"%(rates_[i]*100.)
			txt(row,value_,Rect2(t_width+i*column+1,0,column-3,65),15 if wide else 14,A.GRADE[P.C.RARITIES[i]],675)
		if not j:meter(row,Rect2(11,59,bw-22,4),float(n_-from_)/(next_at-from_),GOLD)
		y+=71
	space(6)
	prose("10회 소환 중에도 누적 횟수가 다음 단계에 닿으면 바로 다음 한 번부터 새 확률이 적용돼요.",MUTE,16)

func late():
	var teaser=not opened or vm.get("teaser",false)
	var announced=vm.get("announcement",false) and not teaser
	var ids=vm.get("ids",special_ids).duplicate()
	ids.sort_custom(func(a,b):return P.rarity(a,P.H)>P.rarity(b,P.H))
	var title="새 동료가 합류했어요" if announced else "새로 만나는 동료"
	frame(title,"스테이지 %d 클리어"%P.C.LATE_UNLOCK_STAGE,648,895,{"icon":"collection"})
	var text="%d명의 새 동료"%ids.size()
	var rates_=P.distribution(p,banner,now)
	section(text,"도감 추가" if opened else "해금 전")
	var counts=[]
	for grade in ["UR","SR","R","C"]:
		var total=ids.filter(func(id):return P.H[id].rarity==grade).size()
		if total:counts.append([grade,total])
	var step=bw/counts.size()
	for j in counts.size():
		var t=counts[j]
		tag(body,Rect2(j*step+1,y,step-7,32),"%s   %d"%t,A.GRADE[t[0]],16)
	y+=47
	var columns=4 if bw>=480. else 3
	var w=(bw-7.*(columns-1))/columns
	var h=w+46
	for i in ids.size():
		var id=ids[i]
		var h_=P.H[id]
		var r=Rect2(i%columns*(w+7.),y+i/columns*(h+8),w,h)
		var tile=click(body,r,"late_"+id,show_sheet.bind("hero",{"id":id}) if opened else null,"plate",{"trim":A.GRADE[h_.rarity],"corner":-7.})
		var face=art(tile,A.thumb(id),Rect2(6,7,w-12,w-14))
		if not opened:
			face.modulate=Color(.41,.52,.67,.78)
			icon(tile,"lock",w-18,18,20,MUTE)
		badge(tile,h_.rarity,4,4,33)
		txt(tile,h_.name,Rect2(5,h-54,w-10,26),16,CREAM,675)
		var sub=h_.role.split(" · ")[0]
		if rates_.has(id) and vm.get("banner"):sub=percent(rates_[id])
		txt(tile,sub,Rect2(5,h-30,w-10,22),14,MUTE,590)
		if announced and not vm.get("shown",false):
			pulse_in(tile,.037*i,Vector2(0,14),.27)
	y+=ceili(float(ids.size())/columns)*(h+8)+7
	prose("일반·수호자 소환과 도감에 추가되었습니다." if opened else "스테이지 %d를 클리어하면 일반·수호자 소환과 도감에 합류합니다."%P.C.LATE_UNLOCK_STAGE,SKY,16)
	if announced:
		actions(["later","계속 진행" if app.guide.resume_news.has("next") else "나중에",dismiss],["summon","소환하러 가기",visit_recruits,"gold","summon"])
		if not vm.get("shown",false):
			act("noticeLate")
			app.session.late=true
			app.cue("join_sr")
	else:primary()
	vm.shown=true
	end()


func visit_recruits():
	app.guide.cancel_next()
	app.go("summon",{"banner":"normal"},true)

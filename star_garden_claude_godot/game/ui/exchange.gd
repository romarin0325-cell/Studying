extends "res://ui/sheet.gd"
const Seal=preload("res://ui/progress_seal.gd")
const Summon=preload("res://ui/summon.gd")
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
			note("픽업이 바뀌었습니다.")
		else:clock_label.text=duration(until-now)+" 남음"

func stamp():
	clock_label=txt(body,duration(until-now)+" 남음",Rect2(0,y,bw,32),16,GOLD,690,RIGHT)
	txt(body,"현재 수호자" if guardian else "현재 픽업",Rect2(1,y,bw*.41,32),17,WHITE,645,LEFT)
	y+=42

func history():
	frame("소환 기록","최근 50회",567,844,{"icon":"history"})
	if not p.history:
		icon(body,"summon",bw*.5,90,100)
		y=175
		prose("소환 기록이 없습니다.",MUTE,18,MID,600,33)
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
	place(summary,Seal.new(),Rect2(14,12,68,68)).assign(float(n)/cap,SKY,"",bright)
	txt(summary,"%d / %d"%[n,cap],Rect2(96,13,bw-111,34),25,SKY,900,LEFT,"num")
	txt(summary,"UR을 획득해도 횟수가 유지됩니다.",Rect2(96,45,bw-106,29),15,CREAM,555,LEFT)
	y+=104.
	prose("꿈의결정을 사용한 소환 1회마다 1씩 쌓이고, %d회에 도달하면 %s. 무료 소환과 추가 소환은 횟수에 포함되지 않습니다."%[cap,"현재 수호자와 교환할 수 있습니다" if guardian else "원하는 UR 동료 1명과 교환할 수 있습니다"],WHITE,16)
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
		var pick=click(body,rect,"exchange_"+key,choose.bind(key),"plate",{"trim":A.AQUA,"edge":3.} if is_chosen else {})
		if guardian:art(pick,A.figure(key),Rect2(10,10,w-20,w-38))
		else:art(pick,A.thumb(key),Rect2(8,5,w-16,w-12))
		if i==0:tag(pick,Rect2(6,7,57,22),"수호자" if guardian else "픽업",GOLD,14,true)
		if is_chosen:
			var disc=plate(pick,Rect2(w-31,6,25,25),"active",{"corner":13.,"lean":0.,"drop":Color.TRANSPARENT})
			icon(disc,"check",12.5,12.5,16)
		txt(pick,P.H[key].name,Rect2(6,h-57,w-12,26),16,CREAM,745)
		txt(pick,"보유 +%d"%p.heroes[key].enhance if owned else "미보유",Rect2(4,h-32,w-8,23),14,SKY if owned else MUTE,605)
	y+=ceili(float(pool.size())/cols)*(h+gap)
	var message="스테이지 %d 클리어 후 교환 가능"%P.C.LATE_UNLOCK_STAGE if locked else P.H[chosen].name+" 교환" if available else "교환까지 %d회"%(cap-n)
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
	if relic:
		ladder(tier)
		full_list()
	else:
		stamp()
		var info=P.H[target]
		var warm=coverage.has(target)
		var header=click(body,Rect2(0,y,bw,83),"rate_feature",show_sheet.bind("hero",{"id":target}),"royal",{"facet":0.})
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
		y+=9
		full_list()
		y+=5
		if guardian:
			prose("UR 획득 시 50%% 확률로 이번 수호자가 등장합니다. 수호자는 %s 변경됩니다."%P.rotation("guardian") if warm else "현재 수호자가 해금되지 않아 UR은 일반 동료만 등장합니다.",CREAM,16)
		else:prose("UR 획득 시 %s %s, 나머지 UR %d종이 각각 %s 확률로 등장합니다. 픽업은 %s 변경됩니다."%[P.josa(info.name,"이","가"),Summon.share(pool_.size()),pool_.size()-1,Summon.percent(.5/pool_.size()),P.rotation("pickup")],CREAM,16)
		prose("꿈의결정 소환 %d회마다 %s. 픽업이 바뀌어도 횟수는 유지됩니다."%[P.T.pity[banner],"현재 수호자와 교환할 수 있습니다" if guardian else "원하는 일반 UR 동료 1명과 교환할 수 있습니다"])
		if not (p.get("guardianTen",false) if guardian else p.firstTen):prose("첫 만남 10회는 무료입니다. 9회까지 SR 이상이 등장하지 않으면 10회째에 SR 이상이 확정됩니다. 이때 SR과 UR의 비율은 기존 확률을 따릅니다.",GOLD,15)
		var more=click(body,Rect2(0,y,bw,48),"late",show_sheet.bind("late",{"teaser":not opened,"banner":banner}),"plate")
		icon(more,"people",24,24,20)
		txt(more,"신규 동료 %d명"%special_ids.size(),Rect2(46,0,bw*.5-46.,48),16,CREAM,760,LEFT)
		txt(more,"등장 중" if opened else "스테이지 %d 이후"%P.C.LATE_UNLOCK_STAGE,Rect2(bw*.5,0,bw*.5-40.,48),15,AQUA if opened else MUTE,740,RIGHT)
		icon(more,"next",bw-21,24,16,MUTE)
		y+=61.
	prose("꿈의결정으로 10회 소환하면 10% 확률로 10회를 추가로 소환합니다. 이미 보유한 동료는 강화 재료로 전환됩니다." if P.PUBLIC else ("별빛 퀴즈 정답 시 10% 확률로 10회를 추가로 소환합니다. 유물의 등급별 확률은 변하지 않습니다." if relic else "별빛 퀴즈 정답 시 이번 10회 소환의 UR 확률이 2배가 되며, 10% 확률로 10회를 추가로 소환합니다."),WHITE,16)
	primary()
	end()

## 대상별 확률. 등급표 바로 아래에 두어 내리지 않아도 보이게 한다.
func full_list():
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
		prose("1회 소환 기준입니다. 소수점 반올림으로 합계가 다를 수 있습니다.",MUTE,14)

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
		var row=plate(body,Rect2(0,y,bw,65),"plate" if j==0 else "dark",{"trim":A.AQUA,"edge":2.} if j==0 else {})
		var name_="%d단계"%current if j<4 else "한계"
		var note_="지금" if j==0 else "%d회 남음"%(next_at-n_) if j==1 else "누적 %s회"%fmt(P.relic_threshold(current)) if j<4 else "∞"
		txt(row,name_,Rect2(14,7,t_width-17,25),16,CREAM,760 if j==0 else 715,LEFT)
		if j==0:pin(row,13,33,note_,A.AQUA,13,true,19.)
		else:txt(row,note_,Rect2(14,32,t_width-16,23),14,MUTE,565,LEFT)
		for i in 4:
			var value_="%.3f%%"%(rates_[i]*100.)
			txt(row,value_,Rect2(t_width+i*column+1,0,column-3,65),15 if wide else 14,A.GRADE[P.C.RARITIES[i]],780)
		if not j:meter(row,Rect2(14,57,bw-28,4),float(n_-from_)/(next_at-from_),GOLD)
		y+=71
	space(6)
	prose("10회 소환 도중 다음 단계에 도달하면 그다음 1회부터 새 확률이 적용됩니다.",MUTE,16)

func late():
	var teaser=not opened or vm.get("teaser",false)
	var announced=vm.get("announcement",false) and not teaser
	var ids=vm.get("ids",special_ids).duplicate()
	ids.sort_custom(func(a,b):return P.rarity(a,P.H)>P.rarity(b,P.H))
	var title="새 동료 합류" if announced else "추가되는 동료"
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
	prose("일반·수호자 소환과 도감에 추가되었습니다." if opened else "스테이지 %d 클리어 시 일반·수호자 소환과 도감에 추가됩니다."%P.C.LATE_UNLOCK_STAGE,SKY,16)
	if announced:
		actions(["later","계속 진행" if app.guide.resume_news.has("next") else "나중에",dismiss],["summon","소환하러 가기",visit_recruits,"gold","summon"])
		if not vm.get("shown",false):
			# 저장이 안 되어도 같은 소식을 되풀이해 열지 않는다.
			app.session.late_told=true
			act("noticeLate")
			app.session.late=true
			app.cue("join_sr")
	else:primary()
	vm.shown=true
	end()


func visit_recruits():
	app.guide.cancel_next()
	app.go("summon",{"banner":"normal"},true)

extends "res://ui/sheet.gd"
var current=""
var gains=[]
var counting=.0
var ready_ids=[]

func build():
	match page_id:
		"dispatch_info":info()
		"dispatch":pick_party()
		"receipt":show_receipt()
		"daily":missions()
		"balances":balances()

func info():
	frame("동료 파견","정원",536,762,{"icon":"garden"})
	section("%d시간 후 귀환"%P.T.dispatchHours)
	prose("동료 한 명을 보내 별가루와 꿈의결정을 모으세요. 정원을 떠나거나 게임을 꺼도 시간이 흐릅니다.")
	prose("파견 중에도 편성과 전투에 참여할 수 있어요." if P.PUBLIC else "파견 중인 동료는 돌아올 때까지 전투에 참여할 수 없습니다. 편성 중인 동료가 떠나면 다른 동료가 빈자리를 채워요.",AQUA)
	divider()
	var inc=roundi(P.level_of(p.cleared)*P.T.dispatchStageStep*100)
	section("출발할 때 정해지는 보상","+%d%%"%inc)
	prose("출발하는 동료의 전투력과 메인 클리어 진도로 계산합니다. 지금은 클리어 진도로 보상이 %d%% 늘어요."%inc)
	var dust=roundi(P.stardust_bonus(p.beds,P.unlock_stage(p))*100)
	if dust:
		section("받을 때 더하는 별가루","+%d%%"%dust)
		prose("새벽 온실의 유성우 은방울이 별가루를 더해 줍니다.")
	divider()
	section("파견 자리")
	var labels=[]
	for s in P.G.DISPATCH_UNLOCK_STAGES:
		labels.append(str(maxi(s,0 if p.ftue.legacy else P.G.UNLOCKS.dispatch)))
	prose("스테이지 "+" · ".join(labels)+"을 클리어하면 하나씩 열려요.")
	primary()
	end()

func pick_party():
	frame("파견 보내기","정원   ·   %d시간"%P.T.dispatchHours,571,865,{"foot":19.})
	var free=owned_heroes().filter(func(id):return not P.away(p,id))
	if not free:prose("보낼 수 있는 동료가 없어요. 먼저 파견 보상을 받아 주세요.")
	else:
		prose("동료를 선택하면 바로 출발해요.\n파견 중인 동료도 전투에서 함께할 수 있어요." if P.PUBLIC else "동료를 선택하면 바로 출발합니다. 귀환 전까지는 전투에 참여할 수 없습니다.",WHITE)
		for id in free:
			var h=P.H[id]
			var power=P.power_of(p,id)
			var pay=P.dispatch_reward(power,p.cleared)
			var dust=P.dispatch_dust(pay.dust,p.beds,P.unlock_stage(p))
			var b=click(body,Rect2(0,y,bw,83),"send_"+id,send.bind(id),"plate",{"corner":-7.})
			portrait(b,id,42,41,61)
			badge(b,h.rarity,44,54,34)
			var right=bw-113.
			txt(b,h.name,Rect2(86,12,right-90,30),19,CREAM,765,LEFT)
			txt(b,"전투력 %s"%fmt(power)+("  ·  편성 중" if id in p.deck else ""),Rect2(86,43,right-90,26),15,MUTE,600,LEFT)
			for i in 2:
				icon(b,"dream" if i else "dust",right+10,27+29*i,23)
				txt(b,"+%s"%fmt(pay.dreams if i else dust),Rect2(right+26,13+29*i,61,28),16,SKY if i else GOLD,700,LEFT)
			icon(b,"next",bw-16,41,16,MUTE)
			y+=90.
	end()

func send(id):
	var result=act("dispatch",{"slot":vm.slot,"id":id})
	if result.ok:
		app.cue("travel")
		close_sheet()
		note(P.H[id].name+"   ·   "+result.message)

func show_receipt():
	frame("파견 귀환","정원   ·   %d명"%vm.heroes.size(),562,734,{"icon":"garden"})
	var list_=vm.heroes
	var span=minf(112.,bw/list_.size())
	for i in list_.size():
		var id=list_[i]
		var mid=bw*.5+(i+.5-list_.size()*.5)*span
		var n=span-12
		var b=portrait(body,id,mid,y+span*.5,n,"returned_"+id,show_sheet.bind("hero",{"id":id}))
		txt(body,P.H[id].name,Rect2(mid-.5*span+1,y+span,span-2,24),16,CREAM,675)
		if not vm.get("shown",false):pulse_in(b,.081*i,Vector2(0,22))
	y+=span+39
	var types=["dust","dreams"] if vm.dust else ["dreams"]
	var w=(bw+9.)/types.size()-9
	for i in types.size():
		var k=types[i]
		var c=GOLD if k=="dust" else SKY
		var node=plate(body,Rect2(i*(w+9),y,w,127),"veil",{"corner":-9.,"trim":Color(c,.68)})
		haze(node,w*.5,34,103,74,Color(c,.54))
		icon(node,"dust" if k=="dust" else "dream",w*.5,31,47)
		var label=txt(node,"+%s"%fmt(vm[k]),Rect2(9,58,w-18,35),28,c,815)
		txt(node,"별가루" if k=="dust" else "꿈의결정",Rect2(7,92,w-14,26),16,WHITE,670)
		gains.append({"label":label,"to":vm[k]})
	y+=131
	primary()
	end()
	if vm.get("shown",false) or reduced:
		gains.clear()
	else:
		vm.shown=true
		for item in gains:item.label.text="+0"
		sparkle(surface,Vector2(panel_w*.5,panel_h*.37),GOLD,1.62)

func _process(delta):
	if not gains or app.top()!=self:return
	counting+=delta
	var u=1.-pow(1.-minf(1.,counting/.7),3.)
	for item in gains:item.label.text="+%s"%fmt(roundi(item.to*u))
	if counting>=.7:gains.clear()

func missions():
	var cal=P.calendar(now)
	current=cal.day
	var d=p.daily if current==p.daily.day else P.fresh_daily(now)
	frame("일일 임무","",566,836,{"icon":"daily"})
	var rewards=P.G.DAILY_MISSIONS
	var total=P.T.dailyBonus
	for task in rewards:
		var done=P.mission_done(d,task.id)
		var claimed=task.id in d.claimed
		var ready=done and not claimed
		total+=task.reward
		if ready:ready_ids.append(task.id)
		var goal=task.get("goal",1)
		var count=goal if done else mini(d.merges,goal) if task.id=="merge" else 0
		var b=plate(body,Rect2(0,y,bw,84),"jade" if ready else "plate",{"corner":-7.})
		var emblem="check" if claimed else {"combat":"adventure","idle":"idle","merge":"upgrade"}[task.id]
		icon(b,emblem,30,42,34,AQUA if claimed else Color.WHITE)
		var w=bw-216.
		txt(b,task.name,Rect2(56,10,w+5,30),17,CREAM if not claimed else MUTE,735,LEFT)
		meter(b,Rect2(56,54,w-46,6),float(count)/goal,AQUA if done else GOLD)
		txt(b,"%d/%d"%[count,goal],Rect2(59+w-46,42,40,28),15,AQUA if done else MUTE,630,RIGHT)
		icon(b,"dream",bw-132,42,24)
		txt(b,str(task.reward),Rect2(bw-118,24,36,34),17,SKY,730)
		var btn_=btn(b,Rect2(bw-79,17,69,50),"daily_"+task.id,"완료" if claimed else "받기" if ready else "진행",claim.bind([task.id]),"gold" if ready else "off",16)
		btn_.disabled=not ready
		if not ready and not sunlit:btn_.modulate.a=.77
		y+=93.
	var all=d.claimed.size()==rewards.size()
	var bonus=plate(body,Rect2(0,y,bw,76),"velvet",{"corner":-8.,"trim":Color(WHEAT,.71)})
	icon(bonus,"check" if all else "award",31,38,40,AQUA if all else Color.WHITE)
	txt(bonus,"모두 완료 보너스",Rect2(59,9,bw-158,29),18,GOLD,730,LEFT)
	txt(bonus,"자동 지급 완료" if all else "%d / %d   ·   마지막 보상에 포함"%[d.claimed.size(),rewards.size()],Rect2(59,37,bw-148,30),15,AQUA if all else MUTE,630,LEFT)
	icon(bonus,"dream",bw-70,38,26)
	txt(bonus,str(P.T.dailyBonus),Rect2(bw-55,20,43,36),20,SKY,740)
	y+=86
	if feature("request"):
		var requests=P.request_state(p,now).active
		if requests:
			divider()
			section("동료의 부탁","%d건"%requests.size())
			for q in requests:request_row(q)
	if ready_ids.size()>1:primary("모두 받기",claim.bind(ready_ids),"daily_all","gold","gift")
	else:primary("닫기",dismiss,"confirm","button")
	end()

func claim(ids):
	if P.calendar(now).day!=current:
		refresh()
		note("새로운 하루가 시작됐어요. 오늘의 임무를 확인해 주세요.")
		return
	var total=0
	var all=false
	for id in ids:
		var r=act("daily",{"id":id})
		if not r.ok:break
		total+=r.reward
		all=r.all
	if total:
		app.cue("harvest" if all else "reward")
		note("꿈의결정  +%d"%total+("   ·   모두 완료 보너스 포함" if all else ""))
		app.base.update_alerts()
		var screen_=refresh()
		sparkle(screen_,Vector2(W*.5,H*.72),AQUA,1.51)

func second():
	if page_id=="daily" and current!=P.calendar(now).day:refresh()

func balances():
	frame("보유 재화","별빛 정원",518,673,{"icon":"gift"})
	var selected=vm.get("key","dreams")
	for key in [selected,"dust" if selected=="dreams" else "dreams"]:
		var star=key=="dust"
		var color=GOLD if star else SKY
		var panel=plate(body,Rect2(0,y,bw,104),"plate",{"high":Color("47384f") if star else Color("173866"),"corner":-12.,"trim":Color(color,.86),"inlay":3.,"surge":.07 if not reduced else .0})
		haze(panel,49,50,104,97,Color(color,.42))
		icon(panel,"dust" if star else "dream",48,51,62)
		glint(panel,66,31,13,color)
		txt(panel,"별가루" if star else "꿈의결정",Rect2(90,10,bw-105,32),18,color,720,LEFT,"title")
		var value=txt(panel,P.fmt(p[key]),Rect2(89,38,bw-107,52),30,CREAM,810,LEFT)
		value.set_meta("balance",key)
		var n=value.get_theme_font_size("font_size")
		while n>13 and A.measure(value.text,n,810)>value.size.x-1:n-=1
		value.add_theme_font_size_override("font_size",n)
		y+=116
		if star:
			prose("전투에서 얻거나 홈의 별똥별에서 모아요. 정원의 화단에 물을 줄 때 써요.",WHITE,16,LEFT,550,19)
		else:
			prose("모험을 클리어하거나 일일 임무를 마치면 받아요. 소환에서 동료와 유물을 만날 때 써요.",WHITE,16,LEFT,550,19)
	actions(["balance_daily","일일 임무",to_daily,"button","daily"],["confirm","확인",dismiss],.49)
	end(0)

func to_daily():
	app.open("daily",{},true)

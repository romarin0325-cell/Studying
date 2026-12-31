extends "res://ui/page.gd"
const KEYS={"weekly":"mode-draft","monthly":"mode-moon","oath":"mode-oath","twin":"mode-twin"}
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
	Day.mark(self,bright)
	total=B.last_wave(mode)
	met=P.met_bosses(p)
	opened=P.unlock_stage(p)>=P.C.TIERS.easy.unlock
	tier=stage.tier
	if tier not in P.C.TIER_IDS or P.unlock_stage(p)<P.C.TIERS[tier].unlock:
		tier="easy"
		stage.tier=tier
		app.session.tier=tier
	# 진행 중인 도전이 있으면 그 난이도의 보상과 기록을 보인다. 이어하기는 늘 그 전투로 돌아간다.
	if running():tier=p.active.get("tier",tier)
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
		bottom=Rect2(x,top+h-footer+3,bw,footer)
		# 남은 시간을 한 줄 아래에 두는 두 모드는 제목과 닿지 않을 만큼 높이를 먼저 확보한다.
		var high=clampf(h*.31,{"monthly":200.,"weekly":178.}.get(mode,138.),209.)
		var clocks=stage.clock_nodes.size()
		column(high)
		var spare=minf(rect.size.y-y-14.,150.)
		if spare>16.:
			for n in wrap.get_children():n.free()
			stage.clock_nodes.resize(clocks)
			column(high+spare)
	if wide:
		section("도전 난이도")
		contents()
	extent(wrap,y+8)
	action()

func running() -> bool:
	return p.active and p.active.mode==mode

func column(high):
	panel_art(Rect2(0,0,bw,high))
	y=high+12
	contents()

func contents():
	tier_bar()
	match mode:
		"weekly":meteor()
		"monthly":full_moon()
		"oath":contract()
		"twin":duet()

func panel_art(rect):
	var w=rect.size.x
	var h=rect.size.y
	var root=self if wide else wrap
	var base=plate(root,rect,"panel",{"corner":12.,"edge":0.,"depth":3.,"soft":7.})
	base.set_meta("action","challenge_art")
	var fog=Color("f4faff") if bright else Color("141d4c")
	cutout(base,KEYS[mode],Rect2(Vector2.ZERO,rect.size),0.,12.,Vector2(.72,.42) if wide else Vector2(.62,.45),{"dusk":0. if bright else 1.,"wash":Color(fog,.94 if bright else .98),"wash_axis":Vector2(-1.,.32) if not wide else Vector2(-.35,.95),"wash_from":.52,"wash_to":1.12})
	if mode=="monthly":boss_strip(base,w,h)
	elif mode=="weekly":pick_cards(base,w,h)
	var pad=30. if wide else 17.
	var top=22. if wide else 14.
	var hours=(period.end-period.start)/P.HOUR
	# 이벤트 자리는 서약과 쌍성이 번갈아 쓴다. 시즌(기록과 보상이 새로 시작되는 때)과 주기가 달라 말을 나눈다.
	var window="%d시간마다 %s"%[hours,"서약·쌍성 교대" if event_mode else "초기화"]
	var cw=pin(base,pad,top,window,WHITE,15 if wide else 13,true,30. if wide else 25.)
	# 세로 화면의 토벌전과 드래프트는 보스 원화와 카드가 윗변까지 차지하므로 남은 시간을 한 줄 아래에 둔다.
	var under=mode in ["monthly","weekly"] and not wide
	# 그림의 밝은 자리에 걸려도 읽히도록 이름표와 같은 높이의 판에 얹는다.
	var tall=30. if wide else 25.
	var left_=duration(period.end-now)+" 남음"
	var span=A.measure(left_,16 if wide else 14,800)+35.
	var stamp=plate(base,Rect2(pad if under else pad+cw+7.,top+30. if under else top,span,tall),"caption",{"corner":5.,"lean":10.})
	icon(stamp,"time",15,tall*.5,15,SKY)
	var text=txt(stamp,left_,Rect2(26,0,span-28.,tall),16 if wide else 14,WHITE,800,LEFT)
	stage.clock_nodes.append([text,period.end," 남음"])
	icbtn(base,Rect2(w-(66 if wide else 52),top-5,44,44),"rules","info",show_sheet.bind("rules",{"mode":mode,"tier":tier}),"float",22,CREAM)
	var desc={"weekly":"두 후보 중 한 명씩 선택해 %d웨이브에 도전합니다."%total,"monthly":"보스 %d체와 연속으로 싸웁니다. 코어가 피해를 입으면 끝납니다."%total,
		"oath":"서약을 선택하고 %d웨이브를 완주하면 점수를 얻습니다."%total,"twin":"은빛과 금빛 별길을 서로 다른 두 부대로 방어합니다."}[mode]
	var px=40 if wide else 28
	# 세로 화면에서는 그림의 어두운 왼쪽 절반 안에서 줄을 바꾼다. 더 길면 기둥과 꽃 위로 넘어가 흐려진다.
	var words=A.compose(desc,minf(w-2*pad,(w*.40 if mode in ["monthly","weekly"] else 440.) if wide else w*(.44 if mode in ["monthly","weekly"] else .48)),18 if wide else 15,650)
	var title_y=h-(152+27*words.count("\n") if wide else 82+22*words.count("\n"))
	marker(base,pad-4,title_y+px*1.06,A.measure(mode_name(mode),px,850,"title")+14,px*.36)
	txt(base,mode_name(mode),Rect2(pad,title_y,w-2*pad,px*1.42),px,CREAM,850,LEFT,"title")
	para(base,words,pad,title_y+px*1.42+6,w-2*pad,18 if wide else 15,WHITE,650,LEFT,3)
	if wide:
		var note_="시즌 이벤트" if event_mode else "도전 횟수 무제한" if mode=="monthly" else "회차당 %d번 입장"%P.E.WEEKLY_ENTRIES
		pin(base,pad,h-46,note_,SKY,15,true,28)

# 만월 토벌전: 첫 보스의 원화를 오른쪽에 비스듬히 세운다.
func boss_strip(base,w,h):
	var id=B.monthly_boss(1,met)
	var x=w*(.47 if wide else .54)
	var cut=h*SLOPE
	for part in [[-14.,ROSE],[-6.,Color.WHITE if bright else Color("202c62")]]:
		cutout(base,A.gradient([part[1],part[1]]),Rect2(x+part[0],0,w-x-part[0],h),0.,12.,Vector2(.5,.5),{"slash":-cut,"round":Vector4(0,1,1,0)})
	var box=Rect2(x,0,w-x,h)
	var face=cutout(base,A.bust("boss-"+id,box.size,2.5 if wide else 2.0,Vector2(.58,.36 if wide else .44)),box,0.,12.,Vector2(.5,.5),{"slash":-cut,"round":Vector4(0,1,1,0),"dusk":0.,"wash":Color("14204f",.80),"wash_axis":Vector2(.10,1.),"wash_from":.62,"wash_to":1.10})
	if wide:
		over(base,"첫 보스",Rect2(x,h-82.,w-x-24.,24),15,Color("bfe9ff"),Color("14204f"),800,RIGHT,"body",4)
		over(base,P.C.BOSSES[id].name,Rect2(x,h-60.,w-x-24.,42),27,Color.WHITE,Color("14204f"),850,RIGHT,"title",6)
	pulse_in(face,.04,Vector2(18,0),.30)

# 유성 드래프트: 후보 두 장. 회차마다 다른 UR이 놓인다.
func pick_cards(base,w,h):
	var pool=P.H.keys().filter(func(id):return P.H[id].rarity=="UR" and P.draft_eligible(p,id))
	if pool.size()<2:return
	var seed_=int(period.start/P.HOUR)
	var a=pool[posmod(seed_*7+3,pool.size())]
	var b=pool[posmod(seed_*7+3+1+posmod(seed_*5,pool.size()-1),pool.size())]
	var cw=minf(h*(.37 if wide else .47),w*(.31 if wide else .225))
	var ch=cw/.76
	var mid=Vector2(w*(.615 if wide else .735),h*(.42 if wide else .53))
	for i in 2:
		var id=[a,b][i]
		var box=Rect2(0,0,cw,ch)
		var node=layer(base,Rect2(mid+Vector2((i*2-1)*cw*.53-cw*.5,-ch*.5+(i*2-1)*ch*.05),box.size))
		node.pivot_offset=box.size*.5
		node.rotation=(i*2-1)*.055
		plate(node,box.grow(4.),"tag",{"fill":GRADE_FILL.UR,"corner":9.,"lean":8.,"steep":true,"drop":Color("14204f66"),"depth":5.,"soft":14.})
		cutout(node,A.bust(id,Vector2(cw-4.,ch-4.),1.9,Vector2(.5,.44)),Rect2(2,2,cw-4.,ch-4.),8.,5.)
		badge(node,"UR",ch*.115,7.,clampf(cw*.30,28.,52.))
		if wide:
			# 이름은 카드 아랫변에 걸친 남색 띠 위에 놓는다. 편성 카드와 같은 방식이다.
			var tag_w=A.measure(P.H[id].name,18,850,"title")+30.
			var tab=plate(node,Rect2(cw*.5-tag_w*.5-ch*.03,ch-24.,tag_w,31.),"tag",{"fill":Color("1b2a56"),"tone":false,"corner":3.,"lean":10.,"depth":2.,"soft":4.})
			txt(tab,P.H[id].name,Rect2(0,0,tag_w,30),18,Color.WHITE,850,MID,"title")
		pulse_in(node,.05+.07*i,Vector2(16*(i*2-1),10),.30)

func section(text,right=""):
	plate(wrap,Rect2(3,y+7,5,17),"tag",{"fill":A.AQUA,"corner":1.,"lean":10.})
	txt(wrap,text,Rect2(16,y,bw*.6,31),18,CREAM,820,LEFT)
	if right:txt(wrap,right,Rect2(bw*.45,y,bw*.55-4,31),15,SKY,840,RIGHT)
	y+=36

func tier_bar():
	var gap=8.
	var w=(bw-gap*2.)/3.
	var height=66 if wide else 58.
	for i in 3:
		var k=P.C.TIER_IDS[i]
		var spec=P.C.TIERS[k]
		var live=P.unlock_stage(p)>=spec.unlock
		var active=tier==k and live
		var b=click(wrap,Rect2((w+gap)*i,y,w,height),"tier_"+k,choose.bind(k),"active" if active else "button" if live else "off",{"edge":0. if active or not live else 1.2})
		if live:
			var line_="기본 %d점"%P.E.OATH_TIER_BASE[k] if mode=="oath" else "보상 ×%s"%str(spec.reward).trim_suffix(".0")
			txt(b,spec.name,Rect2(4,height*.10,w-8,height*.46),20 if wide else 18,CREAM,850)
			txt(b,line_,Rect2(4,height*.53,w-8,height*.36),14 if wide else 13,(GOLD if bright else CREAM) if active else MUTE,720)
		else:
			txt(b,spec.name,Rect2(4,height*.10,w-8,height*.46),18 if wide else 17,Day.INK2 if bright else MUTE,780)
			var note_="스테이지 %d"%spec.unlock
			var nw=A.measure(note_,13,700)
			icon(b,"lock",w*.5-nw*.5-6,height*.71,13,Day.INK2 if bright else MUTE)
			txt(b,note_,Rect2(w*.5-nw*.5+4,height*.53,nw+6,height*.36),13,Day.INK2 if bright else MUTE,700,LEFT)
	y+=height+14

func choose(k):
	if running():
		if k!=tier:note("진행 중인 전투를 마치면 난이도를 바꿀 수 있습니다.")
		return
	if P.unlock_stage(p)<P.C.TIERS[k].unlock:
		note("스테이지 %d 클리어 시 해금됩니다."%P.C.TIERS[k].unlock)
		return
	app.session.tier=k
	app.refresh(stage)

func route(ids,every=3,skip=0):
	y+=lineup(wrap,Rect2(0,y,bw,0),ids,74. if wide else 60.,Callable(),every,skip)+12.

func meteor():
	var ids=[]
	for i in total/3:ids.append(B.weekly_boss(P.weekly_stage(p,now)-1,(i+1)*3,met))
	section("보스 등장 순서","남은 입장  %d / %d"%[summary.left,P.E.WEEKLY_ENTRIES])
	route(ids)
	var paid=summary.best.reward if summary.best else 0
	var full=P.weekly_reward(tier,total,true)
	reward_steps(func(n):return P.weekly_reward(tier,n,n>=total),summary.best,"%d웨이브")
	stats(summary.best,paid,full,"이번 회차 최고",0)
	if wide:explain("보유하지 않은 동료도 선택할 수 있습니다.")

func full_moon():
	var paid=P.monthly_paid(p,now)
	var due=P.monthly_due(p,now)
	section("보스 등장 순서")
	var part=clampi(app.session.get("moon_part",0),0,total/6-1)
	var pw=66. if wide else 60.
	for i in total/6:
		btn(wrap,Rect2(bw-(total/6-i)*(pw+4.)+4.,y-39.,pw,34),"moon_part_%d"%i,"%d~%d"%[i*6+1,i*6+6],turn.bind(i),"active" if i==part else "light",14)
	route(range(part*6+1,part*6+7).map(func(i):return B.monthly_boss(i,met)),1,part*6)
	reward_steps(func(n):return P.monthly_reward({"round":n,"tier":tier}),summary,"%d체 격파")
	stats(summary,paid,P.monthly_reward({"round":total,"tier":tier}),"이번 만월 최고",due)
	if summary:
		var line_="기록 당시 편성   ·   "+P.calendar(summary.at).day
		section(line_)
		five(wrap,Rect2(0,y,bw,76),summary.deck,null,"history_",true)
		y+=86
	if p.monthlyLifetime:
		var all=p.monthlyLifetime
		explain("역대 최고   %s   ·   %d보스   ·   %s 피해"%[P.C.TIERS[all.get("tier","easy")].name,all.round,fmt(all.damage)])
	elif wide:explain("제한 시간은 없습니다. 격파한 보스 수가 같으면 총 피해가 큰 쪽이 최고 기록으로 남습니다.")

func turn(part):
	if app.session.get("moon_part",0)==part:return
	app.session.moon_part=part
	app.refresh(stage)

func explain(value):
	var desc=para(wrap,A.compose(value,bw-14,15,600),6,y,bw-12,15,MUTE,600,LEFT,5)
	y+=desc.size.y+11

## 어디까지 가면 얼마를 받는지 시작 전에 알려 준다. 완주하지 못해도 받는 몫이 있다는 뜻이다.
func reward_steps(value,record,unit):
	section("구간 보상","최고 기록 갱신 시 추가 지급")
	var h=66. if wide else 62.
	var box=plate(wrap,Rect2(0,y,bw,h),"plate")
	var step=bw/3.
	var got=record.round if record and record.get("tier","easy")==tier else 0
	for i in 3:
		var n=total/3*(i+1)
		var x=step*i
		if i:block(box,Rect2(x,15,1,h-30.),Color("d5e0ee") if bright else Color("46579a"))
		var done=got>=n
		var label=unit%n
		var lw=A.measure(label,14,700)
		txt(box,label,Rect2(x+4,8,step-8,22),14,AQUA if done else MUTE,720)
		if done:icon(box,"check",x+step*.5+lw*.5+11.,19,14,AQUA)
		var amount=fmt(value.call(n))
		var aw=A.measure(amount,19,900,"num")
		icon(box,"dream",x+(step-aw)*.5-4,h-20,21)
		txt(box,amount,Rect2(x+(step-aw)*.5+10,h-34,aw+8,28),19,SKY,900,LEFT,"num")
	y+=h+12

func record_row(label,value,own):
	var row=plate(wrap,Rect2(0,y,bw,50),"plate")
	txt(row,label,Rect2(16,0,bw*.34,49),15,MUTE,700,LEFT)
	txt(row,value,Rect2(bw*.36,0,bw*.64-16,49),17,SKY if own else Day.INK2 if bright else MUTE,800,RIGHT)
	y+=62

func stats(record,paid,full,label,due=0):
	if not record and not due:
		# 기록이 없을 때는 한 줄로 줄인다. 받을 보상은 바로 위 구간 보상에 있다.
		record_row(label,"기록 없음",false)
		return
	var box=plate(wrap,Rect2(0,y,bw,88),"plate")
	var name_=label+(" · "+P.C.TIERS[record.get("tier","easy")].name if record else "")
	block(box,Rect2(bw*.52,16,1,56),Color("d5e0ee") if bright else Color("46579a"))
	txt(box,name_,Rect2(16,11,bw*.5-18,24),14,MUTE,700,LEFT)
	if record:
		var big=str(record.round)
		var tw=A.measure(big,32,900,"num")
		txt(box,big,Rect2(16,34,tw+8,42),32,CREAM,900,LEFT,"num")
		txt(box,"/ %d"%total,Rect2(16+tw+10,43,80,30),17,MUTE,800,LEFT,"num")
	else:txt(box,"기록 없음",Rect2(16,36,bw*.48,38),21,Day.INK2 if bright else MUTE,800,LEFT)
	if due:
		btn(box,Rect2(bw*.54,18,bw*.46-14,52),"claim_month","%s 받기"%fmt(due),claim,"teal",17,"dream")
	else:
		var more="완주하면 +%s"%fmt(full-paid) if paid and paid<full else "받은 보상" if paid else "완주 보상"
		txt(box,more,Rect2(bw*.54,11,bw*.46-16,24),14,MUTE,700,RIGHT)
		var amount="수령 완료" if paid==P.SAFE_INT else fmt(paid if paid else full)
		var aw=A.measure(amount,25,900,"num")
		icon(box,"dream",bw-34-aw,56,27)
		txt(box,amount,Rect2(bw-20-aw,38,aw+8,36),25,SKY,900,LEFT,"num")
	y+=100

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
	var height=80 if wide else 72
	var rect=plate(wrap,Rect2(0,y,bw,height),"plate")
	var length=bw-52
	var step=length/(n-1)
	var next_target="모두 받음"
	var cy=height*.60
	var bar=Color("dfe8f3") if bright else Color("17204a")
	plate(rect,Rect2(26,cy-3,length,6),"meter",{"fill":bar,"corner":3.,"lean":0.})
	var filled=0
	for j in n:
		var at=bands[j].get("score",bands[j].get("total"))
		if at<=maxi(score,goal):filled=j
	var first=bands[0].get("score",bands[0].get("total"))
	if maxi(score,goal)>=first:plate(rect,Rect2(26,cy-3,maxf(6.,step*filled),6),"meter",{"fill":A.AQUA,"corner":3.,"lean":0.})
	for j in n:
		var row=bands[j]
		var at=row.get("score",row.get("total"))
		var cx=26+j*step
		var got=j<paid
		var lit=at<=goal or at<=score
		if j==paid:
			var gain=row.reward if mode=="oath" else P.twin_band_reward(tier,j)
			next_target="%d%s 달성 시 +%s"%[at,unit,fmt(gain)]
		plate(rect,A.center(Vector2(cx,cy),17),"tag",{"fill":A.AQUA if got else Color("ffdb3c") if lit else Color.WHITE if bright else Color("34468d"),"corner":9.,"lean":0.,"edge":1.5,"trim":Color("9fb4d3") if not got and not lit else Color.WHITE})
		if got:icon(rect,"check",cx,cy,12,Color("0d3f5c") if bright else Color.WHITE)
		txt(rect,str(at),Rect2(cx-20,cy+9,40,17),14,CREAM if lit else MUTE,850,MID,"num")
	txt(rect,"보상 구간",Rect2(14,6,bw*.4,22),14,MUTE,720,LEFT)
	txt(rect,next_target,Rect2(bw*.33,6,bw*.67-14,22),14,SKY,780,RIGHT)
	y+=height+10.

func contract():
	var st=summary
	var best=st.best.score if st.best else 0
	var ids=P.event_lineup(mode,P.season(now).index,met)
	section("시즌 보스","%d웨이브"%total)
	route(ids)
	var target=P.oath_score(tier,app.session.get("oaths",[]))
	next_reward(best,st.paid,target,"점")
	var note_="%d점   ·   %s   ·   서약 %d개"%[best,P.C.TIERS[st.best.tier].name,st.best.oaths.size()] if st.best else "기록 없음"
	record_row("시즌 최고",note_,st.best!=null)
	if wide:explain("완주한 기록만 점수로 인정됩니다. 서약을 많이 고를수록 점수가 높아집니다.")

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
		var box=plate(wrap,Rect2(i*(w+gap),y,w,h),"plate")
		plate(box,Rect2(0,0,w,5),"tag",{"fill":Color("7fb2ee") if i==0 else Color("ffc63a"),"corner":8.,"round":Vector4(1,1,0,0),"lean":0.})
		icon(box,"moon" if i==0 else "sun",23,25,27)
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
		var text="종료 시 "+P.E.TWIN_SIDE[other].short+" 기록 초기화" if clash else "%s / %d 웨이브"%[str(rec.round) if rec else "—",total]
		txt(box,text,Rect2(6,goal,w-12,27),15,ROSE if clash else col,750)
		var enter=team_ready and opened and not p.active
		btn(box,Rect2(10,h-54,w-20,44),"enter_"+side,"입장",prepare.bind(side) if enter else null,"teal" if enter and not i else "gold" if enter else "off",17,"play",null if enter else MUTE)
	y+=h+10
	next_reward(credit,summary.paid[tier],sum_,"")
	section("지금 합계   %d / %d"%[sum_,total*2],"시즌 최고  %d"%credit+from)

func action():
	var labels={"weekly":P.C.TIERS[tier].name+" 드래프트 시작","monthly":P.C.TIERS[tier].name+" 도전","oath":"서약 고르기","twin":"편성 바꾸기" if team_ready else "두 부대 편성"}
	var label=labels[mode]
	var enabled=true
	if p.active:label="진행 중인 전투 이어하기"
	elif not opened:
		label="스테이지 %d 클리어 후 개방"%P.C.TIERS.easy.unlock
		enabled=false
	elif mode=="weekly" and summary.left<1:
		label="다음 회차에 개방"
		enabled=false
	# 다음 이벤트 안내는 단추 위에 둔다. 아래에 두면 솟아 있는 모험 탭과 붙는다.
	var lead=22 if event_mode else 0
	var box=Rect2(bottom.position+Vector2(0,5+lead),Vector2(bottom.size.x,bottom.size.y-13-lead))
	btn(self,box,"prepare_mode",label,prepare.bind("") if enabled else null,"gold" if enabled else "off",19,"play" if enabled else "lock").disabled=not enabled
	if event_mode:
		var name_="쌍성 원정" if mode=="oath" else "별빛 서약"
		txt(self,"다음 이벤트   ·   "+name_,Rect2(bottom.position.x,box.position.y-22,bottom.size.x,18),13,MUTE,700,MID)

func prepare(side):
	if p.active:
		show_sheet("active")
		return
	if now>=period.end:
		app.refresh(stage)
		app.toast("새 회차가 시작되었습니다. 편성을 확인한 뒤 다시 출격해 주세요.")
		return
	var args={"mode":mode,"tier":tier,"side":side}
	if mode=="twin":show_sheet("twin_prepare" if side else "twin_party",args)
	elif mode=="oath":show_sheet("oath_prepare",args)
	else:show_sheet("prepare",args)


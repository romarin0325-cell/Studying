extends "res://ui/sheet.gd"
const Laurel=preload("res://ui/laurel.gd")
var r
var regular
var landmark=false
var short_paper=false
var result_hero=""
var h_color=A.GOLD
var rank_heroes=[]
var replay=false
var offset_y=0.
var picture
var motion=false
var go_target
var fast=false
var period_end=0
var past=false
var live_left=0
var oath_open=false

func second():
	if period_end and now>=period_end:refresh()

func review_clock():
	if regular:return
	var at=now
	var kind="draft" if r.mode=="weekly" else "rush" if r.mode=="monthly" else "event"
	var window=P.period(kind,at)
	var start=r.get("started",r.at)
	# Draft consumes the entry at pick time. Hunt records the finishing
	# window. Both alternating events pay against the season of entry.
	if kind=="event":
		past=P.season(start).id!=P.season(at).id
		oath_open=P.event_open("oath",at,p.eventFlip)
	else:
		past=P.period(kind,start if kind=="draft" else r.at).id!=window.id
		if kind=="draft":live_left=P.weekly_state(p,at).left
	period_end=window.end

func build():
	r=vm.result
	regular=r.mode=="main"
	landmark=regular and r.won and r.stage in [P.C.PART_STAGES,P.C.MAIN_STAGES] and r.deck.size()==5 and p.cleared>=r.stage
	replay=vm.get("review",false)
	review_clock()
	motion=not reduced and not replay and not vm.get("shown",false)
	vm.shown=true
	h_color=GOLD if r.won else SKY
	rank_heroes=r.byHero.keys().filter(func(id):return id in P.H)
	rank_heroes.sort_custom(func(a,b):return r.byHero[a]>r.byHero[b])
	result_hero=rank_heroes[0] if rank_heroes else ""
	var heading="방어 성공" if regular else "도전 완주"
	if landmark and r.clearReward>0:heading="새벽의 별길 완주" if r.stage==P.C.MAIN_STAGES else "달빛의 별길 완주"
	if r.mode=="twin":heading="별길 돌파"
	if r.mode=="oath":heading="서약 완수"
	if not r.won:heading="원정 종료" if r.abandoned else "방어 실패" if regular else "도전 종료"
	var label="스테이지 %02d   ·   %s"%[r.stage,r.get("location",P.chapters[r.stage-1].name)] if regular else mode_name(r.mode,r.side)+"   ·   "+P.C.TIERS[r.tier].name
	frame(heading,label,638,876,{"icon":"award" if r.won else "adventure","outside":true})
	# A group photograph takes more height than an individual portrait.
	# Keep the dispatch note on the sheet on a short 16:9 display.
	short_paper=landmark and bh<600.
	if short_paper:y=10.
	if landmark:portrait_lineup()
	else:show_leader()
	wallet_block()
	mode_record()
	study()
	stats()
	followup()
	footer()
	end()
	if vm.get("venue") and not replay:
		dim.material=null
		dim.color=Color("081426")
		preload("res://ui/afterglow.gd").mount(self,dim,vm.venue)
	if motion and r.perfect:app.cue("perfect")

func show_leader():
	var ht=158 if wide else 133
	var wrap=layer(body,Rect2(0,y-3,bw,ht),true)
	var tex="event-oath" if r.won else "event-twin"
	Day.mark(wrap,false)
	cover(wrap,tex,Rect2(0,0,bw,ht),Vector2(.87,.60),Color(1,1,1,.83))
	gradient(wrap,Rect2(0,0,bw,ht),[Color("08132923"),Color("09182e97"),Color("071328f2")],true,[0.,.36,.87])
	gradient(wrap,Rect2(0,0,bw,ht),[Color("18325028"),Color("061a3000"),Color("08152985")])
	var w=minf(ht*1.39,bw*.43)
	picture=place(wrap,Laurel.new(),Rect2(-2,2,w,ht-4)).setup(result_hero,r.won,not motion)
	var left=w-2
	var space_=bw-left-14
	if result_hero:
		var pct=roundi(r.byHero[result_hero]*100./maxf(1.,r.damage))
		tag(wrap,Rect2(left,15,58,24),"MVP",h_color,14,true)
		txt(wrap,P.H[result_hero].name,Rect2(left+68,11,space_-66,32),21,CREAM,800,LEFT,"title",1)
		txt(wrap,"기여 피해   %s   ·   %d%%"%[fmt(r.byHero[result_hero]),pct],Rect2(left,42,space_,27),16,WHITE,655,LEFT,"body",1)
		meter(wrap,Rect2(left,74,space_-3,5),pct*.01,Color(P.H[result_hero].color))
	else:
		txt(wrap,"원정 기록",Rect2(left,16,space_,39),23,CREAM,745,LEFT,"title",1)
	var label=""
	var glyph="crown" if r.perfect else "check" if r.won else "map"
	if r.perfect:label="퍼펙트 클리어"
	elif r.won:label="스테이지 클리어" if regular else "완주"
	elif r.mode=="monthly":label="보스 %d체 격파"%r.round
	else:label="%d웨이브 완료"%r.round
	var cy=ht-26
	icon(wrap,glyph,left+15,cy,32,h_color if glyph=="check" else Color.WHITE)
	txt(wrap,label,Rect2(left+36,cy-20,space_-36,40),22,h_color,825,LEFT,"body",2)
	if motion:
		pulse_in(wrap,0.,Vector2(-13,0),.28)
		glint(wrap,left+28,cy-13,12,GOLD,.74)
	line(wrap,0,ht-1,bw,Color(h_color,.53))
	y+=ht+7

func roll(node,target):
	if not motion or target<1:return
	node.text="+0"
	var tw=node.create_tween()
	tw.tween_interval(.15)
	tw.tween_method(func(v):node.text="+"+fmt(roundi(v)),.0,float(target),.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func wallet_block():
	var has_receipt=r.mode in ["weekly","monthly"]
	var retained=has_receipt and r.reward==0
	var sum_=r.paidBefore if retained else r.reward
	var awards=[["dream",sum_,SKY,"이미 수령" if retained else "꿈의결정"]]
	if regular:awards.append(["dust",r.dust,GOLD,"별가루"])
	var step=(bw+7.)/awards.size()
	for j in awards.size():
		var item=awards[j]
		var w=step-7
		var slot=plate(body,Rect2(step*j,y,w,68),"dark",{"trim":Color(item[2],.37)})
		icon(slot,item[0],32,34,38)
		txt(slot,item[3],Rect2(59,6,w-69,22),14,MUTE,610,LEFT)
		var amount=txt(slot,("" if retained else "+")+fmt(item[1]),Rect2(58,24,w-69,35),24,item[2],831,LEFT)
		if not retained:roll(amount,item[1])
	y+=74 if short_paper else 77
	if r.firstPerfect:
		prose(("첫 클리어 +%d   ·   "%r.clearReward if r.clearReward else "")+"퍼펙트 +%d"%P.G.PERFECT_REWARD,GOLD,15,MID,680,8)
	if retained:prose("최고 기록을 넘으면 오른 만큼 더 받아요.",MUTE,15)
	elif has_receipt and r.paidBefore>0:prose("기간 누적 보상   %s   →   %s"%[fmt(r.paidBefore),fmt(r.earned)],MUTE,15,MID)

func mode_record():
	match r.mode:
		"weekly":
			var best=r.get("best")
			var report=("최고 기록 갱신" if r.newBest else "최고 기록 유지") if best else "이번 회차"
			section("지난 회차" if past else report,"종료 시점 기록" if past else "입장  %d / %d 남음"%[r.left,P.E.WEEKLY_ENTRIES])
			if best:prose("%s   ·   %s"%[P.C.TIERS[best.tier].name,"완주" if best.won else "%d웨이브"%best.round],SKY,16)
		"monthly":
			var current=P.current_record(p,r.at)
			if current:
				section("지난 만월 최고" if past else "이번 만월 최고","기록 갱신" if r.newBest else "기록 유지")
				prose("%s   ·   보스 %d체   ·   총 피해 %s"%[P.C.TIERS[current.get("tier","easy")].name,current.round,fmt(current.damage)],CREAM,16)
				five(body,Rect2(0,y,bw,65),current.deck,null,"record_",true)
				y+=78
			var best=p.monthlyLifetime
			if best:prose("역대 최고   ·   %s   ·   %d보스   ·   %s 피해"%[P.C.TIERS[best.get("tier","easy")].name,best.round,fmt(best.damage)],MUTE,15)
			if not r.won and not r.abandoned:prose("보스가 코어에 닿아 도전이 끝났습니다.",ROSE,15)
		"oath":
			if past and r.won:prose("입장한 시즌의 서약 기록에 반영했어요.",AQUA,15)
			if r.won:section("서약   %d점"%r.score,"시즌 최고" if r.newBest else "")
			else:prose("서약을 완수한 기록만 점수가 남아요.",MUTE)
			if r.bands:oath_rewards()
		"twin":
			if past:prose("입장한 시즌의 쌍성 기록에 반영했어요.",AQUA,15)
			section(P.E.TWIN_SIDE[r.side].name+"   %d / %d"%[r.round,P.E.TWIN_WAVES],"시즌 최고" if r.newBest else "")
			prose("두 길 합계   %d / %d"%[r.total,P.E.TWIN_WAVES*2],AQUA,17)
			if r.bands:twin_rewards()

# Style the receipt using the actual payment lines. Never infer an award
# from the final score. A player's previous best may already have paid it.
func oath_rewards():
	var n=r.bands.size()
	var columns=mini(5,ceili(float(n)/ceili(float(n)/5.)))
	var h=72.
	var step=(bw-16.)/columns
	var height=h*ceili(float(n)/columns)+14.
	var band=plate(body,Rect2(0,y,bw,height),"dark",{"trim":Color(WHEAT,.42)})
	var i=0
	while i<n:
		var count=mini(columns,n-i)
		var origin=Vector2((bw-count*step)*.5,6+h*(i/columns))
		if i:line(band,15,origin.y,bw-30,Color(WHEAT,.24))
		for j in count:
			var item=r.bands[i+j]
			var group=layer(band,Rect2(origin.x+j*step,origin.y,step,h))
			var center=step*.5
			var glow=Color(GOLD,.46 if i+j==n-1 else .24)
			if j:line(group,0,13,center-10,Color(WHEAT,.5))
			if j<count-1:line(group,center+10,13,center-10,Color(WHEAT,.5))
			haze(group,center,13,53,35,glow)
			icon(group,"star",center,13,21 if i+j==n-1 else 16,GOLD)
			txt(group,"%d점"%item.score,Rect2(0,21,step,22),15,A.ICE,630)
			txt(group,"+"+fmt(item.reward),Rect2(0,41,step,26),18,GOLD,790)
			if motion:pulse_in(group,.15+(i+j)*.058,Vector2(0,-6),.22)
		i+=count
	y+=height+12

func twin_rewards():
	var amounts={}
	for grant in r.bands:
		if not amounts.has(grant.tier):amounts[grant.tier]={}
		amounts[grant.tier][grant.total]=grant.reward
	var tiers=P.C.TIER_IDS.filter(func(k):return k in amounts)
	var totals=P.E.TWIN_BANDS.map(func(value):return value.total)
	var height=45.+35*tiers.size()
	var strip=plate(body,Rect2(0,y,bw,height),"dark",{"trim":Color(WHEAT,.4)})
	var prefix=clampf(bw*.22,76.,104.)
	var step=(bw-prefix-9.)/totals.size()
	txt(strip,"난이도",Rect2(0,4,prefix,28),14,MUTE,640)
	for i in totals.size():
		txt(strip,"합계 %d"%totals[i],Rect2(prefix+step*i,4,step,28),15,A.ICE,675)
	line(strip,12,33,bw-24,Color(WHEAT,.32))
	var accent={"easy":A.MINT,"hard":A.GOLD,"abyss":A.LILAC}
	var seq=0
	for j in tiers.size():
		var id=tiers[j]
		var col=accent.get(id,CREAM)
		var cy=51+j*35
		if j:line(strip,13,cy-17,bw-26,Color(MUTE,.13))
		txt(strip,P.C.TIERS[id].name,Rect2(0,cy-16,prefix,32),16,col,690)
		for i in totals.size():
			var amount=amounts[id].get(totals[i],0)
			var cell=Rect2(prefix+step*i,cy-16,step,32)
			if not amount:
				txt(strip,"—",cell,14,Color(MUTE,.55))
				continue
			var group=layer(strip,cell)
			haze(group,step*.5,16,step*1.14,33,Color(col,.16))
			txt(group,"+"+fmt(amount),Rect2(1,0,step-2,32),17,GOLD,755)
			if motion:pulse_in(group,.13+seq*.06,Vector2(-6,0),.24)
			seq+=1
	y+=height+12.

func study():
	var n=r.bond.size()
	if n:
		var step=minf(91.,bw/n)
		var width=n*step
		var opened=""
		var height=minf(54. if short_paper else 61.,step-9)
		section("동료 호감도")
		for i in n:
			var row=r.bond[i]
			var cx=(bw-width)*.5+step*(i+.5)
			var cb=show_sheet.bind("memory",{"id":row.id}) if row.opened else show_sheet.bind("bond",{"id":row.id})
			var face=portrait(body,row.id,cx,y+height*.5,height,"bond_"+row.id,cb)
			txt(body,"+%d"%row.points,Rect2(cx-step*.5,y+height+1,step,24),16,AQUA,760)
			if row.hearts:
				icon(face,"heart",height*.88,height*.87,22.)
				if motion:glint(face,height*.83,height*.75,16,GOLD,.82)
			if row.opened and not opened:opened=row.id
			if motion:pulse_in(face,.17+i*.055,Vector2(0,8),.2)
		y+=height+(29. if short_paper else 34.)
		if opened:row_button("memory","인연 이야기 열림   ·   보기",show_sheet.bind("memory",{"id":opened}),"royal","love")
	var star=r.star
	if star:
		var spec=P.G.CONSTELLATIONS.filter(func(e):return e.id==star.constellation)[0]
		var block_=plate(body,Rect2(0,y,bw,46),"veil")
		icon(block_,"star",24,23,24,GOLD)
		txt(block_,"별의 서재   ·   "+spec.name,Rect2(46,0,bw-133,46),16,WHITE,670,LEFT)
		txt(block_,"%d / %d"%[star.stars,star.of],Rect2(bw-88,0,72,46),17,GOLD,760,RIGHT)
		y+=56
		if star.completed:row_button("artwork","루미의 그림 보기",show_sheet.bind("artwork",{"id":star.completed}),"royal","image")
	if r.get("requestsDone",[]):
		section("부탁 완료")
		for key in r.requestsDone:
			if not key in P.Q:continue
			var q=P.Q[key]
			var paid=key in P.request_state(p,now).claimed
			var mark=click(body,Rect2(0,y,bw,52),"request_"+key,show_sheet.bind("bond",{"id":q.hero}) if paid else show_sheet.bind("request",{"id":key}),"plate" if paid else "jade")
			portrait(mark,q.hero,28,26,41)
			txt(mark,q.title,Rect2(58,0,bw-113,52),16,CREAM,700,LEFT)
			if paid:txt(mark,"수령",Rect2(bw-55,0,51,52),15,MUTE,655)
			else:icon(mark,"check",bw-28,26,22,AQUA)
			y+=58
		if r.requestsDone.any(func(id):return not id in P.request_state(p,now).claimed):prose("홈에서도 감사 인사를 받을 수 있어요.",MUTE,14)

func stats():
	var strip=plate(body,Rect2(0,y,bw,65),"veil")
	var labels_=["처치","총 피해","전투 시간"]
	var values=[fmt(r.kills),fmt(r.damage),duration(r.seconds*1000)]
	for i in 3:
		var step=bw/3.
		txt(strip,labels_[i],Rect2(step*i+3,6,step-6,23),14,MUTE,625)
		txt(strip,values[i],Rect2(step*i+3,27,step-6,30),18,CREAM,790)
		if i>0:block(strip,Rect2(step*i,14,1,37),Color("7497b043"))
	y+=73 if short_paper else 77
	if rank_heroes.size()>1:
		var list=vm.get("contributors",false)
		row_button("contributors","피해 기여도 접기" if list else "동료별 피해 기여도",change_report,"dark","list",16,43)
		if list:
			for id in rank_heroes:
				var cx=21
				var info=P.H[id]
				var amount=r.byHero[id]
				var percent=amount/maxf(r.damage,1.)
				portrait(body,id,cx,y+24,40)
				txt(body,info.name,Rect2(52,y+1,bw*.47-55,26),16,WHITE,700,LEFT)
				txt(body,"%s  ·  %.1f%%"%[fmt(amount),percent*100.],Rect2(bw*.43,y+1,bw*.57-7,26),16,GOLD,685,RIGHT)
				meter(body,Rect2(53,y+34,bw-62,5),percent,Color(info.color))
				y+=52
			space(6)

func change_report():
	vm.contributors=not vm.get("contributors",false)
	refresh()

func followup():
	if regular and r.won:
		if r.unlocked:
			for id in r.unlocked:
				var key=id if id is String else id.get("id","")
				if key in P.H:
					choice_row("new_"+key,P.H[key].name+" 합류","동료 정보 보기",show_sheet.bind("hero",{"id":key}),true,"collection")
		if r.partOpened:prose("2부 새벽의 별길과 새벽 온실이 열렸어요.",GOLD,17)
		if not r.perfect and not r.stage in p.perfect:
			prose("코어 피해 없이 다시 클리어하면 퍼펙트 보상 +%d"%P.G.PERFECT_REWARD,SKY,15,LEFT,520,6 if short_paper else 10)
		if feature("dispatch"):
			if r.clearReward and P.dispatch_slots(P.unlock_stage(p))>P.dispatch_slots(P.unlock_stage(p)-1):
				prose("새 파견 슬롯이 열렸어요.",AQUA,15)
			prose("파견 보상 +%d%%"%(P.level_of(p.cleared)*5),MUTE,15,MID,580,0)
	elif not r.won:
		prose("동료를 키우거나 배치를 바꿔 다시 도전하세요." if regular else "동료와 유물을 키워 더 높은 기록에 도전하세요.",MUTE,15,MID,580,4)

func footer():
	var collection=["grow","동료 강화",app.go.bind("collection")]
	var okay=["finish","확인",dismiss,"gold"]
	if replay:
		primary("확인")
	elif r.won and regular and P.ftue_next(p)=="firstTen":
		primary("새 동료 만나러 가기",app.go.bind("summon",{"banner":"normal"},true),"first_ten","gold","summon")
	elif r.won and regular and r.stage<P.C.MAIN_STAGES:
		actions(collection,["next_stage","다음 스테이지",next_level,"gold","next"])
	elif r.mode=="weekly":
		var repeat_text=("새 회차" if past else "재도전")+" · %d회 남음"%live_left
		actions(["retry",repeat_text,retry] if live_left else collection,okay,.56)
	elif r.mode=="oath" and oath_open:actions(collection,["retry","새 시즌 도전" if past else "다시 도전",retry])
	elif r.mode=="monthly":actions(["finish","기록 확인",dismiss],["retry","새 회차 도전" if past else "다시 도전",retry])
	elif regular and not r.won:
		actions(collection,["retry","다시 도전",retry])
	else:actions(collection,okay)

func retry():
	if period_end and now>=period_end:
		refresh()
		return
	var mode_=r.mode
	var stage_=r.stage if regular else mini(p.cleared+1,P.C.MAIN_STAGES)
	var tier_=r.tier
	app.close()
	if mode_=="oath" and not P.event_open(mode_,now,p.eventFlip):
		app.toast("이벤트가 교대했어요.")
		return
	app.open("oath_prepare" if mode_=="oath" else "prepare",{"mode":mode_,"stage":stage_,"tier":tier_})

func next_level():
	var next=r.stage+1
	app.close()
	app.guide.advance_stage(next)


# A compact contact print. Keep rewards, earned affection, contributors
# and navigation accessible even if the player never opens the large plate.
func portrait_lineup():
	var day=r.stage==P.C.MAIN_STAGES
	var ht=207. if wide else 167.
	var bounds=Rect2(0,0,bw,ht)
	var holder=layer(body,Rect2(0,y-3,bw,ht),true)
	var photo=click(holder,bounds,"photo",show_sheet.bind("postcard",{"stage":r.stage,"result":r}))
	photo.no_zoom=true
	Day.mark(photo,false)
	cover(photo,"bright-garden" if day else "garden",bounds,Vector2(.5,.024),Color("fff2de") if day else Color.WHITE)
	gradient(photo,bounds,[Color("130e2c66"),Color("1d0a2400"),Color("090d228a"),Color("041328ff")],false,[0.,.46,.71,.96])
	var crew=r.deck.duplicate()
	if result_hero in crew:
		crew.erase(result_hero)
		crew.insert(2,result_hero)
	var step=bw/5.12
	var level=ht-44.
	for i in [0,4,1,3,2]:
		var id=crew[i]
		var dist=abs(i-2)
		var pos=Vector2(bw*.5+step*(i-2),level-dist*8.)
		var rect=Rect2(pos.x-step*.65,0,step*1.3,pos.y-(7.+dist*3.))
		rect.position.y=pos.y-rect.size.y
		image(photo,A._light,A.center(pos,Vector2(step*1.24,step*.24)),Color("1e0f24e9"))
		if i==2:haze(photo,pos.x,pos.y-.4*step,step*2.,step*2.2,Color(GOLD,.48))
		var actor=art(photo,A.figure(id),rect,Vector2(.5,1.))
		actor.material=preload("res://ui/figure.gd").print_material()
		if motion:pulse_in(actor,.08+.081*(2.-dist),Vector2(0,19),.34)
		if id==result_hero:
			icon(photo,"crown",actor.position.x+actor.size.x*.5,clampf(actor.position.y*.75,11.,32.),25.)
	gradient(photo,Rect2(0,level-11.,bw,55.),[Color("06112600"),Color("071228d5"),Color("071328ff")],false,[0.,.32,1.])
	var badge="퍼펙트" if r.perfect else "코어 %d"%maxi(0,r.get("core",0))
	var label="동료 5명"
	if result_hero:label="MVP  "+P.H[result_hero].name+"  %d%%"%roundi(r.byHero[result_hero]*100./maxf(1.,r.damage))
	txt(photo,label+"   ·   "+badge,Rect2(9,ht-38,bw-143,32),17,CREAM,720,LEFT,"body",1)
	icon(photo,"eye",bw-108,ht-22,20,GOLD)
	txt(photo,"기념사진 보기",Rect2(bw-94,ht-39,86,34),16,GOLD,715,RIGHT)
	line(photo,0,ht-1.,bw,Color(GOLD,.71))
	y+=ht+7.

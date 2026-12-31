extends "res://ui/sheet.gd"
const Doll=preload("res://ui/figure.gd")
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
	if not r.won:heading="전투 종료" if r.abandoned else "방어 실패" if regular else "도전 종료"
	var label="스테이지 %02d   ·   %s"%[r.stage,r.get("location",P.chapters[r.stage-1].name)] if regular else mode_name(r.mode,r.side)+"   ·   "+P.C.TIERS[r.tier].name
	if wide:frame(heading,label,1164,804,{"outside":true,"aside":566.,"bare":true,"head":136.,"pad":30.})
	else:frame(heading,label,638,876,{"icon":"award" if r.won else "adventure","outside":true,"mark":false}) # 밑줄은 아래 그림의 큰 글자에만 긋는다
	if wide:headline(heading,label)
	else:
		# A group photograph takes more height than an individual portrait.
		# Keep the dispatch note on the sheet on a short 16:9 display.
		short_paper=landmark and bh<600.
		if short_paper:y=10.
		if landmark:portrait_lineup()
		else:show_leader()
	wallet_block()
	mode_record()
	study()
	foe_row()
	advise()
	stats()
	followup()
	footer()
	if wide:
		fit_aside(640.)
		if landmark:lineup_pane()
		else:leader_pane()
	end()
	if vm.get("venue") and not replay:
		dim.material=null
		dim.color=Color("dcecfa") if bright else Color("141d48")
		preload("res://ui/afterglow.gd").mount(self,dim,vm.venue)
	if motion and r.perfect:app.cue("perfect")

func verdict(heading):
	if landmark and r.clearReward>0:return heading
	if r.perfect:return "퍼펙트 클리어"
	if r.won:return "스테이지 클리어" if regular else heading if r.mode in ["oath","twin"] else "완주"
	if r.mode=="monthly":return "보스 %d체 격파"%r.round if r.round>0 else "첫 보스 방어 실패"
	return "%d웨이브까지 방어"%r.round if r.round>0 else "1웨이브 도달"

func share():
	return roundi(r.byHero[result_hero]*100./maxf(1.,r.damage)) if result_hero else 0

# 넓은 창의 머리. 어디서 어떤 결과를 냈는지 한눈에 읽힌다.
func headline(heading,label):
	var title=verdict(heading)
	if regular and not r.won:
		label+="   ·   "+title
		title=heading
	var x=0.
	var kick=txt(top_bar,label,Rect2(2,20,bw-60.,24),17,MUTE,760,LEFT)
	if r.perfect:
		x=A.measure(label,17,760)+18.
		for i in 3:
			var s=image(top_bar,A.icon("star"),A.center(Vector2(x+13.+i*27.,31.),25.),Color("ffc21f"))
			if motion:pulse_in(s,.30+i*.10,Vector2(0,-20),.20)
	var px=52
	while px>30 and A.measure(title,px,900,"slant")>bw-14.:px-=1
	var tw=A.measure(title,px,900,"slant")
	marker(top_bar,-3.,50.+px*.98,tw+16.,px*.36,(A.LEMON if bright else Color("2b8dbd")) if r.won else Color("c9d6e8") if bright else Color("4b5b97"))
	var head=txt(top_bar,title,Rect2(0,50,bw,px*1.4),px,WHITE,900,LEFT,"slant")
	if motion:
		pulse_in(kick,.04,Vector2(24,0),.22)
		pulse_in(head,.10,Vector2(44,0),.28)

# 넓은 창의 왼쪽. 가장 활약한 동료를 크게 세운다.
func leader_pane():
	var h=aside_box.size.y
	var w=aside-14.
	var navy=Color("14204f") if r.won else Color("1a2340")
	var band=A.LEMON if r.perfect else A.AQUA if r.won else Color("8fa0c4")
	if not result_hero:
		var site=A.scenery(P.chapters[r.stage-1],true) if regular else A.texture({"weekly":"mode-draft","monthly":"mode-moon","oath":"mode-oath","twin":"mode-twin"}.get(r.mode,"mode-draft"))
		stage_art(site,band,{"wash":Color(navy,.80),"wash_axis":Vector2(0,1),"wash_from":.45,"wash_to":1.05,"gray":0. if r.won else .75})
		return
	picture=stage_art(A.texture("place-garden"),band,{"wash":Color(navy,.93),"wash_axis":Vector2(0,1),"wash_from":.53,"wash_to":.88,"gray":0. if r.won else .72})
	var foot_x=w-h*SLOPE
	var n=minf(foot_x-10.,h-204.)
	var box=Rect2((foot_x-n)*.5+18.,(h-168.-n)*.59,n,n)
	image(aside_box,A._light,A.center(Vector2(box.get_center().x,box.end.y-4.),Vector2(n*.92,n*.20)),Color(.06,.10,.28,.42))
	var doll=Doll.new().configure(aside_box,result_hero,box,reduced)
	click(aside_box,box,"cheer",doll.hop).no_zoom=true
	var low=layer(aside_box,Rect2(28,h-168.,foot_x-36.,150))
	Day.mark(low,false)
	var info=P.H[result_hero]
	pin(low,0,0,"MVP",GOLD if r.won else SKY,15,true,27)
	var px=42
	while px>26 and A.measure(info.name,px,900,"title")>low.size.x-4.:px-=1
	txt(low,info.name,Rect2(-2,30,low.size.x+4.,px*1.36),px,WHITE,900,LEFT,"title")
	var room=minf(low.size.x-14.,250.)
	txt(low,"피해 %s"%fmt(r.byHero[result_hero]),Rect2(0,92,room*.7,24),16,Color("dbe6ff"),720,LEFT)
	txt(low,"%d%%"%share(),Rect2(room*.55,86,room*.45,32),25,WHITE,900,RIGHT,"num")
	meter(low,Rect2(0,122,room,8),share()*.01,A.LEMON if r.won else SKY,null if bright else Color("55669f"))
	if motion:
		pulse_in(picture,0.,Vector2(-34,0),.30)
		pulse_in(low,.16,Vector2(-26,0),.26)
		if r.won:
			var hop_=doll.create_tween()
			hop_.tween_interval(.55)
			hop_.tween_callback(doll.hop)

# 두 큰 고비(18, 36)에서는 함께 싸운 다섯이 모여 선다. 누르면 기념사진을 크게 본다.
func lineup_pane():
	var day=r.stage==P.C.MAIN_STAGES
	var h=aside_box.size.y
	var w=aside-14.
	var slant=h*SLOPE
	stage_art(A.texture("map-4" if day else "map-2"),A.LEMON,{"dusk":0. if bright else 1.,"wash":Color("14204f",.86),"wash_axis":Vector2(0,1),"wash_from":.70,"wash_to":1.02})
	var crew=r.deck.duplicate()
	if result_hero in crew:
		crew.erase(result_hero)
		crew.push_front(result_hero)
	# [가로(그 높이의 판 폭 대비), 세로, 크기] 뒤에서 앞으로 그린다.
	var seats=[[.50,.845,.46],[.18,.63,.35],[.82,.63,.35],[.34,.43,.31],[.72,.43,.31]]
	var photo=click(aside_box,Rect2(0,0,w-slant*.5,h),"photo",show_sheet.bind("postcard",{"stage":r.stage,"result":r}))
	photo.no_zoom=true
	for i in [3,4,1,2,0]:
		if i>=crew.size():continue
		var seat=seats[i]
		var n=w*seat[2]
		var foot_y=h*seat[1]
		var at=Vector2(24.+(w-slant*seat[1]-48.)*seat[0],foot_y)
		image(aside_box,A._light,A.center(at,Vector2(n*.88,n*.19)),Color(.08,.13,.32,.46))
		var actor=art(aside_box,A.figure(crew[i]),Rect2(at.x-n*.5,at.y-n+3.,n,n),Vector2(.5,1.))
		actor.material=Doll.print_material()
		if i==0 and result_hero:icon(aside_box,"crown",at.x,at.y-n-9.,34)
		if motion:pulse_in(actor,.06+.09*(4-i),Vector2(0,26),.34)
	move_child_front(aside_box,photo)
	var low=layer(aside_box,Rect2(28,h-92.,w-slant-60.,74))
	Day.mark(low,false)
	if result_hero:
		var cw=pin(low,0,0,"MVP",GOLD,14,true,25)
		txt(low,P.H[result_hero].name+"   %d%%"%share(),Rect2(cw+10,-3,low.size.x-cw,30),20,WHITE,850,LEFT)
	icon(low,"eye",9,51,20,WHITE)
	txt(low,"기념사진 보기",Rect2(27,38,180,26),16,WHITE,780,LEFT)

func move_child_front(parent,node):parent.move_child(node,-1)

# 세로 화면. 오른쪽에 가장 활약한 동료의 얼굴, 왼쪽에 결과를 둔다.
func show_leader():
	var ht=clampf(bh*.27,150.,196.)
	var wrap=layer(body,Rect2(0,y-3,bw,ht))
	Day.mark(wrap,bright)
	var won=r.won
	var fog=(Color("e6f6fd") if won else Color("e8edf5")) if bright else (Color("2a3a86") if won else Color("232c5e"))
	plate(wrap,Rect2(0,0,bw,ht),"tag",{"fill":fog,"corner":9.,"lean":0.,"facet":0.,"drop":Color.TRANSPARENT})
	var aw=bw*.66
	if result_hero:
		picture=cutout(wrap,A.texture("place-garden"),Rect2(bw-aw,0,aw,ht),0.,9.,Vector2(.5,.5),{"round":Vector4(0,1,1,0),"wash":fog,"wash_axis":Vector2(-1.,0.),"wash_from":.52,"wash_to":.86,"gray":0. if won else .7})
		var doll=Doll.new().configure(wrap,result_hero,Rect2(bw*.57,9.,bw*.42,ht-19.),reduced)
		if motion:
			pulse_in(picture,0.,Vector2(24,0),.28)
			if won:doll.hop()
	else:
		var site=A.scenery(P.chapters[r.stage-1],true) if regular else {"weekly":"mode-draft","monthly":"mode-moon","oath":"mode-oath","twin":"mode-twin"}.get(r.mode,"mode-draft")
		cutout(wrap,site,Rect2(0,0,bw,ht),0.,9.,Vector2(.5,.14) if regular else Vector2(.7,.45),{"wash":fog,"wash_axis":Vector2(-1.,0.),"wash_from":.45,"wash_to":.95,"gray":0. if won else .7,"dusk":0. if bright else 1.})
	var left=16.
	var space_=bw*.58
	var label=verdict("방어 성공")
	var px=30
	while px>19 and A.measure(label,px,900,"slant")>space_-6.:px-=1
	var tw=A.measure(label,px,900,"slant")
	var top=ht*.19
	marker(wrap,left-3.,top+px*.97,tw+11.,px*.36,(A.LEMON if bright else Color("2b8dbd")) if won else Color("c9d6e8") if bright else Color("4b5b97"))
	var head=txt(wrap,label,Rect2(left,top,space_+10.,px*1.4),px,WHITE,900,LEFT,"slant")
	if motion:pulse_in(head,.08,Vector2(20,0),.24)
	if r.perfect:
		for i in 3:
			var s=image(wrap,A.icon("star"),A.center(Vector2(left+11.+i*23.,ht*.125),21.),Color("ffc21f"))
			if motion:pulse_in(s,.18+i*.08,Vector2(0,-14),.20)
	if result_hero:
		var my=ht*.55
		var room=bw*.43
		var cw=pin(wrap,left,my,"MVP",GOLD if won else SKY,14,true,22)
		txt(wrap,P.H[result_hero].name,Rect2(left+cw+8,my-3,room-cw+14.,27),17,WHITE,840,LEFT)
		meter(wrap,Rect2(left,my+34,room,7),share()*.01,SKY,Color("c0cee4") if bright else null)
		txt(wrap,"피해 %s"%fmt(r.byHero[result_hero]),Rect2(left,my+45,room*.74,22),14,MUTE,720,LEFT)
		txt(wrap,"%d%%"%share(),Rect2(left+room*.6,my+43,room*.4,24),18,WHITE,900,RIGHT,"num")
	y+=ht+9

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
	# 받지 않은 재화는 +0으로 적지 않고 칸을 비운다.
	awards=awards.filter(func(item):return item[1]>0)
	if awards.is_empty():return
	var step=(bw+7.)/awards.size()
	# 첫 클리어와 퍼펙트 보상은 받은 칸 안에서 바로 풀어 준다.
	var why=("첫 클리어 %s + 퍼펙트 %d"%[fmt(r.clearReward),P.G.PERFECT_REWARD] if r.clearReward else "퍼펙트 클리어 보너스") if r.firstPerfect else ""
	if wide:
		y=8.
		for j in awards.size():
			var item=awards[j]
			var w=step-7
			var slot=plate(body,Rect2(step*j,y,w,96),"dark")
			icon(slot,item[0],46,48,54)
			var tall_=item[0]=="dream" and why
			txt(slot,item[3],Rect2(86,9 if tall_ else 16,w-94,22),15,MUTE,680,LEFT)
			var amount=txt(slot,("" if retained else "+")+fmt(item[1]),Rect2(85,26 if tall_ else 34,w-93,44),33,item[2],900,LEFT,"num")
			if tall_:txt(slot,why,Rect2(86,69,w-92,20),13,MUTE,680,LEFT)
			if not retained:roll(amount,item[1])
			if motion:pulse_in(slot,.16+j*.07,Vector2(0,14),.24)
		y+=106.
		awards=[]
	var tall=86. if why else 68.
	for j in awards.size():
		var item=awards[j]
		var w=step-7
		var slot=plate(body,Rect2(step*j,y,w,tall),"dark")
		var told=item[0]=="dream" and why
		var lift=0. if told or not why else 9.
		icon(slot,item[0],32,34+lift,38)
		txt(slot,item[3],Rect2(59,6+lift,w-69,22),14,MUTE,610,LEFT)
		var amount=txt(slot,("" if retained else "+")+fmt(item[1]),Rect2(58,24+lift,w-69,35),24,item[2],831,LEFT)
		if told:txt(slot,why,Rect2(8,59,w-16,21),13,MUTE,680,MID,"body",0,0,true)
		if not retained:roll(amount,item[1])
	if not wide:y+=tall+(6 if short_paper else 9)
	if retained:prose("최고 기록을 갱신하면 늘어난 만큼 보상을 더 받습니다.",MUTE,15)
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
			if past and r.won:prose("해당 시즌의 서약 기록에 반영되었습니다.",AQUA,15)
			if r.won:section("서약   %d점"%r.score,"시즌 최고" if r.newBest else "")
			else:prose("완주한 기록만 점수로 인정됩니다.",MUTE)
			if r.bands:oath_rewards()
		"twin":
			if past:prose("해당 시즌의 쌍성 기록에 반영되었습니다.",AQUA,15)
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
	var band=plate(body,Rect2(0,y,bw,height),"dark")
	var i=0
	while i<n:
		var count=mini(columns,n-i)
		var origin=Vector2((bw-count*step)*.5,6+h*(i/columns))
		if i:line(band,15,origin.y,bw-30,Color(WHEAT,.24))
		for j in count:
			var item=r.bands[i+j]
			var group=layer(band,Rect2(origin.x+j*step,origin.y,step,h))
			var center=step*.5
			if j:line(group,0,13,center-10,Color(WHEAT,.5))
			if j<count-1:line(group,center+10,13,center-10,Color(WHEAT,.5))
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
	var strip=plate(body,Rect2(0,y,bw,height),"dark")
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
		if r.requestsDone.any(func(id):return not id in P.request_state(p,now).claimed):prose("감사 인사는 홈에서도 받을 수 있습니다.",MUTE,14)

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
		# 진 뒤에는 누가 얼마나 싸웠는지가 가장 쓸모 있으므로 넓은 창에서는 펼쳐 둔다.
		# 추천 편성이 있으면 그 줄이 먼저 보이도록 접어 둔다.
		var list=vm.get("contributors",wide and not r.won and y<250. and not advice)
		vm.contributors=list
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
				# 동료 색이 옅으면 흰 판에서 막대가 사라진다. 낮에는 색을 진하게 쓴다.
				var hue=Color(info.color)
				if bright:hue=Color.from_hsv(hue.h,minf(1.,hue.s*1.25+.16),minf(hue.v,.90))
				meter(body,Rect2(53,y+34,bw-62,5),percent,hue)
				y+=52
			space(6)

## 어디까지 갔는지. 보스에게 졌으면 남은 생명력을 그대로 보여 준다.
func foe_row():
	var foe=r.get("foe",{})
	if r.won or not foe:return
	var row=plate(body,Rect2(0,y,bw,58),"veil")
	image(row,A.boss(foe.id),A.center(Vector2(32,29),44))
	txt(row,P.C.BOSSES[foe.id].name,Rect2(64,6,bw*.5-60,26),16,CREAM,820,LEFT)
	txt(row,"남은 생명력",Rect2(bw*.45,7,bw*.55-68,24),13,MUTE,640,RIGHT)
	txt(row,"%d%%"%ceili(foe.left*100.),Rect2(bw-66,5,54,27),20,ROSE,860,RIGHT,"num")
	meter(row,Rect2(64,38,bw-78,7),foe.left,A.CORAL)
	y+=66

## 다음 도전에 붙는 보너스.
func retry_row():
	var lift=roundi(P.G.RETRY.step*r.retry*100.)
	var top=r.retry>=int(P.G.RETRY.max)
	var row=plate(body,Rect2(0,y,bw,58),"jade")
	icon(row,"upgrade",28,29,24,AQUA)
	txt(row,"재도전 보너스",Rect2(52,7,bw-170,25),16,CREAM,820,LEFT)
	txt(row,"다음 도전부터 모든 동료에게 적용" if not top else "모든 동료에게 적용 · 최대",Rect2(52,30,bw-170,20),13,MUTE,620,LEFT)
	var gain="+%d%%"%lift
	var gw=A.measure(gain,24,880,"num")
	txt(row,gain,Rect2(bw-14.-gw-4.,0,gw+4.,58),24,AQUA,880,RIGHT,"num")
	txt(row,"공격력",Rect2(bw-gw-84.,1,62,58),14,CREAM,760,RIGHT)
	y+=66

## 지금 편성보다 이 보스에게 훨씬 잘 맞는 편성이 있을 때만 권한다. 누르면 그 편성으로 바꾸고 출격 준비를 연다.
var advice=null
func advise():
	# 화면을 다시 그릴 때마다 셈하지 않도록 한 번만 구한다.
	if advice!=null:return
	advice={}
	if r.won or replay or not regular or r.get("retry",0)<1:return
	advice=P.advice(p,r.stage,p.deck,p.equipped,feature("relic"))

func advice_row():
	if not advice:return
	var row=click(body,Rect2(0,y,bw,58),"advice",adopt.bind(advice.ids,advice.relics),"plate")
	icon(row,"auto",28,29,24,SKY)
	var face=minf(40.,(bw-168.)/5.)
	for i in 5:portrait(row,advice.ids[i],bw-32.-(face+3.)*(4-i)-face*.5,29.,face)
	var roomy=bw>440.
	txt(row,"추천 편성",Rect2(52,7 if roomy else 0,92,25 if roomy else 58),16,CREAM,820,LEFT)
	if roomy:txt(row,"이 보스에게 더 강한 조합",Rect2(52,30,bw*.4,20),13,MUTE,620,LEFT)
	icon(row,"next",bw-16,29,15,MUTE)
	y+=66

func adopt(ids,gear):
	if act("loadout",{"ids":ids,"relics":gear}).ok:retry()

func change_report():
	vm.contributors=not vm.contributors
	refresh()

func followup():
	if regular and r.won:
		if r.unlocked:
			for id in r.unlocked:
				var key=id if id is String else id.get("id","")
				if key in P.H:
					choice_row("new_"+key,P.H[key].name+" 합류","동료 정보 보기",show_sheet.bind("hero",{"id":key}),true,"collection")
		if r.partOpened:prose("2부 '새벽의 별길'과 새벽 온실이 해금되었습니다.",GOLD,17)
		if not r.perfect and not r.stage in p.perfect:
			prose("코어 피해 없이 다시 클리어하면 퍼펙트 보상 +%d"%P.G.PERFECT_REWARD,SKY,15,MID,620,6 if short_paper else 10)
		if feature("dispatch"):
			if r.clearReward and P.dispatch_slots(P.unlock_stage(p))>P.dispatch_slots(P.unlock_stage(p)-1):
				prose("파견 슬롯이 추가되었습니다.",AQUA,15)
			if r.clearReward:prose("파견 보상이 +%d%%로 올랐습니다."%(P.level_of(p.cleared)*5),MUTE,15,MID,580,0)
	elif not r.won:
		if regular and r.get("retry",0)>0:
			retry_row()
			advice_row()
		else:prose("동료를 강화하거나 배치를 바꿔 다시 도전해 보세요." if regular else "동료와 유물을 강화해 더 높은 기록에 도전해 보세요.",MUTE,15,MID,580,4)

func footer():
	var collection=["grow","동료 강화",app.go.bind("collection")]
	var okay=["finish","확인",dismiss,"gold"]
	if replay:
		primary("확인")
	elif r.won and regular and P.ftue_next(p)=="firstTen":
		primary("새 동료 소환하기",app.go.bind("summon",{"banner":"normal"},true),"first_ten","gold","summon")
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
		app.toast("새 이벤트가 시작되었습니다.")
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
	Day.mark(photo,bright)
	cutout(photo,"map-4" if day else "map-2",bounds,0.,9.,Vector2(.5,.35),{"dusk":0. if bright else 1.})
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
		image(photo,A._light,A.center(pos,Vector2(step*1.24,step*.24)),Color(.10,.17,.36,.5))
		var actor=art(photo,A.figure(id),rect,Vector2(.5,1.))
		actor.material=preload("res://ui/figure.gd").print_material()
		if motion:pulse_in(actor,.08+.081*(2.-dist),Vector2(0,19),.34)
		if id==result_hero:
			icon(photo,"crown",actor.position.x+actor.size.x*.5,clampf(actor.position.y*.75,11.,32.),25.)
	var badge="퍼펙트" if r.perfect else "코어 %d"%maxi(0,r.get("core",0))
	var label="동료 5명"
	if result_hero:label="MVP  "+P.H[result_hero].name+"  %d%%"%roundi(r.byHero[result_hero]*100./maxf(1.,r.damage))
	var foot_=plate(photo,Rect2(0,ht-38,bw,38),"royal",{"lean":0.,"corner":9.,"round":Vector4(0,0,1,1),"drop":Color.TRANSPARENT})
	txt(foot_,label+"   ·   "+badge,Rect2(13,0,bw-150,38),15,WHITE,780,LEFT)
	icon(foot_,"eye",bw-112,19,18)
	txt(foot_,"기념사진 보기",Rect2(bw-98,0,88,38),14,WHITE,780,RIGHT)
	y+=ht+7.

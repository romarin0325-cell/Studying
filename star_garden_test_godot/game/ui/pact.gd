extends "res://ui/sheet.gd"
## Commit only a complete pair. Visiting an item, returning to a tab, or
## rotating a display preserves the independent edit buffer for both teams.
var mode="oath"
var tier="easy"
var info
var until=0
var party={}
var focus="left"
var tab="deck"
var ids=[]
var problem=""
var side=""

func build():
	mode="oath" if page_id=="oath_prepare" else "twin"
	tier=vm.get("tier",app.session.get("tier","easy"))
	info=P.C.TIERS[tier]
	until=P.period("event",now).end
	if not vm.has("until"):vm.until=until
	side=vm.get("side","")
	if p.active or now>=vm.until or not P.event_open(mode,now,p.eventFlip):
		frame("이벤트",mode_name(mode),470,400)
		prose("진행 중인 원정을 먼저 마쳐 주세요." if p.active else "이벤트가 교대했어요. 바뀐 별길을 확인하세요.",CREAM)
		primary()
		end()
		return
	match page_id:
		"oath_prepare":oath()
		"twin_prepare":twin()
		"twin_party":editor()

func second():
	if now>=until and app.top()==self:refresh()

func route():
	var bosses=P.event_lineup(mode,P.season(now).index,P.met_bosses(p),side)
	var gap=8.
	var w=(bw-gap*(bosses.size()-1))/bosses.size()
	for j in bosses.size():
		var key=bosses[j]
		var enemy=P.C.BOSSES[key]
		var c=click(body,Rect2(j*(w+gap),y,w,82),"boss_"+str(j),show_sheet.bind("glossary",{"text":enemy.trait,"title":enemy.name}),"dark")
		var h=minf(69.,w*.52)
		image(c,A.boss(key),A.center(Vector2(w*.26,42),h))
		txt(c,"%d웨이브"%((j+1)*3),Rect2(w*.48,12,w*.5-6,23),14,WHEAT,660)
		txt(c,enemy.name,Rect2(w*.46,34,w*.54-6,31),17,WHITE,720)
	y+=94

func oath():
	if not app.session.has("oaths"):app.session.oaths=[]
	ids=app.session.oaths
	var score=P.oath_score(tier,ids)
	var base_score=P.E.OATH_TIER_BASE[tier]
	problem=P.oath_conflict(ids)
	if not problem:problem=P.oath_deck_problem(ids,p.deck)
	frame("별빛 서약","출격 준비   ·   "+info.name,703,912,{"icon":"quill","foot":129. if problem else 83.})
	var h=68.
	var banner=plate(surface,Rect2(pad,hh+8,bw,h),"velvet")
	icon(banner,"award",34,h*.5,45)
	txt(banner,"목표  %d점"%score,Rect2(64,2,bw*.5-48,h-4),23,GOLD,790,LEFT)
	txt(banner,"기본 %d   +   서약 %d"%[base_score,score-base_score],Rect2(bw*.4,2,bw*.6-15,h-4),17,WHITE,620,RIGHT)
	var sticky=h+17
	bh-=sticky
	scroll_host.position.y+=sticky
	scroll_host.size.y=bh
	y=3
	route()
	section("참가 조건",str(ids.size())+"개 선택")
	prose("서약을 지켜 %d웨이브를 마치면 점수를 받아요."%P.E.OATH_WAVES,MUTE,15)
	for group in P.E.OATH_GROUPS:
		oath_category(group)
	section("출전 편성","전투력 "+fmt(P.team_power(p)))
	loadout(p.deck,p.equipped,feature("relic"))
	row_button("reset_oath","서약 모두 해제",reset_oath,"tab","reset",16)
	var foot_y=0
	if problem:
		foot_y=47
		icon(foot,"info",13,23,21,ROSE)
		txt(foot,problem,Rect2(31,0,bw-32,43),15,ROSE,660,LEFT)
	var n=(bw-15.)*.216
	btn(foot,Rect2(0,foot_y+7,n,56),"team","편성",show_sheet.bind("formation"),"button",17)
	btn(foot,Rect2(n+7,foot_y+7,n*1.32,56),"auto_oath","자동 편성",auto_oath,"jade",16)
	btn(foot,Rect2(2.32*n+14,foot_y+7,bw-2.32*n-14,56),"begin","%d점 서약 입장"%score,start if not problem else null,"gold" if not problem else "off",18,"play" if not problem else "lock")
	end()

func oath_category(group):
	var items=P.E.OATHS.filter(func(item):return item.group==group)
	var count=items.filter(func(item):return item.id in ids).size()
	var col={"deck":GOLD,"tempo":AQUA,"board":SKY,"pressure":ROSE}[group]
	var prefix=P.E.OATH_GROUPS[group]
	var fold=vm.get("fold",[])
	var hidden=group in fold
	var c=click(body,Rect2(0,y,bw,45),"group_"+group,fold_section.bind(group))
	icon(c,"plus" if hidden else "minus",15,22,16,col)
	txt(c,prefix,Rect2(36,0,bw-127,45),18,col,730,LEFT)
	txt(c,"%d / %d"%[count,items.size()],Rect2(bw-100,0,95,45),15,col,630,RIGHT)
	line(c,86,23,bw-163,Color(col,.27))
	y+=49
	if hidden:return
	var columns=2 if bw>=621 else 1
	var w=(bw-8*(columns-1))/columns
	var tallest=0.
	for j in items.size():
		var item=items[j]
		var on=item.id in ids
		var box=click(body,Rect2((j%columns)*(w+8),y,w,68),"oath_"+item.id,toggle.bind(item.id),"active" if on else "plate",{"trim":col if on else Color(col,.31)})
		tag(box,Rect2(10,10,38,28),"+%d"%item.points,col,16,on)
		txt(box,item.name,Rect2(58,9,w-103,26),17,CREAM,720,LEFT)
		icon(box,"check" if on else "plus",w-22,23,19,col if on else MUTE)
		var desc=para(box,item.text,58,36,w-68,15,WHITE if on else MUTE,550,LEFT,2)
		box.size.y=maxf(68.,desc.size.y+47.)
		tallest=maxf(tallest,box.size.y)
		if j%columns==columns-1 or j==items.size()-1:
			y+=tallest+7.
			tallest=.0
	space(8.)

func fold_section(group):
	if not vm.has("fold"):vm.fold=[]
	if group in vm.fold:vm.fold.erase(group)
	else:vm.fold.append(group)
	refresh()

func toggle(id):
	if id in ids:ids.erase(id)
	else:
		var key=P.O[id].get("exclusive","")
		if key:
			for other in ids.duplicate():
				if P.O[other].get("exclusive","")==key:ids.erase(other)
		ids.append(id)
	ids.sort_custom(func(a,b):return P.O.keys().find(a)<P.O.keys().find(b))
	refresh()

func reset_oath():
	ids.clear()
	refresh()

func auto_oath():
	var deck=P.oath_deck(p,ids)
	if not deck:
		note("지금 서약을 지킬 수 있는 동료가 부족해요.")
		return
	if act("deck",{"ids":deck}).ok:
		refresh()
		note("편성 완료   ·   전투력 "+fmt(P.team_power(p)))

func loadout(deck,worn,relics=true):
	five(body,Rect2(0,y,bw,94),deck)
	y+=106
	if relics:
		relic_slots(body,Rect2(0,y,bw,57),worn,_relic,"equipped_",true)
		y+=70
	for e in suited_requests(deck):
		var q=P.Q[e.id]
		var b=click(body,Rect2(0,y,bw,52),"request_"+e.id,show_sheet.bind("request",{"id":e.id}),"velvet")
		portrait(b,q.hero,28,26,39)
		txt(b,q.title,Rect2(57,0,bw-140,52),16,CREAM,650,LEFT)
		txt(b,"%d / %d"%[mini(e.count,P.request_goal(e.id)),P.request_goal(e.id)],Rect2(bw-86,0,70,52),15,GOLD,710,RIGHT)
		y+=60

func start():
	if now>=vm.until or not P.event_open(mode,now,p.eventFlip):
		refresh()
		return
	app.begin({"mode":mode,"tier":tier,"side":side,"oaths":ids},vm.until)

func twin():
	var summary=P.E.TWIN_SIDE[side]
	var team=P.twin_party(p)[side]
	var other=P.E.TWIN_SIDE["right" if side=="left" else "left"]
	frame(summary.name,"쌍성 원정   ·   "+info.name,607,824,{"icon":"moon" if side=="left" else "sun"})
	var terrain=layer(body,Rect2(0,y,bw,101),true)
	cover(terrain,"event-twin",Rect2(0,0,bw,101),Vector2(.5,.27))
	gradient(terrain,Rect2(0,0,bw,101),[Color("06142ae6"),Color("06142a4c")],true)
	txt(terrain,"%d웨이브"%P.E.TWIN_WAVES,Rect2(15,14,bw-28,38),24,CREAM,730,LEFT,"title",1)
	txt(terrain,"스테이지 %d–%d 수준"%[info.from,info.to],Rect2(16,54,bw-32,29),16,WHITE,630,LEFT,"body",1)
	y+=112
	route()
	section(summary.short+" 편성","전투력 "+fmt(P.team_power(p,team.deck)))
	loadout(team.deck,team.relics)
	if P.twin_overlap(p,now,tier,side):
		prose("%s 기록과 겹치는 동료나 유물이 있어요. 이번 결과가 남고 %s 기록이 비워집니다."%[other.name,other.short],ROSE,17)
	var valid=not P.twin_party_problem(p,P.twin_party(p))
	actions(["team","편성",show_sheet.bind("twin_party",vm.duplicate()),"button","edit"],["begin","입장",start if valid else null,"gold" if valid else "off","play"])
	end()

func editor():
	var previous=P.twin_party(p)
	var base=app.session.get("draft_base",{})
	if base!=previous or not app.session.has("pair"):
		app.session.pair=previous.duplicate(true)
		app.session.draft_base=previous
		app.session.side="left" if previous.left.deck.size()<5 or previous.right.deck.size()>=5 else "right"
	party=app.session.pair
	if vm.has("edit_side"):
		app.session.side=vm.edit_side
		vm.erase("edit_side")
	focus=app.session.side
	tab=app.session.get("pair_tab","deck")
	var full=not P.twin_party_problem(p,party)
	var silver=party.left.deck.size()
	var gold=party.right.deck.size()
	frame("쌍성 편성","은빛 %d명   ·   금빛 %d명"%[silver,gold],721,922,{"fit":false,"icon":"people","outside":false})
	var top=hh+8
	# On narrow screens, keep eight separate targets across the team bar.
	# Borrow the sheet padding outside the team, never the next member's slot.
	var compact=bw<414.
	var inset=6. if compact else pad
	var bar_width=panel_w-2.*inset
	var group_gap=4. if compact else 6.
	var slot_inset=.0 if compact else 8.
	var step=(bar_width-slot_inset*2.-group_gap)/8.
	var sh=minf(58.,step-(6. if compact else 2.25))
	for key in P.E.TWIN_SIDES:
		var team=party[key]
		var col=SKY if key=="left" else GOLD
		var on=focus==key
		var h=sh+55.
		var area=click(surface,Rect2(inset,top,bar_width,h),"focus_"+key,select.bind(key,tab),"active" if on else "plate",{"trim":col if on else Color(col,.4),"inlay":3. if on else .0,"corner":-8.})
		icon(area,"moon" if key=="left" else "sun",25,22,33)
		txt(area,P.E.TWIN_SIDE[key].name+"   %d / 5"%team.deck.size(),Rect2(47,6,bar_width-188,31),18,col if on else WHITE,700,LEFT)
		txt(area,"전투력 "+fmt(P.team_power(p,team.deck)),Rect2(bar_width-145,6,130,31),15,col if on else MUTE,660,RIGHT)
		for i in 8:
			var k="deck" if i<5 else "relics"
			var j=i if i<5 else i-5
			var id=team[k][j] if j<team[k].size() else ""
			var x=slot_inset+(i+.5)*step+(group_gap if i>=5 else 0.)
			var action=drop.bind(key,k,id) if id else select.bind(key,k)
			var slot=click(area,Rect2(x-step*.5,38,step,sh+10),"%s_%s_%s"%[key,k,j],action)
			var r=A.center(Vector2(step*.5,slot.size.y*.5),sh)
			if not id:
				plate(slot,r,"dark")
				icon(slot,"plus" if i<5 else "relic",r.get_center().x,r.get_center().y,sh*.53,Color(MUTE,.78))
			elif i<5:portrait(slot,id,r.get_center().x,r.get_center().y,sh)
			else:
				plate(slot,r,"velvet",{"trim":A.GRADE[P.R[id].rarity]})
				art(slot,A.thumb(id,"relics"),r.grow(-2))
			if i==4:block(slot,Rect2(step+group_gap*.5-.5,6,1,sh),Color(WHEAT,.64))
		top+=h+9
	tabs(surface,Rect2(pad,top,bw-109,46),{"deck":"동료","relics":"유물"},tab,tab_select,16)
	btn(surface,Rect2(pad+bw-102,top,102,46),"auto_twin","자동",autofit,"jade",16,"auto",AQUA)
	top+=55
	bh-=top-hh
	scroll_host.position.y=top
	scroll_host.size.y=bh
	y=1.
	var pick_heroes=tab=="deck"
	var list_=owned_heroes() if pick_heroes else owned_relics()
	if not list_:prose("아직 보유한 유물이 없어요.",MUTE,16,MID)
	if pick_heroes:
		list_.sort_custom(func(a,b):
			var ar=P.rarity(a,P.H)
			var br=P.rarity(b,P.H)
			return ar>br if ar!=br else choice_power[a]>choice_power[b])
	var columns=clampi(int(bw/76.),5,8)
	var cw=bw/float(columns)
	var n=minf(77.,cw-7)
	var lines_=ceili(float(list_.size())/columns)
	for i in list_.size():
		var id=list_[i]
		var place_="left" if id in party.left[tab] else "right" if id in party.right[tab] else ""
		var color=SKY if place_=="left" else GOLD
		var label=P.E.TWIN_SIDE[place_].short if place_ else ""
		if pick_heroes:
			var current=place_==focus
			var tile=click(body,Rect2((i%columns)*cw,y+i/columns*(n+34.),cw,n+34.),"pick_"+id,pick.bind(id))
			var slot=portrait(tile,id,cw*.5,n*.5+3.,n,"",null,false,"plate","faces",color if place_ else null)
			if place_:
				tag(slot,Rect2(1,n-20,36,20),label,color,13,true)
				if current:icon(slot,"check",n-11,11,18,CREAM)
			txt(tile,P.H[id].name,Rect2(1,n+4,cw-2,24),14,color if place_ else WHITE,620)
		else:
			var row=relic_choice(body,Rect2(0,y,bw,79),id,pick.bind(id),place_==focus)
			if place_:tag(row,Rect2(17,row.size.y-26,42,21),label,color,14,true)
			y+=row.size.y+8
	if pick_heroes:y+=lines_*(n+34.)
	var save_btn=primary("편성 확정" if full else "동료 %d명 더 선택"%[10-silver-gold],save,"save_twin","gold" if full else "off")
	if not full:press_once(save_btn)
	end()

func pick(id):
	var other="right" if focus=="left" else "left"
	var members=party[focus][tab]
	if id in members:
		members.erase(id)
	elif members.size()>=(5 if tab=="deck" else 3):
		note(P.E.TWIN_SIDE[focus].name+"이 가득 찼어요. 먼저 다른 칸을 비워 주세요.")
		return
	else:
		party[other][tab].erase(id)
		members.append(id)
		if tab=="deck" and members.size()==5 and party[other].deck.size()<5:app.session.side=other
	refresh()

func select(key,kind):
	app.session.side=key
	tab_select(kind)

func drop(key,kind,id):
	party[key][kind].erase(id)
	select(key,kind)

func tab_select(kind):
	if kind!=tab:scroll_host.scroll_vertical=0
	app.session.pair_tab=kind
	refresh()

func autofit():
	app.session.pair=P.auto_twin(p)
	refresh()

func save():
	if not act("twinParty",party).ok:return
	app.session.erase("pair")
	app.session.erase("draft_base")
	close_sheet()
	app.refresh(app.base)
	note("은빛과 금빛 별길의 편성을 저장했습니다.")


func _relic(id):
	if id:show_sheet("relic",{"id":id})
	elif mode=="twin":
		app.session.pair_tab="relics"
		app.session.side=side
		var data=vm.duplicate()
		data.edit_side=side
		show_sheet("twin_party",data)
	else:show_sheet("formation",{"tab":"relic"})

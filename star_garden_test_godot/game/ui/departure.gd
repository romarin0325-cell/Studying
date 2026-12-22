extends "res://ui/sheet.gd"
var mode="main"
var level=1
var tier="easy"
var locked=false
var refresh_at=0
var lines_=[]

func uncovered():
	# The comparison dialog only reads the draft. Keep the same viewport
	# and focus on cancel, rebuild once if a replacement is accepted.
	if page_id=="formation":
		after_scroll.call_deferred()
	else:super.uncovered()

func second():
	if refresh_at and now>=refresh_at:refresh()

func build():
	match page_id:
		"prepare":
			if p.active:active_run()
			else:prepare()
		"formation":formation()
		"active":active_run()

func active_run():
	var a=p.active
	var label="스테이지 %02d"%a.stage if a.mode=="main" else mode_name(a.mode,a.get("side",""))
	var card=preload("res://ui/voyage.gd").read(p)
	frame(label,card.progress,522,653,{"icon":"map"})
	if P.pending_draft(a):
		prose("드래프트에서 남은 %d명을 마저 골라 주세요."%(P.TEAM-a.draft.size()),WHITE)
		five(body,Rect2(0,y,bw,96),a.draft,func(id):
			if id:show_sheet("hero",{"id":id})
		)
	else:
		if card.boss:
			var royal=P.C.BOSSES[card.boss]
			var band=plate(body,Rect2(0,y,bw,96),"danger" if card.live else "dark")
			haze(band,53,49,127,102,Color(royal.color,.39))
			art(band,A.boss(card.boss),Rect2(2,-1,100,99))
			var hint="교전 중" if card.live else "%d웨이브 등장"%card.at
			txt(band,hint,Rect2(111,14,bw-126,26),15,Color("ffd7dc") if card.live else GOLD,700,LEFT)
			txt(band,royal.name,Rect2(110,40,bw-125,38),23,CREAM,700,LEFT,"title")
			y+=111
		prose("출격 당시의 편성과 성장 상태로 이어서 싸워요. 동료와 유물 변경은 다음 원정부터 적용됩니다.",WHITE)
		five(body,Rect2(0,y,bw,99),a.deck)
	y+=112
	if card.relics:
		section("출격 유물")
		relic_slots(body,Rect2(0,y,bw,58),card.relics,func(id):
			if id:show_sheet("relic",{"id":id})
		,"active_relic_")
		y+=70
	actions(["close_run","나중에",dismiss],["resume","이어하기",app.resume,"gold","play"])
	end()

func prepare():
	mode=vm.get("mode","main")
	level=vm.get("stage",mini(p.cleared+1,P.C.MAIN_STAGES))
	tier=vm.get("tier",app.session.get("tier","easy"))
	var weekly=mode=="weekly"
	var main=mode=="main"
	if not main:
		var period=P.period("draft" if weekly else "rush",now)
		if not vm.has("until"):vm.until=period.end
		if now>=vm.until:
			frame("새 회차가 열렸어요",mode_name(mode),476,403,{"icon":"adventure"})
			prose("준비 중에 드래프트가 갱신됐어요. 새 회차의 입장 횟수는 그대로예요." if weekly else "새로운 만월 토벌이 시작됐어요. 이번 회차의 기록 보상을 다시 받을 수 있어요.",CREAM)
			primary("새 회차 확인")
			end()
			return
		refresh_at=vm.until
	frame("스테이지 %02d"%level if main else mode_name(mode),"출격 준비",570,830,{"icon":"adventure"})
	var area=P.chapters[level-1]
	var boss_id=area.bosses[0]
	var boss=P.C.BOSSES[boss_id]
	var title=boss.name if main else P.C.TIERS[tier].name
	var over="%s   ·   6웨이브"%area.name if main else ("동료 선택전" if weekly else "%d연전"%P.C.CHALLENGE_WAVES)
	var desc=boss.trait if main else "보유하지 않은 동료도 등장해요. 두 명 중 한 명씩, 동료 5명을 고르세요." if weekly else "보스가 코어에 닿으면 끝나요. 제한 시간은 없습니다."
	var panel=click(body,Rect2(0,y,bw,139),"boss_traits",show_sheet.bind("glossary",{"text":desc,"title":boss.name}) if main else show_sheet.bind("rules",{"mode":mode,"tier":tier}),"dark")
	var backdrop=A.scenery(area,area.part==2) if main else "event-twin" if weekly else "event-oath"
	cover(panel,backdrop,Rect2(3,3,bw-6,133),Vector2(.7,.03),Color(.85,.89,1.,.75))
	gradient(panel,Rect2(3,3,bw-6,133),[Color("fffbf4ff"),Color("eff8fffa"),Color("afd9ff3b")] if sunlit else [Color("07182afa"),Color("0f2346ea"),Color("16294821")],true,[0.,.48,1.])
	if main:
		haze(panel,bw-72,75,172,145,Color(boss.color,.49))
		art(panel,A.boss(boss_id),Rect2(bw-151,-1,142,140))
	txt(panel,over,Rect2(17,12,bw-142,23),15,GOLD,650,LEFT)
	txt(panel,title,Rect2(16,34,bw-145,42),28,CREAM,700,LEFT,"title",1)
	para(panel,desc,17,80,bw-141 if main else bw-42,15,WHITE,600,LEFT,3)
	icon(panel,"info",bw-18,17,19,CREAM)
	y+=152
	if main:
		var first=level>p.cleared
		var perfect=level in p.perfect
		var mid=bw*.5-4.
		for i in 2:
			var box=plate(body,Rect2((mid+8)*i,y,mid,45),"veil")
			var cost=(fmt(P.stage_reward(level)) if first else "별가루") if i==0 else ("달성" if perfect else fmt(P.G.PERFECT_REWARD))
			var text=("첫 클리어" if first else "반복 보상") if i==0 else "퍼펙트"
			var ico="check" if i==1 and perfect else "dust" if i==0 and not first else "dream"
			txt(box,text,Rect2(8,0,mid*.49-9,45),15,GOLD if i else WHITE,700)
			icon(box,ico,mid*.55,22.5,20,AQUA if ico=="check" else Color.WHITE)
			txt(box,cost,Rect2(mid*.61,0,mid*.37,45),16,SKY if ico=="dream" else GOLD,750)
		y+=51
		if not perfect:prose("코어 생명력을 잃지 않고 클리어하면 퍼펙트",MUTE,14,MID)
	if not weekly:
		space(8)
		txt(body,"출전 편성",Rect2(0,y,87,42),19,CREAM,750,LEFT)
		txt(body,"전투력 "+fmt(P.team_power(p)),Rect2(88,y,bw-217,42),16,GOLD,670,LEFT)
		btn(body,Rect2(bw-119,y-1,119,45),"auto_prepare","자동 편성",auto_prepare,"jade",15,"auto",AQUA)
		y+=54
		var ht=minf(113.,(bw-20)/5.+26.)
		five(body,Rect2(0,y,bw,ht),p.deck)
		y+=ht+12.
	if feature("relic"):
		if weekly:section("장착 유물")
		relic_slots(body,Rect2(0,y,bw,53),p.equipped)
		y+=65
	if not weekly:
		for e in suited_requests(p.deck):
			var q=P.Q[e.id]
			var b=click(body,Rect2(0,y,bw,47),"request_"+e.id,show_sheet.bind("request",{"id":e.id}),"velvet")
			portrait(b,q.hero,25,23.5,37)
			txt(b,q.title,Rect2(54,0,bw-137,47),16,CREAM,650,LEFT)
			txt(b,"%d / %d"%[mini(e.count,P.request_goal(e.id)),P.request_goal(e.id)],Rect2(bw-86,0,69,47),16,GOLD,700,RIGHT)
			y+=54
	var start=["begin","출격" if main else "입장",begin,"gold","play"]
	if weekly and not feature("relic"):primary("입장",begin,"begin")
	else:actions(["team","유물" if weekly else "편성",show_sheet.bind("formation",{"weekly":weekly}),"button","edit"],start)
	end()

func auto_prepare():
	var ids=P.auto_deck(p)
	if ids.size()!=5:return note("출격할 동료를 확인해 주세요.")
	var wear=P.auto_relics(p) if feature("relic") else p.equipped
	var before=P.team_power(p)
	if ids.all(func(id):return id in p.deck) and (wear.size()==p.equipped.size() and wear.all(func(id):return id in p.equipped)):
		return note("지금 편성이 자동 편성과 같아요.")
	var r=act("loadout",{"ids":ids,"relics":wear})
	if r.ok:
		var after=P.team_power(p)
		refresh()
		app.refresh(app.base)
		note(("전투력 %s → %s"%[fmt(before),fmt(after)]) if after>=before else "역할을 맞춰 편성했어요.")

func begin():
	app.begin({"mode":mode,"stage":P.weekly_stage(p,now) if mode=="weekly" else level,"tier":tier},refresh_at)

func formation():
	var heroes=not vm.get("weekly",false)
	var relics=feature("relic")
	if not vm.has("deck"):
		vm.deck=p.deck.duplicate()
		vm.worn=p.equipped.duplicate()
	if not vm.has("tab"):vm.tab="hero"
	if not heroes:vm.tab="relic"
	elif not relics:vm.tab="hero"
	var tab=vm.tab
	var hero_tab=tab=="hero"
	var deck=vm.deck
	var equip=vm.worn
	var kicker="전투력 "+fmt(P.team_power(p,deck)) if heroes else "장착 %d / 3"%equip.size()
	frame("출전 편성" if heroes else "유물 장착",kicker,639,885,{"fit":false,"outside":false,"icon":"collection" if heroes else "relic"})
	var slot_y=hh+14.
	if heroes:
		var which=vm.get("slot",0)
		var stored=p.get("presets",[null,null,null])
		var x=pad
		var w=(bw-88.)/3.
		for i in 3:
			var tab_=btn(surface,Rect2(x,slot_y,w-5,44),"preset_"+str(i),"프리셋 "+str(i+1),use_preset.bind(i),"active" if i==which else "tab",15)
			if stored[i]:glint(tab_,w-12,8,8,AQUA)
			x+=w
		var save_btn=btn(surface,Rect2(x,slot_y,88.,44),"preset_save","저장",save_preset.bind(which),"button" if deck.size()==5 else "off",16,"save")
		save_btn.disabled=deck.size()!=5
		slot_y+=51
		var height=minf(102.,(bw-20.)/5.+26.)
		five(surface,Rect2(pad,slot_y,bw,height),deck,pick.bind("hero"))
		slot_y+=height+10.
	if relics:
		relic_slots(surface,Rect2(pad,slot_y,bw,53),equip,pick.bind("relic"))
		slot_y+=66
	if heroes and relics:
		tabs(surface,Rect2(pad,slot_y,bw-138,45),{"hero":"동료 %d/5"%deck.size(),"relic":"유물 %d/3"%equip.size()},tab,switch_tab,15)
	else:
		txt(surface,"보유 동료" if heroes else "보유 유물",Rect2(pad+2,slot_y,bw-140,45),17,CREAM,700,LEFT)
	btn(surface,Rect2(pad+bw-130,slot_y,130,45),"auto_pick","자동 편성" if hero_tab else "자동 장착",autofill,"jade",16,"auto",AQUA)
	slot_y+=56
	bh-=slot_y-hh
	scroll_host.position.y=slot_y
	scroll_host.size.y=bh
	y=0
	var ids=owned_heroes() if hero_tab else owned_relics()
	if ids.is_empty():prose("아직 유물이 없어요.",MUTE,17,MID)
	for id in ids:
		var row=Rect2(0,y,bw,69)
		var cb=pick.bind(id,tab)
		var party=deck if hero_tab else equip
		var b=click(body,row,"pick_"+id,cb,"active" if id in party else "plate")
		b.no_zoom=true
		var ink=preload("res://ui/roster_item.gd").new()
		ink.visible=false
		place(b,ink,Rect2(Vector2.ZERO,row.size))
		ink.setup(self,id,party,hero_tab,choice_power.get(id,0))
		lines_.append([y,ink])
		y+=b.size.y+8.
	var confirm=primary(("편성" if heroes else "장착")+" 확정"+(" · 다음 출격부터" if p.active else ""),save,"save_team")
	if heroes and deck.size()!=5:press_once(confirm)
	end()
	scroll_host.get_v_scroll_bar().value_changed.connect(show_rows)
	show_rows(vm.get("scroll_sheet",0))
	after_scroll.call_deferred()

func use_preset(slot):
	vm.slot=slot
	var stored=p.get("presets",[null,null,null])[slot]
	if not stored:
		refresh()
		note("빈 프리셋입니다. 현재 편성을 저장할 수 있습니다.")
		return
	vm.deck=stored.deck.filter(func(id):return p.heroes[id].owned and P.can_fight(p,id))
	if feature("relic"):vm.worn=stored.relics.duplicate()
	var absent=5-vm.deck.size()
	refresh()
	note("파견 중인 동료 %d명을 제외했습니다."%absent if absent else "프리셋 %d 불러옴   ·   확정하면 적용됩니다."%(slot+1))

func save_preset(slot):
	if act("preset",{"slot":slot,"deck":vm.deck,"relics":vm.worn}).ok:
		refresh()
		note("프리셋 %d에 저장했습니다."%(slot+1))

func show_rows(at):
	var bottom=at+scroll_host.size.y
	for line_ in lines_:
		var ink=line_[1]
		var show_now=at<=line_[0]+ink.size.y+75. and bottom+75.>=line_[0]
		if ink.visible!=show_now:ink.visible=show_now

func after_scroll():
	if is_inside_tree() and not is_queued_for_deletion():
		show_rows(scroll_host.scroll_vertical)

func exchange_slot(kind,incoming,outgoing):
	var ids=vm.deck if kind=="hero" else vm.worn
	var index=ids.find(outgoing)
	if index<0 or incoming in ids or app.top()!=self:return
	ids[index]=incoming
	vm.tab=kind
	var renewed=refresh()
	if renewed:renewed.flash_slot(kind,index)
	app.cue("confirm")

func flash_slot(kind,index):
	if reduced:return
	var slot=app.by_key(("member_" if kind=="hero" else "equipped_")+str(index),self)
	if not slot:return
	var c=plate(slot,Rect2(Vector2.ZERO,slot.size),"active",{"high":Color("fff6bd66"),"low":Color("ffe79625"),"trim":A.GOLD,"edge":1.7,"gloss":.14})
	var tw=c.create_tween().set_parallel()
	slot.scale=Vector2(.9,.9)
	tw.tween_property(slot,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c,"modulate:a",0.,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(c.queue_free)

func pick(id,kind):
	if not id:return switch_tab(kind)
	var ids=vm.deck if kind=="hero" else vm.worn
	if id in ids:ids.erase(id)
	elif ids.size()>=(5 if kind=="hero" else 3):
		show_sheet("substitute",{"tab":kind,"id":id,"members":ids.duplicate()})
		return
	else:ids.append(id)
	vm.tab=kind
	refresh()

func switch_tab(kind):
	if vm.tab==kind:return
	vm.tab=kind
	scroll_host.scroll_vertical=0
	refresh()

func autofill():
	if vm.tab=="hero":vm.deck=P.auto_deck(p)
	else:vm.worn=P.auto_relics(p)
	refresh()

func save():
	if not act("loadout",{"ids":vm.deck,"relics":vm.worn}).ok:return
	if P.ftue_next(p)=="formation" and act("ftue",{"done":"formation"}).ok:
		app.guide.finish_intro()
		return
	close_sheet()
	if app.base.page_id=="home":app.refresh(app.base)
	note("편성을 저장했습니다." if not vm.get("weekly",false) else "유물 장착을 저장했습니다.")

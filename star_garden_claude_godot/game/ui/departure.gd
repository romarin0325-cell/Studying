extends "res://ui/sheet.gd"
var mode="main"
var level=1
var tier="easy"
var locked=false
var refresh_at=0
var lines_=[]
const Score=preload("res://field/score.gd")
const Miniature=preload("res://ui/miniature.gd")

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
		prose("드래프트에서 남은 동료 %d명을 선택해 주세요."%(P.TEAM-a.draft.size()),WHITE)
		five(body,Rect2(0,y,bw,96),a.draft,func(id):
			if id:show_sheet("hero",{"id":id})
		)
	else:
		if card.boss:
			var royal=P.C.BOSSES[card.boss]
			var band=plate(body,Rect2(0,y,bw,96),"danger" if card.live else "dark")
			cutout(band,A.bust("boss-"+card.boss,Vector2(116,96),1.35,Vector2(.5,.52)),Rect2(0,0,116,96),0.,7.,Vector2(.5,.5),{"slash":96.*SLOPE,"round":Vector4(1,0,0,1)})
			var hint="교전 중" if card.live else "%d웨이브 등장"%card.at
			txt(band,hint,Rect2(121,14,bw-136,26),15,Color("ffd7dc") if card.live else GOLD,700,LEFT)
			txt(band,royal.name,Rect2(119,40,bw-134,38),23,CREAM,700,LEFT,"title")
			y+=111
		prose("출격 당시의 편성과 성장 상태로 이어집니다. 변경한 편성은 다음 전투부터 적용됩니다.",WHITE)
		five(body,Rect2(0,y,bw,99),a.deck)
	y+=112
	if card.relics:
		section("출격 유물")
		relic_slots(body,Rect2(0,y,bw,relic_rows),card.relics,func(id):
			if id:show_sheet("relic",{"id":id})
		,"active_relic_",a.get("relicLevels",{}))
		y+=relic_rows+12.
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
		if not vm.has("until"):vm.merge({"until":period.end,"round":period.id})
		if now>=vm.until or vm.get("round",period.id)!=period.id:
			frame("새 회차 시작",mode_name(mode),476,403,{"icon":"adventure"})
			prose("드래프트 회차가 갱신되었습니다. 새 회차의 입장 횟수가 적용됩니다." if weekly else "새로운 만월 토벌전이 시작되었습니다. 기록 보상을 다시 받을 수 있습니다.",CREAM)
			primary("새 회차 확인")
			end()
			return
		refresh_at=vm.until
	var area=P.chapters[level-1]
	if wide:
		# 오른쪽 내용의 높이를 먼저 셈해 창 크기를 맞춘다. 왼쪽 그림은 그 높이를 가득 채운다.
		var need=194.
		if main:need+=52.+(0. if level in p.perfect else 30.)+(62. if P.rule_of(level-1) else 0.)+(44. if P.retry_bonus(p,level)>0. else 0.)
		if not weekly:need+=184.+54.*suited_requests(p.deck).size()
		if feature("relic"):need+=relic_rows+12.+(38. if weekly else 0.)
		if not main:need+=167.
		frame("출격 준비",area.name if main else mode_name(mode),1128,maxf(500. if weekly else 560.,need),{"aside":566.,"pad":28.,"head":86.})
	else:frame("스테이지 %02d"%level if main else mode_name(mode),"출격 준비",570,830,{"icon":"adventure"})
	var boss_id=area.bosses[0]
	var boss=P.C.BOSSES[boss_id]
	var title=boss.name if main else P.C.TIERS[tier].name
	var over="%s   ·   6웨이브"%area.name if main else ("동료 선택전" if weekly else "%d연전"%P.C.CHALLENGE_WAVES)
	var points=boss_points(boss_id) if main else ["두 후보 중 한 명씩, 총 5명 선택","보유하지 않은 동료도 등장"] if weekly else ["코어가 피해를 입으면 종료","제한 시간 없음"]
	var detail=show_sheet.bind("glossary",{"text":boss.trait,"title":boss.name}) if main else show_sheet.bind("rules",{"mode":mode,"tier":tier})
	if aside>0.:poster(boss_id if main else "",title,over,points,detail)
	else:brief_card(boss_id if main else "",area,title,over,points,detail,weekly)
	if main:rule_row()
	if main and P.retry_bonus(p,level)>0.:
		var rate=P.G.RETRY
		var about="패배할 때마다 공격력 +%d%%, 최대 +%d%%입니다. 클리어하면 사라집니다."%[roundi(rate.step*100.),roundi(rate.step*rate.max*100.)]
		var row=click(body,Rect2(0,y,bw,36),"retry_bonus",note.bind(about),"jade")
		icon(row,"upgrade",20,18,19,AQUA)
		txt(row,"재도전 보너스",Rect2(38,0,bw*.5,36),15,CREAM,800,LEFT)
		txt(row,"모든 동료 공격력 +%d%%"%roundi(P.retry_bonus(p,level)*100.),Rect2(bw*.38,0,bw*.62-36,36),16,AQUA,840,RIGHT)
		icon(row,"info",bw-19,18,16,AQUA)
		y+=44.
	if main:
		var first=level>p.cleared
		var perfect=level in p.perfect
		var mid=bw*.5-4.
		for i in 2:
			var box=plate(body,Rect2((mid+8)*i,y,mid,46),"dark")
			var cost=(fmt(P.stage_reward(level)) if first else fmt(P.stage_dust(level,true,false))) if i==0 else ("달성" if perfect else fmt(P.G.PERFECT_REWARD))
			var text=("첫 클리어" if first else "반복 보상") if i==0 else "퍼펙트"
			var ico="check" if i==1 and perfect else "dust" if i==0 and not first else "dream"
			var tw=A.measure(cost,18,850,"num")
			txt(box,text,Rect2(12,0,mid*.5,46),14,MUTE,740,LEFT)
			icon(box,ico,mid-tw-30,23,21,AQUA if ico=="check" else Color.WHITE)
			txt(box,cost,Rect2(mid-tw-15,0,tw+8,46),18,CREAM,850,LEFT,"num")
		y+=52
		if not perfect:prose("퍼펙트 조건   코어 피해 없이 클리어",MUTE,14,MID)
	if not main:
		section("보스 등장 순서","" if weekly else "%d체 중 1~6번째"%P.Battle.last_wave("monthly"))
		var met=P.met_bosses(p)
		var chapter=P.weekly_stage(p,now)-1
		y+=lineup(body,Rect2(0,y,bw,0),range(1,7).map(func(i):return P.Battle.weekly_boss(chapter,i*3,met) if weekly else P.Battle.monthly_boss(i,met)),58.,func(id):show_sheet("glossary",{"text":P.C.BOSSES[id].trait,"title":P.C.BOSSES[id].name}),3 if weekly else 1)+8.
	if not weekly:
		space(8)
		plate(body,Rect2(0,y+13,5,17),"tag",{"fill":A.AQUA,"corner":1.,"lean":10.})
		txt(body,"출전 편성",Rect2(13,y,80,42),17,CREAM,820,LEFT)
		txt(body,"전투력",Rect2(95,y+1,44,42),13,MUTE,700,LEFT)
		txt(body,fmt(P.team_power(p)),Rect2(138,y,bw-262,42),20,SKY,900,LEFT,"num")
		btn(body,Rect2(bw-119,y-1,119,45),"auto_prepare","자동 편성",auto_prepare,"jade",15,"auto",AQUA)
		y+=54
		var ht=minf(113.,(bw-20)/5.+26.)
		five(body,Rect2(0,y,bw,ht),p.deck)
		y+=ht+12.
	if feature("relic"):
		if weekly:section("장착 유물")
		relic_slots(body,Rect2(0,y,bw,relic_rows),p.equipped)
		y+=relic_rows+12.
	if not weekly:
		for e in suited_requests(p.deck):
			var q=P.Q[e.id]
			var b=click(body,Rect2(0,y,bw,47),"request_"+e.id,show_sheet.bind("request",{"id":e.id}),"plate")
			portrait(b,q.hero,25,23.5,37)
			txt(b,q.title,Rect2(54,0,bw-137,47),16,CREAM,650,LEFT)
			txt(b,"%d / %d"%[mini(e.count,P.request_goal(e.id)),P.request_goal(e.id)],Rect2(bw-86,0,69,47),16,GOLD,700,RIGHT)
			y+=54
	var start=["begin","출격" if main else "입장",begin,"gold","play"]
	if weekly and not feature("relic"):primary("입장",begin,"begin")
	else:actions(["team","유물" if weekly else "편성",show_sheet.bind("formation",{"weekly":weekly,"mode":mode,"stage":level}),"button","edit"],start)
	end()

# 넓은 창의 왼쪽. 누구를 상대하는지 그림과 특성으로 먼저 보여 준다.
func poster(boss_id,title,over,points,detail):
	var h=aside_box.size.y
	var w=aside-14.
	var slant=h*SLOPE
	var navy=Color("1c2c6b") if bright else Color("131b44")
	stage_art(A.gradient([navy,navy.darkened(.18)]),A.CORAL if boss_id else A.AQUA)
	var lines_=points.size()
	var low=h-(74.+lines_*25.+34.)
	var art_h=minf(low+62.,h*.80)
	var tex=A.bust("boss-"+boss_id,Vector2(w,art_h),3.1,Vector2(.45,.46)) if boss_id else A.cover(A.texture("mode-draft" if mode=="weekly" else "mode-moon"),Vector2(w,art_h),Vector2(.62,.4))
	cutout(aside_box,tex,Rect2(0,0,w,art_h),0.,13.,Vector2(.5,.5),{"slash":slant*art_h/h,"round":Vector4(1,0,0,0),"wash":navy,"wash_axis":Vector2(0,1),"wash_from":.52,"wash_to":.93})
	if boss_id:
		stage_flag(aside_box,level)
	var pad_=28.
	var room=w-slant-pad_+10.
	var box=layer(aside_box,Rect2(pad_,low,room,h-low))
	Day.mark(box,false)
	pin(box,0,0,"보스" if boss_id else over,ROSE if boss_id else SKY,13,true,23)
	if boss_id:txt(box,"총 6웨이브",Rect2(A.measure("보스",13,800)+28,0,160,23),14,Color("cfdcff"),700,LEFT)
	var px=38
	while px>25 and A.measure(title,px,900,"title")>room+20.:px-=1
	txt(box,title,Rect2(-2,23,room+26.,50),px,WHITE,900,LEFT,"title")
	icon(box,"info",minf(A.measure(title,px,900,"title")+22.,room+8.),50,22,Color("cfdcff"))
	var row=77.
	for point in points:
		var small_=point.begins_with("(")
		if not small_:plate(box,Rect2(1,row+9,6,6),"tag",{"fill":A.AQUA,"corner":1.,"lean":0.,"drop":Color.TRANSPARENT})
		txt(box,point,Rect2(16,row,room+6.,24),14 if small_ else 16,Color("cfdcff") if small_ else WHITE,640,LEFT)
		row+=25.
	var hit=click(aside_box,Rect2(0,0,w-slant*.5,h),"boss_traits",detail)
	hit.no_zoom=true

func brief_card(boss_id,area,title,over,points,detail,weekly):
	var main=boss_id!=""
	var panel=click(body,Rect2(0,y,bw,139),"boss_traits",detail,"dark")
	var fog=Color("f6fbff") if bright else Color("1a2454")
	var lines=[]
	for point in points:
		var small=point.begins_with("(")
		# 두 줄뿐이면 긴 문장을 접어 그림을 비켜 간다.
		var rows=[point] if not main or points.size()>2 else Array(A.compose(point,bw*.5-30.,14,650).split("\n"))
		for i in rows.size():lines.append([rows[i],small,i==0 and not small])
	if main:
		var aw=bw*.56
		var from=bw-aw-1.
		# 글이 그림에 걸치는 만큼 바탕색을 더 깔고 얼굴을 오른쪽으로 옮긴다. 밝은 그림 위의 흰 글자는 읽히지 않는다.
		var far=16.+A.measure(title,27,850,"title")
		for line_ in lines:far=maxf(far,30.+A.measure(line_[0],13 if line_[1] else 14,650))
		var over_=clampf((far+8.-from)/aw,.03,.42)
		plate(panel,Rect2(1,1,bw-2,137),"tag",{"fill":fog,"corner":7.,"lean":0.,"drop":Color.TRANSPARENT})
		cutout(panel,A.bust("boss-"+boss_id,Vector2(aw,137),1.75,Vector2(.55+maxf(0.,over_-.10)*.45,.50)),Rect2(from,1,aw,137),0.,7.,Vector2(.5,.5),{"round":Vector4(0,1,1,0),"wash":fog,"wash_axis":Vector2(-1.,0.),"wash_from":1.-over_-lerpf(.41,.22,clampf(over_/.33,0.,1.)),"wash_to":1.-over_})
	else:
		var far=16.+A.measure(title,27,850,"title")
		for line_ in lines:far=maxf(far,30.+A.measure(line_[0],13 if line_[1] else 14,650))
		var end_=1.-(far+6.)/(bw-2.)
		cutout(panel,"mode-draft" if weekly else "mode-moon",Rect2(1,1,bw-2,137),0.,7.,Vector2(.75,.45),{"dusk":0. if bright else 1.,"wash":fog,"wash_axis":Vector2(-1.,0.),"wash_from":end_-.26,"wash_to":end_})
	var room=bw-(158 if main else 42)
	txt(panel,over,Rect2(17,10,room,21),14,SKY,760,LEFT)
	txt(panel,title,Rect2(16,28,room,40),27,CREAM,850,LEFT,"title")
	var row=71.
	for line_ in lines:
		if line_[2]:plate(panel,Rect2(18,row+7,6,6),"tag",{"fill":A.AQUA,"corner":1.,"lean":0.,"drop":Color.TRANSPARENT})
		txt(panel,line_[0],Rect2(30,row,room-12,20),13 if line_[1] else 14,MUTE if line_[1] else WHITE,650,LEFT)
		row+=19. if line_[1] else 20.
	# 안내 표시는 그림 위에 놓이므로 바탕을 가진 단추로 둔다.
	icon(plate(panel,Rect2(bw-36,8,28,28),"float"),"info",14,14,15)
	y+=151

# 이 스테이지에 걸린 장 규칙. 편성을 고르기 전에 보여 준다.
func rule_row():
	var id=P.rule_of(level-1)
	if not id:return
	var r=P.trail_rules[id]
	var row=click(body,Rect2(0,y,bw,50),"trail_rule",show_sheet.bind("trail",{"cycle":(level-1)/P.C.CHAPTER_STAGES}),"plate",{"lean":0.})
	var tile=plate(row,Rect2(8,8,42,34),"tag",{"fill":Color(r.color),"corner":4.,"lean":8.,"drop":Color.TRANSPARENT})
	icon(tile,"rule-"+id,21,17,23,INK if id in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
	txt(row,r.name,Rect2(62,5,bw-104,24),16,CREAM,820,LEFT)
	txt(row,r.short,Rect2(62,26,bw-100,19),13,MUTE,640,LEFT)
	icon(row,"info",bw-20,25,17,SKY)
	if app.rule_new(id):pin(row,bw-34.,-7.,"새 규칙",ROSE,12,true,19.,RIGHT)
	y+=58.

func auto_prepare():
	var party=P.auto_party(p,mode,level)
	var ids=party.ids
	if ids.size()!=5:return note("출격할 수 있는 동료가 5명보다 적습니다.")
	var wear=party.relics if feature("relic") else p.equipped
	var before=P.team_power(p)
	if ids.all(func(id):return id in p.deck) and (wear.size()==p.equipped.size() and wear.all(func(id):return id in p.equipped)):
		return note("이미 자동 편성과 같은 구성입니다.")
	var r=act("loadout",{"ids":ids,"relics":wear})
	if r.ok:
		var after=P.team_power(p)
		refresh()
		app.refresh(app.base)
		# 보스에 맞추면 전투력 숫자는 내려갈 수도 있다. 그때는 숫자 대신 무엇에 맞췄는지를 말한다.
		var foe="%s에게 강한 편성입니다."%P.C.BOSSES[party.bosses[0]].name if party.bosses.size()==1 else ""
		var gain="전투력 %s → %s"%[fmt(before),fmt(after)] if after>before else ""
		note("  ".join([foe,gain].filter(func(t):return t!="")) if foe or gain else "역할에 맞춰 편성했습니다.")

func begin():
	var order={"mode":mode,"stage":P.weekly_stage(p,now) if mode=="weekly" else level,"tier":tier}
	if mode!="main":order.period=vm.round
	app.begin(order,refresh_at)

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
	if wide and heroes:
		formation_wide(deck,equip,relics)
		return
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
			if stored[i]:block(tab_,Rect2(w*.5-10,37,20,2.5),A.AQUA)
			x+=w
		var save_btn=click(surface,Rect2(x,slot_y,88.,44),"preset_save",save_preset.bind(which),"button" if deck.size()==5 else "off")
		var save_ink=WHITE if deck.size()==5 else MUTE
		txt(save_btn,"프리셋",Rect2(4,4,80,18),13,save_ink,760)
		txt(save_btn,"저장",Rect2(4,20,80,20),15,save_ink,840)
		save_btn.disabled=deck.size()!=5
		slot_y+=51
		var height=minf(102.,(bw-20.)/5.+26.)
		five(surface,Rect2(pad,slot_y,bw,height),deck,pick.bind("hero"))
		slot_y+=height+10.
	if relics:
		relic_slots(surface,Rect2(pad,slot_y,bw,relic_rows),equip,pick.bind("relic"))
		slot_y+=relic_rows+13.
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
	if ids.is_empty():prose("보유한 유물이 없습니다.",MUTE,17,MID)
	for id in ids:pick_row(id,deck if hero_tab else equip,hero_tab)
	var confirm=primary(("편성" if heroes else "장착")+" 확정"+(" · 다음 출격부터" if p.active else ""),save,"save_team")
	if heroes and deck.size()!=5:press_once(confirm)
	end()
	scroll_host.get_v_scroll_bar().value_changed.connect(show_rows)
	show_rows(vm.get("scroll_sheet",0))
	after_scroll.call_deferred()

# 넓은 화면의 편성: 왼쪽에 지금 부대, 오른쪽에 보유 동료.
func formation_wide(deck,equip,relics):
	var hero_tab=vm.tab=="hero"
	var full=minf(1240.,W-64.)
	frame("출전 편성","",full,810,{"fit":false,"outside":false,"aside":roundf(full*.572),"bare":true,"head":78.,"pad":26.})
	squad_pane(deck,equip,relics)
	var entries={"hero":"동료 %d/5"%deck.size()}
	if relics:entries.relic="유물 %d/3"%equip.size()
	tabs(top_bar,Rect2(0,17,bw-54.,46),entries,vm.tab,switch_tab,16)
	var x=aside+pad
	var top=hh+6.
	var ids=owned_heroes() if hero_tab else owned_relics()
	txt(surface,"보유 %s %d"%["동료" if hero_tab else "유물",ids.size()],Rect2(x+2,top,bw-150,44),16,MUTE,720,LEFT)
	btn(surface,Rect2(x+bw-134,top,134,44),"auto_pick","자동 편성" if hero_tab else "자동 장착",autofill,"jade",16,"auto",AQUA)
	bh-=56.
	scroll_host.position.y=top+52.
	scroll_host.size.y=bh
	y=3.
	if hero_tab:
		var cols=4
		var gap=10.
		var w=(bw-gap*(cols-1))/cols
		var h=w*1.34
		for i in ids.size():
			var id=ids[i]
			var r=Rect2(i%cols*(w+gap),y+i/cols*(h+gap),w,h)
			var b=click(body,r,"pick_"+id,pick.bind(id,"hero"),"plate",{"tone":bright,"trim":Color(A.GRADE[P.H[id].rarity],.95),"edge":1.4})
			var ink=place(b,Miniature.new(),Rect2(Vector2.ZERO,r.size)).enlist(self,id,choice_power.get(id,0),deck.find(id)+1)
			ink.visible=false
			lines_.append([r.position.y,ink])
		y+=ceili(float(ids.size())/cols)*(h+gap)
	else:
		if ids.is_empty():prose("보유한 유물이 없습니다.",MUTE,17,MID)
		for id in ids:pick_row(id,equip,false)
	var confirm=primary("편성 확정"+(" · 다음 출격부터" if p.active else ""),save,"save_team")
	if deck.size()!=5:press_once(confirm)
	end()
	scroll_host.get_v_scroll_bar().value_changed.connect(show_rows)
	show_rows(vm.get("scroll_sheet",0))
	after_scroll.call_deferred()

func pick_row(id,party,hero_tab):
	var row=Rect2(0,y,bw,69)
	var b=click(body,row,"pick_"+id,pick.bind(id,"hero" if hero_tab else "relic"),"active" if id in party else "plate")
	b.no_zoom=true
	var ink=preload("res://ui/roster_item.gd").new()
	ink.visible=false
	place(b,ink,Rect2(Vector2.ZERO,row.size))
	ink.setup(self,id,party,hero_tab,choice_power.get(id,0))
	lines_.append([y,ink])
	y+=b.size.y+8.

func squad_pane(deck,equip,relics):
	var h=aside_box.size.y
	var w=aside-14.
	stage_art(A.gradient([Color("eaf8ff"),Color("b3dafa")] if bright else [Color("2f4396"),Color("171f4e")]),A.AQUA)
	for f in [[.02,.30,.34],[.40,.16,.22]]:
		plate(aside_box,Rect2(w*f[0],1,w*f[1],h-2),"tag",{"fill":Color(1,1,1,f[2] if bright else f[2]*.12),"lean":SLOPE*50.,"steep":true,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
	var box=layer(aside_box,Rect2(Vector2.ZERO,Vector2(w,h)))
	Day.mark(box,bright)
	marker(box,26,55,A.measure("출전 편성",32,850,"title")+12,12)
	txt(box,"출전 편성",Rect2(29,20,260,46),32,CREAM,850,LEFT,"title")
	# 프리셋
	var which=vm.get("slot",0)
	var stored=p.get("presets",[null,null,null])
	var tab_w=88.
	var x=w-34.-tab_w*3.-124.
	for i in 3:
		var b=btn(box,Rect2(x+i*tab_w,24,tab_w-6.,44),"preset_"+str(i),"프리셋 "+str(i+1),use_preset.bind(i),"active" if i==which else "light",15)
		if stored[i]:block(b,Rect2(tab_w*.5-13,37,20,2.5),A.AQUA)
	var save_btn=btn(box,Rect2(x+tab_w*3.+2.,24,118.,44),"preset_save","프리셋 저장",save_preset.bind(which),"button" if deck.size()==5 else "off",15)
	save_btn.disabled=deck.size()!=5
	# 부대 다섯 칸
	var top=92.
	var ch=minf(h*.47,392.)
	var lean=ch*SLOPE
	var gap=9.
	var room=w-top*SLOPE-18.-28.
	var pitch=(room-lean+gap)/5.
	var cw=pitch-gap+lean
	var line_=layer(box,Rect2(28,top,room,ch))
	line_.set_meta("action","member_line")
	for i in 5:
		member_card(line_,deck[i] if deck.size()>i else "",i,Rect2(i*pitch,0,cw,ch),lean)
	var yy=top+ch+20.
	# 유물 세 칸
	if relics:
		var rw=(w-(yy+90.)*SLOPE-18.-28.-20.)/3.
		for i in 3:relic_card(box,equip[i] if equip.size()>i else "",i,Rect2(28+i*(rw+10.),yy-4.,rw,100))
		yy+=90.+20.
	# 전투력과 필살기 구성
	var power=P.team_power(p,deck)
	var change=power-P.team_power(p)
	txt(box,"전투력",Rect2(30,yy+3,80,24),15,MUTE,760,LEFT)
	var value=fmt(power)
	txt(box,value,Rect2(28,yy+20,300,60),50,CREAM,900,LEFT,"num")
	if change:
		txt(box,("+" if change>0 else "−")+fmt(abs(change)),Rect2(40+A.measure(value,50,900,"num"),yy+42,160,32),22,AQUA if change>0 else ROSE,850,LEFT,"num")
	var cy=yy+94.
	txt(box,"필살기 구성",Rect2(30,cy,120,24),15,MUTE,760,LEFT)
	var sorts={}
	for id in deck:
		var reach=Score.reach_of(P.H[id].skill.type)
		if not sorts.has(reach[0]):sorts[reach[0]]=[0,reach[1]]
		sorts[reach[0]][0]+=1
	var px_=30.
	var limit=w-(cy+60.)*SLOPE-20.
	cy+=30.
	for key in sorts:
		var label=key+"  %d"%sorts[key][0]
		var need=A.measure(label,15,820)+26.
		if px_+need>limit:
			px_=30.
			cy+=36.
		px_+=pin(box,px_,cy,label,sorts[key][1],15,true,28)+8.
	if deck.size()<5:txt(box,"동료 %d명을 더 골라 주세요."%(5-deck.size()),Rect2(30,h-38.,340,26),15,ROSE,760,LEFT)
	else:txt(box,"카드를 누르면 편성에서 빠집니다.",Rect2(30,h-38.,340,26),14,MUTE,640,LEFT)

func member_card(parent,id,i,r,lean):
	# 이웃한 빗면끼리 겹치지 않도록 누르는 자리는 가운데 기둥만 쓴다.
	var b=click(parent,Rect2(r.position.x+lean*.5,0,r.size.x-lean,r.size.y),"member_"+str(i),pick.bind(id,"hero"))
	var box=Rect2(-lean*.5,0,r.size.x,r.size.y)
	var k=SLOPE*50.
	if not id:
		plate(b,box,"track",{"lean":k,"steep":true,"corner":9.})
		icon(b,"plus",b.size.x*.5,r.size.y*.46,34,MUTE)
		txt(b,"빈 칸",Rect2(-10,r.size.y*.54,b.size.x+20,26),15,MUTE,700)
		return
	var item=P.H[id]
	plate(b,box,"tag",{"fill":GRADE_FILL[item.rarity],"lean":k,"steep":true,"corner":10.,"facet":0.,"drop":Color("1b2f6b55"),"depth":4.,"soft":12.})
	var ink=box.grow(-3.)
	var navy=Color("14204f")
	var pair=A.tints(item.rarity)
	var face=cutout(b,A.gradient(pair),ink,k,8.,Vector2(.5,.5),{"wash":navy,"wash_axis":Vector2(0,1),"wash_from":.49,"wash_to":.74})
	var stage_h=ink.size.y-134.
	var mid=Vector2(ink.size.x*.5+lean*.08,34.+stage_h*.5)
	var span=ink.size.x-lean-5.
	image(face,A._light,A.center(mid,Vector2(span,stage_h)),Color(Color(item.color).lightened(.46),.60))
	var actor=art(face,A.thumb(id,"figures"),A.center(mid,Vector2(span,stage_h)))
	image(face,A._light,A.center(Vector2(mid.x,actor.get_rect().end.y+4.),Vector2(span*.78,13.)),Color(.05,.10,.22,.44))
	Day.mark(face,false)
	badge(b,item.rarity,lean*.5-3.,9.,44)
	var x=-lean*.5+15.
	var w=b.size.x-10.
	var h=r.size.y
	var reach=Score.reach_of(item.skill.type)
	pin(face,-ink.position.x+x+9.,h-97.,reach[0] if A.measure(reach[0],12,820)<w-24. else reach[4],reach[1],12,true,20)
	var px=20
	while px>14 and A.measure(item.name,px,860,"title")>w-4.:px-=1
	over(face,item.name,Rect2(-ink.position.x+x+3.,h-76.,w+8.,30),px,Color.WHITE,navy,860,LEFT,"title",5)
	txt(face,fmt(P.power_of(p,id)),Rect2(-ink.position.x+x-3.,h-46.,w,30),23,GOLD,900,LEFT,"num")

func relic_card(parent,id,i,r):
	var b=click(parent,r,"equipped_"+str(i),pick.bind(id,"relic"),"light" if id else "track",{"lean":0.,"corner":9.})
	if not id:
		icon(b,"plus",r.size.x*.5-26.,r.size.y*.5,18,MUTE)
		txt(b,"유물",Rect2(r.size.x*.5-10.,0,60,r.size.y),15,MUTE,700,LEFT)
		return
	var item=P.R[id]
	plate(b,Rect2(0,12,4,r.size.y-24.),"tag",{"fill":A.GRADE[item.rarity],"lean":0.,"corner":2.,"drop":Color.TRANSPARENT})
	art(b,A.thumb(id,"relics"),Rect2(10,6,36,36))
	var level_=P.relic_level(p.relics[id])
	var lv="Lv.%d"%level_
	var lw=A.measure(lv,14,850,"num")
	var gist=relic_gist(id,level_)
	var x=51.
	var px=15
	while px>13 and A.measure(item.name,px,760)>r.size.x-x-lw-16.:px-=1
	txt(b,item.name,Rect2(x,13,r.size.x-x-lw-12.,22),px,WHITE,760,LEFT)
	txt(b,lv,Rect2(r.size.x-lw-14.,13,lw+6.,22),14,MUTE,850,RIGHT,"num")
	px=19
	while px>15 and A.measure(gist[0],px,880)>r.size.x-24.:px-=1
	txt(b,gist[0],Rect2(14,43,r.size.x-18.,27),px,SKY,880,LEFT)
	txt(b,gist[1],Rect2(14,70,r.size.x-18.,21),14,WHITE,620,LEFT)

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
	# 가로 창의 카드는 기울어 있다. 카드 판과 같은 자리, 같은 각도로 덮는다.
	var first_=slot.get_child(0) if slot.get_child_count() else null
	var skewed=kind=="hero" and first_ is Control and first_.position.x<-1.
	var area=Rect2(first_.position,first_.size) if skewed else Rect2(Vector2.ZERO,slot.size)
	var c=plate(slot,area,"tag",{"fill":Color("ffe04a66"),"corner":10. if skewed else 8.,"trim":A.LEMON,"edge":2.,"lean":SLOPE*50. if skewed else 0.,"steep":skewed,"facet":0.})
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
	var bosses=P.bosses_of(p,vm.get("mode","main"),vm.get("stage",p.cleared+1))
	if vm.tab=="hero":vm.deck=P.auto_deck(p,[],null,P.TEAM,bosses)
	else:vm.worn=P.auto_relics(p,[],3,vm.deck,bosses)
	refresh()

func save():
	if not act("loadout",{"ids":vm.deck,"relics":vm.worn}).ok:return
	if P.ftue_next(p)=="formation" and act("ftue",{"done":"formation"}).ok:
		app.guide.finish_intro()
		return
	close_sheet()
	if app.base.page_id=="home":app.refresh(app.base)
	note("편성을 저장했습니다." if not vm.get("weekly",false) else "유물 장착을 저장했습니다.")

extends "res://ui/sheet.gd"
## Dialogs whose content comes from the live, paused simulation. Skill and
## status text share the same queries as the board's hold-to-preview cards.
const B=P.Battle
const Tactics=preload("res://ui/counterplay.gd")
const SOLO=["luna","storm_sage","snow_rabbit","time_ruler","phantom","galaxy_whale","frost_witch","great_detective","guardian","behemoth"]
var b
var s
var stage
var locked=false

func build():
	b=app.run
	if b:s=b.s
	stage=app.base
	match page_id:
		"training":training()
		"reward":blessings()
		"intel":enemy()
		"skill_info":skill()
		"unit_info":unit()
		"status":status()
		"leave":departure()
		"retire":retire()


func rich_line(value,px=16,c=WHITE,after=8.):
	y+=rich(body,value,1,y,bw-3,px,c).size.y+after

func measure_chip(parent,value,x,cy,col=GOLD):
	var w=A.measure(value,14,710)+19
	tag(parent,Rect2(x,cy,w,25),value,col,14)
	return w+6

func labels(values,c=AQUA):
	var x=0.
	for line_ in values:
		if not line_:continue
		var w=A.measure(line_,14,710)+19
		if x+w>bw and x>0:
			x=0
			y+=31
		if w>bw:
			rich_line(line_,15,c)
		else:x+=measure_chip(body,line_,x,y,c)
	if x>0:y+=34

func training():
	var cap=b.train_cap()
	frame("동료 훈련","이번 전투 한정",609,830,{"icon":"upgrade"})
	var gold=stage.field.effects.shown_gold(s.deck.map(func(id):return b.upgrade_cost(id) if s.upgrades[id]<cap else 0))
	var intro=plate(body,Rect2(0,y,bw,44),"dark")
	icon(intro,"coin",23,22,22)
	txt(intro,"%s G"%fmt(gold),Rect2(41,0,bw*.31,44),19,GOLD,810,LEFT)
	var guide="공격력 +25%%씩   ·   최대 %d회"%cap if cap else "별빛 서약으로 훈련 제한"
	txt(intro,guide,Rect2(bw*.34,0,bw*.66-14,44),15,AQUA if cap else ROSE,660,RIGHT)
	y+=58
	for id in s.deck:
		var u=b.best_unit(id)
		var rank=0
		for on_board in s.board:
			if on_board and on_board.hero==id:rank=maxi(rank,on_board.rank)
		var h=P.H[id]
		var amount=s.upgrades[id]
		var price=b.upgrade_cost(id)
		var full=amount>=cap
		var enabled=not full and s.gold>=price
		var role=" · ".join(b.given_effects(u,s.board.find(u))) if u and id in ["snow_rabbit","frost_witch"] else B.training_bonus(id,amount)
		# 골드를 쓰기 전에 무엇이 얼마나 오르는지 먼저 보여 준다.
		var now_=drill(u,id,0) if u else ""
		var then_=drill(u,id,1) if u and not full else ""
		var gain=("공격력 %s"%now_ if now_ else "공격력 +%d%%"%(amount*25) if amount or full else "")
		var chosen=vm.get("fresh","")==id
		var r=click(body,Rect2(0,y,bw,90),"train_"+id,train.bind(id) if enabled else null,"velvet" if chosen else "plate" if enabled else "dark")
		var x=72
		var w=bw-x-84
		var heading=h.name+"  "+("%d성"%rank if rank else "· 미배치")
		txt(r,heading,Rect2(x,8,w,23),17,CREAM if rank else MUTE,760,LEFT)
		for i in cap:
			var seg=minf(24.,w/float(maxi(1,cap))-4.)
			block(r,Rect2(x+i*(seg+4),36,seg,5),A.AQUA if i<amount else Color("cfdcec") if bright else Color("46579a"))
		var line_y=47.
		if gain:
			if now_:line_y=drill_line(r,x,line_y,w,now_,then_)
			else:
				txt(r,gain,Rect2(x,line_y,w,22),15,WHITE,700,LEFT)
				line_y+=22.
		elif not role:
			txt(r,"공격력 +25%",Rect2(x,line_y,w,22),15,AQUA,700,LEFT)
			line_y+=22.
		if role:
			var more=para(r,role,x,line_y+1.,w,14,MUTE,590,LEFT,2)
			line_y=more.position.y+more.size.y
		var ht=maxf(82.,line_y+10.)
		r.size.y=ht
		var badge_=plate(r,Rect2(bw-80,ht*.5-19,71,38),"teal" if enabled else "off")
		if full or not cap:txt(badge_,"완료" if full and cap else "제한",Rect2(4,-1,63,38),16,GOLD if full and cap else MUTE,800)
		else:
			icon(badge_,"coin",20,19,19)
			txt(badge_,str(price),Rect2(30,-1,35,38),17,INK if enabled else MUTE,850,MID,"num")
		var face=portrait(r,id,37,ht*.5,55.)
		if chosen:
			if not reduced:pulse_in(face,.0,Vector2(0,-4),.18)
		y+=ht+7.
	prose("훈련하면 오라와 감속 등 일부 특성 수치도 함께 증가합니다.",MUTE,14,LEFT,560,0)
	primary("전투로 돌아가기")
	end()

# 완료 후에도 첫 수치의 시작점과 글자 크기를 유지한다. 10만 이상은 공통 단위를 사용한다.
func drill_line(r,x,line_y,w,now_,then_):
	var px=16 if w>=176. else 14
	var cw=ceilf(maxf(A.measure("88,888",px,900,"num"),A.measure("88.8만",px,900,"num")))+6.
	var label_w=minf(48.,w-cw*2.-18.)
	if label_w<36.:
		txt(r,"공격력",Rect2(x,line_y,w,19),13,MUTE,700,LEFT)
		line_y+=18.
		label_w=0.
	else:txt(r,"공격력",Rect2(x,line_y,label_w,22),13,MUTE,700,LEFT)
	txt(r,now_,Rect2(x+label_w,line_y,cw,22),px,WHITE,820,LEFT,"num",0,0,false)
	if then_:
		icon(r,"next",x+label_w+cw+8.,line_y+11.,12,MUTE)
		txt(r,then_,Rect2(x+label_w+cw+18.,line_y,cw,22),px,AQUA,820,LEFT,"num",0,0,false)
	return line_y+22.

## 지금 배치 그대로 훈련을 한 번 더 했을 때의 공격력. 셈은 전투 엔진이 한다.
func drill(u,id,more):
	s.upgrades[id]+=more
	var i=s.board.find(u)
	var hit=b.combat_stats(u,i).damage*b.personal_trait(u,i).get("zoneDamageMultiplier",1.)
	s.upgrades[id]-=more
	return strength(hit)

func train(id):
	if locked:return
	locked=true
	if stage.train_hero(id):
		vm.fresh=id
		refresh()
	else:locked=false

func blessings():
	frame("축복 선택","웨이브 %d 클리어"%s.wave,615,796,{"closable":false,"foot":23.,"icon":"award"})
	var name_=s.get("settlement")
	if name_:
		var sum_=name_.base+name_.dividend+name_.edict
		if sum_>0:section("기본 보상과 배당","+%s G"%fmt(sum_))
	prose("축복 하나를 선택해 주세요.",MUTE,16,LEFT,600,19)
	for j in s.reward.size():
		var id=s.reward[j]
		var blessing=P.blessing[id]
		var col=[AQUA,GOLD,LILAC][j]
		var r=click(body,Rect2(0,y,bw,108),"reward_"+id,accept_blessing.bind(id),"plate",{"corner":9.})
		r.sound=""
		var n=clampf(bw*.19,68.,93.)
		var left=n+22.
		var w=bw-left-26
		var category="전투 내내" if blessing.category=="영구" else blessing.category
		var tag_w=A.measure(category,13,760)+18
		tag(r,Rect2(bw-tag_w-18,15,tag_w,24),category,col,13)
		txt(r,blessing.name,Rect2(left,12,w-tag_w,30),20,CREAM,785,LEFT)
		var t=para(r,blessing.text,left,48,w,16,WHITE,550,LEFT,3)
		var h=maxf(n+23,t.position.y+t.size.y+18)
		r.size.y=h
		var center=Vector2(n*.5+12,h*.5)
		plate(r,A.center(center,n),"tag",{"fill":[Color("eaf7fd"),Color("cfeaf8")] if bright else [Color("35478f"),Color("2a3a7a")],"corner":8.,"lean":0.})
		image(r,A.frame("blessings",blessing.icon),A.center(center,n*.92))
		pulse_in(r,j*.063,Vector2(0,18),.3)
		y+=h+11
	end(0)

func hotkey(e):
	if page_id=="reward" and e.keycode>=KEY_1 and e.keycode<=KEY_3:
		accept_blessing(s.reward[e.keycode-KEY_1])
		return true
	return false

func accept_blessing(id):
	if locked or not app.run:return
	locked=true
	if app.command(b.choose_reward(id)):
		app.cue("blessing")
		app.reward_guide=true
		app.close()
		app.saving_due()
	else:locked=false

func skill():
	var id=vm.id
	var h=P.H[id]
	var u=b.best_unit(id)
	var preview=b.cast_preview(id)
	var title=preview.get("name",b.skill_name(id)) if preview else b.skill_name(id)
	frame(title,h.name+"   ·   필살기",585,764)
	var cast=b.cast_problem(id)
	var ready=not cast and not app.paused
	portrait(body,id,40,y+39,77)
	var cost="별빛  %d"%b.skill_cost(id)
	if id=="star_boy":cost+=" 이상"
	if h.skill.get("goldCost",0):cost+="   ·   골드 %d"%h.skill.goldCost
	txt(body,cost,Rect2(96,y+1,bw-98,27),19,GOLD,765,LEFT)
	var who="전장에 이 동료가 없습니다."
	if u:who="현재 %d성 %s 발동"%[u.rank,h.name]
	if id=="miracle_larva":who="전장의 라바와 코쿤 모두 우화합니다."
	var read=para(body,who,96,y+36,bw-99,16,MUTE,590)
	y+=maxf(92.,44.+read.size.y)
	if preview:
		divider()
		section("지금 사용하면","%d성"%preview.rank)
		if preview.get("boost"):
			labels([preview.boost.label],AQUA if preview.boost.on else MUTE)
		for line_ in preview.lines:rich_line(line_)
		if preview.get("boost",{}).get("hint",""):rich_line(preview.boost.hint,15,SKY)
	else:rich_line(h.skill.text)
	if b.has_method("rule_cast_warning"):
		var warning=b.rule_cast_warning(id)
		if warning:prose(str(warning),ROSE,15)
	if cast:prose(cast.reason,ROSE,15)
	elif not ready:prose("일시 정지 중입니다.",MUTE,15)
	else:prose("전투 화면에서는 이 동료의 얼굴 카드를 짧게 눌러 사용합니다.",MUTE,15)
	actions(["close_info","돌아가기",dismiss],["cast_now","바로 사용",use_now if ready else null,"gold" if ready else "off","ray"])
	end()

func use_now():
	var id=vm.id
	app.close(true)
	stage.cast_now(id)

func unit():
	var i=vm.index
	var u=s.board[i]
	var id=u.hero
	var h=B.unit_hero(u)
	var given=b.given_effects(u,i)
	var info=b.combat_stats(u,i,true)
	var tr=b.personal_trait(u,i)
	var flame=id=="flame_sage"
	var form=b.unit_form(u)
	var preview=b.cast_preview(id)
	frame(h.name,"%d성   ·   전투 정보"%u.rank,630,832)
	var pow_=strength(info.damage*tr.get("zoneDamageMultiplier",1.))
	var data=[["장판 피해" if flame else "공격력",pow_],["공격 간격","%.2f초"%info.interval],["사거리",h.range],["공격 방식",P.glossary.SHAPE_TEXT.get(h.shape,h.shape)]]
	var t=plate(body,Rect2(0,y,bw,126),"dark")
	var fig=A.figure(form if form else id)
	art(t,fig,Rect2(4,5,99,116))
	var w=(bw-113.)*.5
	for j in 4:
		var x=109.+w*(j%2)
		var top=9.+55.*floori(j*.5)
		txt(t,data[j][0],Rect2(x,top,w,21),15,MUTE,700)
		txt(t,data[j][1],Rect2(x,top+19,w,30),20,GOLD if j==0 else WHITE,810)
	y+=138.
	section("특성","훈련 %d / %d"%[s.upgrades[id],b.train_cap()])
	rich_line(replace_tokens(h.trait.text,b.live_trait_tokens(u),true))
	var values=[]
	var label=tr.get("label","")
	if label:
		if id=="lightning_sage" and tr.active:
			label+=" · 체인 %d%%"%roundi(tr.chainRatio*100.)+(" · 추가 대상 +1" if tr.extraChain else "")
		values.append(label)
	if u.get("cursed",false) or id not in SOLO:
		for effect in given:
			if effect!=label:values.append(effect)
	if values:
		prose("현재 효과",GOLD,14,LEFT,700,5)
		labels(values)
	divider()
	var skill_name=preview.get("name",b.skill_name(id)) if preview else b.skill_name(id)
	section(skill_name,"%d성 시전"%preview.rank if preview else "필살기")
	if preview:
		for line_ in preview.lines:rich_line(line_)
	else:rich_line(h.skill.text)
	divider()
	section("받는 효과")
	var bonuses=info.bonuses.filter(func(k):return k!=tr.get("label",""))
	if bonuses:labels(bonuses,LILAC)
	else:prose("없음")
	prose(h.role,MUTE,15,LEFT,500,2)
	primary("전투로 돌아가기")
	end()

func status():
	var id=vm.id
	var data=P.glossary.STATUS.filter(func(e):return e.id==id)[0]
	frame(data.name,data.side+"에게 걸리는 상태",456,548,{"icon":"aura"})
	prose(data.text,CREAM,18,LEFT,700,16)
	if data.rule:prose(data.rule,WHITE,16)
	actions(["status_all","전체 보기",show_sheet.bind("glossary",{"focus":id})],["confirm","돌아가기",dismiss])
	end()

func enemy():
	var id=vm.get("boss","")
	var boss=P.C.BOSSES.get(id)
	frame("전장 정보",mode_name(s.mode,s.side)+"   ·   웨이브 %d / %d"%[s.wave,B.last_wave(s.mode)],594,820)
	if boss:
		var badge_=plate(body,Rect2(0,y,bw,116),"velvet")
		var col=Color(boss.color)
		image(badge_,A.boss(id),Rect2(0,0,114,114))
		txt(badge_,boss.name,Rect2(122,14,bw-134,29),22,CREAM,830,LEFT)
		var phrase=A.compose(boss.get("trait",boss.get("warning","")),bw-140,15,595)
		var trait_label=rich(badge_,phrase,122,48,bw-136,15,WHITE)
		badge_.size.y=maxf(116,63+trait_label.size.y)
		y+=badge_.size.y+13
		var live=stage.strip.foe
		if live and live.boss==id:
			var detail=["체력 %s / %s"%[P.fmt(ceili(live.hp)),P.fmt(ceili(live.maxHp))]]
			if live.shield>0:detail.append("보호막 "+P.fmt(ceili(live.shield)))
			labels(detail,SKY)
			if s.telegraph and s.telegraph.uid==live.uid:
				var t=s.telegraph
				var now=Tactics.forecast(b,t)
				var tell=t.text.get_slice(" · ",0)
				section(tell,"%.1f초 후 발동"%(ceilf((t.ends-s.time)*10.-.000001)*.1),GOLD)
				prose(now.line,AQUA if now.safe else ROSE,17,LEFT,690,6)
				rich_line(Tactics.GUIDE.get(t.pattern,t.text),16,WHITE,13)
		var attacks=boss.pattern.duplicate() if boss.pattern is Array else [boss.pattern]
		if boss.has("judgement"):attacks.append("thunder")
		for attack in attacks:
			var note=boss.judgement if attack=="thunder" else boss.get("warnings",{}).get(attack,boss.warning)
			var heading=note.get_slice(" · ",0)
			var seconds=3.5 if attack=="thunder" else P.F.TELEGRAPH_TIME.get(attack,2.6)
			var timing="예고 없음" if attack=="curse" else "예고 %.1f초"%seconds
			var chosen=live and s.telegraph and s.telegraph.pattern==attack
			if chosen:continue
			section(heading,timing)
			rich_line(Tactics.GUIDE.get(attack,note),16,WHITE,12)
		divider()
	section("전투 기록",duration(s.time*1000.))
	labels(["처치 %d"%s.stats.kills,"합성 %d"%s.stats.merges,"필살기 %d"%s.stats.skills,"피해 %s"%fmt(s.stats.damage)],AQUA)
	if s.artifacts:
		divider()
		section("장착 유물")
		for key in s.artifacts:
			var level=s.relicLevels.get(key,0)
			prose(P.R[key].name+("  +%s"%level if level else ""),GOLD,16,LEFT,650,5)
			rich_line(relic_text(key,level,true),15,WHITE)
	if s.blessings:
		divider()
		section("선택한 축복")
		for j in s.blessings.size():
			var entry=P.blessing[s.blessings[j]]
			prose("%d   ·   %s"%( [j+1,entry.name]),CREAM,17,LEFT,670,4)
			rich_line(entry.text,15,MUTE)
	prose("동료를 끌어 위치를 옮깁니다. 이름과 성급이 같은 동료끼리 겹치면 합성됩니다. 동료를 누르면 공격 목표를 바꾸거나 회수할 수 있습니다.",MUTE,15)
	if wide:prose("S 소환    T 훈련    A 자동    1–5 필살기    V 배속    P 정지",SKY,15)
	primary("돌아가기")
	end()

func departure():
	frame("전투를 중단하시겠습니까?","일시 정지",522,614)
	prose("저장하면 현재 배치와 웨이브부터 이어서 진행할 수 있습니다. 이어할 때는 입장 횟수가 차감되지 않습니다.",WHITE,16,LEFT,540,18)
	choice_row("retire","이번 전투 포기","격파한 보스까지 기록" if s.mode=="monthly" else "완료한 웨이브까지 정산",show_sheet.bind("retire"),false,"leave")
	actions(["return","계속 전투",dismiss],["save_leave","저장 후 나가기",app.leave_match,"gold","save"])
	end()

func retire():
	frame("도전을 종료하시겠습니까?","이번 전투 포기",480,580)
	var rounds=b.cleared_rounds()
	var line_="완료한 %d웨이브까지 정산됩니다."%rounds
	if s.mode=="monthly":line_="격파한 보스 %d체까지 기록됩니다. 이번 만월 최고 기록을 넘으면 늘어난 만큼 보상을 받습니다."%rounds
	prose(line_,WHITE)
	if s.mode=="weekly":prose("사용한 입장 횟수는 돌아오지 않습니다.",ROSE)
	elif s.mode=="main":prose("첫 클리어 보상을 받을 수 없습니다.",ROSE)
	actions(["return","계속 전투",app.close.bind(true)],["retire_yes","종료하고 기록" if s.mode=="monthly" else "종료하고 정산",app.settle.bind(true),"danger"])
	end()


class_name GardenActions
extends "res://profile/challenges.gd"
## Pure profile commands. The disk store executes these on a private copy
## and publishes the result only after a successful commit.

static func _did(p,id):
	var b=p.beginner
	if b and not b.closed and id not in b.did: b.did.append(id)

static func _receive(table,id) -> bool:
	var ent=table[id]
	var fresh=not ent.owned
	if fresh: ent.owned=true
	else: ent.copies+=1
	return fresh

static func _claim_beginner(p,args) -> Dictionary:
	var day=args.get("day")
	if not PUBLIC:
		var kind=args.get("kind")
		if not is_natural(day,7) or day<1 or kind not in ["login","task"]:return no("보상을 확인해 주세요.")
		var slot=beginner_state(p).days[day-1][kind]
		if not slot.claimable:return no("아직 받을 수 없는 보상입니다.")
		var target=p.beginner
		var prize=slot.reward
		var output={"ok":true,"reward":prize}
		if kind=="login" and day==7:
			var id=args.get("choice")
			if not ur_choices(p).any(func(x):return x.id==id):return no("동료를 선택하세요.")
			output.hero={"id":id,"fresh":_receive(p.heroes,id)}
			target.choice=id
		for key in ["dreams","dust"]:p[key]=mini(SAFE_INT,p[key]+prize.get(key,0))
		p.gifts.bouquet=mini(999,p.gifts.bouquet+prize.get("bouquet",0))
		target["claimed" if kind=="login" else "tasks"].append(day)
		target.closed=target.claimed.size()==7 and target.tasks.size()==7
		return output
	if not is_natural(day,7) or day<1 or not beginner_state(p).days[day-1].claimable: return no("보상을 받을 수 없습니다.")
	var step=G.BEGINNER_DAYS[day-1]
	var b=p.beginner
	var choice=args.get("choice")
	var result={"ok":true,"reward":{"dreams":0,"dust":0,"bouquet":0}}
	if step.login.get("choice") and not ur_choices(p).any(func(x):return x.id==choice): return no("동료를 선택하세요.")
	var parts=[]
	if not day in b.claimed:
		if step.login.get("choice"):
			result.hero={"id":choice,"fresh":_receive(p.heroes,choice)}
			b.choice=choice
		parts.append(step.login)
		b.claimed.append(day)
	if not day in b.tasks:
		parts.append(step.task.reward)
		b.tasks.append(day)
	for part in parts:
		for key in result.reward: result.reward[key]+=part.get(key,0)
	for key in ["dreams","dust"]: p[key]=mini(SAFE_INT,p[key]+result.reward[key])
	p.gifts.bouquet=mini(999,p.gifts.bouquet+result.reward.bouquet)
	b.count=beginner_state(p).count
	if b.claimed.size()==7 and b.tasks.size()==7: b.closed=true
	return result

static func _pull(p,banner,now,c,paid,first,bonus,min_sr=false,boost=false) -> Dictionary:
	if paid and not bonus: p.pity[banner]=mini(9999,p.pity[banner]+1)
	var relic=banner=="relic"
	var id=draw_relic(p,p.relicDraws) if relic else draw_character(p,banner=="season",c.guardian,c.pickup,late_open(unlock_stage(p)),min_sr,boost)
	var item={"id":id,"fresh":_receive(p.relics if relic else p.heroes,id),"banner":banner,"at":now}
	if bonus: item.bonus=true
	if first: item.first=true
	p.history.push_front(item)
	if relic: p.relicDraws+=1
	else: p.draws+=1
	return item

static func _draw(p,args,now) -> Dictionary:
	var banner=args.get("banner")
	var count=args.get("count")
	var free=args.get("free",false)
	var first=args.get("first",false)
	var boost=HAS_STUDY and args.get("boost",false)==true
	var first_key="guardianTen" if banner=="season" else "firstTen"
	if boost and (free or first or count!=10):return no("10회 소환만 퀴즈 혜택을 받을 수 있어요.")
	if banner not in ["normal","season","relic"] or count not in [1,10] or not free is bool or not first is bool: return no("소환 정보를 확인하세요.")
	for k in args:
		if k not in ["banner","count","free","first"] and (PUBLIC or k!="boost"): return no("소환 정보를 확인하세요.")
	if first and (banner=="relic" or count!=10 or p.get(first_key,false) or (banner=="season" and not feature_open(p,"season")) or free): return no("첫 10회 소환을 확인하세요.")
	var key="relicFree" if banner=="relic" else "free"
	if free and (banner=="season" or count!=1 or p.daily[key]): return no("오늘의 무료 소환은 이미 사용했습니다.")
	var cost=0 if free or first else (T.relicDrawCost if banner=="relic" else T.heroDrawCost)*count
	if p.dreams<cost: return no("꿈의결정이 부족합니다. (%d 필요)"%cost)
	if free: p.daily[key]=true
	if first:p[first_key]=true
	p.dreams-=cost
	var c=calendar(now)
	var paid=banner!="relic" and cost>0
	var items=[]
	for i in count:
		var guarantee=first and i==9 and not items.any(func(x):return H[x.id].rarity in ["SR","UR"])
		items.append(_pull(p,banner,now,c,paid,first,false,guarantee,boost))
	var lucky=cost>0 and count==10 and (PUBLIC or boost) and roll(p)<.1
	var bonus=[]
	if lucky:
		for i in 10: bonus.append(_pull(p,banner,now,c,paid,first,true,false,boost))
	if banner=="relic": _did(p,"relic")
	p.history=p.history.slice(0,50)
	var result={"ok":true,"items":items,"bonus":bonus,"lucky":lucky,"cost":cost,"free":free,"pity":p.pity.duplicate()}
	if first: result.first=true
	return result

static func _pity(p,args,now) -> Dictionary:
	var banner=args.get("banner")
	if banner not in ["normal","season"]: return no("교환할 수 없는 소환입니다.")
	if p.pity[banner]<T.pity[banner]: return no("소환 %d회마다 교환할 수 있어요."%T.pity[banner])
	var id=args.get("id")
	var pool=[calendar(now).guardian] if banner=="season" else hero_pool("UR",late_open(unlock_stage(p)))
	if not id in pool: return no("교환할 수 있는 동료를 골라 주세요.")
	if id in C.LATE_COMPANIONS and not late_open(unlock_stage(p)): return no("%s은(는) 스테이지 %d 클리어 후에 교환할 수 있어요."%[H[id].name,C.LATE_UNLOCK_STAGE])
	p.pity[banner]-=T.pity[banner]
	var item={"id":id,"fresh":_receive(p.heroes,id),"banner":banner,"at":now,"pity":true}
	p.history.push_front(item)
	p.history=p.history.slice(0,50)
	return {"ok":true,"item":item,"message":"%s을(를) 데려왔어요"%H[id].name}

static func _dispatch(p,args,now) -> Dictionary:
	if not feature_open(p,"dispatch"): return no("스테이지 %d 클리어 시 해금됩니다."%G.UNLOCKS.dispatch)
	var slot=args.get("slot")
	var id=args.get("id")
	if not is_natural(slot,3) or slot>=dispatch_slots(unlock_stage(p)) or p.dispatches.any(func(d):return d.slot==slot):
		return no("사용 가능한 파견 슬롯을 선택하세요.")
	if id not in H or not p.heroes[id].owned or away(p,id): return no("이미 파견 중인 동료이거나 보유하지 않은 동료입니다.")
	if not PUBLIC:
		if p.active and (id in p.active.deck or id in p.active.get("draft",[])):return no("원정 중인 동료는 파견할 수 없어요.")
		if available(p).size()<=TEAM:return no("전투에 남을 동료가 5명 필요해요.")
	var reward=dispatch_reward(power_of(p,id),p.cleared)
	p.dispatches.append({"slot":slot,"hero":id,"start":now,"end":now+T.dispatchHours*HOUR,"reward":reward.dreams,"dust":reward.dust})
	if not PUBLIC:
		var a=p.active
		if a and pending_draft(a) and id in a.draftPool:
			var missing=TEAM-a.draft.size()-remaining_draft(p).size()
			if missing>0:a.draftPool.append_array(draft_pool(p).filter(func(k):return k not in a.draftPool).slice(0,missing))
			if missing>0 or a.offers.any(func(option):return option.id==id):a.offers=draft_offers(p)
		p.deck.erase(id)
		for k in available(p):
			if p.deck.size()<TEAM and k not in p.deck:p.deck.append(k)
	return {"ok":true,"message":"파견 출발 · %d시간 후 귀환"%T.dispatchHours}

static func _claim_dispatch(p,slot,now) -> Dictionary:
	for d in p.dispatches:
		if d.slot!=slot or d.end>now: continue
		var dust=dispatch_dust(d.get("dust",0),p.beds,unlock_stage(p))
		p.dreams+=d.reward
		p.dust+=dust
		p.dispatches.erase(d)
		if not PUBLIC and p.active and pending_draft(p.active) and p.active.offers.size()==2 and p.active.offers[0].id==p.active.offers[1].id and remaining_draft(p).size()>1:
			p.active.offers=draft_offers(p)
		var msg="파견 보상 · "+("별가루 +%s · "%fmt(dust) if dust else "")+"꿈의결정 +"+fmt(d.reward)
		return {"ok":true,"reward":d.reward,"dust":dust,"message":msg}
	return no("아직 파견 중입니다.")

static func _request_arrive(p,now) -> Dictionary:
	var state=request_state(p,now)
	var empty={"ok":true,"arrived":[]}
	if now<state.next or state.active.size()>=E.REQUEST_MAX: return empty
	var busy=state.active.map(func(t):return Q[t.id].hero)
	var candidates=[]
	for hero in request_heroes:
		if not p.heroes[hero].owned or hero in busy: continue
		var next=null
		for id in Q:
			var item=Q[id]
			if item.hero==hero and not id in state.claimed and (not next or item.order<next.order): next=item
		if next: candidates.append(next.id)
	if not candidates: return empty
	var id=rand_item(p,candidates)
	state.next=now+E.REQUEST_GAP_MIN+floori(roll(p)*E.REQUEST_GAP_SPAN)
	state.active.append({"id":id,"at":now,"seen":false,"count":0,"done":false})
	p.requests=state
	return {"ok":true,"arrived":[id]}

static func _request_command(p,action,id) -> Dictionary:
	for task in safe_dict(p.get("requests")).get("active",[]):
		if task.id!=id: continue
		if action=="requestSeen":
			task.seen=true
			return {"ok":true}
		if action=="requestDecline":
			if task.done: return no("이미 끝낸 부탁은 거절할 수 없습니다.")
			p.requests.active.erase(task)
			return {"ok":true}
		if not task.done: return no("아직 끝나지 않은 부탁입니다.")
		var hero=Q[id].hero
		var gift=G.FAVORITE[hero]
		p.gifts[gift]=mini(999,p.gifts[gift]+E.REQUEST_REWARD.gifts)
		add_bond(p.heroes[hero],E.REQUEST_REWARD.bond)
		p.requests.active.erase(task)
		p.requests.claimed.append(id)
		var afterword=Q.values().all(func(q):return q.hero!=hero or q.id in p.requests.claimed)
		if afterword and not hero in p.requests.after: p.requests.after.append(hero)
		return {"ok":true,"hero":hero,"gift":gift,"points":E.REQUEST_REWARD.bond,"afterword":afterword}
	return no("부탁을 찾을 수 없습니다.")

static func _begin(p,args,now) -> Dictionary:
	if p.active: return no("진행 중인 원정을 먼저 이어하세요.")
	var mode=args.get("mode")
	if mode in ["oath","twin"]: return begin_event(p,mode,args,now)
	if mode not in ["main","weekly","monthly"]: return no("원정 종류를 확인하세요.")
	var ids=args.get("deck",p.deck)
	if not valid_ids(ids,H,TEAM,true) or not owns(ids,p.heroes) or not all_ready(p,ids): return no("서로 다른 동료 %d명이 필요합니다."%TEAM)
	var c=calendar(now)
	var stage=args.get("stage",mini(C.MAIN_STAGES,p.cleared+1))
	if mode=="weekly" and unlock_stage(p)>=C.TIERS.easy.unlock: stage=weekly_stage(p,now)
	var unlocked=maxi(p.cleared,p.get("stageLegacyCleared",0)) if mode=="weekly" else p.cleared
	if not is_natural(stage,C.MAIN_STAGES) or stage<1 or stage>unlocked+1: return no("이전 스테이지를 먼저 클리어하세요.")
	var tier=args.get("tier","easy")
	if mode!="main":
		var issue=tier_problem(p,tier)
		if issue: return no(issue)
	if mode=="weekly":
		if weekly_state(p,now).left<=0: return no("이번 드래프트의 입장 횟수를 모두 사용했습니다.")
		if p.weekly!=c.week:
			p.weekly=c.week
			p.weeklyRuns=0
			p.weeklyBest=null
		p.weeklyRuns+=1
	p.active=new_active(p,mode,stage,ids,now,tier)
	if mode=="main": p.active.erase("tier")
	if mode=="weekly":
		p.active.draftPool=draft_pool(p)
		p.active.draft=[]
		p.active.offers=draft_offers(p)
	capture_battle(p)
	return {"ok":true}

static func _draft(p,index) -> Dictionary:
	var a=p.active
	if not a or a.mode!="weekly" or a.draft.size()>=TEAM or not is_natural(index,1): return no("제시된 두 후보 중에서 선택하세요.")
	if index>=a.offers.size() or a.offers[index].id in a.draft: return no("선택할 수 없는 동료입니다.")
	var choice=a.offers[index]
	if not can_fight(p,choice.id):return no("파견 중인 동료입니다.")
	a.draft.append(choice.id)
	if choice.boon=="focus": a.boon+=1
	if a.draft.size()==TEAM:
		a.deck=a.draft.duplicate()
		a.offers=[]
		a.snapshot.meta=battle_meta(p,a.deck)
	else: a.offers=draft_offers(p)
	return {"ok":true}

static func grant_clear_unlocks(p) -> Array:
	var fresh=[]
	for stage in C.CLEAR_UNLOCKS:
		if p.cleared<int(stage): continue
		for id in C.CLEAR_UNLOCKS[stage]:
			if p.heroes.has(id) and not p.heroes[id].owned:
				p.heroes[id].owned=true
				fresh.append(id)
	return fresh

static func valid_record(r) -> bool:
	if r==null: return true
	if not r is Dictionary or not r.get("period") is String or not r.get("token") is String or r.token.length()>100: return false
	if not is_natural(r.get("round"),1000) or not is_natural(r.get("at")) or calendar(r.at).month!=r.period: return false
	for k in ["damage","seconds"]:
		if not is_number(r.get(k)) or r[k]<0 or r[k]>=1e100: return false
	return r.get("tier","easy") in C.TIERS and valid_ids(r.get("deck"),H,TEAM,true)

static func _settle(p,args,now) -> Dictionary:
	var a=p.active
	if not a or a.token!=args.get("token") or not is_natural(args.get("round")): return no("이미 정산한 원정입니다.")
	var out={"ok":true,"reward":0,"record":null,"newBest":false,"perfect":false,"firstPerfect":false,"clearReward":0,
		"unlocked":[],"partOpened":false,"dust":0,"bond":[],"star":null}
	var won=args.get("won",false)==true
	var tier=a.get("tier","easy")
	match a.mode:
		"main":
			var first=won and a.stage==p.cleared+1
			if first:
				p.cleared=a.stage
				out.clearReward=stage_reward(a.stage)
				out.reward=out.clearReward
				out.unlocked=grant_clear_unlocks(p)
				out.partOpened=a.stage==C.PART_STAGES
			out.dust=stage_dust(a.stage,won,first,args.round)
			p.dust+=out.dust
			if PUBLIC and won and feature_open(p,"library"): out.star=light_star(p.study.library)
			out.perfect=won and args.get("perfect",false)==true
			if out.perfect and a.stage<=p.cleared and not a.stage in p.perfect:
				p.perfect.append(a.stage)
				p.perfect.sort()
				out.reward+=G.PERFECT_REWARD
				out.firstPerfect=true
		"weekly":
			if PUBLIC and a.draft.size()==TEAM: _did(p,"draft")
			var wave=mini(C.CHALLENGE_WAVES,args.round)
			out.earned=weekly_reward(tier,wave,won)
			out.paidBefore=p.weeklyBest.reward if p.weeklyBest else 0
			if out.earned>out.paidBefore:
				out.reward=out.earned-out.paidBefore
				out.newBest=true
				p.weeklyBest={"round":wave,"won":won,"tier":tier,"reward":out.earned}
			out.best=p.weeklyBest.duplicate(true) if p.weeklyBest else null
			out.left=E.WEEKLY_ENTRIES-p.weeklyRuns
		"monthly":
			var record={"period":calendar(now).month,"token":a.token,"round":args.round,"damage":args.get("damage",0),
				"seconds":args.get("seconds",0),"at":now,"deck":a.deck.duplicate(),"tier":tier}
			if not valid_record(record): return no("전투 기록을 확인하세요.")
			out.record=record
			out.newBest=better_month(record,current_record(p,now))
			if out.newBest: p.monthlyBest=record
			if better_record(record,p.monthlyLifetime): p.monthlyLifetime=record
			var best=current_record(p,now)
			var paid=monthly_paid(p,now)
			out.earned=monthly_reward(best)
			out.paidBefore=paid if paid!=SAFE_INT else out.earned
			out.reward=monthly_due(p,now)
			if out.reward>0:
				p.monthly=best.period
				p.monthlyClaim=best.duplicate(true)
		"oath","twin":
			if not args.has("won"): args=plus(args,{"won":false})
			var result=settle_oath(p,a,args,now) if a.mode=="oath" else settle_twin(p,a,args,now)
			out.reward+=result.pay
			result.erase("pay")
			out.merge(result,true)
	if PUBLIC and a.mode in ["weekly","monthly"] and tier=="abyss" and args.round>=1:
		# Personal records are portable. There is no network client in the
		# standalone edition and the web server's rank identity is never sent.
		var rounds=mini(C.CHALLENGE_WAVES,args.round)
		if p.get("abyssBest",{}).get("rev")!=1:p.abyssBest={"rev":1,"weekly":null,"monthly":null}
		var old=p.abyssBest[a.mode]
		var seconds=clampi(roundi(args.get("seconds",0)),60,21600) if won and rounds==C.CHALLENGE_WAVES else null
		if old==null or old.round<rounds or old.round==rounds and seconds!=null and (old.seconds==null or seconds<old.seconds):
			p.abyssBest[a.mode]={"round":rounds,"seconds":seconds}
	var points=(G.BATTLE_BOND.win if won else mini(G.BATTLE_BOND.lossMax,args.round)) if PUBLIC else 0
	if points>0:
		for id in a.deck:
			var e=p.heroes[id]
			if not e.owned or e.bond>=G.BOND_MAX: continue
			var hearts=add_bond(e,points)
			out.bond.append({"id":id,"points":points,"hearts":hearts,"opened":e.bond==G.BOND_MAX})
	if args.has("feats"): out.requestsDone=apply_requests(p,a.deck,args.feats) if valid_feats(args.feats) else []
	p.dreams+=out.reward
	p.daily.combat=true
	if is_natural(args.get("merges"),999): p.daily.merges=mini(9999,p.daily.merges+args.merges)
	var receipt={"at":now,"mode":a.mode,"stage":a.stage,"round":args.round,"reward":out.reward,"won":won}
	if a.get("tier"): receipt.tier=a.tier
	if out.perfect: receipt.perfect=true
	p.results.push_front(receipt)
	p.results=p.results.slice(0,30)
	p.active=null
	return out


static func command(p,action,args: Dictionary={},now=-1) -> Dictionary:
	now=safe_now(p,xp_millis() if now<0 else now)
	if p.daily.day!=calendar(now).day:p.daily=fresh_daily(now)
	if not PUBLIC and p.beginner and not p.beginner.closed and p.beginner.last!=p.daily.day and p.beginner.count<7:
		p.beginner.count+=1
		p.beginner.last=p.daily.day
	var id=args.get("id")
	var ids=args.get("ids")
	var ent=p.heroes.get(id)
	match action:
		"lab":return laboratory(p,args.get("op",""),args.get("data",{}),now)
		"tick":pass
		"answer":
			return _answer(p,args,now)
		"studyReward":
			# Saving the answer and issuing the exact perk is a single transaction.
			# Killing the application during the reveal cannot roll the same draw twice.
			var response=_answer(p,args,now)
			if not response.ok:return response
			var result
			if args.get("kind")=="term":
				result=_hurry(p,response.correct,now)
			else:
				result=_draw(p,{"banner":args.get("banner"),"count":10,"boost":response.correct},now)
			result.correct=response.correct
			return result
		"accelerate":
			return _hurry(p,args.get("correct")==true,now)
		"libraryStar":
			if not HAS_STUDY:return no()
			var library=p.study.library
			if library.index>=G.CONSTELLATIONS.size():return no("별자리를 모두 완성했어요.")
			var day=calendar(now).day
			if library.day==day:return no("오늘의 별은 이미 밝혔어요.")
			for item in p.study.wrong:
				if item.kind!=args.get("kind") or item.id!=id:continue
				p.study.wrong.erase(item)
				library.day=day
				var point=light_star(library)
				return {"ok":true,"star":point,"completed":point.completed,"message":"별 하나를 밝혔어요."}
			return no("오답 노트에서 복습할 문제를 골라 주세요.")
		"preset":
			var slot=args.get("slot")
			var group=args.get("deck",[])
			var worn=args.get("relics",[])
			if not is_natural(slot,2) or not valid_ids(group,H,TEAM,true) or not owns(group,p.heroes) or not valid_ids(worn,R,3) or not owns(worn,p.relics):return no("동료 다섯 명과 유물을 확인하세요.")
			if not p.has("presets"):p.presets=[null,null,null]
			p.presets[slot]={"deck":group.duplicate(),"relics":worn.duplicate()}
			return {"ok":true,"message":"편성 %d 저장 완료"%(slot+1)}
		"eventSeen":
			if not id is String or id.length()>12: return no("이벤트를 확인하세요.")
			p.eventSeen=id
		"ftue":
			if args.get("reset",false) or (args.has("done") and not args.done in G.FTUE_STEPS) or (args.has("seen") and not args.seen in G.UNLOCKS) or (args.has("tour") and not args.tour in G.TOUR_IDS):
				return no("튜토리얼 정보를 확인하세요.")
			for key in ["tour","done","seen"]:
				var list=p.ftue["tours" if key=="tour" else key]
				if args.has(key) and args[key] not in list: list.append(args[key])
			if args.get("skip")==true:
				p.ftue.skipped=true
				p.ftue.done=G.FTUE_STEPS.duplicate()
		"beginnerClaim": return _claim_beginner(p,args)
		"memory":
			var story=stories.get(id)
			if not story or not ent or not ent.owned or ent.bond<story.unlockBond or not is_natural(args.get("page"),story.paragraphs.size()-1):
				return no("호감도 10에서 인연 이야기가 열립니다.")
			p.memories[id]={"page":args.page,"of":story.paragraphs.size(),"read":p.memories.get(id,{}).get("read",false) or args.page==story.paragraphs.size()-1}
		"draw": return _draw(p,args,now)
		"pityClaim": return _pity(p,args,now)
		"bed":
			if id not in G.BED_IDS: return no("알 수 없는 화단입니다.")
			if not bed_open(id,unlock_stage(p)): return no("스테이지 %d 클리어 후 열립니다."%T.beds[id].unlock)
			var cost=bed_cost(id,p.beds[id])
			if cost>SAFE_INT or p.dust<cost: return no("별가루가 부족합니다.")
			p.dust-=cost
			p.beds[id]+=1
			_did(p,"water")
			return {"ok":true,"level":p.beds[id]}
		"enhance":
			var relic=args.get("kind")=="relic"
			var e=p.relics.get(id) if relic else ent
			if not e or not e.owned: return no("보유한 동료나 유물만 강화할 수 있습니다.")
			var cost=relic_cost(R[id].rarity,e.enhance) if relic else duplicate_cost(e.enhance)
			if cost>SAFE_INT or e.copies<cost: return no("중복 %s이 %d개 필요합니다."%["유물" if relic else "동료",cost])
			e.copies-=cost
			e.enhance+=1
			return {"ok":true,"message":"강화 +%d 달성"%e.enhance}
		"partner":
			if not ent or not ent.owned: return no("아직 획득하지 못한 동료입니다.")
			if p.partner!=id: p.lobby=null
			p.partner=id
		"pet":
			var day=calendar(now).day
			if p.petDay==day: return no("오늘 인사는 이미 완료했습니다.")
			p.petDay=day
			var hearts=add_bond(p.heroes[p.partner],G.GREETING_POINTS)
			p.dreams+=40
			_did(p,"greet")
			return {"ok":true,"hearts":hearts,"message":"인사 완료 · 꿈의결정 +40"+(" · 호감도 상승!" if hearts else "")}
		"gift":
			var gift=args.get("gift")
			if not ent or not ent.owned or not gift in G.GIFT_IDS: return no("선물할 수 없습니다.")
			if p.gifts[gift]<1: return no("%s이(가) 없습니다."%G.GIFTS[gift].name)
			if ent.bond>=G.BOND_MAX: return no("호감도가 이미 최고예요.")
			p.gifts[gift]-=1
			var points=gift_points(id,gift)
			var hearts=add_bond(ent,points)
			var favorite=G.FAVORITE[id]==gift
			_did(p,"gift")
			return {"ok":true,"points":points,"hearts":hearts,"favorite":favorite,"line":lines.FAVORITE_LINES.get(id) if favorite else lines.GIFT_LINES.get(id)}
		"noticeLate": p.noticeLate=unique(p.noticeLate+late_notices(p))
		"lobby":
			if args.has("id") and id==null:
				p.lobby=null
				return {"ok":true}
			if id not in stories or not ent or not ent.owned or ent.bond<G.BOND_MAX: return no("호감도 10에서 메모리얼을 메인 화면으로 쓸 수 있습니다.")
			p.lobby=id
			p.partner=id
		"loadout":
			var worn=args.get("relics")
			if not valid_ids(ids,H,TEAM,true) or not owns(ids,p.heroes) or not all_ready(p,ids):return no("서로 다른 동료 5명을 선택하세요.")
			if not valid_ids(worn,R,3) or not owns(worn,p.relics):return no("서로 다른 유물을 3개까지 장착할 수 있습니다.")
			p.deck=ids.duplicate()
			p.equipped=worn.duplicate()
			return {"ok":true,"message":"출전 편성을 저장했습니다."}
		"deck":
			if not valid_ids(ids,H,TEAM,true) or not owns(ids,p.heroes) or not all_ready(p,ids): return no("서로 다른 동료 %d명을 선택하세요."%TEAM)
			p.deck=ids.duplicate()
			return {"ok":true,"message":"편성을 저장했습니다."}
		"relics":
			if not valid_ids(ids,R,3) or not owns(ids,p.relics): return no("보유한 서로 다른 유물을 3개까지 장착할 수 있습니다.")
			p.equipped=ids.duplicate()
			return {"ok":true,"message":"유물 장착을 저장했습니다."}
		"equip":
			if not id in R or not p.relics[id].owned: return no("보유한 유물만 장착할 수 있습니다.")
			if id in p.equipped: p.equipped.erase(id)
			elif p.equipped.size()<3: p.equipped.append(id)
			else: return no("유물은 최대 3개까지 장착할 수 있습니다.")
		"dispatch": return _dispatch(p,args,now)
		"claimDispatch": return _claim_dispatch(p,args.get("slot"),now)
		"idle":
			var reward=idle_reward(p,now)
			if reward<1: return no("아직 모인 별똥별이 없습니다.")
			p.dust+=reward
			p.idleAt=now
			p.daily.idle=true
			return {"ok":true,"reward":reward,"message":"별가루 +"+fmt(reward)}
		"basket":
			var b=basket_state(p,now)
			if b.ready<1: return no("아직 선물이 준비되지 않았어요.")
			var got=[]
			for i in b.ready:
				var gift=G.GIFT_IDS[(b.next+i)%G.GIFT_IDS.size()]
				got.append(gift)
				p.gifts[gift]=mini(999,p.gifts[gift]+1)
			p.basket.next=(b.next+b.ready)%G.GIFT_IDS.size()
			p.basket.at=now if b.full else p.basket.at+b.ready*basket_ms()
			return {"ok":true,"gifts":got,"message":"선물 %d개를 받았어요"%b.ready}
		"daily":
			for task in G.DAILY_MISSIONS:
				if task.id!=id or not mission_done(p.daily,id) or id in p.daily.claimed: continue
				p.daily.claimed.append(id)
				var all=p.daily.claimed.size()==G.DAILY_MISSIONS.size()
				var reward=task.reward+(T.dailyBonus if all else 0)
				p.dreams+=reward
				return {"ok":true,"all":all,"reward":reward,"message":"꿈의결정 +%d"%reward+(" · 모두 완료 보너스 포함" if all else "")}
			return no("아직 받을 수 없는 보상입니다.")
		"begin": return _begin(p,args,now)
		"draft": return _draft(p,args.get("index"))
		"settle": return _settle(p,args,now)
		"claimMonthly":
			var record=current_record(p,now)
			if p.active or not record or record.token!=args.get("token"): return no("현재 만월 토벌전 최고 기록을 확인하세요.")
			var reward=monthly_due(p,now)
			if reward<=0: return no("이번 토벌전 기록 보상은 이미 받았습니다.")
			p.dreams+=reward
			p.monthly=record.period
			p.monthlyClaim=record.duplicate(true)
			return {"ok":true,"reward":reward,"message":"만월 토벌전 기록 보상 · 꿈의결정 +%d"%reward}
		"setting":
			if id=="quality":
				if args.get("value") not in ["standard","high","low"]: return no("화질을 확인하세요.")
			elif id not in ["sound","auto","reduced","cutin"] or not args.get("value") is bool: return no("설정 값을 확인하세요.")
			p.settings[id]=args.value
		"twinParty":
			if p.active and p.active.mode=="twin": return no("진행 중인 쌍성 원정을 먼저 마치세요.")
			var problem=twin_party_problem(p,args)
			if problem: return no(problem)
			var party={}
			for key in E.TWIN_SIDES: party[key]={"deck":args[key].deck.duplicate(),"relics":args[key].relics.duplicate()}
			p.twin=plus(p.get("twin",{}),{"party":party})
			p.twin.erase("set")
		"requestArrive": return _request_arrive(p,now)
		"requestSeen","requestDecline","requestThank": return _request_command(p,action,id)
		"requestAfterRead":
			var hero=args.get("hero")
			if not p.get("requests") or not hero in p.requests.after: return no("아직 후기를 볼 수 없습니다.")
			if not hero in p.requests.read: p.requests.read.append(hero)
		_: return no("사용할 수 없는 동작입니다.")
	return {"ok":true}

static func _answer(p,args,now) -> Dictionary:
	var q=question(args.get("kind"),args.get("id"))
	if not q or not is_natural(args.get("choice"),q.choices.size()-1):return no("문제를 확인해 주세요.")
	var key=q.kind+":"+q.id
	var correct=args.choice==q.answer
	if correct:
		if key not in p.study.solved:p.study.solved.append(key)
	else:
		var wrong=p.study.wrong
		for i in range(wrong.size()-1,-1,-1):
			if wrong[i].id==q.id and wrong[i].kind==q.kind:wrong.remove_at(i)
		wrong.append({"kind":q.kind,"id":q.id,"choice":args.choice,"at":now})
		if wrong.size()>60:wrong.pop_front()
	return {"ok":true,"correct":correct}

static func _hurry(p,correct,now) -> Dictionary:
	if not HAS_STUDY:return no()
	if p.daily.accel:return no("오늘의 가속을 이미 사용했어요.")
	var running=p.dispatches.filter(func(d):return d.end>now)
	if not running:return no("진행 중인 파견이 없습니다.")
	p.daily.accel=true
	if not correct:return {"ok":true,"shifted":0,"message":"내일 다시 도전해 보세요."}
	for d in running:
		var shift=mini(4*HOUR,d.end-now)
		d.start-=shift
		d.end-=shift
	return {"ok":true,"shifted":running.size(),"hours":4,"message":"파견 %d건의 귀환을 최대 4시간 앞당겼어요."%running.size()}

# Only this standalone build has the test commands and test save namespace.
const LAB_CAP=9999999

static func laboratory(p,op,args,now):
	var hint="적용했습니다."
	match op:
		"edit":
			for key in ["dreams","dust"]:
				if not is_natural(args.get(key),LAB_CAP):return no("재화는 0~9,999,999 사이의 정수로 입력하세요.")
				p[key]=args[key]
			var limit=args.get("stage")
			if not is_natural(limit,C.MAIN_STAGES):return no("클리어 수를 확인하세요.")
			if limit!=p.cleared:
				if p.active:return no("먼저 진행 중인 원정을 끝내거나 테스트 메뉴에서 취소해 주세요.")
				p.cleared=limit
				p.perfect=p.perfect.filter(func(n):return n<=limit)
				p.dispatches=p.dispatches.filter(func(d):return d.slot<dispatch_slots(limit))
				p.ftue=fresh_ftue(false)
				p.ftue.done=G.FTUE_STEPS.duplicate()
				p.ftue.skipped=true
				for id in G.UNLOCKS:
					if G.UNLOCKS[id]<=limit:p.ftue.seen.append(id)
				p.ftue.tours=G.TOUR_IDS.duplicate()
				grant_clear_unlocks(p)
			hint="클리어 %d / %d   ·   재화 반영 완료"%[p.cleared,C.MAIN_STAGES]
		"wallet":
			for k in ["dreams","dust"]:p[k]=mini(LAB_CAP,p[k]+10000)
			hint="꿈의결정과 별가루를 10,000씩 지급했습니다."
		"roster":
			test_roster(p)
			p.noticeLate=C.LATE_COMPANIONS.duplicate()
			hint="모든 동료와 유물을 해금했습니다."
		"bond":
			test_roster(p)
			for h in p.heroes.values():
				h.bond=G.BOND_MAX
				h.bondXp=0
			hint="모든 동료의 기억을 열었습니다."
		"spares":
			for h in p.heroes.values():
				if h.owned:h.copies=mini(LAB_CAP,h.copies+30)
			for r in p.relics.values():
				if r.owned:r.copies=mini(LAB_CAP,r.copies+30)
			for k in p.gifts:p.gifts[k]=mini(999,p.gifts[k]+100)
			hint="강화 재료 30개와 선물 100개를 종류별로 지급했습니다."
		"elite","base":
			for h in p.heroes.values():
				if h.owned:h.enhance=15 if op=="elite" else 0
			hint="동료 강화 +15" if op=="elite" else "동료 강화를 0으로 되돌렸습니다."
		"dawn","bare":
			for key in p.beds:
				p.beds[key]={"rose":45,"spring":30,"seed":20,"crit":30,"critDamage":25,"stardust":49}.get(key,0) if op=="dawn" else 0
			hint="온실 성장치를 변경했습니다."
		"dispatch":
			for d in p.dispatches:
				d.end=now
				d.start=now-T.dispatchHours*HOUR
			hint="파견 중인 동료가 귀환했습니다. 정원에서 보상을 받으세요."
		"rest":
			p.idleAt=now-T.idleHours*HOUR
			p.basket.at=now-24*HOUR
			hint="방치 보상과 선물 바구니를 채웠습니다."
		"event":
			p.eventFlip=not p.eventFlip
			p.eventSeen=period("event",now).id
			hint="별빛 서약을 열었습니다." if active_event(now,p.eventFlip)=="oath" else "쌍성 원정을 열었습니다."
		"day":
			if p.beginner and not p.beginner.closed:
				p.beginner.count=mini(7,p.beginner.count+1)
				p.beginner.last=calendar(now).day
			p.daily=fresh_daily(now)
			p.petDay=""
			p.study.library.day=""
			hint="다음 출석일과 오늘의 보상을 준비했습니다."
		"onboarding":
			p.ftue=fresh_ftue()
			p.beginner=fresh_beginner(now)
			p.firstTen=false
			p.erase("guardianTen")
			hint="튜토리얼과 초보자 미션을 초기화했습니다."
		"first":
			p.firstTen=false
			p.erase("guardianTen")
			p.daily.free=false
			p.daily.relicFree=false
			hint="무료 소환을 다시 이용할 수 있습니다."
		"board":
			p.beginner=fresh_beginner(now)
			hint="초보자 미션을 1일차로 되돌렸습니다."
		"week":
			if p.active and p.active.mode=="weekly":p.active=null
			p.weekly=null
			p.weeklyRuns=0
			p.weeklyBest=null
			hint="유성 드래프트 기록을 초기화했습니다."
		"month":
			if p.active and p.active.mode=="monthly":p.active=null
			p.monthly=null
			p.monthlyBest=null
			p.monthlyClaim=null
			hint="이번 만월 토벌전 기록을 초기화했습니다."
		"season":
			p.erase("oath")
			if p.has("twin") and p.twin is Dictionary and p.twin.get("party"):p.twin={"party":p.twin.party}
			else:p.erase("twin")
			if p.active and p.active.mode in ["oath","twin"]:p.active=null
			hint="서약과 쌍성 시즌 기록을 초기화했습니다."
		"request":
			p.requests=request_state(p,now)
			p.requests.next=0
			var arrived=_request_arrive(p,now)
			hint="새 부탁이 도착했습니다." if arrived.arrived else "지금 받을 수 있는 새 부탁이 없습니다."
		"review":
			seed_review(p)
			hint="오답 노트, 오늘의 별과 파견 가속을 준비했습니다."
		"gallery":
			p.study.library.unlocked=G.CONSTELLATIONS.map(func(c):return c.id)
			p.study.library.index=G.CONSTELLATIONS.size()
			p.study.library.stars=0
			hint="별자리 그림을 모두 해금했습니다."
		"course":
			p.study=fresh_study()
			hint="학습 기록을 지웠습니다."
		"cancel":
			p.active=null
			hint="진행 중인 원정을 취소했습니다."
		"new","reset":
			var profile=create_profile(now) if op=="reset" else plain_profile(now)
			profile.settings=p.settings.duplicate()
			profile.revision=p.revision
			profile.trial=op=="new"
			p.clear()
			p.merge(profile)
			hint="해금 계정을 다시 만들었습니다." if op=="reset" else "신규 계정으로 시작합니다."
		_:return no("지원하지 않는 조작입니다.")
	p.godotEdition=Edition.ID
	return {"ok":true,"message":hint}

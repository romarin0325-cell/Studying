class_name GardenChallenges
extends "res://profile/progress.gd"
## A seasonal score and its payment receipt form one transaction. Completing
## a battle across a boundary never erases a newer season's record.

static func oath_bands(score) -> int:
	return E.OATH_BANDS.filter(func(b):return score>=b.score).size()

static func oath_state(p,now) -> Dictionary:
	var key=season(now).id
	var old=p.get("oath")
	var current=old!=null and old.period==key
	return {"period":key,"best":old.best if current else null,"paid":old.paid if current else 0,
		"lifetime":old.lifetime if old else null}.duplicate(true)

static func twin_band_reward(tier,index) -> int:
	return roundi(E.TWIN_BANDS[index].base*C.TIERS[tier].reward)*T.challengeRewardScale

static func twin_party(p) -> Dictionary:
	var raw=safe_dict(safe_dict(p.get("twin")).get("party"))
	var party={}
	for side in E.TWIN_SIDES:
		var value=safe_dict(raw.get(side))
		party[side]={"deck":safe_list(value.get("deck")).duplicate(),"relics":safe_list(value.get("relics")).duplicate()}
	return party

static func owns(ids,table) -> bool:
	if not ids is Array: return false
	for id in ids:
		if not table.has(id) or not table[id].owned: return false
	return true

static func twin_party_problem(p,party) -> String:
	for side in E.TWIN_SIDES:
		var a=safe_dict(safe_dict(party).get(side))
		if not valid_ids(a.get("deck"),H,TEAM,true) or not owns(a.deck,p.heroes) or not all_ready(p,a.deck):
			return "은빛·금빛에 서로 다른 동료 %d명씩 필요합니다."%TEAM
		if not valid_ids(a.get("relics"),R,3) or not owns(a.relics,p.relics):
			return "보유한 서로 다른 유물을 별길마다 3개까지 장착할 수 있습니다."
	if party.left.deck.any(func(id):return id in party.right.deck): return "같은 동료를 두 별길에 편성할 수 없습니다."
	if party.left.relics.any(func(id):return id in party.right.relics): return "같은 유물을 두 별길에 장착할 수 없습니다."
	return ""

static func twin_state(p,now) -> Dictionary:
	var key=season(now).id
	var old=p.get("twin")
	var current=old!=null and old.get("period")==key
	var st={"period":key,"party":twin_party(p),"records":{},"best":{},"paid":{},"lifetime":old.get("lifetime") if old else null}
	for tier in C.TIER_IDS:
		st.records[tier]=old.records[tier].duplicate(true) if current else {"left":null,"right":null}
		st.best[tier]=old.best[tier] if current else null
		st.paid[tier]=old.paid[tier] if current else 0
	return st.duplicate(true)

static func twin_credit(best,tier) -> int:
	var value=0
	for id in C.TIER_IDS.slice(maxi(0,C.TIER_IDS.find(tier))):
		if best.get(id): value=maxi(value,best[id].total)
	return value

static func twin_bands(total) -> int:
	return E.TWIN_BANDS.filter(func(b):return total>=b.total).size()

static func twin_locks(p,now,tier,side) -> Dictionary:
	var other="right" if side=="left" else "left"
	var record=twin_state(p,now).records[tier][other] if tier in C.TIERS and side in E.TWIN_SIDES else null
	return {"heroes":record.deck if record else [],"relics":record.relics if record else []}

static func twin_overlap(p,now,tier,side) -> bool:
	var group=twin_party(p)[side]
	var locks=twin_locks(p,now,tier,side)
	return group.deck.any(func(id):return id in locks.heroes) or group.relics.any(func(id):return id in locks.relics)

static func disjoint(a,b) -> bool:
	if not a or not b: return true
	for id in a.deck:
		if id in b.deck: return false
	for id in a.relics:
		if id in b.relics: return false
	return true

static func settle_oath(p,a,args,now) -> Dictionary:
	var window=season(a.started)
	var at=mini(now,window.end-1)
	var st=oath_state(p,at)
	var none={"record":null,"newBest":false,"score":0,"bands":[],"pay":0}
	if p.get("oath") and int(p.oath.period.substr(1))>window.index: return none
	if not args.won:
		if not st.best: st.paid=0
		p.oath=st
		return none
	var tier=a.get("tier","easy")
	var oaths=a.get("oaths",[]).duplicate()
	var score=oath_score(tier,oaths,a.oathRules)
	var record={"period":st.period,"token":a.token,"score":score,"tier":tier,"oaths":oaths,"deck":a.deck.duplicate(),"at":at,"rules":a.oathRules}
	var new_best=not st.best or score>st.best.score
	if new_best: st.best=record
	var reached=oath_bands(st.best.score)
	var bands=[]
	var pay=0
	for i in range(st.paid,reached):
		var band=E.OATH_BANDS[i]
		bands.append({"score":band.score,"reward":band.reward})
		pay+=band.reward
	st.paid=reached
	if not st.lifetime or score>st.lifetime.score: st.lifetime=record
	p.oath=st
	return {"record":record,"newBest":new_best,"score":score,"bands":bands,"pay":pay}

static func settle_twin(p,a,args,now) -> Dictionary:
	var window=season(a.started)
	var at=mini(now,window.end-1)
	var st=twin_state(p,at)
	var tier=a.get("tier","easy")
	var side=a.side
	var wave=clampi(args.round,0,E.TWIN_WAVES)
	if p.get("twin") and p.twin.get("period") and int(p.twin.period.substr(1))>window.index:
		return {"newBest":false,"side":side,"round":wave,"total":0,"bands":[],"pay":0}
	var value=args.get("damage",0)
	var records=st.records[tier]
	records[side]={"round":wave,"damage":value if is_number(value) and value>0 else 0,"deck":a.deck.duplicate(),"relics":a.get("relics",[]).duplicate(),"at":at}
	var other="right" if side=="left" else "left"
	if not disjoint(records[side],records[other]): records[other]=null
	var snapshot={"at":at,"total":0}
	for key in E.TWIN_SIDES:
		var r=records[key]
		snapshot[key]={"round":r.round if r else 0,"damage":r.damage if r else 0}
		snapshot.total+=snapshot[key].round
	var total=snapshot.total
	var new_best=not st.best[tier] or total>st.best[tier].total
	if new_best: st.best[tier]=snapshot
	var bands=[]
	var pay=0
	var index=C.TIER_IDS.find(tier)
	for id in C.TIER_IDS.slice(0,index+1):
		var reached=twin_bands(twin_credit(st.best,id))
		for i in range(st.paid[id],reached):
			var reward=twin_band_reward(id,i)
			pay+=reward
			bands.append({"tier":id,"total":E.TWIN_BANDS[i].total,"reward":reward})
		st.paid[id]=maxi(st.paid[id],reached)
	if not st.lifetime or index>C.TIER_IDS.find(st.lifetime.tier) or tier==st.lifetime.tier and total>st.lifetime.total:
		st.lifetime={"tier":tier,"total":total,"at":at}
	p.twin=st
	return {"newBest":new_best,"side":side,"round":wave,"total":total,"bands":bands,"pay":pay}

static func new_active(p,mode,stage,deck,now,tier) -> Dictionary:
	roll(p)
	return {"mode":mode,"stage":stage,"deck":deck.duplicate(),"started":now,"seed":p.rng,
		"token":"%d-%d-%d"%[now,p.rng,p.revision],"boon":0,"run":null,"tier":tier}

static func tier_problem(p,tier) -> String:
	if unlock_stage(p)<C.TIERS.easy.unlock: return "스테이지 %d 클리어 시 해금됩니다."%C.TIERS.easy.unlock
	if not tier in C.TIERS or unlock_stage(p)<C.TIERS[tier].unlock:
		return "%s는 스테이지 %d 클리어 후 열립니다."%[C.TIERS.get(tier,{}).get("name","난이도"),C.TIERS.get(tier,C.TIERS.easy).unlock]
	return ""

static func begin_event(p,mode,args,now) -> Dictionary:
	if not event_open(mode,now,p.eventFlip): return no("지금 열려 있는 이벤트가 아니에요.")
	var tier=args.get("tier","easy")
	var issue=tier_problem(p,tier)
	if issue: return no(issue)
	var stage=season(now).index%clampi(p.cleared,1,C.MAIN_STAGES)+1
	if mode=="oath":
		var ids=args.get("deck",p.deck)
		if not valid_ids(ids,H,TEAM,true) or not owns(ids,p.heroes) or not all_ready(p,ids): return no("서로 다른 동료 %d명이 필요합니다."%TEAM)
		issue=oath_conflict(args.get("oaths"))
		if issue: return no(issue)
		issue=oath_deck_problem(args.oaths,ids)
		if issue: return no(issue)
		p.active=new_active(p,mode,stage,ids,now,tier)
		p.active.oaths=args.oaths.duplicate()
		p.active.oathRules=E.OATH_RULES
	else:
		if args.get("side") not in E.TWIN_SIDES: return no("별길을 확인하세요.")
		var party=twin_party(p)
		issue=twin_party_problem(p,party)
		if issue: return no(issue)
		p.active=new_active(p,mode,stage,party[args.side].deck,now,tier)
		p.active.side=args.side
		p.active.relics=party[args.side].relics
	capture_battle(p)
	return {"ok":true}

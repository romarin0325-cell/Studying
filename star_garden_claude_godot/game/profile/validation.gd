class_name GardenValidation
extends "res://profile/actions.gd"
## Validation is shared by migration, transactional writes and backup imports.
## No deserialization of Objects, scripts, resource paths or scene references.

static func _counts(d,keys,limit=SAFE_INT) -> bool:
	if not d is Dictionary: return false
	for k in keys:
		if not is_natural(d.get(k),limit): return false
	return true

static func _switches(d,keys) -> bool:
	if not d is Dictionary: return false
	for k in keys:
		if not d.get(k) is bool: return false
	return true

static func _allowed(a,values) -> bool:
	if not a is Array or a.size()>values.size(): return false
	var seen={}
	for v in a:
		if v not in values or seen.has(v): return false
		seen[v]=true
	return true

static func _label(v,limit=100) -> bool:
	return v is String and v.length()<=limit

static func _period_key(key,prefix) -> bool:
	if not _label(key):return false
	if not PUBLIC and prefix in ["R","D"]:
		if key.length()!=(7 if prefix=="R" else 10) or key[4]!="-" or not key.substr(0,4).is_valid_int():return false
		var m=int(key.substr(5,2))
		return m>=1 and m<=12 and (prefix=="R" or (key[7]=="-" and int(key.substr(8)) in range(1,32)))
	if not key.begins_with(prefix):return false
	var tail=key.substr(1)
	return tail.is_valid_int() and not tail.begins_with("+")

static func _valid_guides(p) -> bool:
	var f=p.get("ftue")
	var b=p.get("beginner")
	if not _switches(f,["legacy","skipped"]) or not _allowed(f.get("done"),G.FTUE_STEPS) or not _allowed(f.get("seen"),G.UNLOCKS) or not _allowed(f.get("tours"),G.TOUR_IDS): return false
	if not p.has("beginner"): return false
	if b!=null:
		if not _switches(b,["closed"]) or not is_natural(b.get("count"),7) or b.count<1 or not _label(b.get("last"),10): return false
		if not _allowed(b.get("claimed"),range(1,8)) or not _allowed(b.get("tasks"),range(1,8)) or not _allowed(b.get("did"),["greet","water","gift","relic"]+(["draft"] if PUBLIC else [])): return false
		if not b.has("choice") or b.choice!=null and (not b.choice in H or H[b.choice].rarity!="UR"): return false
	if p.has("guardianTen") and p.guardianTen!=true:return false
	return _switches(p,["firstTen","eventFlip","trial"]) and (TESTER or (not p.eventFlip and not p.trial)) and _label(p.get("eventSeen"),12)

static func _valid_collection(p) -> bool:
	if not p.get("heroes") is Dictionary or not p.get("relics") is Dictionary: return false
	for id in H:
		var v=p.heroes.get(id)
		if not _switches(v,["owned"]) or not _counts(v,["level","enhance","copies","bondXp"]) or v.level<1: return false
		if not is_natural(v.get("bond"),G.BOND_MAX) or v.bondXp>=maxi(1,bond_need(v.bond)): return false
	for id in R:
		var v=p.relics.get(id)
		if not _switches(v,["owned"]) or not _counts(v,["enhance","copies"]): return false
	if not _counts(p.get("gifts"),G.GIFT_IDS,999) or p.gifts.size()!=G.GIFT_IDS.size(): return false
	if not p.get("noticeLate") is Array or p.noticeLate.size()>60 or p.noticeLate.any(func(id):return not id in H): return false
	if not p.has("lobby") or not p.get("memories") is Dictionary: return false
	if p.lobby!=null and (p.lobby not in stories or not p.heroes[p.lobby].owned or p.heroes[p.lobby].bond<G.BOND_MAX): return false
	for id in p.memories:
		if not id in stories or not p.heroes[id].owned or p.heroes[id].bond<G.BOND_MAX: return false
		var mem=p.memories[id]
		var pages=stories[id].paragraphs.size()
		if not _switches(mem,["read"]) or not is_natural(mem.get("page"),pages-1) or mem.get("of",pages)!=pages: return false
	if not valid_ids(p.get("deck"),H,TEAM,true) or not owns(p.deck,p.heroes) or p.get("partner") not in H or not p.heroes[p.partner].owned: return false
	if not valid_ids(p.get("equipped"),R,3) or not owns(p.equipped,p.relics): return false
	if p.has("presets"):
		if not p.presets is Array or p.presets.size()!=3:return false
		for preset in p.presets:
			if preset==null:continue
			if not preset is Dictionary or preset.size()!=2 or not valid_ids(preset.get("deck"),H,TEAM,true) or not owns(preset.deck,p.heroes) or not valid_ids(preset.get("relics"),R,3) or not owns(preset.relics,p.relics):return false
	var slots=dispatch_slots(unlock_stage(p))
	var cast={}
	var taken={}
	if not p.get("dispatches") is Array or p.dispatches.size()>slots: return false
	for d in p.dispatches:
		if not _counts(d,["slot","start","end","reward"]) or not is_natural(d.get("dust",0)) or d.get("hero") not in H or not p.heroes[d.hero].owned: return false
		if not PUBLIC and d.hero in p.deck:return false
		if d.slot>=slots or d.slot in taken or d.hero in cast or d.end-d.start!=T.dispatchHours*HOUR: return false
		taken[d.slot]=true
		cast[d.hero]=true
	return true

static func _valid_study(v) -> bool:
	if not v is Dictionary or not v.get("wrong") is Array or not v.get("solved") is Array:return false
	if PUBLIC:
		if v.wrong or v.solved:return false
	else:
		if v.get("quizRev")!=2 or v.wrong.size()>60 or v.solved.size()>2000 or unique(v.solved).size()!=v.solved.size():return false
		if v.solved or v.wrong:curriculum()
		for k in v.solved:
			if not k is String or not bank.has(k):return false
		var seen={}
		for miss in v.wrong:
			if not miss is Dictionary or not question(miss.get("kind"),miss.get("id")) or not is_natural(miss.get("at")):return false
			if miss.get("choice")!=-1 and not is_natural(miss.get("choice"),9):return false
			var key=miss.kind+":"+miss.id
			if seen.has(key):return false
			seen[key]=true
	var l=v.get("library")
	if not _counts(l,["index","stars"]) or l.index>G.CONSTELLATIONS.size() or not _label(l.get("day"),10) or (PUBLIC and l.day!="") or not l.get("unlocked") is Array: return false
	if l.index<G.CONSTELLATIONS.size():
		if l.stars>=G.CONSTELLATIONS[l.index].stars.size(): return false
	elif l.stars!=0: return false
	if l.unlocked.size()!=l.index: return false
	for i in l.index:
		if l.unlocked[i]!=G.CONSTELLATIONS[i].id: return false
	return true

static func _valid_daily(p) -> bool:
	if not is_natural(p.get("clockAt")) or not p.get("petDay") is String or not is_number(p.get("idleAt")): return false
	if not is_natural(absf(p.idleAt)) or p.idleAt < -T.idleHours*HOUR: return false
	var daily=p.get("daily")
	if not _switches(daily,["combat","idle","free","relicFree","bouquet","accel"]) or not _label(daily.get("day")) or not is_natural(daily.get("merges"),9999): return false
	if not _allowed(daily.get("claimed"),G.DAILY_MISSIONS.map(func(m):return m.id)): return false
	if not _switches(p.get("settings"),["sound","auto","reduced","cutin"]) or p.settings.get("quality") not in ["standard","high","low"]: return false
	if not _counts(p.get("basket"),["at","next"]) or p.basket.next>=G.GIFT_IDS.size(): return false
	if not p.get("perfect") is Array or p.perfect.size()>C.MAIN_STAGES: return false
	var prev=0
	for n in p.perfect:
		if not is_natural(n,p.cleared) or n<=prev: return false
		prev=n
	if p.has("retry"):
		var again=p.retry
		if not _counts(again,["stage","count"]) or again.stage<1 or again.stage>C.MAIN_STAGES or again.count<1 or again.count>99: return false
	return _valid_study(p.get("study"))

static func stage_limit(mode) -> int:
	return C.MAIN_STAGES if mode=="main" else C.PREVIOUS_MAIN_STAGES

static func _valid_records(p) -> bool:
	if PUBLIC and p.has("abyssBest"):
		var bests=p.abyssBest
		if not bests is Dictionary or not is_natural(bests.get("rev")) or not bests.has_all(["weekly","monthly"]):return false
		for record in [bests.weekly,bests.monthly]:
			if record==null:continue
			if not record is Dictionary or not is_natural(record.get("round"),C.CHALLENGE_WAVES) or record.round<1 or not record.has("seconds"):return false
			if record.seconds!=null and (record.round<C.CHALLENGE_WAVES or not is_natural(record.seconds,21600) or record.seconds<60):return false
	if PUBLIC and p.has("rank"):
		var r=p.rank
		if not r is Dictionary or r.size()!=2 or not r.get("key") is String or not r.get("id") is String:return false
		if not RegEx.create_from_string("^[가-힣A-Za-z0-9_]{2,12}$").search(r.id) or not RegEx.create_from_string("^[0-9a-f]{32}$").search(r.key):return false
	for key in ["monthlyBest","monthlyLifetime","monthlyClaim"]:
		if not p.has(key) or not valid_record(p[key]): return false
	if not p.has("monthly") or (p.monthly!=null and not _period_key(p.monthly,"R")): return false
	if p.monthlyClaim and p.monthlyClaim.period!=p.monthly: return false
	if not p.get("history") is Array or p.history.size()>50 or not p.get("results") is Array or p.results.size()>30: return false
	for h in p.history:
		if not _switches(h,["fresh"]) or not is_natural(h.get("at")) or h.get("banner") not in ["normal","season","relic"]: return false
		if h.get("id") not in H and h.get("id") not in R: return false
	for r in p.results:
		if not _switches(r,["won"]) or not _counts(r,["at","round","reward"]) or r.get("mode") not in Battle.MODES: return false
		if not is_natural(r.get("stage"),stage_limit(r.mode)): return false
	if not p.has("weekly") or p.weekly!=null and not _period_key(p.weekly,"D"): return false
	if not is_natural(p.get("weeklyRuns"),E.WEEKLY_ENTRIES) or not p.has("weeklyBest"): return false
	var best=p.weeklyBest
	if p.weekly==null and (p.weeklyRuns!=0 or best!=null): return false
	if best!=null:
		if not _switches(best,["won"]) or not is_natural(best.get("round"),C.CHALLENGE_WAVES) or not best.get("tier") in C.TIERS: return false
		if not is_natural(best.get("reward")) or best.reward<=0: return false
	return true

static func _valid_snapshot(p,a) -> bool:
	var snap=a.get("snapshot")
	if not snap is Dictionary or not valid_ids(snap.get("artifacts"),R,3) or not owns(snap.artifacts,p.relics): return false
	if a.mode=="twin" and snap.artifacts!=a.relics: return false
	if not is_natural(snap.get("met"),9) or not _counts(snap,["gaugeMax","startGold"]) or snap.gaugeMax<120: return false
	var crit=snap.get("crit")
	if not crit is Dictionary or not is_number(crit.get("chance")) or crit.chance<=0 or not is_number(crit.get("damage")) or crit.damage<1: return false
	if not a.get("relicLevels") is Dictionary or a.relicLevels.size()!=snap.artifacts.size(): return false
	for id in snap.artifacts:
		if not is_natural(a.relicLevels.get(id)) or a.relicLevels[id]<1: return false
	if not snap.has("meta"): return false
	if pending_draft(a): return snap.meta==null
	if not snap.meta is Dictionary or snap.meta.size()!=a.deck.size(): return false
	for id in a.deck:
		var m=snap.meta.get(id)
		if not m is Dictionary or not is_number(m.get("power")) or not is_number(m.get("special")) or m.power<1 or m.special<1: return false
	return true

static func _valid_draft(p,a) -> bool:
	if not valid_ids(a.get("draftPool"),H,H.size()) or a.draftPool.size()<TEAM: return false
	for id in a.draftPool:
		if not draft_eligible(p,id): return false
	if not valid_ids(a.get("draft"),H,TEAM) or a.draft.any(func(id):return not id in a.draftPool) or a.boon>a.draft.size(): return false
	var full=a.draft.size()==TEAM
	if not a.get("offers") is Array or a.offers.size()!=(0 if full else 2): return false
	for o in a.offers:
		if not o is Dictionary or o.get("id") not in a.draftPool or o.id in a.draft or not can_fight(p,o.id) or o.get("boon") not in ["focus","spark"]: return false
	if not full and remaining_draft(p).size()>1 and a.offers[0].id==a.offers[1].id: return false
	if full and a.deck!=a.draft or not full and a.run!=null: return false
	return p.weekly==calendar(a.started).week and p.weeklyRuns>=1

static func _valid_active(p) -> bool:
	if not p.has("active"): return false
	var a=p.active
	if a==null: return true
	if not a is Dictionary or not a.get("mode") in Battle.MODES or not valid_ids(a.get("deck"),H,TEAM,true): return false
	if not _counts(a,["stage","started"]) or not _label(a.get("token")) or not is_natural(a.get("boon"),TEAM): return false
	var cleared=p.cleared if a.mode=="main" else maxi(unlock_stage(p),p.get("stageLegacyCleared",0))
	if a.stage<1 or a.stage>stage_limit(a.mode) or a.stage>cleared+1 or not is_natural(a.get("seed"),UINT) or a.seed==0: return false
	if not a.has("run") or a.run!=null and not _label(a.run,2097152): return false
	if a.has("legacyMainStage") and (a.mode!="main" or not p.has("stageLegacyCleared") or not is_natural(a.legacyMainStage,C.PREVIOUS_MAIN_STAGES) or a.legacyMainStage<1): return false
	if not all_ready(p,a.deck):return false
	if a.mode=="weekly":
		if not _valid_draft(p,a): return false
	elif a.boon!=0: return false
	if (a.mode!="weekly" or pending_draft(a)) and not owns(a.deck,p.heroes): return false
	if a.mode=="oath":
		if a.get("oathRules") not in [1,2,3,4,5] or oath_conflict(a.get("oaths")) or oath_deck_problem(a.oaths,a.deck,a.oathRules) or not a.get("tier") in C.TIERS: return false
	if a.mode=="twin":
		if not a.get("side") in E.TWIN_SIDES or not a.get("tier") in C.TIERS or not valid_ids(a.get("relics"),R,3) or not owns(a.relics,p.relics): return false
	if a.mode!="main" and not a.get("tier","easy") in C.TIERS: return false
	if not is_number(a.get("relicAttack")) or a.relicAttack<0 or a.relicAttack>10 or not _valid_snapshot(p,a): return false
	if a.has("requestLog") and not valid_feats(a.requestLog): return false
	if a.run!=null and not resume_battle(p): return false
	return true

static func _oath_record(r) -> bool:
	if not r is Dictionary or not _period_key(r.get("period"),"S") or not _label(r.get("token")) or not r.token: return false
	if not is_natural(r.get("at")) or season(r.at).id!=r.period or not r.get("tier") in C.TIERS: return false
	if oath_conflict(r.get("oaths")) or not valid_ids(r.get("deck"),H,TEAM,true) or oath_deck_problem(r.oaths,r.deck,int(r.get("rules",1)) if is_natural(r.get("rules",1)) else 0): return false
	var rules=r.get("rules",1)
	return rules in [1,2,3,4,5] and r.get("score")==oath_score(r.tier,r.oaths,rules)

static func _valid_oath(p) -> bool:
	if not p.has("oath"): return true
	var o=p.oath
	if not o is Dictionary or not _period_key(o.get("period"),"S") or not o.has_all(["best","paid","lifetime"]): return false
	if o.best==null:
		if o.paid!=0: return false
	elif not _oath_record(o.best) or o.best.period!=o.period or not is_natural(o.paid,oath_bands(o.best.score)): return false
	if o.lifetime!=null and not _oath_record(o.lifetime): return false
	return not (o.best and o.lifetime and o.lifetime.score<o.best.score)

static func _twin_result(r) -> bool:
	return r is Dictionary and is_natural(r.get("round"),E.TWIN_WAVES) and is_number(r.get("damage")) and r.damage>=0 and r.damage<1e15

static func _valid_twin(p) -> bool:
	if not p.has("twin"): return true
	var v=p.twin
	if not v is Dictionary or v.has("period") and not _period_key(v.period,"S"): return false
	if v.has("party") and twin_party_problem(p,v.party): return false
	for k in ["records","lifetime","best","paid"]:
		if v.get(k)!=null and not v[k] is Dictionary: return false
	var progress=v.get("records")!=null or v.get("lifetime")!=null
	var best=safe_dict(v.get("best"))
	var paid=safe_dict(v.get("paid"))
	if v.get("lifetime")!=null:
		if not v.lifetime.get("tier") in C.TIERS or not is_natural(v.lifetime.get("total"),E.TWIN_WAVES*2) or not is_natural(v.lifetime.get("at")): return false
	for tier in C.TIER_IDS:
		if v.get("records")!=null:
			var row=v.records.get(tier)
			if not row is Dictionary: return false
			for side in E.TWIN_SIDES:
				var r=row.get(side)
				if r==null: continue
				if not _twin_result(r) or not is_natural(r.get("at")): return false
				if not valid_ids(r.get("deck"),H,TEAM,true) or not owns(r.deck,p.heroes) or not valid_ids(r.get("relics"),R,3) or not owns(r.relics,p.relics): return false
			if not disjoint(row.get("left"),row.get("right")): return false
		var b=best.get(tier)
		if b!=null:
			progress=true
			if not b is Dictionary or not _twin_result(b.get("left")) or not _twin_result(b.get("right")) or not is_natural(b.get("at")): return false
			if b.get("total")!=b.left.round+b.right.round: return false
		if not is_natural(paid.get(tier,0),E.TWIN_BANDS.size()): return false
		if paid.get(tier,0)>0: progress=true
	for tier in C.TIER_IDS:
		if paid.get(tier,0)>twin_bands(twin_credit(best,tier)): return false
	return not progress or v.has("period")

static func _valid_requests(p) -> bool:
	if not p.has("requests"): return true
	var r=p.requests
	if not r is Dictionary or not is_natural(r.get("next")) or not r.get("active") is Array or r.active.size()>E.REQUEST_MAX: return false
	if not valid_ids(r.get("claimed"),Q,Q.size()) or not _allowed(r.get("after"),request_heroes) or not _allowed(r.get("read"),r.after): return false
	var present={}
	var orders={}
	for id in r.claimed:
		var q=Q[id]
		if not orders.has(q.hero): orders[q.hero]=[]
		orders[q.hero].append(q.order)
	for list in orders.values():
		list.sort()
		if list!=range(1,list.size()+1): return false
	for task in r.active:
		if not _switches(task,["seen","done"]) or not task.get("id") in Q or not is_natural(task.get("at")): return false
		var q=Q[task.id]
		if task.id in r.claimed or present.has(q.hero) or q.order!=orders.get(q.hero,[]).size()+1: return false
		present[q.hero]=true
		var target=request_goal(task.id)
		if not is_natural(task.get("count"),target) or task.done!=(task.count>=target): return false
	var counts={}
	for id in Q:
		var hero=Q[id].hero
		counts[hero]=counts.get(hero,0)+1
	for hero in request_heroes:
		if (hero in r.after)!=(orders.get(hero,[]).size()==counts.get(hero,0)): return false
	return true

static func validate_profile(p) -> bool:
	if not p is Dictionary or p.get("version")!=1 or p.get("bedRev")!=4 or p.get("relicRev")!=2 or p.get("stageRev")!=STAGE_REV or p.get("schemaRevision")!=1: return false
	if not _counts(p,["revision","dreams","dust","draws","relicDraws"]) or not is_natural(p.get("rng"),UINT) or not p.rng: return false
	if not _counts(p.get("beds"),G.BED_IDS) or p.beds.size()!=G.BED_IDS.size() or not _counts(p.get("pity"),["normal","season"]): return false
	if not is_natural(p.get("cleared"),C.MAIN_STAGES): return false
	if p.has("stageGate") and (not PUBLIC or not is_natural(p.stageGate,C.MAIN_STAGES) or p.stageGate==0):return false
	if p.has("stageLegacyCleared") and (not is_natural(p.stageLegacyCleared,C.PREVIOUS_MAIN_STAGES) or floori(compressed_stage(p.stageLegacyCleared)+1e-9)>p.cleared): return false
	return (_valid_guides(p) and _valid_collection(p) and _valid_daily(p) and _valid_records(p)
		and _valid_active(p) and _valid_oath(p) and _valid_twin(p) and _valid_requests(p))

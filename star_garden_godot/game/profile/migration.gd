class_name GardenProfile
extends "res://profile/validation.gd"
## Ordered v1 save migrations. Only the in-flight checkpoint is disposable;
## inventory, entry receipts, partner and the expedition itself remain intact.

const PARAGRAPHS_BEFORE_LAYOUT = {"miracle_larva":6,"silver_rabbit":1,"night_rabbit":9,"guardian":13,"santa":9,
	"aurora":1,"galaxy_whale":1,"cinderella":7,"frost_witch":1,"behemoth":13,"toffee_apple":11,"underdog":12,
	"joker":13,"sunflower":12,"antropy":12,"cure_master":12,"ash":12,"venom":12}
const MAX_BACKUP_SIZE = 8388608

static func _run_data(a):
	if not a.get("run") is String or a.run.length()>2097152: return null
	var v=decode(a.run)
	return v if v is Dictionary else null

static func _guides(p,now):
	var legacy=not (p.cleared<=2 and p.draws==0)
	p.merge({"ftue":fresh_ftue(legacy),"firstTen":legacy,"eventSeen":"","eventFlip":false,"trial":false})
	if not p.has("beginner"): p.beginner=null if legacy else fresh_beginner(now)
	if p.ftue is Dictionary:
		p.ftue.merge({"tours":[]})
		for k in ["seen","tours"]:
			var list=p.ftue.get(k)
			if list is Array and "challenge" in list:
				p.ftue[k]=unique(list.filter(func(v):return v!="challenge")+["draft","monthly","event"])
	if not p.get("noticeLate") is Array: p.noticeLate=[]

static func _monthly(p,a):
	if p.has("monthlyBest"): return
	p.monthlyBest=null
	p.monthlyLifetime=null
	for r in safe_list(p.get("results")):
		if not r is Dictionary or r.get("mode")!="monthly" or not is_natural(r.get("at")) or not is_natural(r.get("round")): continue
		var record={"period":calendar(r.at).month,"token":"legacy-%d"%r.at,"round":r.round,"damage":0,"seconds":0,"at":r.at,"deck":p.deck.duplicate()}
		if not p.monthlyBest and p.get("monthly")==record.period: p.monthlyBest=record
		if better_record(record,p.monthlyLifetime): p.monthlyLifetime=record
	p.monthlyClaim=p.monthlyBest
	if a.get("mode")=="monthly" and not p.monthlyBest: p.monthly=null

static func _weekly(p,a):
	if p.has("weeklyRuns"): return
	p.weeklyRuns=1 if p.get("weekly") is String else 0
	p.weeklyBest=null
	if not p.weeklyRuns or a.get("mode")=="weekly": return
	for r in safe_list(p.get("results")):
		if not r is Dictionary or r.get("mode")!="weekly" or not is_natural(r.get("at")) or calendar(r.at).week!=p.weekly: continue
		if _counts(r,["round","reward"]) and r.reward>0:
			p.weeklyBest={"round":mini(C.CHALLENGE_WAVES,r.round),"won":r.get("won")==true,
				"tier":r.tier if r.get("tier") in C.TIERS else "easy","reward":r.reward}
			return
		break
	p.weeklyRuns=E.WEEKLY_ENTRIES

static func _beds(p):
	if not p.has("beds") and is_natural(p.get("garden")) and p.garden>=1:
		p.beds={"rose":4*(p.garden-1),"spring":0,"seed":0}
		p.erase("garden")
		p.bedRev=2
	if not p.get("beds") is Dictionary: return
	var b=p.beds
	if not p.has("bedRev") and is_natural(b.get("rose")):
		b.rose*=2
		p.bedRev=2
	if p.get("bedRev")==2 and _counts(b,["spring","seed"]):
		b.spring=3*mini(b.spring,10)+maxi(0,b.spring-10)
		b.seed=2*mini(b.seed,10)+maxi(0,b.seed-10)
		p.bedRev=3
	if p.get("bedRev")==3:
		b.merge({"crit":0,"critDamage":0,"stardust":0})
		p.bedRev=4

static func _old_garden(p,a) -> bool:
	if p.has("garden") or p.has("beds"): return true
	var spent=0
	for e in p.heroes.values():
		if not e is Dictionary or not is_natural(e.get("level")): continue
		# Once the single purchase exceeds the exact integer wallet, it cannot
		# be part of a valid save. Bound migration even for a malformed level.
		if e.level>310: return false
		for lv in range(1,e.level):
			spent+=_price(18*pow(1.14,lv-1))
			if spent>SAFE_INT: return false
		e.level=1
	p.garden=1
	while spent>=level_cost(p.garden):
		spent-=level_cost(p.garden)
		p.garden+=1
	p.dust+=spent
	_beds(p)
	var run=_run_data(a)
	if run and valid_ids(a.get("deck"),H,TEAM,true):
		for id in a.deck:
			if not _switches(p.heroes.get(id),["owned"]) or not is_natural(p.heroes[id].get("enhance")): return false
		run.meta=battle_meta(p,a.deck)
		a.run=encode(run)
	return true

static func _daily_and_bond(p):
	var d=p.get("daily")
	if d is Dictionary:
		if not d.has("merges"):
			p.daily=fresh_daily(0)
			p.daily.day=d.day if d.get("day") is String else ""
			p.daily.combat=d.get("combat")==true
			p.daily.claimed=safe_list(d.get("claimed")).filter(func(x):return x=="combat")
		else: d.merge({"accel":false,"relicFree":false,"bouquet":false})
	for e in p.heroes.values():
		if not e is Dictionary: continue
		e.merge({"bondXp":0})
		if is_natural(e.get("bond")) and e.bond>=G.BOND_MAX:
			e.bond=G.BOND_MAX
			e.bondXp=0
	p.merge({"gifts":{"candy":0,"letter":0,"bouquet":0},"lobby":null})
	if p.lobby!=null and p.lobby!=p.get("partner"): p.lobby=null

static func _relics(p,a) -> bool:
	for id in R:
		var v=p.relics.get(id)
		if v==null: continue
		if not _switches(v,["owned"]) or not is_natural(v.get("enhance")): return false
	if not p.has("relicRev"):
		p.relicRev=2
		var r=_run_data(a)
		if r:
			r.relicAttack=collection_bonus(p.relics)
			r.relicLevels={}
			for id in safe_list(p.get("equipped")): r.relicLevels[id]=relic_level(p.relics.get(id))
			a.run=encode(r)
	if a and not a.has_all(["relicAttack","relicLevels"]):
		var run=safe_dict(_run_data(a))
		var equips=safe_list(a.get("relics") if a.get("mode")=="twin" else p.get("equipped"))
		if not a.has("relicAttack"):
			a.relicAttack=run.relicAttack if is_number(run.get("relicAttack")) else collection_bonus(p.relics)
		if not a.has("relicLevels"):
			var levels=safe_dict(run.get("relicLevels"))
			a.relicLevels={}
			for id in equips: a.relicLevels[id]=levels[id] if is_natural(levels.get(id)) else relic_level(p.relics.get(id))
	return true

static func _memories(p):
	for id in safe_dict(p.get("memories")):
		var m=p.memories[id]
		if not m is Dictionary or not id in stories or not is_natural(m.get("page")): continue
		var pages=stories[id].paragraphs.size()
		var old=m.of if is_natural(m.get("of")) and m.of>0 else PARAGRAPHS_BEFORE_LAYOUT.get(id,pages)
		if old!=pages: m.page=clampi(roundi(m.page/float(old-1)*(pages-1)),0,pages-1) if old>1 else 0
		m.of=pages

static func _shift(n):
	return n+C.INTRO_STAGES if is_natural(n) and n>0 else n

const THIRD_ROUTE=[[0,0],[1,1],[4,6],[7,11],[8,14],[9,20],[12,22],[15,24.5],[18,28],[24,38],[30,49],[36,62]]

static func _prior(rev,stage) -> float:
	if stage<=0:return 0.0
	if rev==3:return interpolate(THIRD_ROUTE,stage)
	if rev==2:return 1.0+(stage-1)*107.0/89.
	return float(stage)

static func _remap(n,rev):
	var limit=[0,108,90,36][rev]
	return floori(compressed_stage(_prior(rev,n))+1e-9) if is_natural(n,limit) else n

static func _stages(p,a):
	if not p.has("stageRev"):
		p.stageRev=1
		if p.cleared>0:
			p.cleared+=C.INTRO_STAGES
			if p.get("perfect") is Array: p.perfect=p.perfect.map(_shift)
			for r in safe_list(p.get("results")):
				if r is Dictionary and r.get("mode")=="main": r.stage=_shift(r.get("stage"))
			if a.get("mode")=="main":
				a.stage=_shift(a.get("stage"))
				var run=_run_data(a)
				if run and is_natural(run.get("chapter")):
					run.chapter+=C.INTRO_STAGES
					a.run=encode(run)
	if not PUBLIC or p.stageRev not in [1,2,3]:return
	var rev=p.stageRev
	var limit=[0,108,90,36][rev]
	if not is_natural(p.cleared,limit) or not is_natural(p.get("stageLegacyCleared",0),108):return
	var old=p.cleared
	var reached=floori(_prior(rev,old)+1e-9)
	var retained=p.get("stageLegacyCleared",0)
	var gate=maxi(old,roundi(interpolate(THIRD_ROUTE,retained,true))) if rev==3 else roundi(interpolate(THIRD_ROUTE,maxi(reached,retained),true))
	if gate>0:p.stageGate=gate
	p.stageRev=STAGE_REV
	if old or retained or rev==1:p.stageLegacyCleared=maxi(reached,retained)
	p.cleared=maxi(_remap(old,rev),_remap(retained,1))
	if p.get("perfect") is Array:p.perfect=unique(p.perfect.map(func(x):return _remap(x,rev)))
	for r in safe_list(p.get("results")):
		if r is Dictionary and r.get("mode")=="main":r.stage=_remap(r.get("stage"),rev)
	if a.get("mode")=="monthly":
		var prior=_run_data(a)
		if prior and prior.get("queue") is Array:
			for e in prior.queue:
				if e is Dictionary and is_number(e.get("hp")):e.hp=maxi(1,roundi(e.hp*.2))
			a.run=encode(prior)
	if a.get("mode")!="main" or not is_natural(a.get("stage"),limit) or a.stage<1:return
	var before=a.stage
	if rev==1:a.legacyMainStage=before
	a.stage=mini(C.MAIN_STAGES,p.cleared+1 if before==old+1 else _remap(before,rev))
	var run=_run_data(a)
	if run and run.get("chapter")==before-1:
		run.chapter=a.stage-1
		if rev==1:run.legacyMainStage=before
		a.run=encode(run)

static func _migrate(p,now) -> bool:
	if not _counts(p,["cleared","draws","dust"]) or not p.get("heroes") is Dictionary or not p.get("relics") is Dictionary: return false
	if not p.get("deck") is Array: return false
	var a=safe_dict(p.get("active"))
	_guides(p,now)
	_monthly(p,a)
	if not _old_garden(p,a): return false
	_beds(p)
	_daily_and_bond(p)
	if not _relics(p,a): return false
	p.merge({"study":fresh_study(),"basket":{"at":p.get("clockAt",0),"next":0},"pity":{},"memories":{},"perfect":[]})
	if p.study is Dictionary:
		p.study.merge({"solved":[]})
		if HAS_STUDY:
			if p.study.get("wrong") is Array:
				p.study.wrong=p.study.wrong.filter(func(v):return v is Dictionary and question(v.get("kind"),v.get("id"))!=null)
				if p.study.get("quizRev")!=2:
					for item in p.study.wrong:item.choice=-1
			p.study.quizRev=2
			if p.study.solved is Array and p.study.solved:
				curriculum()
				p.study.solved=p.study.solved.filter(func(key):return key is String and key in bank)
	p.schemaRevision=1
	if p.pity is Dictionary: p.pity.merge({"normal":0,"season":0})
	for d in safe_list(p.get("dispatches")):
		if _counts(d,["start","end"]) and d.end-d.start==20*HOUR: d.start=d.end-T.dispatchHours*HOUR
	_memories(p)
	if p.get("twin") is Dictionary: p.twin.erase("set")
	_weekly(p,a)
	_stages(p,a)
	grant_clear_unlocks(p)
	for id in R:
		if p.relics.get(id)==null: p.relics[id]={"owned":false,"enhance":0,"copies":0}
	for id in H:
		if p.heroes.get(id)==null: p.heroes[id]=entry(false)
	if p.get("settings") is Dictionary: p.settings.merge({"quality":"standard","cutin":true})
	if a:
		if a.get("mode")=="oath" and not a.has("oathRules"): a.oathRules=3
		if not a.has("snapshot"):
			if not a.get("mode") in Battle.MODES or not valid_ids(a.get("deck"),H,TEAM,true): return false
			if not _counts(p.get("beds"),G.BED_IDS) or not is_natural(p.get("stageLegacyCleared",0)): return false
			if a.mode=="weekly" and not a.get("draft") is Array: return false
			if not valid_ids(p.get("equipped"),R,3) or a.mode=="twin" and not valid_ids(a.get("relics"),R,3): return false
			for id in a.deck:
				if not _switches(p.heroes.get(id),["owned"]) or not is_natural(p.heroes[id].get("enhance")): return false
			capture_battle(p)
	return true

static func parse_profile(raw,notes: Dictionary={},now=-1):
	if raw is String and (raw.is_empty() or raw.length()>MAX_BACKUP_SIZE): return null
	var p=decode(raw) if raw is String else (raw.duplicate(true) if raw is Dictionary else null)
	if not p is Dictionary or p.get("version")!=1: return null
	if p.get("schemaRevision",1)!=1:return null
	if p.has("godotEdition") and p.godotEdition!=Edition.ID:return null
	if PUBLIC and p.get("study") is Dictionary and p.study.has("quizRev"):return null
	if not PUBLIC and p.get("stageRev",1)!=1:return null
	if p.has("schemaRevision") and validate_profile(p):return p
	if not _migrate(p,xp_millis() if now<0 else now): return null
	if validate_profile(p): return p
	if p.get("active") is Dictionary and p.active.get("run") is String:
		p.active.run=null
		p.active.erase("requestLog")
		if validate_profile(p):
			notes.runDropped=true
			return p
	return null

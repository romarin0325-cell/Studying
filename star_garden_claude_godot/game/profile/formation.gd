class_name GardenFormation
extends "res://profile/economy.gd"
## Selection is deterministic. Equal candidates keep the current member,
## then favour attack shapes not yet covered and finally content order.

static func away(p,id) -> bool:
	return p.dispatches.any(func(d):return d.hero==id)

static func available(p) -> Array:
	return H.keys().filter(func(id):return p.heroes[id].owned and can_fight(p,id))

static func can_fight(p,id) -> bool:
	return PUBLIC or not away(p,id)

static func all_ready(p,ids) -> bool:
	return ids.all(func(id):return can_fight(p,id))

static func draft_eligible(p,id) -> bool:
	return id in H and (p.heroes[id].owned or id not in C.LATE_COMPANIONS or late_open(unlock_stage(p)))

static func draft_pool(p) -> Array:
	return H.keys().filter(func(id):return draft_eligible(p,id) and can_fight(p,id))

static func remaining_draft(p) -> Array:
	var a=p.active
	return a.draftPool.filter(func(id):return not id in a.draft and can_fight(p,id))

static func draft_offers(p) -> Array:
	var a=p.active
	var pool=shuffle_copy(p,remaining_draft(p))
	if pool.size()==1: return [{"id":pool[0],"boon":"focus"},{"id":pool[0],"boon":"spark"}]
	return pool.slice(0,2).map(func(id):return {"id":id,"boon":"focus" if roll(p)<.5 else "spark"})

static func has_role(id,role) -> bool:
	return H[id].shape!="single" if role=="area" else role in H[id].roles

static func synergy(id,team) -> float:
	var n=0
	for need in H[id].prefers:
		for x in team:
			if x!=id and need in H[x].gives:
				n+=1
				break
	return minf(G.SYNERGY_MAX,G.SYNERGY_STEP*n)

static func _team_score(team,power) -> float:
	var total=0.0
	for id in team: total+=power[id]*(1+synergy(id,team))
	return total

static func rarity(id,table) -> int:
	return C.RARITIES.find(table[id].rarity)

# ---------------------------------------------------------------- 자동 편성
# 예전 계산은 전투력 숫자와 등급만 보았다. 그래서 보스에게 피해를 못 주는 동료를 그대로 내보내고, 편성과 상관없는 유물이나
# 코어 피해가 3배인 로열 크라운을 끼워 자동 편성만 쓰는 계정이 한 스테이지에 계속 막혔다.
# 지금은 무작위 편성 수천 번의 전투에서 잰 표(content/fit.json, 만드는 법은 tools/affinity.gd)로 이 보스에게 줄 피해를 어림해 고른다.
#   hit  그 동료가 보스에게 직접 준 피해 · aid  함께 있는 동료의 피해를 얼마나 늘리는가(로그) · vs  보스마다의 차이(로그)
#   slip 함께 있을 때 일반 적을 얼마나 더 놓치는가(로그, 음수면 잘 막는다) · leak  승패에서 놓침이 보스 피해보다 얼마나 무거운가

static func growth(p,id) -> float:
	var e=p.heroes[id] if p.heroes[id].owned else {"enhance":0}
	return hero_multiplier(e,p.beds)*(1.+G.POWER_SPECIAL_SHARE*(special_multiplier(e.enhance)-1.))

## 유물이 동료 한 명의 피해를 바꾸는 몫(로그). 편성에 맞는 동료가 있어야 듣는 유물은 그 특성을 함께 본다.
static func relic_gain(p,relic,id,deck) -> float:
	var f=fit.relics[relic]
	var sum=f.base
	if f.has("own") and id in fit.traits[f.own.trait]:sum+=f.own.gain
	if f.has("deck") and deck.any(func(x):return x in fit.traits[f.deck.trait]):sum+=f.deck.gain
	return sum*relic_scale(relic_level(p.relics[relic]))

## 편성의 힘을 로그로 어림한 값. 두 편성의 차이가 0.1이면 화력이 약 10% 다른 것과 같다.
static func deck_fit(p,deck,bosses: Array=[],relics: Array=[]) -> float:
	var total=0.
	var lift=0.
	var slip=0.
	var grown=0.
	for r in relics:slip+=fit.relics[r].slip*relic_scale(relic_level(p.relics[r]))
	for id in deck:
		var f=fit.heroes[id]
		lift+=f.aid
		slip+=f.slip
		grown+=growth(p,id)/maxf(1.,deck.size())
		var rate=0. if bosses else 1.
		for b in bosses:rate+=exp(f.vs.get(b,0.))/bosses.size()
		var gear=0.
		for r in relics:gear+=relic_gain(p,r,id,deck)
		total+=f.hit*rate*growth(p,id)*exp(gear)
	return log(maxf(.01,total))+lift-fit.leak*slip+log(maxf(1.,grown))

## 등급 한 단계에 더하는 점수. 자동 편성은 뽑은 동료를 벤치에 두지 않도록 등급을 먼저 보고, 비슷한 등급 안에서 보스에 맞춘다.
## 0.2면 원작 자동 편성만큼 UR을 쓰면서 가장 센 편성과의 차이가 0.14에 그친다. 패배 화면의 추천 편성은 0으로 고른다.
static var grade_lean=.2
const ADVICE_GAP=.22 # 예상 피해가 25%쯤 더 나올 때만 다른 편성을 권한다
static func _seat_value(p,deck,bosses,lean) -> float:
	var sum=deck_fit(p,deck,bosses)
	for id in deck:sum+=(.03 if id in p.deck else 0.)+lean*rarity(id,H)
	return sum

## 보스에 맞춰 다섯 명씩 앉힌다. 부대가 여럿이면 한 명씩 번갈아 고른 뒤, 남은 동료와 바꿔서 나아지는 자리가 없을 때까지 바꾼다.
static func seat(p,pool: Array,lineups: Array,lean=grade_lean) -> Array:
	var decks=lineups.map(func(_x):return [])
	var used=[]
	for turn in TEAM*lineups.size():
		var lap=turn/lineups.size()
		var i=turn%lineups.size() if lap%2==0 else lineups.size()-1-turn%lineups.size()
		var best=""
		var top=-INF
		for id in pool:
			if id in used:continue
			var value=_seat_value(p,decks[i]+[id],lineups[i],lean)
			if value>top:
				top=value
				best=id
		if not best:break
		decks[i].append(best)
		used.append(best)
	for lap in 4:
		var moved=false
		for i in decks.size():
			for n in decks[i].size():
				var now_=_seat_value(p,decks[i],lineups[i],lean)
				for id in pool:
					if id in used:continue
					var trial=decks[i].duplicate()
					trial[n]=id
					var value=_seat_value(p,trial,lineups[i],lean)
					if value>now_+.001:
						used.erase(decks[i][n])
						used.append(id)
						decks[i]=trial
						now_=value
						moved=true
		if not moved:break
	# 화면에서는 등급이 높고 피해를 많이 주는 동료부터 놓는다.
	for deck in decks:
		deck.sort_custom(func(a,b):
			if H[a].rarity!=H[b].rarity:return rarity(a,H)>rarity(b,H)
			return fit.heroes[a].hit>fit.heroes[b].hit)
	return decks

static func auto_deck(p,exclude: Array=[],allow=null,size=TEAM,bosses: Array=[],lean=grade_lean) -> Array:
	if size!=TEAM:return ranked_deck(p,exclude,allow,size)
	return seat(p,available(p).filter(func(id):return id not in exclude and (not allow or allow.call(id))),[bosses],lean)[0]

## 그 전투에서 만나는 보스. 정해져 있지 않으면 비워 둔다(보스를 가리지 않는 평균값으로 고른다).
static func bosses_of(p,mode: String,stage: int) -> Array:
	match mode:
		"main":return unique(chapters[clampi(stage,1,C.MAIN_STAGES)-1].bosses)
		"monthly":return C.BOSS_ORDER.slice(0,met_bosses(p)) if met_bosses(p)>0 else []
	return []

## 이 전투에 가장 알맞은 다섯 명과 유물 셋. 화면의 자동 편성과 튜토리얼이 같은 답을 쓴다.
static func auto_party(p,mode: String,stage: int,lean=grade_lean) -> Dictionary:
	var bosses=bosses_of(p,mode,stage)
	var ids=auto_deck(p,[],null,TEAM,bosses,lean)
	return {"ids":ids,"relics":auto_relics(p,[],3,ids,bosses),"bosses":bosses}

## 메인 스테이지에서 진 뒤에 권할 편성. 등급은 보지 않고 이 보스에게 가장 센 조합을 찾는다. 지금 편성과 별 차이가 없으면 비어 있다.
static func advice(p,stage: int,deck: Array,gear: Array,relics_open=true) -> Dictionary:
	var best=auto_party(p,"main",stage,0.)
	if not relics_open:best.relics=gear
	if best.ids.size()!=TEAM or deck_fit(p,best.ids,best.bosses,best.relics)-deck_fit(p,deck,best.bosses,gear)<ADVICE_GAP:return {}
	return best

## 다섯 명보다 많이 필요할 때(서약)는 전투력과 역할로 줄을 세운다.
static func ranked_deck(p,exclude: Array=[],allow=null,size=TEAM) -> Array:
	var bonus=collection_bonus(p.relics)
	var deck=[]
	var pool=[]
	var power={}
	var order={}
	for id in H:
		if not p.heroes[id].owned or not can_fight(p,id) or id in exclude or (allow and not allow.call(id)): continue
		order[id]=pool.size()
		pool.append(id)
		power[id]=combat_power(id,p.heroes[id],p.beds,bonus)
	pool.sort_custom(func(a,b):
		if power[a]!=power[b]: return power[a]>power[b]
		if H[a].rarity!=H[b].rarity: return rarity(a,H)>rarity(b,H)
		return order[a]<order[b])
	var ranged=pool.filter(func(id):return H[id].shape!="pulse")
	var floor_pool=ranged if ranged.size()>=mini(size,TEAM) else pool
	var threshold=G.ROLE_FLOOR*power[floor_pool[mini(TEAM,floor_pool.size())-1]] if floor_pool else 0.0
	while pool and deck.size()<size:
		var eligible=ranged if ranged else pool
		var missing=[]
		for role in G.ROLE_NEEDS:
			if deck.any(func(id):return has_role(id,role)): continue
			if eligible.any(func(id):return power[id]>=threshold and has_role(id,role)): missing.append(role)
		var slots=mini(size,TEAM)-deck.size()
		var must=slots>0 and missing.size()>=slots
		var base=_team_score(deck,power)
		var shapes=deck.map(func(id):return H[id].shape)
		var best=""
		var score=-INF
		for id in eligible:
			var covers=0
			if power[id]>=threshold:
				for role in missing:
					if has_role(id,role): covers+=1
			if must and not covers: continue
			var gain=roundi((_team_score(deck+[id],power)-base)*(1+G.ROLE_STEP*covers))
			var value=gain*4+int(id in p.deck)*2+int(not H[id].shape in shapes)
			if value>score:
				score=value
				best=id
		if not best: break
		deck.append(best)
		pool.erase(best)
		ranged.erase(best)
	return deck

## 편성에 가장 보탬이 되는 유물. 하나씩 고르며 앞서 고른 것과 함께 셈한다.
## 코어를 위험하게 하는 로열 크라운은 자동으로 끼우지 않는다. 보스를 한 번만 놓쳐도 바로 진다.
static func auto_relics(p,exclude: Array=[],count=3,deck: Array=[],bosses: Array=[]) -> Array:
	var team=deck if deck else p.deck
	var all=R.keys()
	var pool=all.filter(func(id):return p.relics[id].owned and not id in exclude and not fit.relics[id].get("risk",false))
	var picked=[]
	while picked.size()<count and pool:
		var worth={}
		for id in pool:worth[id]=deck_fit(p,team,bosses,picked+[id])
		pool.sort_custom(func(a,b):
			if absf(worth[a]-worth[b])>.0001:return worth[a]>worth[b]
			if R[a].rarity!=R[b].rarity: return rarity(a,R)>rarity(b,R)
			return all.find(a)<all.find(b))
		picked.append(pool.pop_front())
	return picked

static func auto_twin(p,lineups: Dictionary={}) -> Dictionary:
	var sides=["left","right"]
	var bosses=sides.map(func(s):return lineups.get(s,[]))
	var decks=seat(p,available(p),bosses)
	var result={}
	for i in 2:result[sides[i]]={"deck":decks[i],"relics":[]}
	var taken=[]
	for turn in 6:
		var i=turn%2
		var side=result[sides[i]]
		var pick=auto_relics(p,taken,1,side.deck,bosses[i])
		if not pick:break
		side.relics.append(pick[0])
		taken.append(pick[0])
	return result

static func oath_deck(p,oaths):
	if oath_conflict(oaths): return null
	var allow=func(id):
		var h=H[id]
		return not ("lowstar" in oaths and h.rarity not in ["C","R"] or "crownless" in oaths and h.rarity=="UR" or "nobeam" in oaths and h.shape=="beam")
	var pool=ranked_deck(p,[],allow,H.size())
	var required=["silver_rabbit","snow_rabbit","night_rabbit"] if "rabbits" in oaths else []
	if required.any(func(id):return not id in pool): return null
	var deck=pool.filter(func(id):return id in required)
	for id in pool:
		if deck.size()<TEAM and not id in deck: deck.append(id)
	if deck.size()!=TEAM: return null
	if "shapes" in oaths:
		while true:
			var shapes=deck.map(func(id):return H[id].shape)
			if unique(shapes).size()>=4: break
			var add=""
			var drop=-1
			for id in pool:
				if not id in deck and not H[id].shape in shapes:
					add=id
					break
			for i in range(TEAM-1,-1,-1):
				if not deck[i] in required and shapes.count(shapes[i])>1:
					drop=i
					break
			if not add or drop<0: return null
			deck[drop]=add
	return null if oath_deck_problem(oaths,deck) else deck

static func met_bosses(p) -> int:
	return mini(9,maxi(p.cleared,p.get("stageLegacyCleared",0)))

static func battle_meta(p,deck) -> Dictionary:
	var meta={}
	for id in deck:
		var ent=p.heroes[id] if p.heroes[id].owned else {"owned":true,"enhance":0}
		meta[id]={"power":hero_multiplier(ent,p.beds),"special":special_multiplier(ent.enhance)}
	return meta

static func pending_draft(active) -> bool:
	return active.mode=="weekly" and active.get("draft",[]).size()!=TEAM

## 재도전 보너스. 아직 깨지 못한 메인 스테이지에서 코어가 무너질 때마다 다음 도전의 공격력이 오른다.
## 뽑기 운이 없는 계정도 한 스테이지에 며칠씩 묶이지 않게 하는 장치다. 다른 전투와 이미 깬 스테이지에는 붙지 않는다.
static func retry_bonus(p,stage) -> float:
	var r=p.get("retry")
	return G.RETRY.step*r.count if r and r.stage==stage and stage==p.cleared+1 else 0.

static func battle_snapshot(p) -> Dictionary:
	var a=p.active
	var meta=null if pending_draft(a) else battle_meta(p,a.deck)
	var lift=retry_bonus(p,a.stage) if a.mode=="main" else 0.
	if lift>0.:
		for id in meta:meta[id].power*=1.+lift
	return {"meta":meta,
		"artifacts":(a.get("relics",[]) if a.mode=="twin" else p.equipped).duplicate(),
		"met":met_bosses(p),"gaugeMax":bed_effect("spring",p.beds.spring),"startGold":bed_effect("seed",p.beds.seed),
		"crit":crit_stats(p.beds,unlock_stage(p))}

static func _relic_levels(p,artifacts) -> Dictionary:
	var data={}
	for id in artifacts: data[id]=relic_level(p.relics[id])
	return data

static func capture_battle(p):
	var a=p.active
	a.snapshot=battle_snapshot(p)
	if a.get("relicAttack")==null: a.relicAttack=collection_bonus(p.relics)
	if a.get("relicLevels")==null: a.relicLevels=_relic_levels(p,a.snapshot.artifacts)

static func create_battle(p):
	var a=p.active
	if not a or pending_draft(a): return null
	var snap=a.snapshot if a.get("snapshot") else battle_snapshot(p)
	var twin=a.mode=="twin"
	var index=season(a.started).index if a.mode=="oath" or twin else 0
	var side=a.get("side") if twin else null
	var lineup=event_lineup(a.mode,index,snap.met,side) if a.mode=="oath" or twin else null
	var instance=Battle.new()
	var s=instance.start({"deck":a.deck,"chapter":a.stage-1,"legacyMainStage":a.get("legacyMainStage"),"seed":a.seed,
		"artifacts":snap.artifacts,"meta":snap.meta,"relicAttack":a.get("relicAttack",collection_bonus(p.relics)),
		"relicLevels":a.get("relicLevels",_relic_levels(p,snap.artifacts)),"mode":a.mode,"boon":a.boon,"tier":a.get("tier","easy"),
		"met":snap.met,"gaugeMax":snap.gaugeMax,"startGold":snap.startGold,"crit":snap.crit,
		"oaths":a.get("oaths",[]) if a.mode=="oath" else [],"oathRules":a.get("oathRules",E.OATH_RULES),"side":side,"lineup":lineup,
		"rule":rule_of(a.stage-1) if a.mode=="main" else ""})
	if a.mode=="weekly":
		s.globalAttack=.05*a.boon
		s.gauge=minf(s.gaugeMax,s.gauge+(TEAM-a.boon)*4)
	if a.mode=="monthly": s.health=F.MONTHLY_HEALTH
	return instance

static func resume_battle(p):
	var a=p.active
	if not a or not a.get("run") or pending_draft(a): return null
	var b=Battle.new()
	if not b.restore_run(a.run,a.get("oathRules",E.OATH_RULES)): return null
	var value=b.s
	if value.oaths!=a.get("oaths",[]) or value.get("legacyMainStage")!=a.get("legacyMainStage"): return null
	var expected=create_battle(p).s
	# JSON has one number type. A freshly calculated power of 1.0 and the
	# saved integer 1 must compare equally inside nested dictionaries.
	canonical(expected.meta)
	canonical(expected.crit)
	for k in ["mode","chapter","deck","meta","relicAttack","relicLevels","gaugeMax","artifacts","boon","seed","tier"]:
		if value.get(k)!=expected.get(k): return null
	if value.get("critRevision")==2 and value.crit!=expected.crit: return null
	return b

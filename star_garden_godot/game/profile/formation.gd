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

static func auto_deck(p,exclude: Array=[],allow=null,size=TEAM) -> Array:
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

static func auto_relics(p,exclude: Array=[],count=3) -> Array:
	var all=R.keys()
	var pool=all.filter(func(id):return p.relics[id].owned and not id in exclude)
	pool.sort_custom(func(a,b):
		if R[a].rarity!=R[b].rarity: return rarity(a,R)>rarity(b,R)
		if p.relics[a].enhance!=p.relics[b].enhance: return p.relics[a].enhance>p.relics[b].enhance
		return all.find(a)<all.find(b))
	return pool.slice(0,count)

static func auto_twin(p) -> Dictionary:
	var heroes=auto_deck(p,[],null,10)
	var relics=auto_relics(p,[],6)
	var result={"left":{"deck":[],"relics":[]},"right":{"deck":[],"relics":[]}}
	for i in heroes.size(): result["left" if i in [0,3,4,7,8] else "right"].deck.append(heroes[i])
	for i in relics.size(): result["right" if i%2 else "left"].relics.append(relics[i])
	return result

static func oath_deck(p,oaths):
	if oath_conflict(oaths): return null
	var allow=func(id):
		var h=H[id]
		return not ("lowstar" in oaths and h.rarity not in ["C","R"] or "crownless" in oaths and h.rarity=="UR" or "nobeam" in oaths and h.shape=="beam")
	var pool=auto_deck(p,[],allow,H.size())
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

static func battle_snapshot(p) -> Dictionary:
	var a=p.active
	return {"meta":null if pending_draft(a) else battle_meta(p,a.deck),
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
		"oaths":a.get("oaths",[]) if a.mode=="oath" else [],"oathRules":a.get("oathRules",E.OATH_RULES),"side":side,"lineup":lineup})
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

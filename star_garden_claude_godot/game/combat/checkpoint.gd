class_name BattleCheckpoint
extends "res://combat/simulation.gd"
## Restores the complete, in-flight simulation. An invalid checkpoint must
## never replace the running battle. The journal validates its snapshot too.

const NUM_RUN := ["gold","gauge","health","time","waveTime","spawnIn","breakTime","summons","paidSummons","freeSummons","trainingDiscount","globalAttack","surgeWave","waveTotal","tutorial","seed","relicAttack","moveCooldown","sandStore"]
const NUM_PIECE := ["cooldown","windup","attacks","pose","born","harvest","disabled","invincible","aim","idleFor"]
const NUM_ENEMY := ["hp","maxHp","progress","speed","slow","slowTime","stun","burn","burnTime","poison","poisonTime","exposed","exposeTime","hit","skillIn","channel","channelHp","dotFlash","divine","divineTime","rage","shield","ccImmune","frostLock","dawn","ultControl","freeze"]
const PATTERNS := ["seal","heal","drain","rush","storm","duel","creation","stun1","starlust","thunder","shuffle","warp","judgement"]
const IN_FLIGHT := ["shots","finishers","volleys","zones","bombs"]

static func _numeric(d,keys) -> bool:
	if not d is Dictionary: return false
	for k in keys:
		if not is_number(d.get(k)) or absf(d[k])>=1e100: return false
	return true

static func _in(n,low,high) -> bool:
	return is_number(n) and low<=n and n<=high

static func _id(n,maximum=SAFE_INT) -> bool:
	return is_natural(n,maximum) and n>0

static func _crit(c) -> bool:
	return c==null or (_numeric(c,["chance","damage"]) and _in(c.chance,0,1) and _in(c.damage,1,11))

static func _ground(p) -> bool:
	var b=F.GROUND_BOUNDS
	return _in(p.x,b.left,b.right) and _in(p.y,b.top,b.bottom)

func restore_run(raw, rules=5) -> bool:
	var value=decode(raw) if raw is String else (raw.duplicate(true) if raw is Dictionary else null)
	if not value is Dictionary: return false
	var old=s
	s=value
	if not _restore(rules):
		s=old
		return false
	_interval=wave_plan(s.wave,s.chapter,s.mode,s.tier,s.get("legacyMainStage"),s.get("curve",1)).interval
	_aura_time=-1
	_aura_count=-1
	_bosses=[]
	_echo_record=null
	_cast_crit=false
	_fresh_embers.clear()
	s.events=[]
	return true

func _restore(rules) -> bool:
	if s.get("version")!=C.VERSION or s.get("mode") not in MODES: return false
	if not valid_ids(s.get("deck"),H,TEAM,true) or not valid_ids(s.get("artifacts"),R,3): return false
	var old=not s.has("checkpointRevision")
	if not old and s.checkpointRevision!=F.CHECKPOINT_REVISION:return false
	if old and (s.get("statusRevision",1)!=1 or s.get("balanceRevision",2) not in [2,3]):return false
	if s.get("critRevision",2)!=2: return false
	if not s.get("buffs") is Dictionary or not s.get("stats") is Dictionary: return false
	s.merge({"finishers":[],"volleys":[],"goldCharge":null,"buffTotals":s.buffs.duplicate(),"buffScale":{},"buffSpotlight":{},
		"edictWave":0,"sunlight":0,"jokerColor":"red","bombs":[],"sandStore":0,"amuletUsed":0,"crit":null,"tier":"easy",
		"met":C.BOSS_ORDER.size(),"timeRulerUid":null,"toffeeBlooms":0,"relicLevels":{},"oaths":[],"moveCooldown":0,
		"castWave":[],"side":null,"lineup":null,"gaugeMax":F.GAUGE_MAX,"telegraph":null,"settlement":null,
		"endless":false,"won":false,"reward":null,"meta":{},"relicAttack":0,"boon":0,"rule":"","moonlit":[],"curve":1})
	if not s.rule is String or s.rule and (s.mode!="main" or not trail_rules.has(s.rule)): return false
	if not s.moonlit is Array or s.moonlit.size()>CELLS or not s.moonlit.all(func(i):return is_natural(i,CELLS-1)): return false
	if not is_natural(s.curve,2) or s.curve<1: return false
	s.erase("clockBank")
	var caps={"board":CELLS,"enemies":1000,"queue":2048,"shots":1000,"finishers":100,"zones":F.ZONE_CAP,"bombs":16,
		"volleys":F.RUMI_DREAM.phases.size()+F.CRUSH.hits*F.CRUSH.queue+1,"bag":6,"reserves":1000,"blessings":1000}
	for k in caps:
		if not s.get(k) is Array or s[k].size()>caps[k]: return false
	if s.board.size()!=CELLS or not _numeric(s,NUM_RUN): return false
	if not is_natural(s.gaugeMax,F.GAUGE_MAX+400) or s.gaugeMax<F.GAUGE_MAX or not _in(s.gauge,0,s.gaugeMax): return false
	if s.gold<0 or s.time<0 or not _in(s.health,0,20) or not _id(s.get("wave"),1000): return false
	if not _id(s.get("rng"),UINT) or not _id(s.get("nextId")): return false
	if not is_natural(s.freeSummons,3) or not is_natural(s.paidSummons) or not _in(s.trainingDiscount,0,.5) or s.globalAttack<0: return false
	if not s.get("phoenixUsed") is bool or not s.endless is bool or not s.won is bool: return false
	if not s.has("phoenixUses"): s.phoenixUses=int(s.phoenixUsed)
	if not is_natural(s.phoenixUses,9) or not is_natural(s.amuletUsed,9) or not _in(s.sandStore,0,1000): return false
	if s.get("phase") not in ["combat","intermission","reward","victory","defeat"] or not s.tier in C.TIERS: return false
	var limit=C.MAIN_STAGES if s.mode=="main" else C.PREVIOUS_MAIN_STAGES
	if not is_natural(s.get("chapter"),limit-1) or not _id(s.met,C.BOSS_ORDER.size()): return false
	if s.has("legacyMainStage") and (s.mode!="main" or not _id(s.legacyMainStage,C.PREVIOUS_MAIN_STAGES)): return false
	if not _crit(s.crit) or (s.crit!=null and (s.crit.chance<=0 or s.crit.damage>10)): return false
	if not _id(s.get("critRng")): s.critRng=maxi(1,(int(s.seed)&UINT)^0x9e3779b9)
	if not is_natural(s.edictWave,1000) or not is_natural(s.toffeeBlooms,9999) or not is_natural(s.sunlight,F.SUNFLOWER.max): return false
	var chaos=s.jokerColor=="chaos"
	if not chaos and s.jokerColor not in F.JOKER.colors: return false
	if not s.has("jokerSeen"):
		if chaos: return false
		s.jokerSeen=1|joker_bit(s.jokerColor)
	if not _id(s.jokerSeen,F.JOKER.all) or not (s.jokerSeen & 1): return false
	if chaos and s.jokerSeen!=F.JOKER.all or not chaos and not (s.jokerSeen & joker_bit(s.jokerColor)): return false
	if not _load_team(rules) or not _load_board() or not _load_bookkeeping(): return false
	for ticket in s.queue:
		if not _numeric(ticket,["hp"]) or ticket.hp<=0 or not ticket.get("kind") in WEIGHT: return false
	for e in s.enemies:
		if not e is Dictionary or not _load_enemy(e,old and not s.has("statusRevision")): return false
	if not _load_projectiles(): return false
	var seen={}
	for k in ["board","enemies"]+IN_FLIGHT:
		for v in s[k]:
			if v==null: continue
			if not _id(v.get("uid")) or v.uid>=s.nextId or seen.has(v.uid): return false
			seen[v.uid]=true
	if not s.has("appleBase"):
		var u=best_unit("toffee_apple")
		if u: s.appleBase=combat_stats(u).damage/apple_multiplier()
		elif s.bombs and s.bombs[0].damage>0: s.appleBase=s.bombs[0].damage/F.APPLEBOMB.factor/apple_multiplier()
		else: s.appleBase=0
	if not is_number(s.appleBase) or s.appleBase<0: return false
	# Pre-revision boss adjustment is applied exactly once.
	if old and not s.has("balanceRevision"):
		for e in s.enemies:
			if e.kind!="boss": continue
			var hp=maxi(1,roundi(e.maxHp*F.BOSS_HEALTH_SCALE))
			var ratio=float(hp)/e.maxHp
			e.maxHp=hp
			e.hp*=ratio
			e.channelHp*=ratio
		for v in s.queue:
			if v.kind=="boss": v.hp=maxi(1,roundi(v.hp*F.BOSS_HEALTH_SCALE))
	s.erase("balanceRevision")
	s.erase("statusRevision")
	s.checkpointRevision=F.CHECKPOINT_REVISION
	if has_relic("spotlight"):
		var target=spotlight_target()
		if target:
			for key in F.ULT_BUFF:
				if buff(key)>0 and not s.buffSpotlight.has(key): s.buffSpotlight[key]=target.uid
	return true

func _load_team(rules) -> bool:
	if not s.oaths is Array or oath_conflict(s.oaths) or not _in(s.moveCooldown,0,8): return false
	s.oathMods=oath_mods(s.oaths,rules)
	if s.side not in [null,"left","right"]: return false
	if s.lineup!=null:
		if not s.lineup is Array: return false
		for key in s.lineup:
			if not key in C.BOSSES: return false
	for k in ["relicLevels","buffTotals","buffScale","buffSpotlight","meta","upgrades"]:
		if not s.get(k) is Dictionary: return false
	for id in s.meta:
		var m=s.meta[id]
		if id not in H or not m is Dictionary: return false
		if not is_number(m.get("power",1)) or not is_number(m.get("special",1)): return false
	for id in s.relicLevels:
		if id not in s.artifacts or not _id(s.relicLevels[id],999): return false
	for id in s.deck:
		if not is_natural(s.upgrades.get(id),5): return false
	for key in ["bag","castWave"]:
		if not valid_ids(s[key],H,TEAM): return false
		for id in s[key]:
			if not id in s.deck: return false
	for v in s.reserves:
		if v is String:
			if not v in s.deck: return false
		elif not v is Dictionary or not v.get("hero") in s.deck or v.get("rank") not in [1,2]: return false
	for id in s.blessings:
		if id not in blessing: return false
	for k in ["buffs","buffTotals","buffScale"]: s[k].erase("tax")
	for n in s.buffs.values():
		if not is_number(n): return false
	for k in s.buffTotals:
		if not k in F.ACTIVE_SKILLS.values() or not _in(s.buffTotals[k],0,60): return false
	for k in s.buffScale:
		if not k in F.ACTIVE_SKILLS.values() or not _in(s.buffScale[k],1,rank_control(C.MAX_RANK)+EPS): return false
	for k in s.buffSpotlight:
		if not k in F.ULT_BUFF or not _id(s.buffSpotlight[k],s.nextId-1): return false
	return true

func _load_board() -> bool:
	var latest=s.wave+int(s.phase in ["reward","intermission"])
	for i in CELLS:
		var u=s.board[i]
		if u==null: continue
		if not u is Dictionary or closed(i) or u.get("hero") not in s.deck: return false
		u.merge({"birthWave":s.wave,"invincible":0})
		if not _id(u.get("uid")) or not _id(u.get("rank"),C.MAX_RANK) or not _id(u.birthWave,latest) or not _id(u.get("mergedWave",1),latest): return false
		if not _numeric(u,NUM_PIECE) or not _in(u.invincible,0,maxf(10,duration(F.LEMONADE.seconds*special("cure_master"))*chapter_ult_factor("lemonade"))) or not is_natural(u.get("clock",0),11): return false
		if u.get("facing") not in ["down","up","left","right"]: return false
		if u.hero=="miracle_larva":
			if not u.has("form"): u.form="miracle_larva"
			if u.form not in F.MIRACLE_FORMS: return false
		elif u.has("form"): return false
		if targeting_locked(u.hero):
			if u.get("priority") not in PRIORITIES+["random"]: return false
			u.priority="random"
		elif u.get("priority") not in PRIORITIES: return false
	if s.goldCharge!=null:
		var c=s.goldCharge
		if not _numeric(c,["wave","started","ends"]) or not _id(c.get("source")): return false
		var u=find_unit(c.source)
		if s.phase!="combat" or c.wave!=s.wave or not _in(c.started,0,s.time) or c.ends<=s.time: return false
		if absf(c.ends-c.started-F.GOLD_DRAGON.charge)>1e-8 or not u or u.hero!="gold_dragon": return false
	if s.timeRulerUid!=null:
		if not _id(s.timeRulerUid): return false
		var u=find_unit(s.timeRulerUid)
		if not u or u.hero!="time_ruler": s.timeRulerUid=null
	sync_time_ruler()
	return true

func _load_bookkeeping() -> bool:
	var stats=s.stats
	if not stats.has("leaks"): stats.leaks=int(s.health<max_health())
	if not _numeric(stats,["kills","merges","summons","skills","damage"]) or not is_natural(stats.leaks): return false
	if not stats.get("income") is Dictionary or not stats.get("byHero") is Dictionary: return false
	for v in stats.income.values():
		if not is_number(v): return false
	for k in stats.byHero:
		if not k in H or not is_number(stats.byHero[k]): return false
	if s.telegraph!=null:
		var t=s.telegraph
		if not _numeric(t,["ends"]) or not _id(t.get("uid")) or t.get("pattern") not in PATTERNS or not t.get("cells") is Array: return false
		for i in t.cells:
			if not is_natural(i,24): return false
		if not is_number(t.get("total",1)): return false
		t.merge({"total":maxf(.05,t.ends-s.time),"text":"보스의 공격"})
	if s.settlement!=null:
		if not s.settlement is Dictionary: return false
		s.settlement.merge({"edict":0})
		if not _numeric(s.settlement,["base","dividend","edict"]): return false
	return s.phase!="reward" or valid_ids(s.reward,blessing,3,true)

func _load_enemy(e: Dictionary,legacy: bool) -> bool:
	e.merge({"divine":0,"divineTime":0,"rage":0,"shield":0,"ccImmune":0,"frostLock":0,"dawn":0,"ultControl":0,
		"freeze":0,"boss":null,"burnOwner":null,"takenBonus":0})
	e.frostStacks=0
	e.frostTime=0
	if not _id(e.get("uid")) or e.get("kind") not in WEIGHT or not _numeric(e,NUM_ENEMY): return false
	if e.maxHp<=0 or e.burn<0 or e.exposed<0 or not is_natural(e.poison) or not is_natural(e.divine,F.DIVINE_CAP): return false
	if not _in(e.progress,0,PATH_LENGTH) or (e.boss!=null and not e.boss in C.BOSSES) or (e.burnOwner!=null and not e.burnOwner in H): return false
	if e.shield<0 or e.rage<0 or not _in(e.dawn,0,2) or not is_natural(e.get("casts",0)): return false
	for key in ["ccImmune","frostLock","ultControl"]:
		if not _in(e[key],0,s.time+30): return false
	if legacy:
		if not e.has("statusEffects"): e.statusEffects=legacy_statuses(e)
		if not e.has("slowEffects"): e.slowEffects=[{"source":"legacy","amount":e.slow,"until":s.time+e.slowTime}] if e.slowTime>0 and e.slow>0 else []
		if not e.slowEffects is Array: return false
		for slow in e.slowEffects:
			if not slow is Dictionary or not slow.get("source") is String: return false
			var parts=slow.source.split(":")
			if slow.source=="legacy":
				slow.source="legacy:slow"
				slow.owner=null
			elif parts.size()==2 and parts[0] in ["attack","skill"]:
				slow.owner=parts[1]
				slow.source="legacy:slow:"+slow.source
	else:
		for key in ["poison","poisonTime","burn","burnTime","exposed","exposeTime","stun","divine","divineTime"]:
			if e[key]<0: return false
		if e.poison>F.POISON_CAP or e.exposed>F.DAMAGE_TAKEN_CAP: return false
	if not e.get("statusEffects") is Array or not e.get("slowEffects") is Array: return false
	e.statusEffects=e.statusEffects.filter(func(v):return not v is Dictionary or v.get("type")!="frost")
	var divine=0
	var seen={}
	for key in ["statusEffects","slowEffects"]:
		if e[key].size()>2048: return false
		for effect in e[key]:
			if not _numeric(effect,["amount","until"]) or effect.amount<=0 or not _in(effect.until,0,s.time+30): return false
			var type="slow" if key=="slowEffects" else effect.get("type")
			if key=="statusEffects" and not type in STATUS_TYPES: return false
			if not _valid_source(effect,type,e) or not _crit(effect.get("crit")): return false
			var identity=type+":"+effect.source
			if seen.has(identity): return false
			seen[identity]=true
			if type!="poison" and effect.has("power"): return false
			match type:
				"slow":
					if effect.amount>.8: return false
				"poison":
					if not _id(effect.amount,F.POISON_CAP) or not _numeric(effect,["power"]) or effect.power<=0: return false
				"exposure":
					if effect.amount>F.DAMAGE_TAKEN_CAP: return false
				"stun","freeze":
					if effect.amount!=1: return false
				"divine":
					if not _id(effect.amount,F.DIVINE_CAP): return false
					divine+=effect.amount
					if divine>F.DIVINE_CAP: return false
	sync_status(e)
	sync_slows(e)
	return true

func _valid_source(effect,type,e) -> bool:
	if not effect.get("source") is String or not effect.has("owner") or (effect.owner!=null and not effect.owner in H): return false
	if effect.source=="legacy:"+type:
		if type=="poison": return effect.owner=="mushroom_king"
		if type=="burn": return effect.owner!=null
		return effect.owner==null
	var a=effect.source.split(":")
	if type=="slow" and a.size()==4 and a[0]=="legacy" and a[1]=="slow":
		return a[2] in ["attack","skill"] and effect.owner==a[3]
	if a.size()!=3 or not a[2].is_valid_int() or str(int(a[2]))!=a[2]: return false
	var uid=int(a[2])
	if not _id(uid,s.nextId-1): return false
	if a[0]=="interrupt": return type=="stun" and effect.owner==null and e.boss==a[1] and e.uid==uid
	if not a[1] in s.deck or effect.owner!=a[1]: return false
	if a[0]=="spread": return type=="burn"
	if a[0]=="merge": return type=="poison" and effect.owner=="mushroom_king"
	return a[0] in ["attack","skill","zone"]

func _load_projectiles() -> bool:
	var dreams=0
	var breath=0
	for k in IN_FLIGHT:
		for v in s[k]:
			if not v is Dictionary or not _id(v.get("uid")) or not _crit(v.get("crit")): return false
			if k=="bombs":
				if not _numeric(v,["progress","damage"]) or not _in(v.progress,0,PATH_LENGTH) or v.damage<0: return false
				if not _id(v.get("source",1)) or not _id(v.get("rank",1),C.MAX_RANK): return false
				continue
			if not _id(v.get("source")) or not _numeric(v,["damage","rank","life","total"]) or v.total<=0: return false
			if k!="volleys" and v.get("hero") not in s.deck: return false
			if k=="shots":
				if not _shot(v): return false
				continue
			if v.damage<0 or v.life<=0 or v.life>v.total: return false
			if k=="finishers":
				if not _id(v.get("target")) or not _numeric(v.get("origin"),["x","y"]) or not _numeric(v.get("to"),["x","y"]): return false
				if v.get("kind")=="echo":
					if v.damage<=0: return false
				elif not v.get("kind") in LOCKED or H[v.hero].skill.type!=v.kind: return false
				if v.kind=="mirror":
					if not _numeric(v,["stored"]) or v.stored<0 or not is_number(v.get("ratio",.45)): return false
					if v.has("cap") and (not _numeric(v,["cap"]) or v.cap<0 or v.stored>v.cap/.45+1e-6): return false
				continue
			if not _id(v.rank,C.MAX_RANK): return false
			if k=="zones":
				if v.source>=s.nextId or not _numeric(v,["x","y","radius","tick"]) or not _ground(v): return false
				if v.radius<=0 or v.radius>720 or v.total>30 or not _in(v.tick,-.05,.5+EPS) or not v.get("orbit") is bool: return false
			if k=="volleys":
				if not _volley(v): return false
				dreams+=int(v.kind=="dream")
				breath+=int(v.kind=="gold_breath")
	return dreams<=F.RUMI_DREAM.phases.size() and breath<=1

func _shot(v) -> bool:
	for key in ["from","to","origin"]:
		if not _numeric(v.get(key),["x","y"]): return false
	if not _numeric(v,["count"]): return false
	if v.hero=="flame_sage" and not v.has("ground"):
		v.ground=true
		v.target=null
	if v.has("ground"):
		if v.ground!=true or v.hero!="flame_sage" or v.get("target")!=null or not _ground(v.to): return false
	elif not _id(v.get("target")): return false
	if v.has("chainRatio") or v.has("extraChain"):
		if v.hero!="lightning_sage" or v.get("chainRatio") not in [.65,.7,.75,.8] or not is_natural(v.get("extraChain"),1): return false
	if v.get("form")!=null and not (v.form=="trauma" and v.hero=="time_magician" or v.hero=="miracle_larva" and v.form in F.MIRACLE_FORMS): return false
	v.merge({"form":null})
	if not v.get("proc",true) is bool or (v.has("bell") and v.bell!=true): return false
	if v.has("bellPower") and (not v.has("bell") or not _numeric(v,["bellPower"]) or v.bellPower<0): return false
	if v.has("reflected") or v.has("delay"):
		if v.get("reflected")!=true or v.hero!="aurora" or v.get("proc")!=false or not _in(v.get("delay"),0,.42): return false
	return true

func _volley(v) -> bool:
	if v.has("echo"):
		if not v.echo is Dictionary or v.echo.size()>200: return false
		for k in v.echo:
			if not k is String or not k.is_valid_int() or not _id(int(k)) or not is_number(v.echo[k]) or v.echo[k]<0: return false
	match v.get("kind"):
		"dream":
			return v.get("hero")=="rumi" and is_natural(v.get("phase"),F.RUMI_DREAM.phases.size()-1) and v.rank>=F.RUMI_DREAM.rank and v.total<=3
		"crush":
			var c=F.CRUSH
			if v.get("hero")!="behemoth" or not is_natural(v.get("phase"),c.hits-1) or v.total>c.first+2*c.gap+.01: return false
			v.merge({"radius":150})
			if not is_number(v.radius): return false
			for lv in 6:
				if absf(v.radius-c.radius*(1+lv*c.trainingRadius))<1e-8: return true
			return v.radius==150
		"gold_breath":
			if v.get("hero")!="gold_dragon" or not v.hero in s.deck or v.total!=F.GOLD_DRAGON.flight or v.get("radius")!=F.GOLD_DRAGON.radius: return false
			if not v.get("opening") is bool or not _in(v.get("started"),0,s.time) or absf(v.life-(v.started+v.total-s.time))>=1e-8: return false
			return _numeric(v.get("origin"),["x","y"]) and _numeric(v.get("to"),["x","y"]) and _in(v.to.x,0,720) and _in(v.to.y,0,780)
	return false

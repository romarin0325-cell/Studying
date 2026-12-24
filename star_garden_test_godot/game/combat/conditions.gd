class_name BattleConditions
extends "res://combat/stats.gd"
## Each burn, exposure, slow and poison keeps the original source and deadline.
## Derived display fields are never used as the only evidence of a live status.

const STATUS_TYPES = ["poison","burn","exposure","stun","freeze","divine"]
const EPS = 1.0e-9
const NO_AURA = {"immune":{},"control":{},"dotScale":{},"exposeScale":1}
var _cast_crit = false # false outside casts, null for a cast without criticals
var _aura_time := -1.0
var _aura_count := -1
var _bosses := []

static func source_key(kind,hero,uid) -> String:
	return "%s:%s:%s"%[kind,hero,uid]

func legacy_statuses(e: Dictionary) -> Array:
	var effects = []
	for row in [
		["exposure",minf(F.DAMAGE_TAKEN_CAP,e.get("exposed",0)),e.get("exposeTime",0),null],
		["burn",e.get("burn",0),e.get("burnTime",0),e.get("burnOwner") if e.get("burnOwner") else "flame_sage"],
		["poison",mini(F.POISON_CAP,e.get("poison",0)),e.get("poisonTime",0),"mushroom_king"],
		["stun",1,e.get("stun",0),null],["freeze",1,e.get("freeze",0),null],
		["divine",mini(F.DIVINE_CAP,e.get("divine",0)),e.get("divineTime",0),null]
	]:
		if row[1]<=0 or row[2]<=0: continue
		var effect={"type":row[0],"source":"legacy:"+row[0],"owner":row[3],"amount":row[1],"until":s.time+row[2]}
		if row[0]=="poison":
			effect.power=H.mushroom_king.damage*s.meta.get("mushroom_king",{}).get("power",1)*(1+s.relicAttack)
		effects.append(effect)
	return effects

func sync_status(e: Dictionary, at = null):
	if at==null: at=s.time
	if not e.has("statusEffects"): e.statusEffects=legacy_statuses(e)
	e.exposed=0
	e.exposeTime=0
	e.burn=0
	e.burnTime=0
	e.burnOwner=null
	e.erase("burnCrit")
	e.poison=0
	e.poisonTime=0
	e.divine=0
	e.divineTime=0
	e.frostStacks=0
	e.frostTime=0
	e.stun=0
	e.freeze=0
	var live=0
	var effects=e.statusEffects
	for j in effects.size():
		var effect=effects[j]
		var remaining=effect.until-at
		if remaining<=EPS: continue
		if live!=j: effects[live]=effect
		live+=1
		match effect.type:
			"exposure":
				if effect.amount>e.exposed:
					e.exposed=effect.amount
					e.exposeTime=remaining
				elif effect.amount==e.exposed: e.exposeTime=maxf(e.exposeTime,remaining)
			"burn":
				if effect.amount>e.burn or (effect.amount==e.burn and remaining>e.burnTime):
					e.burn=effect.amount
					e.burnTime=remaining
					e.burnOwner=effect.owner
					if effect.has("crit"): e.burnCrit=effect.crit
					else: e.erase("burnCrit")
			"poison":
				e.poison=mini(F.POISON_CAP,e.poison+effect.amount)
				e.poisonTime=maxf(e.poisonTime,remaining)
			"divine":
				e.divine+=effect.amount
				e.divineTime=maxf(e.divineTime,remaining)
			"stun","freeze":
				e[effect.type]=maxf(e[effect.type],remaining)
	if effects.size()!=live: effects.resize(live)
	e.controlTime=maxf(e.stun,e.freeze)
	e.takenBonus=minf(F.DAMAGE_TAKEN_CAP,e.exposed)

static func later_first(a: Dictionary,b: Dictionary) -> bool:
	if a.until!=b.until: return a.until>b.until
	return a.source<b.source

func select_poison(effects: Array) -> Array:
	var poison = effects.filter(func(a):return a.type=="poison")
	poison.sort_custom(func(a,b):return a.power>b.power if a.power!=b.power else later_first(a,b))
	var remaining=F.POISON_CAP
	var selected=[]
	for effect in poison:
		var stacks=mini(remaining,effect.amount)
		if stacks: selected.append({"effect":effect,"stacks":stacks})
		remaining-=stacks
		if remaining==0: break
	return selected

func poison_amp() -> float:
	return 1.0+RV.seed.poison*relic_scale("seed") if has_relic("seed") else 1.0

func status_state(e: Dictionary) -> Dictionary:
	sync_status(e)
	sync_slows(e)
	var dps=0.0
	for pair in select_poison(e.statusEffects):
		dps+=pair.stacks*pair.effect.power*F.POISON_POWER_RATIO
	return {"exposure":e.exposed,"divine":e.divine,"damageTakenBonus":e.takenBonus,"burn":e.burn,"burnOwner":e.burnOwner,
		"poison":e.poison,"poisonDps":dps*poison_amp(),"stun":e.stun,"freeze":e.freeze,"controlTime":e.controlTime,"slow":e.slow}

func aura_mods(e: Dictionary) -> Dictionary:
	if s.time!=_aura_time or s.enemies.size()!=_aura_count:
		_bosses=s.enemies.filter(func(x):return x.boss and C.BOSSES[x.boss].has("aura"))
		_aura_time=s.time
		_aura_count=s.enemies.size()
	if _bosses.is_empty(): return NO_AURA
	var p=path_point(e.progress)
	var mods={"immune":{},"control":{},"dotScale":{},"exposeScale":1.0}
	for x in _bosses:
		if x.hp<=0: continue
		var b=C.BOSSES[x.boss]
		if dist(path_point(x.progress),p)>b.aura: continue
		if b.has("immune"): mods.immune[b.immune]=true
		if b.has("auraImmuneControl"): mods.control[b.auraImmuneControl]=true
		for key in b.get("dotScale",{}):
			mods.dotScale[key]=maxf(mods.dotScale.get(key,0),b.dotScale[key])
		mods.exposeScale=maxf(mods.exposeScale,b.get("exposeScale",1))
	return mods

func cap_stacks(e: Dictionary,type: String,cap: int):
	var list=e.statusEffects.filter(func(x):return x.type==type)
	list.sort_custom(later_first)
	for effect in list:
		effect.amount=mini(cap,effect.amount)
		cap-=effect.amount
	e.statusEffects=e.statusEffects.filter(func(x):return x.amount>0)

func add_status(e: Dictionary,type: String,source: String,owner,amount,life,power_value=null,crit=false):
	if e.hp<=0 or amount<=0 or life<=0 or type in aura_mods(e).immune: return
	sync_status(e)
	var effect=null
	for a in e.statusEffects:
		if a.type==type and a.source==source:
			effect=a
			break
	if effect==null:
		effect={"type":type,"source":source,"owner":owner,"amount":0}
		e.statusEffects.append(effect)
	effect.amount=effect.amount+amount if type in ["poison","divine"] else amount
	if type=="poison": effect.amount=mini(F.POISON_CAP,effect.amount)
	effect.until=s.time+life
	if power_value!=null: effect.power=power_value
	if crit is bool: crit=_cast_crit
	if not crit is bool: effect.crit=crit
	if type=="divine": cap_stacks(e,type,F.DIVINE_CAP)
	sync_status(e)

func add_poison(e: Dictionary,source: String,owner,stacks,life,attack_power,crit=false):
	add_status(e,"poison",source,owner,stacks,life,attack_power,crit)

func add_control(e: Dictionary,type: String,source: String,owner,life: float):
	if type in aura_mods(e).control: return
	if e.boss and not source.begins_with("interrupt:"):
		var ult=source.begins_with("skill:")
		if not ult and e.ccImmune-s.time>EPS: return
		life*=F.BOSS_CONTROL_SCALE*(F.ULT_CONTROL_REPEAT if ult and e.ultControl-s.time>EPS else 1.0)
		e.ccImmune=maxf(e.ccImmune,s.time+life+F.BOSS_CONTROL_IMMUNITY)
		if ult: e.ultControl=s.time+life+F.BOSS_CONTROL_IMMUNITY
	add_status(e,type,source,owner,1,life)

func push_back(e: Dictionary,distance: float):
	e.progress=maxf(0,e.progress-distance*(F.BOSS_PUSH_SCALE if e.boss else 1.0))

func sync_slows(e: Dictionary,at = null):
	if at==null: at=s.time
	e.slow=0
	e.slowTime=0
	var live=0
	for i in e.slowEffects.size():
		var a=e.slowEffects[i]
		if a.until-at<=EPS: continue
		if i!=live: e.slowEffects[live]=a
		live+=1
		if a.amount>e.slow:
			e.slow=a.amount
			e.slowTime=a.until-at
		elif a.amount==e.slow: e.slowTime=maxf(e.slowTime,a.until-at)
	if e.slowEffects.size()!=live: e.slowEffects.resize(live)

func add_slow(e: Dictionary,source: String,amount: float,life: float):
	var owner=source.get_slice(":",1)
	amount=minf(.8,amount*special(owner))
	sync_slows(e)
	var found=false
	for effect in e.slowEffects:
		if effect.source==source:
			effect.amount=amount
			effect.until=s.time+life
			found=true
			break
	if not found: e.slowEffects.append({"source":source,"owner":owner,"amount":amount,"until":s.time+life})
	sync_slows(e)

func slow_base(id: String) -> float:
	if H[id].trait.type=="chrono": return .25+training(id)*.03
	if id=="phantom": return .25
	if id=="snow_rabbit": return F.SNOW_RABBIT.slow+training(id)*F.SNOW_RABBIT.trainingSlow
	return .4

func slow_targets(targets: Array,id: String,source: String,rank_no=1):
	var amount=slow_base(id)*rank_control(rank_no)
	for t in targets: add_slow(t,source,amount,2.4)

func debuff_types(e: Dictionary) -> Array:
	var types={}
	for a in e.get("statusEffects",[]):
		if a.amount>0 and a.until-s.time>EPS and a.type in STATUS_TYPES: types[a.type]=true
	for a in e.get("slowEffects",[]):
		if a.amount>0 and a.until-s.time>EPS: types.slow=true
	return types.keys()

func deathhand_factor(e: Dictionary) -> float:
	return F.DEATHHAND.base+F.DEATHHAND.perDebuff*debuff_types(e).size()

func debuff_count(e: Dictionary) -> int:
	var n=0
	for a in e.statusEffects:
		if a.until-s.time>EPS: n+=1
	for a in e.slowEffects:
		if a.until-s.time>EPS: n+=1
	return n

func clear_debuffs(e: Dictionary) -> int:
	var n=e.statusEffects.size()+e.slowEffects.size()
	e.statusEffects=[]
	e.slowEffects=[]
	sync_status(e)
	sync_slows(e)
	return n

func move(from: int, to: int) -> Dictionary:
	if not s.phase in ["combat","intermission"] or from==to or from<0 or from>=CELLS or not s.board[from] or to<0 or to>=CELLS:
		return failure()
	refresh_apples()
	var a=s.board[from]
	var b=s.board[to]
	var plan=move_plan(a,to)
	if plan.kind=="charge": return failure("별빛을 모으는 동료는 옮기거나 합성할 수 없습니다.")
	if plan.kind=="closed": return failure("닫힌 칸에는 둘 수 없습니다.")
	if plan.kind=="merge":
		var id=plan.unit.hero
		var rank_no=plan.unit.rank
		var refund=plan.refund
		if refund: give_gold(refund,"합성 환급")
		var unit=make_unit(id,rank_no)
		if plan.unit.has("form"): unit.form=plan.unit.form
		unit.priority=plan.unit.priority
		unit.cooldown=.06
		unit.mergedWave=s.wave+int(s.phase in ["reward","intermission"])
		s.board[to]=unit
		s.board[from]=null
		sync_time_ruler()
		if a.hero=="mushroom_king" or b.hero=="mushroom_king":
			for e in s.enemies:
				add_poison(e,source_key("merge",id,unit.uid),id,2,8,power(unit))
		s.stats.merges+=1
		if not s.oathMods.get("noMergeStar",false):
			var gain=F.MERGE_STARLIGHT
			if has_relic("hourglass"):
				gain+=RV.hourglass.starlight*relic_scale("hourglass")
				s.sandStore=minf(RV.hourglass.store,s.sandStore+maxf(0,s.gauge+gain-s.gaugeMax))
			add_gauge(gain)
		s.tutorial=maxi(s.tutorial,2)
		event("merge",{"from":from,"to":to,"hero":id,"rank":rank_no,"refund":refund})
		return {"ok":true,"merged":true,"index":to,"refund":refund}
	if plan.kind=="wait":
		return {"ok":false,"reason":"굳은 발걸음 · %d초 뒤에 옮길 수 있습니다."%ceili(s.moveCooldown),"wait":s.moveCooldown}
	s.board[to]=a
	s.board[from]=b
	sync_time_ruler()
	if s.phase=="combat" and s.oathMods.has("moveCooldown"): s.moveCooldown=s.oathMods.moveCooldown
	event("move",{"from":from,"to":to})
	return {"ok":true,"index":to}

func sell(index: int) -> Dictionary:
	if index<0 or index>=CELLS or not s.board[index] or not s.phase in ["combat","intermission"]: return failure()
	var u=s.board[index]
	if charging(u): return failure("별빛을 모으는 동안에는 회수할 수 없습니다.")
	if s.board.count(null)>=CELLS-1: return failure("마지막 동료는 회수할 수 없습니다.")
	refresh_apples()
	var gold=roundi(6*pow(1.7,u.rank-1))
	s.board[index]=null
	sync_time_ruler()
	give_gold(gold,"회수")
	event("sell",{"index":index,"gold":gold})
	return {"ok":true,"gold":gold}

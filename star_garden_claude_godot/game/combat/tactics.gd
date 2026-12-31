class_name GardenTactics
extends "res://combat/checkpoint.gd"
## Estimates the board from visible state. Hypothetical edits never consume RNG
## or create actual summons. The player owns positioning even in auto mode.

const SHAPE_YIELD := {"single":1.0,"beam":1.5,"cleave":1.9,"pulse":2.4,"chain":2.2,"bounce":1.8,"cross":1.6}
const TEAM_YIELD := {"snow_rabbit":1.9,"time_ruler":1.6,"frost_witch":1.4,"galaxy_whale":1.35,"phantom":1.3,
	"guardian":1.3,"great_detective":1.5,"storm_sage":1.1,"avalanche_maid":1.1,"aurora":1.1}
const AURAS := ["siren","ancient_dragon","harmonious"]
const LINKS := ["lightning_sage","aurora","cinderella","night_rabbit"]
var _memory: Dictionary = {}
var _base_values: Dictionary = {}
var _coverage_cache: Dictionary = {}
var _samples: Array = []
var _weights := 0.0

func _ensure_memory():
	if _memory.is_empty():
		_memory={"dps":0.0,"lastDamage":s.stats.damage,"lastTime":s.time,"scale":0.0}

func _coverage(id: String,cell: int,h: Dictionary) -> float:
	if id=="flame_sage": return 1.0
	if _samples.is_empty():
		for i in 120:
			var d=(i+.5)*PATH_LENGTH/120
			var p=path_point(d)
			p.w=.6+.8*d/PATH_LENGTH
			_samples.append(p)
			_weights+=p.w
			if s.rule=="mist": p.w*=mist_factor(d)
	var form=h.name
	if not _coverage_cache.has(form): _coverage_cache[form]={}
	var cache=_coverage_cache[form]
	if not cache.has(cell):
		var center=cell_point(cell)
		var total=0.0
		for p in _samples:
			var dx=absf(center.x-p.x)
			var dy=absf(center.y-p.y)
			if dx*dx+dy*dy>h.range*h.range: continue
			if h.shape=="cross" and minf(dx,dy)>h.radius*.5: continue
			total+=p.w
		cache[cell]=total/_weights
	return cache[cell]

static func _shape(h) -> float:
	if h.shape=="zone": return 1.0+h.radius/45.0
	if h.shape=="splash": return 1.0+h.radius/70.0
	if h.shape=="chain" and h.trait.type!="chain":return 1.8
	return SHAPE_YIELD.get(h.shape,1.0)

func _value(u,i: int) -> float:
	if not u or u.get("cursed",false): return 0.0
	var h=unit_hero(u)
	var stats=combat_stats(u,i)
	var crit=unit_crit(u,i)
	var v=stats.damage/stats.interval*_shape(h)*_coverage(u.hero,i,h)*TEAM_YIELD.get(u.hero,1.0)
	if crit: v*=1.0+crit.chance*(crit.damage-1.0)
	if miracle_form(u)=="abyss_wing": v*=1.4
	if u.hero=="behemoth" or u.hero in AURAS:
		for n in ADJ[i]:
			var a=s.board[n]
			if not a or a.get("cursed",false): continue
			if u.hero=="behemoth" and a.hero in AURAS:
				v*=1.12
				break
			if u.hero!="behemoth" and a.hero=="behemoth":
				v*=1.08
				break
	if u.hero=="time_magician":
		for n in ADJ[i]:
			var a=s.board[n]
			if not a or a.get("cursed",false): continue
			var ns=combat_stats(a,n)
			v+=ns.damage*.6*rank_support(u.rank)/(3*stats.interval)*_shape(H[a.hero])*_coverage(a.hero,n,H[a.hero])
	return v

func _affected(cells: Array) -> Dictionary:
	var group={}
	for c in cells:
		group[c]=true
		for n in ADJ[c]: group[n]=true
	for c in group.keys():
		if s.board[c] and s.board[c].hero=="harmonious":
			for n in ADJ[c]: group[n]=true
	var ids={}
	for c in group:
		var u=s.board[c]
		if not u: continue
		if u.hero in LINKS: ids[u.hero]=true
		if u.hero.ends_with("_rabbit"): ids.night_rabbit=true
	for id in LINKS:
		if not ids.has(id): continue
		for j in CELLS:
			if s.board[j] and s.board[j].hero==id: group[j]=true
	return group

func _original(group) -> float:
	var total=0.0
	for i in group:
		if not _base_values.has(i): _base_values[i]=_value(s.board[i],i)
		total+=_base_values[i]
	return total

func _projected(group) -> float:
	var total=0.0
	for i in group: total+=_value(s.board[i],i)
	return total

func _delta(replacement: Dictionary,to: int,from: int=-1) -> float:
	var a=s.board[from] if from>=0 else null
	var b=s.board[to]
	var cells=[from,to] if from>=0 else [to]
	var group=_affected(cells)
	if from>=0: s.board[from]=null
	s.board[to]=replacement
	group.merge(_affected(cells))
	var value=_projected(group)
	s.board[to]=b
	if from>=0: s.board[from]=a
	return value-_original(group)

func _candidate(id,rank_no=1,priority="first") -> Dictionary:
	var t={"uid":-1,"hero":id,"rank":rank_no,"cooldown":0,"windup":0,"target":null,"attacks":0,"pose":0,
		"born":s.time,"birthWave":s.wave,"harvest":12,"disabled":0,"invincible":0,"facing":"down","aim":0,"idleFor":0,"priority":priority}
	if id=="miracle_larva" and rank_no>1: t.form="miracle_cocoon"
	return t

func _time_left() -> float:
	if s.mode!="main": return 150.0
	return maxf(20.0,(6-s.wave+(0.0 if s.phase in ["reward","intermission"] else .5))*50.0)

func _empty_cells() -> Array:
	var cells=[]
	for i in CELLS:
		if s.board[i]==null and not closed(i): cells.append(i)
	return cells

func _summon_value() -> float:
	var m=_memory
	var sig=[s.wave]
	for u in s.board:
		if u: sig.append_array([u.uid,u.rank,u.get("form","")])
		else: sig.append(null)
	for id in s.deck: sig.append(training(id))
	for k in s.buffs:
		if buff(k)>0: sig.append(k)
	if m.get("signature")==sig: return m.summonValue
	m.signature=sig
	var free=_empty_cells()
	var total=0.0
	if free:
		for id in s.deck:
			var temp=_candidate(id)
			var best=0.0
			for i in free: best=maxf(best,_delta(temp,i))
			var partner=false
			for u in s.board:
				if u and not u.get("cursed",false) and u.rank==1 and (u.hero==id or u.hero=="rumi" or id=="rumi"):
					partner=true
					break
			total+=best*(1.6 if partner else 1.0)
	m.summonValue=total/s.deck.size()*(1.3 if CELLS-s.board.count(null)<10 else 1.0)
	return m.summonValue

func _gold_value() -> float:
	var cost=summon_cost()
	return _summon_value()*_memory.scale*_time_left()/maxi(8,cost if cost else 10)

func _dividend_value(delta_gold,gold) -> float:
	var waves=maxi(0,last_wave(s.mode)-s.wave)+int(s.phase=="combat")
	return delta_gold*waves*gold/maxf(1e-9,_memory.scale)/maxf(1.,_time_left())

func _training_value(id) -> float:
	if training(id)>=train_cap(): return 0.0
	var cells=[]
	for i in CELLS:
		if s.board[i] and s.board[i].hero==id: cells.append(i)
	if cells.is_empty(): return 0.0
	var group=_affected(cells)
	var old=_original(group)
	var before=dividend() if id=="queen" else 0
	s.upgrades[id]+=1
	var value=_projected(group)
	var after=dividend() if id=="queen" else 0
	s.upgrades[id]-=1
	return value-old+(_dividend_value(after-before,_gold_value()) if after>before else 0.)

func _best_merge(gold: float):
	var best=null
	var cells=[]
	for i in CELLS:
		if s.board[i]: cells.append(i)
	var scale=maxf(1e-9,_memory.scale)
	for i in cells:
		for j in cells:
			var a=s.board[i]
			var b=s.board[j]
			if i==j or not can_merge(a,b): continue
			var id=merged_hero(a,b)
			var rank_no=b.rank+1
			var d=_delta(_candidate(id,rank_no,b.priority),j,i)
			var v=d+12*maxf(1,_memory.dps)*.06/scale
			if id=="queen":
				var before=dividend()
				s.board[i]=null
				s.board[j]=_candidate(id,rank_no,b.priority)
				v+=_dividend_value(dividend()-before,gold)
				s.board[i]=a
				s.board[j]=b
			if H[id].trait.type=="sacrifice": v+=F.DOOM_REFUND*a.rank*gold/scale/maxf(1,_time_left())
			if a.get("cursed",false) or b.get("cursed",false): v+=absf(d)+1
			if not best or v>best.v: best={"from":i,"to":j,"v":v}
	if best and (best.v>0 or _empty_cells().size()<=2): return best
	return null

func _spend():
	var reserve=0
	if "doom" in s.deck and best_unit("doom") and s.gauge>=H.doom.skill.cost-20:
		if s.enemies.any(func(e):return e.boss!=null) or s.queue.any(func(q):return q.kind=="boss"): reserve=85
	var budget=s.gold-reserve
	var free=_empty_cells().size()
	var options=[]
	if free:
		var cost=summon_cost()
		options.append({"id":"","cost":cost,"rate":_summon_value()*(.6 if free<=2 else 1.0)/maxi(1,cost)})
	for id in s.deck:
		var cost=upgrade_cost(id)
		var v=_training_value(id)
		if v>0: options.append({"id":id,"cost":cost,"rate":v/maxi(1,cost)})
	if not options: return
	var best=options[0]
	var alt=null
	for op in options:
		if op.rate>best.rate: best=op
		if op.cost<=budget and (not alt or op.rate>alt.rate): alt=op
	if best.cost>budget:
		if budget>=best.cost*.6 or not alt or alt.rate<best.rate*.75: return
		best=alt
	if best.id: upgrade(best.id)
	else: summon()

func _pick_blessing() -> String:
	if "oath" in s.reward: return "oath"
	var gold=_gold_value()
	var dps=maxf(1,_memory.dps)
	var next_boss=(s.wave+1)%3==0
	var score={"arrival":_summon_value()*2.35*_memory.scale*_time_left(),
		"surge":dps*.25*50*(1.6 if next_boss else 1.0),"training":30*gold*maxi(0,6-s.wave)/3.0,
		"purse":35*gold,"mend":dps*(3*(1+(14-s.health)/4.0) if s.health<14 else .4)*3+dps*20*.06}
	var best=s.reward[0]
	for k in s.reward:
		if score.get(k,0)>score.get(best,0): best=k
	return best

func _update_memory():
	var m=_memory
	var value=_original(range(CELLS))
	if s.phase=="combat" and s.enemies.any(func(e):return e.hp>0) and s.time>m.lastTime+.2:
		var rate=(s.stats.damage-m.lastDamage)/(s.time-m.lastTime)
		m.dps=m.dps*.85+rate*.15 if m.dps else rate
	m.lastDamage=s.stats.damage
	m.lastTime=s.time
	if value>0 and m.dps>0 and s.time>8:
		m.scale=m.scale*.9+(m.dps/value)*.1 if m.scale else m.dps/value
	if not m.scale: m.scale=.6
	m.dps=maxf(m.dps,value*m.scale*.7)

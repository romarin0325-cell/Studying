class_name GardenBoard
extends "res://combat/waves.gd"
## A battle is an isolated state machine. Geometry here uses doubles (including
## projectile distances). Only the scene renderer converts to display vectors.

const CELLS := 25
const FREE_ORDER := [17,12,16,18,11,13,7,6,8,21,23,2,10,14,20,24,1,3,5,9,15,19,0,4,22]
const PRIORITIES := ["first","boss","strong","last"]
const TEMPLE_BUFFS := ["haste","awaken","march","festive","radiance","harmony","echo","lemonade"]
const RULE_EPS := 1e-9
const CLOCK_BUFFS := ["haste","awaken","march","festive","radiance","harmony","echo","trauma"]
const PATH_LENGTH := 2220.0
const PATH := [[76,142],[644,142],[644,684],[76,684],[76,142]]
const ADJ := [[1,5],[0,2,6],[1,3,7],[2,4,8],[3,9],
	[6,0,10],[5,7,1,11],[6,8,2,12],[7,9,3,13],[8,4,14],
	[11,5,15],[10,12,6,16],[11,13,7,17],[12,14,8,18],[13,9,19],
	[16,10,20],[15,17,11,21],[16,18,12,22],[17,19,13,23],[18,14,24],
	[21,15],[20,22,16],[21,23,17],[22,24,18],[23,19]]

var s: Dictionary = {}
var RV: Dictionary = F.RELIC_VALUES
var _interval := 0.0

func start(params: Dictionary = {}) -> Dictionary:
	var ids = params.get("deck",C.DEFAULT_DECK)
	var deck = ids.duplicate() if valid_ids(ids,H,TEAM,true) else C.DEFAULT_DECK.duplicate()
	var artifacts = params.get("artifacts",[])
	var arts = artifacts.duplicate() if valid_ids(artifacts,R,3) else []
	var levels = {}
	var upgrades = {}
	for id in arts:
		var lv = params.get("relicLevels",{}).get(id,0)
		if is_natural(lv,999) and lv > 0:
			levels[id] = lv
	for id in deck:
		upgrades[id] = 0
	var key = int(params.get("seed",xp_millis())) & UINT
	var mode = params.get("mode","main")
	var tier = params.get("tier","easy")
	var limit = C.MAIN_STAGES if mode=="main" else C.PREVIOUS_MAIN_STAGES
	var oaths = params.get("oaths",[]).duplicate()
	var board = []
	board.resize(CELLS)
	s = {
		"version":C.VERSION,"checkpointRevision":F.CHECKPOINT_REVISION,
		"seed":key,"rng":maxi(1,key),"deck":deck,"chapter":clampi(params.get("chapter",0),0,limit-1),
		"phase":"combat","wave":1,"time":0.0,"waveTime":0.0,"board":board,"enemies":[],"shots":[],
		"finishers":[],"volleys":[],"zones":[],"events":[],"critRevision":2,
		"crit":clean_crit(params.get("crit",{"chance":.05,"damage":1.5})),
		"critRng":maxi(1,key^0x9e3779b9),"bombs":[],"sunlight":0,"jokerColor":"red","jokerSeen":1,
		"gold":70+maxi(0,params.get("startGold",0)),"gauge":90,"gaugeMax":maxi(F.GAUGE_MAX,params.get("gaugeMax",0)),
		"health":20,"summons":0,"paidSummons":0,"freeSummons":3,"nextId":1,"bag":[],
		"artifacts":arts,"upgrades":upgrades,"meta":params.get("meta",{}).duplicate(true),
		"relicAttack":params.get("relicAttack",0),"relicLevels":levels,"mode":mode,"boon":params.get("boon",0),
		"tier":tier if tier in C.TIERS else "easy","met":clampi(params.get("met",9),1,C.BOSS_ORDER.size()),
		"buffs":{},"buffTotals":{},"buffScale":{},"buffSpotlight":{},"goldCharge":null,
		"queue":[],"spawnIn":0,"breakTime":0,"reward":null,"endless":false,"telegraph":null,
		"settlement":null,"trainingDiscount":0,"globalAttack":0,"surgeWave":0,"phoenixUsed":false,
		"reserves":[],"blessings":[],"waveTotal":0,"timeRulerUid":null,"edictWave":0,"phoenixUses":0,
		"sandStore":0,"amuletUsed":0,"toffeeBlooms":0,"appleBase":0,
		"stats":{"kills":0,"merges":0,"summons":0,"skills":0,"damage":0,"income":{},"byHero":{},"leaks":0},
		"tutorial":0,"won":false,"oaths":oaths,"oathMods":oath_mods(oaths,params.get("oathRules",E.OATH_RULES)),
		"side":params.get("side"),"lineup":params.get("lineup"),"moveCooldown":0,"castWave":[],
		"rule":params.get("rule","") if mode=="main" and params.get("legacyMainStage")==null else "","moonlit":[],"curve":2
	}
	if params.get("legacyMainStage")!=null: s.legacyMainStage = params.legacyMainStage
	var opening = shuffle_copy(s,deck)
	for i in 3:
		place(opening[i],1,[7,16,18][i])
	begin_wave(1)
	if has_relic("dream_crystal"):
		add_gauge(roundi(RV.dream_crystal.starlight*relic_scale("dream_crystal")))
	if s.oathMods.has("gold"):
		s.gold = roundi(s.gold*s.oathMods.gold)
	s.health = max_health()
	return s

func begin_wave(number: int):
	s.phase = "combat"
	s.wave = number
	s.waveTime = 0.0
	s.spawnIn = .65 if number == 1 else .4
	s.settlement = null
	s.telegraph = null
	s.zones.clear()
	s.castWave.clear()
	s.toffeeBlooms = 0
	var plan = wave_plan(number,s.chapter,s.mode,s.tier,s.get("legacyMainStage"),s.get("curve",2))
	s.queue = plan.sequence
	_interval = plan.interval
	s.waveTotal = s.queue.size()
	if s.queue.any(func(e): return e.kind=="boss"):
		event("bossApproach",{"wave":number})
	event("wave",{"wave":number})
	if s.rule: _open_rule(number)

func _open_rule(number: int):
	var r = trail_rules[s.rule]
	match s.rule:
		"empire":
			var before=s.gauge
			add_gauge(r.starlight)
			event("ruleStarlight",{"rule":s.rule,"amount":s.gauge-before,"requested":r.starlight,"text":"마도제국 · 별빛 회복"})
		"shower":
			var before=s.gauge
			add_gauge(r.starlight)
			event("ruleShower",{"amount":roundi(s.gauge-before)})
		"moonlit":
			s.moonlit = _moonlit_cells(number,r.cells)
			event("ruleMoonlit",{"cells":s.moonlit})

# Chapter time uses waveTime, not wall time, RNG, or the boss telegraph. It can
# be rebuilt from a checkpoint without replaying an opening grant or warning.
func chapter_ult_factor(key: String) -> float:
	return float(trail_rules.temple.buffMultiplier) if s.get("rule","")=="temple" and key in TEMPLE_BUFFS else 1.0

func rule_status(at = -1.0) -> Dictionary:
	var id: String=s.get("rule","")
	var r: Dictionary=trail_rules.get(id,{})
	var out={"id":id,"name":r.get("name",""),"phase":"passive","cells":r.cells.duplicate() if r.get("cells") is Array else [],
		"remaining":0.0,"total":0.0,"warning":false,"active":false,"stun":float(r.get("stun",0))}
	if id not in ["ruins","canyon"]: return out
	if s.phase!="combat":
		out.phase="inactive"
		return out
	var t: float=s.waveTime if at<0 else at
	var cycle=maxi(0,floori((t-r.first+RULE_EPS)/r.every))
	var starts: float=r.first+cycle*r.every
	var elapsed=t-starts
	if id=="ruins" and elapsed>=-RULE_EPS and elapsed<r.active-RULE_EPS:
		out.merge({"phase":"active","active":true,"cells":range(CELLS),"remaining":maxf(0,r.active-elapsed),"total":float(r.active)},true)
		return out
	if elapsed>=-RULE_EPS: starts+=r.every
	var remaining=maxf(0,starts-t)
	var warning=remaining<=r.warning+RULE_EPS
	out.merge({"phase":"warning" if warning else "idle","warning":warning,"remaining":remaining,
		"total":float(r.warning if warning else r.every)},true)
	if id=="ruins": out.cells=range(CELLS)
	return out

# This is advisory only: a deliberate manual cast still resolves. Automated
# casting and the UI reservation queue may wait without consuming the gauge.
func rule_cast_warning(id: String) -> String:
	if s.get("rule","")!="ruins" or not rule_status().active: return ""
	if H.has(id) and H[id].skill.type=="lemonade": return ""
	# A newly summoned ally does not inherit existing units' timed wards. The
	# random summon is not rolled just to preview it: warn conservatively.
	if H.has(id) and H[id].skill.type=="gift" and free_cell()>=0:
		return "유적 각성 · 새로 소환되는 동료가 기절할 수 있습니다."
	for i in CELLS:
		if s.board[i] and not immune(i): return "유적 각성 · 사용 후 아군 전체 %s초 기절"%str(trail_rules.ruins.stun)
	return ""

func _rule_stun(cells: Array, seconds: float) -> Dictionary:
	# Snapshot protection before disabling anyone; a guardian's position must
	# never make immunity depend on the order in which the cells are visited.
	var victims=[]
	var guarded=[]
	for i in cells:
		if not s.board[i]: continue
		if immune(i): guarded.append(i)
		else: victims.append(i)
	for i in victims: s.board[i].disabled=maxf(s.board[i].disabled,seconds)
	for i in guarded: event("ward",plus(cell_point(i),{"hero":ward_hero(i)}))
	return {"cells":cells.duplicate(),"victims":victims,"guarded":guarded,"stun":seconds}

func _rule_after_cast(id: String):
	if s.get("rule","")!="ruins" or not rule_status().active: return
	var data=_rule_stun(range(CELLS),trail_rules.ruins.stun)
	event("ruleBacklash",plus(data,{"rule":"ruins","hero":id,"text":"유적 각성 · 필살기 반동"}))

func _tick_chapter_rule(previous: float):
	var id: String=s.get("rule","")
	if id not in ["ruins","canyon"]: return
	var r: Dictionary=trail_rules[id]
	var now=rule_status()
	var before=rule_status(previous)
	if now.phase!=before.phase:
		if now.warning:
			event("ruleWarning",plus(now,{"rule":id,"text":"유적 각성 예고" if id=="ruins" else "중앙 십자 낙뢰 예고"}))
		elif now.active:
			event("ruleAwaken",plus(now,{"rule":id,"text":"유적 각성 · 필살기 주의"}))
		elif before.active:
			event("ruleSleep",plus(now,{"rule":id,"text":"유적 휴면 · 필살기 사용 가능"}))
	if id=="canyon":
		var previous_strikes=maxi(0,floori((previous-r.first+RULE_EPS)/r.every)+1)
		var strikes=maxi(0,floori((s.waveTime-r.first+RULE_EPS)/r.every)+1)
		if strikes>previous_strikes:
			var data=_rule_stun(r.cells,r.stun)
			event("ruleThunder",plus(data,{"rule":id,"text":"중앙 십자 낙뢰"}))

# 행과 열이 겹치지 않는 칸을 고른다. 전투 난수열은 쓰지 않는다.
func _moonlit_cells(number: int,count: int) -> Array:
	var stream = {"rng":maxi(1,(int(s.seed)^(number*0x9e3779b1))&UINT)}
	for i in 3: roll(stream)
	var cols = shuffle_copy(stream,[0,1,2,3,4])
	var rows = shuffle_copy(stream,[0,1,2,3,4])
	var cells = []
	for i in count: cells.append(rows[i]*5+cols[i])
	cells.sort()
	return cells

# 새벽안개: 안개 속에서는 덜 아프고, 막 빠져나온 구간에서는 더 아프다.
func mist_factor(progress: float) -> float:
	var r = trail_rules.mist
	if progress<r.until: return 1.0-r.guard
	return 1.0+r.open if progress<r.clear else 1.0

# 해돋이 행렬: 절반까지 촘촘하게 나온 뒤 한 번 길게 쉰다. 마지막 적이 나오는 때는 원래와 같다.
func march_gap() -> float:
	var short: float = _interval*trail_rules.march.pace
	var n: int = s.waveTotal
	if n-s.queue.size()!=ceili(n/2.0) or not s.queue: return short
	# 전투는 0.05초씩 진행되므로 간격도 걸음 수로 센다. 그래야 마지막 적이 나오는 때가 어긋나지 않는다.
	return (_steps(_interval)*(n-1)-_steps(short)*(n-2)-.5)*.05

func _steps(gap: float) -> int:
	var n := 0
	while gap>0:
		gap-=.05
		n+=1
	return n

func spawn_enemy(ticket: Dictionary) -> Dictionary:
	var enemy = make_enemy(s,ticket)
	s.enemies.append(enemy)
	if enemy.boss:
		event("boss",{"id":enemy.boss,"name":C.BOSSES[enemy.boss].name})
		if has_relic("royal_seal"):
			add_gauge(RV.royal_seal.starlight*relic_scale("royal_seal"))
	return enemy

func event(kind: String, data: Dictionary = {}):
	var notification = {"type":kind,"time":s.time}
	notification.merge(data,true)
	s.events.append(notification)
	if s.events.size() > 200:
		s.events.pop_front()

func drain() -> Array:
	var out = s.events
	s.events = []
	return out

static func failure(reason: String = "") -> Dictionary:
	return {"ok":false,"reason":reason}

static func cell_point(i: int) -> Dictionary:
	return {"x":180+(i%5)*90,"y":257+(i/5)*90}

static func cell_at(x: float,y: float) -> int:
	var c = floori((x-135)/90.0)
	var r = floori((y-212)/90.0)
	return r*5+c if c>=0 and c<5 and r>=0 and r<5 else -1

static func path_point(distance: float) -> Dictionary:
	var d = clampf(distance,0,PATH_LENGTH)
	if d<=568: return {"x":76.0+d,"y":142.0,"angle":0.0}
	if d<=1110: return {"x":644.0,"y":142.0+(d-568.0),"angle":PI*.5}
	if d<=1678: return {"x":644.0-(d-1110.0),"y":684.0,"angle":PI}
	return {"x":76.0,"y":684.0-(d-1678.0),"angle":-PI*.5}

static func dist(a: Dictionary,b: Dictionary) -> float:
	var x = a.x-b.x
	var y = a.y-b.y
	return sqrt(x*x+y*y)

static func angle_to(a: Dictionary,b: Dictionary) -> float:
	return atan2(b.y-a.y,b.x-a.x)

static func attack_direction(a: Dictionary,b: Dictionary) -> String:
	var dx = b.x-a.x
	var dy = b.y-a.y
	if abs(dx)>abs(dy):
		return "right" if dx>0 else "left"
	return "down" if dy>0 else "up"

static func geometry_contains(g: Dictionary, p: Dictionary) -> bool:
	var dx = p.x-g.from.x
	var dy = p.y-g.from.y
	var d = sqrt(dx*dx+dy*dy)
	var forward = dx*cos(g.angle)+dy*sin(g.angle)
	var side = -dx*sin(g.angle)+dy*cos(g.angle)
	match g.kind:
		"cross": return d<=g.range and minf(absf(dx),absf(dy))<=g.radius*.5
		"beam": return forward>=0 and forward<=g.range and absf(side)<=g.radius*.5
		"cleave": return d<=g.range and forward>=0 and absf(side)<=forward and absf(d-dist(g.to,g.from))<=g.radius*.5
		"pulse": return d<=g.range
	return dist(p,g.to)<=g.radius

static func attack_geometry(h: Dictionary, a: Dictionary,b: Dictionary) -> Dictionary:
	return {"kind":h.shape,"from":a,"to":b,"range":h.range,"radius":h.radius,"angle":angle_to(a,b)}

func choose_target(u: Dictionary, random_target = true, origin := -1):
	var at = cell_point(s.board.find(u) if origin<0 else origin)
	var h = unit_hero(u)
	var pick = null
	var pool = []
	for e in s.enemies:
		if e.hp<=0: continue
		if u.hero=="flame_sage": return e
		var pt = path_point(e.progress)
		if dist(pt,at)>h.range: continue
		if h.shape=="cross" and not geometry_contains(attack_geometry(h,at,pt),pt): continue
		if u.hero=="avalanche_maid":
			if not random_target: return e
			pool.append(e)
			continue
		if pick!=null:
			if u.priority=="boss":
				if pick.boss and not e.boss: continue
				if e.boss and not pick.boss:
					pick = e
					continue
			match u.priority:
				"strong":
					if pick.hp>e.hp: continue
				"last":
					if pick.progress<e.progress: continue
				_:
					if pick.progress>e.progress: continue
		pick = e
	return rand_item(s,pool) if pool.size() else pick

func find_enemy(uid):
	for e in s.enemies:
		if e.uid==uid: return e
	return null

func find_unit(uid):
	for u in s.board:
		if u and u.uid==uid: return u
	return null

func area_targets(radius: float) -> Dictionary:
	var centre = null
	var targets = []
	var live = s.enemies.filter(func(e):return e.hp>0)
	var points = live.map(func(e):return path_point(e.progress))
	for i in live.size():
		var near = []
		for j in live.size():
			if dist(points[i],points[j])<=radius: near.append(live[j])
		if near.size()>targets.size() or (near.size()==targets.size() and (not centre or live[i].progress>centre.progress)):
			centre = live[i]
			targets = near
	return {"centre":centre,"targets":targets}

func highest_hp():
	var target = null
	for e in s.enemies:
		if e.hp>0 and (target==null or e.hp>target.hp or (e.hp==target.hp and e.uid<target.uid)): target=e
	return target

static func clean_crit(c):
	if not c is Dictionary or not is_number(c.get("chance")) or not is_number(c.get("damage")) or c.chance<=0:
		return null
	return {"chance":clampf(c.chance,0,1),"damage":clampf(c.damage,1,10)}

func crit_roll(chance: float) -> bool:
	s.critRng = maxi(1,next_uint(s.critRng))
	return s.critRng/4294967296.0 < chance

func has_relic(id: String) -> bool:
	return id in s.artifacts

func relic_scale(id: String) -> float:
	return 1.0+G.RELIC_LEVEL_STEP*(s.relicLevels.get(id,1)-1)

func summon_cost() -> int:
	return 0 if s.freeSummons>0 else maxi(8,10+s.paidSummons*2-(RV.sprout.discount if has_relic("sprout") else 0))

func upgrade_cost(id: String) -> int:
	return ceili((28+s.upgrades.get(id,0)*24)*(1.0-s.trainingDiscount))

func train_cap() -> int:
	return s.oathMods.get("trainCap",5)

func max_health() -> int:
	return F.MONTHLY_HEALTH if s.mode=="monthly" else s.oathMods.get("core",20)

func crisis() -> bool:
	return s.health<max_health()*.5

func add_gauge(value: float):
	s.gauge = clampf(s.gauge+value,0,s.gaugeMax)

func give_gold(value, source: String):
	s.gold += value
	var income = s.stats.income
	income[source] = income.get(source,0)+value

func special(id: String) -> float:
	return s.meta.get(id,{}).get("special",1)

func training(id: String) -> int:
	return s.upgrades.get(id,0)

func buff(key: String) -> float:
	return s.buffs.get(key,0)

func buff_scale(key: String) -> float:
	return s.buffScale.get(key,1)*chapter_ult_factor(key)

func duration(seconds: float, key = "") -> float:
	if key in CLOCK_BUFFS and has_relic("broken_clock"):
		return seconds*(1.0+RV.broken_clock.duration*relic_scale("broken_clock"))
	return seconds

func rank_cap() -> int:
	return mini(C.MAX_RANK,s.oathMods.get("rankCap",C.MAX_RANK))

func closed(i: int) -> bool:
	return s.oathMods.has("closed") and i in s.oathMods.closed

func move_wait() -> float:
	return maxf(0,s.moveCooldown) if s.phase=="combat" and s.oathMods.has("moveCooldown") else 0.0

func charging(u) -> bool:
	return u!=null and s.phase=="combat" and s.goldCharge!=null and s.goldCharge.wave==s.wave and s.goldCharge.source==u.uid

func gold_opening() -> bool:
	return s.phase=="combat" and s.waveTime<F.GOLD_DRAGON.opening-1e-9

## Passing an alternative layout lets the drag preview query the same
## adjacency and ward rules without temporarily changing the battle.
func invincible(i: int, layout=null) -> bool:
	var formation=s.board if layout==null else layout
	var u = formation[i]
	if not u: return false
	if charging(u) or u.hero=="cure_master" or u.get("invincible",0)>0: return true
	for n in ADJ[i]:
		var other = formation[n]
		if other and other.hero=="cure_master" and not other.get("cursed",false) and other.disabled<=0: return true
	return false

func immune(i: int, layout=null) -> bool:
	var u=s.board[i] if layout==null else layout[i]
	return u!=null and (u.hero=="antropy" or invincible(i,layout))

func ward_hero(i: int) -> String:
	return "gold_dragon" if charging(s.board[i]) else ("cure_master" if invincible(i) else "antropy")

func stun_unit(i: int, seconds: float):
	if s.board[i] and not immune(i):
		s.board[i].disabled = maxf(s.board[i].disabled,seconds)

static func targeting_locked(id: String) -> bool:
	return id in ["avalanche_maid","flame_sage"]

static func miracle_form(u):
	return u.get("form","miracle_larva") if u and u.hero=="miracle_larva" else null

func unit_form(u):
	if u.hero=="time_magician" and buff("trauma")>0: return "trauma"
	return miracle_form(u)

static func unit_hero(u: Dictionary) -> Dictionary:
	if u.hero=="miracle_larva":
		return plus(H[u.hero],F.MIRACLE_FORMS[miracle_form(u)])
	return H[u.hero]

func pending_miracles() -> Array:
	return s.board.filter(func(u):return miracle_form(u) in ["miracle_larva","miracle_cocoon"] and not u.get("cursed",false))

func best_unit(id: String):
	var best = null
	for u in s.board:
		if not u or u.hero!=id: continue
		if id=="gold_dragon" and charging(u): return u
		if id not in ["gold_dragon","time_ruler"] and u.get("cursed",false): continue
		if not best or u.rank>best.rank:
			best = u
		elif u.rank==best.rank:
			if id=="cinderella" and u.uid<best.uid: best=u
			if id=="time_ruler" and (u.uid==s.timeRulerUid or (best.uid!=s.timeRulerUid and u.uid<best.uid)): best=u
	if id=="time_ruler":
		s.timeRulerUid = best.uid if best else null
	return best

func sync_time_ruler():
	best_unit("time_ruler")

func free_cell() -> int:
	for i in FREE_ORDER:
		if not s.board[i] and not closed(i): return i
	return -1

func make_unit(id: String, rank_no = 1) -> Dictionary:
	var h = H[id]
	var u = {"uid":s.nextId,"hero":id,"rank":rank_no,"cooldown":.25,"windup":0,
		"target":null,"attacks":0,"pose":0,"born":s.time,"birthWave":s.wave+int(s.phase in ["reward","intermission"]),
		"harvest":12,"disabled":0,"invincible":0,"facing":"down","aim":PI/2.0,"idleFor":0,
		"priority":"random" if targeting_locked(id) else ("boss" if h.get("bossDamage") or h.get("bossPriority") else "first")}
	s.nextId += 1
	if id=="miracle_larva": u.form = id
	return u

func place(id: String, rank_no = 1, index = -1) -> int:
	var rank_value = mini(rank_no,rank_cap())
	var slot = index if index>=0 and index<CELLS and not s.board[index] and not closed(index) else free_cell()
	if slot<0: return -1
	s.board[slot] = make_unit(id,rank_value)
	sync_time_ruler()
	event("summon",{"index":slot,"hero":id,"rank":rank_value})
	return slot

func summon(preferred = -1) -> Dictionary:
	if not s.phase in ["combat","intermission"]: return failure("전투 중에만 소환할 수 있습니다.")
	if free_cell()<0: return failure("전장이 가득 찼습니다.")
	var cost = summon_cost()
	if s.gold<cost: return failure("골드가 부족합니다. (%d 필요)"%cost)
	s.gold -= cost
	if s.freeSummons>0: s.freeSummons -= 1
	else: s.paidSummons += 1
	s.summons += 1
	s.stats.summons += 1
	var ribbon = has_relic("gift_ribbon") and roll(s)<minf(1,RV.gift_ribbon.chance*relic_scale("gift_ribbon"))
	var rank_no = mini(2 if ribbon else 1,rank_cap())
	var id = rand_item(s,s.deck)
	var index = place(id,rank_no,preferred)
	if ribbon and index>=0:
		event("ribbon",plus(cell_point(index),{"index":index}))
	s.tutorial = maxi(s.tutorial,1)
	return {"ok":true,"index":index,"hero":id,"rank":rank_no}

func can_merge(a,b) -> bool:
	return a!=null and b!=null and a.uid!=b.uid and a.rank==b.rank and a.rank<rank_cap() and (a.hero==b.hero or a.hero=="rumi" or b.hero=="rumi") and not charging(a) and not charging(b)

static func merged_hero(a,b) -> String:
	return a.hero if b.hero=="rumi" else b.hero

# A read-only plan can be shown while a finger or keyboard cursor is held.
# The command always asks again at release. New IDs, refunds, triggers,
# cooldowns and random effects belong only to the committed move.
func move_plan(a,to: int) -> Dictionary:
	if not a or to<0 or to>=CELLS or s.phase not in ["combat","intermission"]:
		return {"kind":"away"}
	var b=s.board[to]
	if b and a.uid==b.uid:return {"kind":"hold"}
	if charging(a) or charging(b):return {"kind":"charge"}
	if closed(to):return {"kind":"closed"}
	if can_merge(a,b):
		var id=merged_hero(a,b)
		var refund=F.DOOM_REFUND*a.rank if H[id].trait.type=="sacrifice" else 0
		var priority="random" if targeting_locked(id) else (a if b.hero=="rumi" else b).priority
		var unit={"hero":id,"rank":b.rank+1,"priority":priority,"aim":PI/2.0,"disabled":0.,"uid":s.nextId}
		if id=="miracle_larva":unit.form="miracle_cocoon"
		return {"kind":"merge","unit":unit,"refund":refund}
	var wait=move_wait()
	if wait>0.:return {"kind":"wait","wait":wait}
	return {"kind":"swap" if b else "move","unit":a}

func upgrade(id: String) -> Dictionary:
	if not id in s.deck or not s.phase in ["combat","intermission"]: return failure()
	if training(id)>=train_cap() and train_cap()<5:
		return failure("이번 전투에서는 훈련할 수 없습니다." if train_cap()==0 else "동료마다 훈련은 %d회까지입니다."%train_cap())
	if training(id)>=5: return failure("훈련을 모두 마쳤습니다.")
	var cost = upgrade_cost(id)
	if s.gold<cost: return failure("골드가 부족합니다. (%d 필요)"%cost)
	s.gold -= cost
	s.upgrades[id] += 1
	event("upgrade",{"hero":id,"level":s.upgrades[id]})
	return {"ok":true}

func cycle_target(index: int):
	if index<0 or index>=CELLS: return
	var u = s.board[index]
	if u and not targeting_locked(u.hero):
		u.priority = PRIORITIES[(PRIORITIES.find(u.priority)+1)%4]

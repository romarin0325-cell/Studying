class_name GardenUltimates
extends "res://combat/strikes.gd"
## A cast pays once and emits one semantic skill event. Delayed strikes stay in
## the serializable state. All presentation targets come from resolved hits.

const SUPPORT := ["echo","haste","awaken","march","gift","trauma","harmony","lemonade","miracle_eclose"]
const LOCKED := ["royal","starfall","mirror"]

func detective_exposure(u: Dictionary) -> float:
	return minf(F.DAMAGE_TAKEN_CAP,(.35+training("great_detective")*.02)*special("great_detective")*rank_control(u.rank))

func mirror_ratio(u: Dictionary) -> float:
	return minf(1,.5*rank_support(u.rank)*special("aurora"))

func ally_points(id="") -> Array:
	var points=[]
	for i in CELLS:
		var a=s.board[i]
		if a and (id=="" or a.hero==id): points.append(plus(cell_point(i),{"uid":a.uid}))
	return points

func wave_income() -> int:
	return 56+s.wave

func cast_problem(id: String):
	if s.phase!="combat" or not s.enemies.any(func(e):return e.hp>0):
		return failure("적이 나타나면 사용할 수 있습니다.")
	if not id in s.deck or not best_unit(id): return failure("전장에 이 동료가 있어야 합니다.")
	var h=H[id]
	var lock=cast_lock(id)
	if lock:
		var reason=lock.get("reason","")
		if not reason:
			reason="꿈의 형태가 아직 이어지고 있습니다." if lock.kind=="dream" else "%s 지속 중 · %d초 남음"%[h.skill.name,ceili(lock.remaining)]
		return {"ok":false,"reason":reason,"kind":lock.kind}
	if h.skill.type=="applebomb" and s.bombs.size()>=F.APPLEBOMB.max: return failure("폭탄이 가득 찼습니다.")
	if s.gold<h.skill.get("goldCost",0): return failure("골드가 부족합니다. (%d 필요)"%h.skill.goldCost)
	var cost=skill_cost(id)
	if s.gauge<cost: return failure("별빛이 부족합니다. (%d 필요)"%cost)
	return null

func cast(id: String) -> Dictionary:
	var issue=cast_problem(id)
	if issue: return issue
	var u=best_unit(id)
	var type=H[id].skill.type
	var gold_cost=H[id].skill.get("goldCost",0)
	var title=skill_name(id)
	var key=F.ACTIVE_SKILLS.get(id,"")
	var dream=rumi_dream(u)
	if s.oathMods.get("oncePerWave",false) and not id in s.castWave: s.castWave.append(id)
	var target_uid=null
	if not dream and key in F.ULT_BUFF and has_relic("spotlight"):
		var top=spotlight_target()
		if top: target_uid=top.uid
	refresh_apples()
	var spent=s.gauge if type=="starfall" else skill_cost(id)
	s.gold-=gold_cost
	s.gauge-=spent
	if has_relic("lantern"): add_gauge(spent*RV.lantern.refund*relic_scale("lantern"))
	if s.sandStore>0:
		add_gauge(s.sandStore)
		s.sandStore=0
	s.stats.skills+=1
	s.tutorial=maxi(s.tutorial,3)
	_echo_record={} if has_relic("twin") else null
	_fresh_embers.clear()
	var base=combat_stats(u).damage
	var targets=s.enemies.filter(func(e):return e.hp>0)
	var control=special(id)
	var scale=rank_control(u.rank)
	_cast_crit=unit_crit(u)
	var cast_start=s.nextId
	var source=source_key("skill",id,s.nextId)
	s.nextId+=1
	var before={}
	for e in targets:
		sync_status(e)
		sync_slows(e)
		before[e.uid]=path_point(e.progress)
	var visual=targets
	var look={}
	var marks={}
	var strike=func(factor):
		for e in targets: damage(e,base*factor,id)
	match "dream" if dream else type:
		"ultimate_breath":
			u.windup=0
			u.target=null
			u.pose=0
			s.goldCharge={"source":u.uid,"wave":s.wave,"started":s.time,"ends":s.time+F.GOLD_DRAGON.charge}
			visual=[]
		"miracle_eclose":
			var points=[]
			for ally in pending_miracles():
				var index=s.board.find(ally)
				ally.form="miracle_wing" if roll(s)<.5 else "abyss_wing"
				points.append(plus(cell_point(index),{"index":index,"uid":ally.uid,"form":ally.form}))
			visual=[]
			event("eclose",{"points":points})
		"deathhand":
			var cluster=area_targets(F.DEATHHAND.radius)
			var receipts=[]
			visual=cluster.targets
			for t in visual:
				receipts.append({"uid":t.uid,"count":debuff_types(t).size(),"factor":deathhand_factor(t)})
			for i in visual.size(): damage(visual[i],base*receipts[i].factor,id)
			if cluster.centre:
				event("deathhandBlast",plus(path_point(cluster.centre.progress),{"radius":F.DEATHHAND.radius,"targets":receipts}))
		"dream":
			for i in F.RUMI_DREAM.phases.size():
				var p=F.RUMI_DREAM.phases[i]
				var volley={"uid":s.nextId,"source":u.uid,"hero":id,"kind":"dream","phase":i,"rank":u.rank,
					"damage":base*p.factor,"life":p.at,"total":p.at}
				if i==F.RUMI_DREAM.phases.size()-1: volley.echo={}
				s.volleys.append(volley)
				s.nextId+=1
		"echo","haste","awaken","march","harmony":
			s.buffs[type]=duration(F.ULT_BUFF[type].seconds*control,type)
		"glassfall":
			strike.call(F.CINDERELLA.ult)
			s.buffs.midnight=duration(10*control)
			u.clock=0
		"gift":
			var picked=rand_item(s,s.deck)
			look.gift=place(picked)
			if look.gift<0: s.reserves.append({"hero":picked,"rank":1})
			s.buffs.festive=duration(F.ULT_BUFF.festive.seconds*control,"festive")
		"goddess":
			strike.call(5)
			s.buffs.radiance=duration(F.ULT_BUFF.radiance.seconds*control,"radiance")
			look.freed=[]
			for i in CELLS:
				var ally=s.board[i]
				if ally:
					if ally.disabled>0 or ally.get("cursed",false):
						look.freed.append(plus(cell_point(i),{"uid":ally.uid}))
					ally.disabled=0
					ally.cursed=false
			look.allies=ally_points()
		"trauma":
			strike.call(4)
			s.buffs.trauma=duration(10*control,"trauma")
			look.struck=targets.map(func(e):return plus(path_point(e.progress),{"uid":e.uid}))
		"ice_court":
			var winter=winter_duration(u)
			strike.call(9)
			for e in targets:
				if e.hp>0:
					add_slow(e,source,F.WINTER_COURT.slow*scale,winter)
					add_status(e,"exposure",source,id,F.WINTER_EXPOSURE,winter)
			s.buffs.winter=winter
		"royal","starfall","mirror":
			var target=highest_hp()
			var total=5 if type=="mirror" else F.FINISHER_DELAY
			var factor=24 if type=="royal" else (12 if type=="mirror" else F.STARFALL_FACTOR*spent)
			visual=[target]
			var finisher={"uid":s.nextId,"source":u.uid,"hero":id,"kind":type,"target":target.uid,
				"origin":cell_point(s.board.find(u)),"to":path_point(target.progress),
				"damage":base*factor,"rank":u.rank,"life":total,"total":total}
			if type=="mirror":
				finisher.stored=0
				finisher.ratio=mirror_ratio(u)
			s.finishers.append(finisher)
			s.nextId+=1
			event("targetLock",plus(path_point(target.progress),{"hero":id,"uid":target.uid}))
			if type=="starfall": look.spent=spent
		"freeze":
			strike.call(3)
			for e in targets:
				add_control(e,"freeze",source,id,F.SNOW_RABBIT.freeze*control*scale)
				add_slow(e,source,F.SNOW_RABBIT.skillSlow*scale,F.SNOW_RABBIT.seconds)
		"avalanche":
			for e in targets:
				damage(e,base*(12 if e.controlTime>0 else 4),id)
				add_slow(e,source,.5,4)
		"dragon":
			var cluster=area_targets(180)
			visual=cluster.targets
			for e in visual:
				damage(e,base*14,id)
				add_status(e,"burn",source,id,base*F.BURN.skill,F.BURN.skillSeconds)
			if cluster.centre:
				look.blast=path_point(cluster.centre.progress)
				look.radius=180
		"inferno":
			strike.call(14 if crisis() else 7)
			for e in targets: add_status(e,"burn",source,id,base*F.BURN.skill,F.BURN.skillSeconds)
		"combust":
			for e in targets:
				damage(e,base*(10 if e.burnTime>0 else 4),id)
				add_status(e,"burn",source,id,base*F.BURN.skill,F.BURN.skillSeconds)
		"plague":
			for e in targets:
				if e.poison>=20:
					var remaining=0.0
					for info in select_poison(e.statusEffects):
						remaining+=info.stacks*info.effect.power*F.POISON_POWER_RATIO*maxf(0,info.effect.until-s.time)
					damage(e,.3*remaining*poison_amp(),id)
			for e in targets: add_poison(e,source,id,8,12,base)
			strike.call(3)
		"expose":
			strike.call(3)
			for e in targets: add_status(e,"exposure",source,id,detective_exposure(u),10)
		"quake":
			strike.call(F.QUAKE_FACTOR)
			for e in targets:
				var near=e.progress>=PATH_LENGTH*2/3
				push_back(e,(320 if near else 160)*control)
				add_control(e,"stun",source,id,(3 if near else 1.5)*control*scale)
		"nightmare":
			strike.call(4)
			for e in targets:
				push_back(e,220*control)
				add_status(e,"exposure",source,id,minf(F.DAMAGE_TAKEN_CAP,.25*control*scale),6)
				add_poison(e,source,id,4,12,base)
		"rewind":
			for e in targets:
				marks[e.uid]={"p0":e.progress}
				push_back(e,e.speed*6*control)
				add_control(e,"stun",source,id,2*control*scale)
			strike.call(3)
		"vortex","singularity":
			var front=0.0
			for e in targets: front=maxf(front,e.progress)
			var point=maxf(120,front-80)
			look.well=point
			for e in targets:
				marks[e.uid]={"p0":e.progress}
				var pull=minf(.9,.65*control)*(F.BOSS_PUSH_SCALE if e.boss else 1.0)
				e.progress=e.progress*(1-pull)+point*pull
				if type=="vortex": add_control(e,"stun",source,id,1.5*control*scale)
				add_slow(e,source,.6,4)
			if type=="vortex":
				strike.call(5)
			else:
				for e in targets:
					var held=e.divine
					e.statusEffects=e.statusEffects.filter(func(a):return a.type!="divine")
					sync_status(e)
					if held: marks[e.uid].harvest=held
					damage(e,base*F.WHALE.factor*(1+F.WHALE.perMark*held),id)
		"execute":
			var order=targets.duplicate()
			order.sort_custom(func(a,b):
				if (a.boss!=null)!=(b.boss!=null): return a.boss!=null
				return a.maxHp>b.maxHp if a.maxHp!=b.maxHp else a.uid<b.uid)
			visual=[]
			var strikes=5
			var extra=0
			for e in order:
				if strikes<=0: break
				strikes-=1
				visual.append(e)
				var execute=float(e.hp)/e.maxHp<=execute_threshold(special("luna"))
				if execute: marks[e.uid]={"execute":true}
				damage(e,base*(30 if execute else 16),id)
				if e.hp<=0 and extra<5:
					extra+=1
					strikes+=1
		"flurry":
			visual=targets.duplicate()
			visual.sort_custom(func(a,b):return a.progress>b.progress if a.progress!=b.progress else a.uid<b.uid)
			visual=visual.slice(0,night_rabbit_targets())
			for e in visual: damage(e,base*9,id)
		"thunder":
			strike.call(F.THUNDER_FACTOR)
			for e in targets: add_control(e,"stun",source,id,1.2*control*scale)
		"fortune":
			strike.call(fortune_factor(s.gold,training(id)))
			look.bonus=mini(5,maxi(0,int(s.gold))/40)
		"dividend":
			var edict=roundi(wave_income()*.5) if s.edictWave!=s.wave else 0
			strike.call(4)
			give_gold(F.QUEEN_TAX,"필살기")
			s.edictWave=s.wave
			look={"tax":F.QUEEN_TAX,"edict":edict}
		"bigshow":
			strike.call(F.UNDERDOG.factor)
			var victims=[]
			for i in CELLS:
				if s.board[i] and not immune(i): victims.append(i)
			for i in victims: stun_unit(i,F.UNDERDOG.stun)
		"solarflare":
			var n=mini(F.SUNFLOWER.max,s.sunlight)
			strike.call(F.SUNFLOWER.base+F.SUNFLOWER.per*n)
			s.sunlight=0
			look.sunlight=n
			event("sunSpend",{"sunlight":n,"points":ally_points("sunflower")})
		"roulette":
			var current=s.jokerColor
			if current=="chaos" or joker_ready():
				look.chaos=true
				strike.call(F.JOKER.chaosRoulette)
				s.jokerColor="chaos"
			else:
				strike.call(F.JOKER.roulette)
				var color=rand_item(s,F.JOKER.colors.filter(func(c):return c!=current))
				s.jokerSeen=s.jokerSeen|joker_bit(current)|joker_bit(color)
				s.jokerColor=color
			if s.jokerColor!=current:
				event("jokerColor",{"from":current,"color":s.jokerColor,"points":ally_points("joker")})
		"applebomb":
			var bomb={"uid":s.nextId,"progress":roll(s)*PATH_LENGTH,"damage":base*F.APPLEBOMB.factor,"source":u.uid,"rank":u.rank}
			s.nextId+=1
			s.bombs.append(bomb)
			event("bombSet",plus(path_point(bomb.progress),{"uid":bomb.uid,"progress":bomb.progress,"damage":bomb.damage}))
			stun_unit(s.board.find(u),F.APPLEBOMB.stun)
		"crush":
			visual=[]
			var radius=crush_radius()
			for i in F.CRUSH.hits:
				var life=F.CRUSH.first+i*F.CRUSH.gap
				var volley={"uid":s.nextId,"source":u.uid,"hero":id,"kind":"crush","phase":i,"rank":u.rank,
					"radius":radius,"damage":base*F.CRUSH.factor,"life":life,"total":life}
				if i==F.CRUSH.hits-1: volley.echo={}
				s.volleys.append(volley)
				s.nextId+=1
		"requiem":
			var points=[]
			for e in targets:
				if e.hp>0: points.append(plus(path_point(e.progress),{"uid":e.uid,"cleared":clear_debuffs(e)}))
			strike.call(F.REQUIEM.factor)
			event("requiem",{"points":points})
		"lemonade":
			var seconds=duration(F.LEMONADE.seconds*control)*chapter_ult_factor("lemonade")
			for a in s.board:
				if a:
					a.disabled=0
					a.cursed=false
					a.invincible=seconds
		"armageddon":
			var picked=reduction_target(u)
			if picked:
				if invincible(picked.i): event("ward",plus(cell_point(picked.i),{"hero":ward_hero(picked.i)}))
				else:
					s.board[picked.i]=null
					sync_time_ruler()
					s.stats.sacrificed=s.stats.get("sacrificed",0)+1
					event("reduce",plus(cell_point(picked.i),{"hero":picked.ally.hero,"by":"ash","index":picked.i}))
			var cluster=area_targets(F.ARMAGEDDON.radius)
			visual=cluster.targets
			for e in visual: damage(e,base*F.ARMAGEDDON.factor,id)
			if cluster.centre: event("armageddonBlast",plus(path_point(cluster.centre.progress),{"radius":F.ARMAGEDDON.radius}))
		"venomplague":
			strike.call(F.VENOM_PLAGUE.factor)
			for e in targets:
				if e.hp>0: add_poison(e,source,id,F.VENOM_PLAGUE.stacks,12,base)
			s.buffs.venom=duration(F.VENOM_PLAGUE.seconds*control)
		_:
			push_error("No resolver for "+type)
	if _echo_record!=null:
		var ratio=RV.twin.echo*relic_scale("twin")
		for uid in _echo_record:
			var t=find_enemy(uid)
			var dealt=_echo_record[uid]
			if not t or t.hp<=0 or dealt<=0: continue
			s.finishers.append({"uid":s.nextId,"source":u.uid,"hero":id,"kind":"echo","target":uid,
				"origin":cell_point(s.board.find(u)),"to":path_point(t.progress),"damage":dealt*ratio,
				"rank":u.rank,"life":1.5,"total":1.5})
			s.nextId+=1
		_echo_record=null
	for delayed in s.finishers+s.volleys+s.bombs:
		if delayed.uid>=cast_start: delayed.crit=_cast_crit
	var support=not dream and type in SUPPORT
	if key and not dream:
		s.buffTotals[key]=s.buffs[key]
		s.buffScale[key]=scale
		if key in F.ULT_BUFF:
			if target_uid!=null: s.buffSpotlight[key]=target_uid
			else: s.buffSpotlight.erase(key)
	var points=[]
	if support:
		points=ally_points("time_magician" if type=="trauma" else "")
	else:
		for t in visual:
			var pt=plus(path_point(t.progress),{"uid":t.uid,"from":before[t.uid]})
			pt.merge(marks.get(t.uid,{}))
			points.append(pt)
	_cast_crit=false
	event("skill",plus({"hero":id,"name":F.RUMI_DREAM.name if dream else title,"kind":"dream" if dream else type,
		"rank":u.rank,"goldCost":gold_cost,"origin":cell_point(s.board.find(u)),"support":support,
		"locked":type in LOCKED,"targets":points},look))
	_rule_after_cast(id)
	return {"ok":true}


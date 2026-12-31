class_name GardenSimulation
extends "res://combat/encounter.gd"
## Deterministic simulation. Call with the fixed step used by the encounter
## clock. Pausing and a short hit stop own the clock, never the combat RNG.

func step(dt: float):
	if not s.phase in ["combat","intermission"]: return
	dt=clampf(dt,0,.05)
	var previous=s.time
	s.time+=dt
	_fresh_embers.clear()
	for key in s.buffs: s.buffs[key]=maxf(0,s.buffs[key]-dt)
	while s.reserves and free_cell()>=0:
		var entrant=s.reserves.pop_front()
		if entrant is String: place(entrant,2)
		else: place(entrant.hero,entrant.rank)
	if s.phase=="intermission":
		s.breakTime-=dt
		if s.breakTime<=0: begin_wave(s.wave+1)
		return
	if s.moveCooldown>0:
		s.moveCooldown=maxf(0,s.moveCooldown-dt)
		if s.moveCooldown<1e-8: s.moveCooldown=0
	var previous_wave_time=s.waveTime
	s.waveTime+=dt
	add_gauge(dt*F.STARLIGHT_PER_SECOND*s.oathMods.get("regen",1))
	s.spawnIn-=dt
	if s.spawnIn<=0 and s.queue:
		if s.rule=="march" and s.waveTotal-s.queue.size()==ceili(s.waveTotal/2.0): event("rulePack",{"count":s.queue.size()})
		spawn_enemy(s.queue.pop_front())
		s.spawnIn=march_gap() if s.rule=="march" else _interval
	for e in s.enemies:
		if e.hp<=0: continue
		e.hit=maxf(0,e.hit-dt)
		e.dotFlash-=dt
		_tick_statuses(e,previous,s.time)
		if e.hp<=0: continue
		if e.rage>0: e.rage=maxf(0,e.rage-dt)
		if e.progress>=PATH_LENGTH: _leak(e)
	refresh_apples()
	var apple_echoes=_tick_apples() if s.bombs else []
	if s.zones: _tick_zones(dt)
	var charging_uid=s.goldCharge.source if s.goldCharge else null
	_release_gold_breath()
	_tick_board(dt,charging_uid)
	# Reflections and extra attacks appended here also advance during this step.
	var i=0
	while i<s.shots.size():
		var shot=s.shots[i]
		i+=1
		if shot.get("delay",0)>0:
			shot.delay=maxf(0,shot.delay-dt)
			continue
		shot.life-=dt
		if shot.life<=0: apply_hit(shot)
	if s.finishers: _tick_finishers(dt)
	if apple_echoes: s.finishers.append_array(apple_echoes)
	if s.volleys: _tick_volleys(dt)
	if s.shots: s.shots=s.shots.filter(func(a):return a.life>0)
	s.enemies=s.enemies.filter(func(e):return e.hp>0)
	if s.telegraph and not find_enemy(s.telegraph.uid): s.telegraph=null
	if s.health>0 and (s.enemies or s.queue): _tick_chapter_rule(previous_wave_time)
	if s.health<=0:
		s.health=0
		s.phase="defeat"
		s.goldCharge=null
		event("defeat")
	elif s.enemies.is_empty() and s.queue.is_empty():
		complete_wave()

func _tick_board(dt: float, charging_uid):
	for i in CELLS:
		var u=s.board[i]
		if not u: continue
		u.pose=maxf(0,u.pose-dt)
		if u.invincible>0: u.invincible=maxf(0,u.invincible-dt)
		if u.uid==charging_uid:
			u.cooldown=maxf(0,u.cooldown-dt)
			u.disabled=maxf(0,u.disabled-dt)
			continue
		if u.disabled>0:
			u.disabled-=dt
			continue
		if u.get("cursed",false): continue
		if u.windup>0:
			u.windup-=dt
			if u.windup<=0: attack(u,i)
			continue
		u.cooldown-=dt
		if u.cooldown<=0:
			var target=choose_target(u,false)
			if target:
				u.idleFor=0
				u.target=target.uid
				var p=cell_point(i)
				var t=path_point(target.progress)
				u.aim=angle_to(p,t)
				u.facing=attack_direction(p,t)
				u.windup=F.ATTACK_WINDUP
				u.cooldown=combat_stats(u,i).cooldown
			else:
				u.cooldown=.1
				u.idleFor+=.1
				if u.idleFor>1: u.facing="down"

func _leak(e: Dictionary):
	if (e.boss or e.kind=="boss") and has_relic("phoenix") and s.phoenixUses<RV.phoenix.uses:
		s.phoenixUses+=1
		s.phoenixUsed=true
		e.progress=PATH_LENGTH/2.0
		e.dawn=RV.phoenix.taken*relic_scale("phoenix")
		event("phoenix")
		return
	var left=e.hp/float(e.maxHp)
	e.hp=0
	s.health-=(7 if e.boss else (2 if e.kind=="armor" else 1))*(RV.royal_crown.core if has_relic("royal_crown") else 1)
	s.stats.leaks+=1
	event("leak",{"boss":e.boss,"health":s.health,"left":left})
	if has_relic("amulet"): add_gauge(RV.amulet.starlight*relic_scale("amulet"))

func _tick_statuses(e: Dictionary,start_at: float,end: float):
	# Split on true deadlines. Poison and burn cannot borrow one extra frame
	# from exposure. Boss channels extend only over actual control time.
	if not e.statusEffects and not e.slowEffects:
		_advance_enemy(e,end-start_at)
		return
	sync_status(e,start_at)
	sync_slows(e,start_at)
	var limits=[]
	for effect in e.statusEffects+e.slowEffects:
		if effect.until>start_at+EPS and effect.until<end-EPS and not effect.until in limits:
			limits.append(effect.until)
	limits.sort()
	limits.append(end)
	var at=start_at
	for until in limits:
		var dt=until-at
		sync_status(e,at)
		sync_slows(e,at)
		if e.burn>0:
			var boost=1+RV.ember.burn*relic_scale("ember") if has_relic("ember") else 1
			damage(e,e.burn*dt*boost,e.burnOwner,{"dot":true,"statusAt":at,"dotType":"burn","crit":e.get("burnCrit",s.crit)})
		if e.poison:
			var groups={}
			for pair in select_poison(e.statusEffects):
				var effect=pair.effect
				var crit=effect.get("crit",s.crit)
				# A restored 2 and a freshly calculated 2.0 describe the same
				# critical multiplier. Roll once per equal snapshot, even across
				# a restore. An absent snapshot inherits the run's current crit
				# settings while an explicit null prevents critical strikes.
				var key=[effect.owner,effect.has("crit")]
				if effect.get("crit") is Dictionary:
					key=[effect.owner,float(crit.chance),float(crit.damage)]
				if not groups.has(key): groups[key]={"owner":effect.owner,"crit":crit,"dps":0.0}
				groups[key].dps+=pair.stacks*effect.power*F.POISON_POWER_RATIO
			for g in groups.values():
				damage(e,g.dps*dt*poison_amp(),g.owner,{"dot":true,"statusAt":at,"dotType":"poison","crit":g.crit})
		if e.hp<=0: break
		if e.controlTime>0:
			if s.telegraph and s.telegraph.uid==e.uid:
				if e.get("judging",false) and s.telegraph.pattern=="thunder":
					e.judging=false
					e.judged=true
					e.channel=0
					s.telegraph=null
					e.skillIn=maxf(e.skillIn,3)
					event("interrupt",{"name":C.BOSSES[e.boss].name})
				else: s.telegraph.ends+=dt
		else: _advance_enemy(e,dt)
		at=until
	sync_status(e,end)
	sync_slows(e,end)

func _advance_enemy(e: Dictionary,dt: float):
	e.progress+=e.speed*dt*(1-e.slow if e.slowTime>0 else 1)*(1.4 if e.rage>0 else 1)
	if e.boss: boss_step(e,dt)

func _echo(source,hero,target,origin,amount,rank_no) -> Dictionary:
	var f={"uid":s.nextId,"source":source,"hero":hero,"kind":"echo","target":target.uid,"origin":origin,
		"to":path_point(target.progress),"damage":amount*RV.twin.echo*relic_scale("twin"),"rank":rank_no,"life":1.5,"total":1.5}
	s.nextId+=1
	return f

func _tick_apples() -> Array:
	var echoes=[]
	var kept=[]
	for bomb in s.bombs:
		if not s.enemies.any(func(e):return e.hp>0 and absf(e.progress-bomb.progress)<=F.APPLEBOMB.trigger):
			kept.append(bomb)
			continue
		refresh_apples()
		var origin=path_point(bomb.progress)
		var hit=within(origin,F.APPLEBOMB.radius)
		var receipts=[]
		for e in hit:
			var dealt=damage(e,bomb.damage,"toffee_apple",{"crit":bomb.get("crit",s.crit)})
			if dealt>0: receipts.append([e,dealt])
		event("bombBlast",plus(origin,{"uid":bomb.uid,"progress":bomb.progress,"damage":bomb.damage,"radius":F.APPLEBOMB.radius,
			"targets":hit.map(func(e):return plus(path_point(e.progress),{"uid":e.uid}))}))
		s.toffeeBlooms+=1
		if has_relic("twin"):
			var caster=null
			for a in s.board:
				if a and a.hero=="toffee_apple" and (not caster or a.rank>caster.rank): caster=a
			var source=bomb.get("source",caster.uid if caster else bomb.uid)
			var rank_no=bomb.get("rank",caster.rank if caster else 1)
			for pair in receipts:
				if pair[0].hp>0: echoes.append(_echo(source,"toffee_apple",pair[0],origin,pair[1],rank_no))
	s.bombs=kept
	return echoes

func _tick_zones(dt: float):
	for z in s.zones:
		z.life-=dt
		z.tick-=dt
		if z.life<=0 or z.tick>0: continue
		z.tick+=.5
		var targets=within(z,z.radius)
		var source=source_key("zone",z.hero,z.uid)
		var crit=z.get("crit",s.crit)
		for e in targets:
			var gravity=z.hero=="galaxy_whale" and not z.orbit
			if gravity: sync_status(e)
			var value=z.damage*(RV.orbit.tick*relic_scale("orbit") if z.orbit else .22)*(1+.3*e.divine if gravity else 1)
			damage(e,value,z.hero,{"dot":true,"basic":true,"crit":crit})
			if z.orbit: continue
			if z.hero=="flame_sage": add_status(e,"burn",source,z.hero,z.damage*F.BURN.attack,F.BURN.attackSeconds,null,crit)
			if z.hero=="mushroom_king": add_poison(e,source,z.hero,1,7,z.damage,crit)
		if not z.orbit and z.hero in ["phantom","galaxy_whale","time_ruler"]:
			slow_targets(targets,z.hero,source,z.rank)
	s.zones=s.zones.filter(func(z):return z.life>0)

func _release_gold_breath():
	var charge=s.goldCharge
	if not charge: return
	var u=find_unit(charge.source)
	if not u or u.hero!="gold_dragon" or charge.wave!=s.wave:
		s.goldCharge=null
		return
	if s.time<charge.ends-EPS: return
	var target=area_targets(F.GOLD_DRAGON.radius).centre
	var origin=cell_point(s.board.find(u))
	var opening=gold_opening()
	if target:
		var to=path_point(target.progress)
		var life=F.GOLD_DRAGON.flight
		var v={"uid":s.nextId,"source":u.uid,"hero":u.hero,"kind":"gold_breath","rank":u.rank,"origin":origin,"to":to,
			"radius":F.GOLD_DRAGON.radius,"damage":combat_stats(u).damage*F.GOLD_DRAGON.factor,"crit":unit_crit(u),
			"opening":opening,"started":s.time,"life":life,"total":life}
		if has_relic("twin"): v.echo={}
		s.volleys.append(v)
		s.nextId+=1
		u.aim=angle_to(origin,to)
		u.facing=attack_direction(origin,to)
		u.pose=.3
		event("goldBreathRelease",{"hero":u.hero,"origin":origin,"to":to,"opening":opening,"rank":u.rank,"radius":F.GOLD_DRAGON.radius,"total":life})
	else:
		event("goldBreathFizzle",plus(origin,{"hero":u.hero}))
	s.goldCharge=null

func _tick_finishers(dt: float):
	var echoes=[]
	for f in s.finishers:
		f.life-=dt
		var target=find_enemy(f.target)
		if not target or target.hp<=0:
			event("finisherFizzle",plus(f.to,{"hero":f.hero,"kind":f.kind}))
			f.life=0
			continue
		f.to=path_point(target.progress)
		if f.life>EPS: continue
		f.life=0
		sync_status(target)
		sync_slows(target)
		var factor=2 if f.kind=="royal" and (target.burnTime>0 or (target.divine>=3 and target.divineTime>0)) else 1
		var echo_damage=0.0
		if f.kind=="mirror":
			echo_damage=f.stored*f.get("ratio",.45)
			if f.has("cap"): echo_damage=minf(f.cap,echo_damage)
		var before=s.stats.damage
		var dealt=0.0
		if f.kind=="echo":
			dealt=damage(target,f.damage,f.hero,{"flat":true})
		else:
			dealt=damage(target,f.damage*factor+echo_damage,f.hero,{"recordMirror":f.kind!="mirror","crit":f.get("crit",s.crit)})
		var data=plus(f.to,{"hero":f.hero,"kind":f.kind,"target":f.target,"targetBoss":target.boss!=null,"origin":f.origin,
			"rank":f.rank,"damage":s.stats.damage-before,"echoDamage":echo_damage})
		if factor>1: data.empowered=true
		event("finisherImpact",data)
		if dealt>0 and target.hp>0 and has_relic("twin") and f.kind in LOCKED:
			echoes.append(_echo(f.source,f.hero,target,f.origin,dealt,f.rank))
	s.finishers=s.finishers.filter(func(f):return f.life>0)
	s.finishers.append_array(echoes)

func _tick_volleys(dt: float):
	for v in s.volleys:
		v.life=clampf(v.started+v.total-s.time,0,v.total) if v.kind=="gold_breath" else v.life-dt
		if v.life>EPS: continue
		v.life=0
		var points=[]
		var alive=s.enemies.filter(func(e):return e.hp>0)
		var last=null
		var at=null
		if v.kind=="gold_breath":
			at=v.to
			if v.has("echo"): last=v
		elif v.kind=="crush":
			if alive: at=path_point(rand_item(s,alive).progress)
			for x in s.volleys:
				if x.kind=="crush" and x.source==v.source and x.has("echo") and (x.uid==v.uid or x.life>0):
					last=x
					break
		else:
			for x in s.volleys:
				if x.source==v.source and x.has("echo"):
					last=x
					break
		for e in alive:
			var p=path_point(e.progress)
			if at and dist(p,at)>v.radius: continue
			var dealt=damage(e,v.damage,v.hero,{"crit":v.get("crit",s.crit)})
			points.append(plus(p,{"uid":e.uid}))
			if last and dealt>0:
				var k=str(e.uid)
				last.echo[k]=last.echo.get(k,0)+dealt
		var info={"hero":v.hero,"rank":v.rank,"targets":points}
		match v.kind:
			"gold_breath": event("goldBreathImpact",plus(plus(at,info),{"origin":v.origin,"radius":v.radius,"opening":v.opening}))
			"crush":
				if alive: event("crushPhase",plus(info,{"phase":v.phase,"x":at.x,"y":at.y,"radius":v.radius}))
			_: event("dreamPhase",plus(info,{"phase":v.phase}))
		if v.has("echo") and has_relic("twin"):
			var keys=v.echo.keys()
			keys.sort_custom(func(a,b):return int(a)<int(b))
			for key in keys:
				var target=find_enemy(int(key))
				if target and target.hp>0 and v.echo[key]>0:
					s.finishers.append(_echo(v.source,v.hero,target,path_point(target.progress),v.echo[key],v.rank))
	s.volleys=s.volleys.filter(func(v):return v.life>0)

func serialize() -> String:
	var value=s.duplicate()
	value.erase("events")
	return encode(value)

# 축복을 고른 뒤 다음 웨이브가 시작되기까지(intermission)도 이번 웨이브를 마친 상태다.
func cleared_rounds() -> int:
	return maxi(0,s.wave-int(s.phase not in ["reward","intermission","victory"]))


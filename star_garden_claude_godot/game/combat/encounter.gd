class_name Encounter
extends "res://combat/ultimates.gd"
## Boss tells pause while controlled. Thunder can be interrupted. Immunity is
## captured for the entire pattern before its first target is affected.

const BOSS_LIMIT := {"shuffle":3,"curse":2,"judgement":2}

func boss_cells(pattern: String) -> Array:
	var occupied=[]
	var empty=[]
	for i in CELLS:
		if s.board[i]: occupied.append(i)
		elif not closed(i): empty.append(i)
	match pattern:
		"seal":
			var row=floori(roll(s)*5)*5
			return range(row,row+5)
		"storm": return (shuffle_copy(s,occupied)+shuffle_copy(s,empty)).slice(0,3)
		"stun1","judgement": return [rand_item(s,occupied) if occupied else floori(roll(s)*25)]
		"thunder":
			var cols=shuffle_copy(s,[0,1,2,3,4]).slice(0,3)
			return range(CELLS).filter(func(i):return i%5 in cols)
		"shuffle": return range(CELLS)
	return []

func boss_resolve(e: Dictionary, boss: Dictionary,pattern: String):
	refresh_apples()
	var cells=s.telegraph.cells if s.telegraph else []
	var victims=[]
	for i in cells:
		if not s.board[i]: continue
		var guarded=invincible(i) if pattern=="judgement" else immune(i)
		if not guarded: victims.append(i)
		elif pattern in ["seal","storm","stun1","thunder","judgement"]:
			event("ward",plus(cell_point(i),{"hero":ward_hero(i)}))
	var data=plus(path_point(e.progress),{"boss":e.boss,"pattern":pattern})
	match pattern:
		"seal","stun1":
			var life=boss.get("sealTime",2.4) if pattern=="seal" else 2.0
			for i in victims: s.board[i].disabled=maxf(s.board[i].disabled,life)
			event("seal",{"cells":cells})
		"storm":
			for i in victims:
				s.board[i].disabled=1.8
				s.gauge=maxf(0,s.gauge-5)
			event("bossCast",plus(data,{"cells":cells}))
		"starlust":
			if s.gauge>=s.gaugeMax-1e-6:
				s.gauge=maxf(0,s.gauge-60)
				event("drain")
			event("bossCast",data)
		"thunder":
			e.judged=true
			e.judging=false
			for i in victims: s.board[i].disabled=maxf(s.board[i].disabled,3)
			event("bossCast",plus(data,{"cells":cells}))
		"shuffle":
			var new_board=[]
			new_board.resize(CELLS)
			var slots=[]
			var units=[]
			for i in CELLS:
				if charging(s.board[i]):
					new_board[i]=s.board[i]
					continue
				if not closed(i): slots.append(i)
				if s.board[i]: units.append(s.board[i])
			slots=shuffle_copy(s,slots)
			for i in mini(slots.size(),units.size()): new_board[slots[i]]=units[i]
			s.board=new_board
			sync_time_ruler()
			event("shuffle")
			event("bossCast",data)
		"warp":
			for t in s.enemies:
				if t.hp<=0: continue
				if t.statusEffects.any(func(a):return a.type in ["stun","freeze"] and a.until-s.time>EPS): continue
				if t.slowEffects.any(func(a):return a.until-s.time>EPS): continue
				t.progress=minf(PATH_LENGTH-1,t.progress+PATH_LENGTH*.15)
			event("rush")
			event("bossCast",data)
		"judgement":
			if cells.is_empty(): return
			var i=cells[0]
			var hit=s.board[i]!=null and not invincible(i)
			if hit and s.board.count(null)<24:
				s.board[i]=null
				sync_time_ruler()
			event("judgement",plus(cell_point(i),{"index":i,"hit":hit}))

func _warn(e: Dictionary,pattern: String,text: String,time: float):
	e.channel=time
	e.channelHp=e.hp+e.shield
	var cells=boss_cells(pattern)
	s.telegraph={"uid":e.uid,"pattern":pattern,"text":text,"cells":cells,"ends":s.time+time,"total":time}
	event("warning",{"text":text,"cells":cells,"pattern":pattern})

func boss_step(e: Dictionary,dt: float):
	var boss=C.BOSSES[e.boss]
	if e.channel>0:
		e.channel-=dt
		if e.channel<=0:
			var pattern=s.telegraph.pattern if s.telegraph else boss.pattern
			if pattern is Array: pattern=pattern[maxi(0,e.get("casts",1)-1)%pattern.size()]
			boss_resolve(e,boss,pattern)
			s.telegraph=null
			e.skillIn=boss.get("every",9)
		return
	if boss.has("judgement") and not e.get("judged",false) and e.progress>=PATH_LENGTH*.5:
		e.judging=true
		_warn(e,"thunder",boss.judgement,3.5)
		return
	e.skillIn-=dt*s.oathMods.get("bossHaste",1)
	if e.skillIn>0: return
	var casts=e.get("casts",0)
	var pattern=boss.pattern[casts%boss.pattern.size()] if boss.pattern is Array else boss.pattern
	if pattern in BOSS_LIMIT and casts>=BOSS_LIMIT[pattern]:
		e.skillIn=99
		return
	e.casts=casts+1
	if pattern=="curse":
		var pool=[]
		for i in CELLS:
			if s.board[i] and not s.board[i].get("cursed",false): pool.append(i)
		e.skillIn=boss.get("every",9)
		if pool.is_empty(): return
		var index=rand_item(s,pool)
		if immune(index):
			event("ward",plus(cell_point(index),{"hero":ward_hero(index)}))
			return
		s.board[index].cursed=true
		event("curse",plus(cell_point(index),{"index":index,"hero":s.board[index].hero}))
		return
	_warn(e,pattern,boss.get("warnings",{}).get(pattern,boss.get("warning","")),F.TELEGRAPH_TIME.get(pattern,2.6))

# 이번 웨이브를 지금 끝냈을 때 들어올 골드. 화면 표시용이며 상태를 바꾸지 않는다.
func wave_forecast() -> Dictionary:
	var info={"base":wave_income(),"dividend":dividend(),"edict":roundi(wave_income()*.5) if s.edictWave==s.wave else 0,"feather":0,"crown":0}
	if has_relic("feather"):info.feather=roundi(minf(RV.feather.cap,RV.feather.base+RV.feather.perWave*s.wave)*relic_scale("feather"))
	if has_relic("royal_crown"):info.crown=roundi(RV.royal_crown.gold*relic_scale("royal_crown"))
	# 이미 지급했으면 그 금액을 그대로 보인다. 쉬는 동안 퀸을 회수해도 표시가 흔들리지 않는다.
	if s.settlement:info.merge(s.settlement,true)
	info.total=info.base+info.dividend+info.edict+info.feather+info.crown
	return info

func complete_wave():
	var payout={"base":wave_income(),"dividend":dividend(),"edict":roundi(wave_income()*.5) if s.edictWave==s.wave else 0}
	give_gold(payout.base,"웨이브")
	give_gold(payout.dividend,"배당")
	if payout.edict: give_gold(payout.edict,"붉은 조공")
	if has_relic("feather"):
		give_gold(roundi(minf(RV.feather.cap,RV.feather.base+RV.feather.perWave*s.wave)*relic_scale("feather")),"첫새벽의 깃털")
	if has_relic("royal_crown"):
		give_gold(roundi(RV.royal_crown.gold*relic_scale("royal_crown")),"로열 크라운")
	s.settlement=payout
	s.amuletUsed=0
	add_gauge(8)
	if s.oathMods.has("carry"): s.gauge=minf(s.gauge,s.oathMods.carry)
	s.shots=[]
	s.finishers=[]
	s.volleys=[]
	s.zones=[]
	s.telegraph=null
	s.goldCharge=null
	if s.sunlight<F.SUNFLOWER.max and s.board.any(func(u):return u and u.hero=="sunflower"):
		s.sunlight+=1
		event("sunCharge",{"sunlight":s.sunlight,"points":ally_points("sunflower")})
	event("clear",plus(payout,{"wave":s.wave}))
	if s.wave==last_wave(s.mode) and not s.endless:
		s.reward=null
		s.phase="victory"
		s.won=true
	else:
		s.reward=shuffle_copy(s,blessing.keys()).slice(0,3)
		s.phase="reward"

func choose_reward(id: String) -> Dictionary:
	if s.phase!="reward" or not id in s.reward: return failure()
	match id:
		"arrival":
			var hero=rand_item(s,s.deck)
			if place(hero,2)<0: s.reserves.append(hero)
		"surge": s.surgeWave=s.wave+1
		"training": s.trainingDiscount=minf(.5,round((s.trainingDiscount+.1)*10)/10.0)
		"oath": s.globalAttack=round((s.globalAttack+.06)*100)/100.0
		"purse": give_gold(35,"축복")
		"mend":
			s.health=mini(max_health(),s.health+3)
			add_gauge(20)
	s.blessings.append(id)
	s.reward=null
	event("blessing",{"id":id})
	if s.wave==last_wave(s.mode) and not s.endless:
		s.phase="victory"
		s.won=true
	else:
		s.phase="intermission"
		s.breakTime=1.4
		s.moveCooldown=0
	return {"ok":true}

func continue_endless():
	if s.phase=="victory":
		s.endless=true
		begin_wave(s.wave+1)

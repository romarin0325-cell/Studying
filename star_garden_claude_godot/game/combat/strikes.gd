class_name BattleStrikes
extends "res://combat/conditions.gd"
## Real impacts are resolved against current enemy positions. Shot damage, rank,
## form and crit are snapshots. Motion, sparks and recoil are consumers only.

var _fresh_embers: Dictionary = {}
var _echo_record = null

func around(e: Dictionary, radius: float) -> Array:
	return within(path_point(e.progress),radius)

func within(point: Dictionary, radius: float) -> Array:
	var matches=[]
	for t in s.enemies:
		if t.hp>0 and dist(path_point(t.progress),point)<=radius: matches.append(t)
	return matches

func spread_burn(dead: Dictionary):
	var owner=dead.burnOwner
	if dead.burn<=0 or not H.has(owner) or not owner in s.deck: return
	var source=source_key("spread",owner,dead.uid)
	for t in around(dead,90):
		sync_status(t)
		var had=t.burn>0
		add_status(t,"burn",source,owner,dead.burn,3)
		if not had: _fresh_embers[t.uid]=true

func damage(e, value, hero, opts: Dictionary = {}) -> float:
	if not e or e.hp<=0: return 0.0
	var at = opts.get("statusAt",s.time)
	if e.statusEffects: sync_status(e,at)
	if e.slowEffects: sync_slows(e,at)
	var instant=opts.get("instant",false)
	var flat=opts.get("flat",false)
	var dot=opts.get("dot",false)
	var dot_type=opts.get("dotType","")
	var amount: float=value
	var critical=false
	if instant:
		amount=e.hp+e.shield
	elif not flat:
		var aura=aura_mods(e)
		amount*=1.0+e.takenBonus*aura.exposeScale
		amount*=aura.dotScale.get(dot_type,1.0)
		if e.boss:
			if opts.get("basic",false): amount*=C.BOSSES[e.boss].get("basicScale",1.0)
			amount*=H.get(hero,{}).get("bossDamage",1.0)
			if has_relic("lens"): amount*=1+RV.lens.boss*relic_scale("lens")
			if has_relic("royal_seal"): amount*=1+RV.royal_seal.boss*relic_scale("royal_seal")
		if e.slowTime>0 and has_relic("frost"): amount*=1+RV.frost.slowed*relic_scale("frost")
		if has_relic("amulet") and e.progress>=PATH_LENGTH*2.0/3.0: amount*=1+RV.amulet.near*relic_scale("amulet")
		if has_relic("chalice") and e.burn>0 and e.poison>=RV.chalice.poison: amount*=1+RV.chalice.taken*relic_scale("chalice")
		amount*=1+e.dawn
		if s.rule=="mist": amount*=mist_factor(e.progress)
		if e.rage>0 and not dot: amount*=.75
		if dot_type in ["burn","poison"] and buff("venom")>0: amount*=1+F.VENOM_PLAGUE.amp
		var crit=opts.get("crit",_cast_crit if _cast_crit else s.crit)
		if crit and crit_roll(crit.chance):
			amount*=crit.damage
			critical=true
	var absorbed=minf(e.shield,amount)
	e.shield=maxf(0,e.shield-absorbed)
	var actual=minf(e.hp,amount-absorbed)+absorbed
	e.hp-=amount-absorbed
	e.hit=.13
	s.stats.damage+=actual
	s.stats.byHero[hero]=s.stats.byHero.get(hero,0)+actual
	if opts.get("recordMirror",true):
		for f in s.finishers:
			if f.kind=="mirror" and f.target==e.uid and f.life>0:
				f.stored=minf(f.cap/.45,f.stored+actual) if f.has("cap") else f.stored+actual
	if not dot and not instant:
		var point=path_point(e.progress)
		point.merge({"uid":e.uid,"damage":roundi(amount),"hero":hero,"big":amount>100 or e.boss!=null})
		if critical: point.crit=true
		event("hit",point)
	if e.hp<=0:
		s.stats.kills+=1
		give_gold(F.BOSS_GOLD if e.boss else (3 if e.kind=="armor" else 2),"격파")
		if opts.get("gift",false): give_gold(1,"선물")
		add_gauge((15 if e.boss else 1.3)+e.divine*(F.DIVINE_BOSS_GAUGE if e.boss else F.DIVINE_GAUGE))
		if e.freeze>0 and s.board.any(func(u):return u and u.hero=="frost_witch"):
			for t in around(e,90):
				add_slow(t,source_key("attack","frost_witch",e.uid),.4,2)
		if buff("winter")>0:
			for t in around(e,120):
				if not t.boss: add_control(t,"freeze",source_key("skill","frost_witch",e.uid),"frost_witch",F.WINTER_COURT.killFreeze)
		if has_relic("ember") and e.burn>0 and not _fresh_embers.has(e.uid): spread_burn(e)
		event("kill",plus(path_point(e.progress),{"uid":e.uid,"kind":e.kind,"boss":e.boss,"color":H.get(hero,{}).get("color"),"divine":e.divine}))
	if _echo_record!=null and not dot and not instant and actual>0:
		_echo_record[e.uid]=_echo_record.get(e.uid,0)+actual
	return actual

func death_warded(e: Dictionary) -> bool:
	var p=path_point(e.progress)
	for x in s.enemies:
		if x.uid==e.uid or x.hp<=0 or not x.boss: continue
		var radius=C.BOSSES[x.boss].get("deathWard",0)
		if radius and dist(path_point(x.progress),p)<=radius: return true
	return false

func normal_hit(e: Dictionary,value,shot: Dictionary,seen: Dictionary,gift = false) -> float:
	if shot.hero=="storm_sage" and shot.get("proc",true) and e.hp>0 and not e.boss and e.kind!="boss" and not seen.has(e.uid):
		seen[e.uid]=true
		if not death_warded(e) and roll(s)<storm_execute_chance(shot.rank):
			var shield_damage=e.shield
			var actual=damage(e,0,shot.hero,{"instant":true})
			event("instantKill",plus(path_point(e.progress),{"uid":e.uid,"hero":shot.hero,"damage":actual,"shieldDamage":shield_damage}))
			return actual
	return damage(e,value,shot.hero,{"gift":gift,"basic":true,"crit":shot.get("crit",s.crit)})

func make_zone(shot: Dictionary,p: Dictionary,orbit=false):
	var id=shot.hero
	var boost=1.3 if id=="flame_sage" and not orbit else 1.0
	var life=2.0 if orbit else 3.0*boost*(1+RV.roots.life*relic_scale("roots") if has_relic("roots") else 1)
	var radius=60.0 if orbit else H[id].radius*boost*(1+RV.roots.radius*relic_scale("roots") if has_relic("roots") else 1)
	# 팬텀의 악몽 장판만 75%로 준다. 유물이 남기는 별장판은 누가 쏘든 설명대로 공격 피해의 5%다.
	var amount=shot.damage*boost*(.75 if id=="phantom" and not orbit else 1)
	s.zones.append({"uid":s.nextId,"source":shot.source,"hero":id,"rank":shot.rank,"damage":amount,
		"crit":shot.get("crit",s.crit),"x":p.x,"y":p.y,"radius":radius,"life":life,"total":life,"tick":0,"orbit":orbit})
	s.nextId+=1
	if s.zones.size()>F.ZONE_CAP: s.zones.pop_front()

func _impact_relics(shot: Dictionary,point: Dictionary):
	if has_relic("orbit") and shot.rank>=3: make_zone(shot,point,true)
	if has_relic("meteor") and shot.get("proc",true) and shot.count%12==0:
		for t in within(point,100):
			damage(t,shot.damage*RV.meteor.hit*relic_scale("meteor"),shot.hero,{"crit":shot.get("crit",s.crit)})
		event("meteor",plus(point,{"color":"#f6c888"}))

func apply_hit(shot: Dictionary):
	var id=shot.hero
	var h=unit_hero(shot)
	var crit=shot.get("crit",s.crit)
	if shot.get("ground",false):
		make_zone(shot,shot.to)
		_impact_relics(shot,shot.to)
		event("impact",plus(shot.to,{"hero":id,"form":shot.form,"angle":angle_to(shot.origin,shot.to),
			"rank":shot.rank,"shape":h.shape,"origin":shot.origin,"ground":true}))
		return
	var e=find_enemy(shot.target)
	if not e or e.hp<=0: return
	var point=path_point(e.progress)
	var src=source_key("attack",id,shot.uid)
	if shot.get("reflected",false):
		damage(e,shot.damage,id,{"basic":true,"crit":crit})
		if e.hp>0: add_status(e,"divine",src,id,1,6)
		event("impact",plus(point,{"hero":id,"rank":shot.rank,"angle":angle_to(shot.from,point),"reflected":true,"on":e.uid}))
		return
	var type=h.trait.type
	var amount=shot.damage
	var proc=shot.get("proc",true)
	var seen={}
	var sun=sun_radius() if id=="sunflower" else 0.0
	var gift=shot.get("gift",false)
	var bell=shot.get("bell",false)
	var g=attack_geometry(h,shot.origin,point)
	if sun:
		g.kind="splash"
		g.radius=sun
	if gift: g.radius*=2
	var area=[]
	if sun or h.shape in ["cleave","pulse","beam","cross","splash"]:
		for t in s.enemies:
			if t.hp>0 and geometry_contains(g,path_point(t.progress)): area.append(t)
	else:
		area.append(e)
		if bell:
			for t in around(e,F.CINDERELLA.radius):
				if t.uid!=e.uid: area.append(t)
	var divine=type in ["divine","battery"] or (buff("march")>0 and proc)
	var lv=training(id)
	for target in area:
		sync_status(target)
		sync_slows(target)
		var factor=1.0
		if type=="execute" and float(target.hp)/target.maxHp<=execute_threshold(special("luna")): factor*=2
		if type=="shatter" and target.slowTime>0: factor*=1.75
		if type=="splash" and target.burnTime>0: factor*=1.4
		if type=="starfall" and shot.count%5==0: factor*=2.2
		if gift: factor*=santa_gift(lv)
		if type=="divine" and target.divine>=3 and target.divineTime>0: factor*=1.65
		if type=="regal" and (target.burnTime>0 or (target.divine>=3 and target.divineTime>0)): factor*=1.6
		var strike=amount*factor
		if type=="miracle" and bell:
			strike=shot.get("bellPower",amount)*(F.CINDERELLA.bell if target.uid==e.uid else F.CINDERELLA.splash)
		normal_hit(target,strike,shot,seen,gift)
		if divine and target.hp>0: add_status(target,"divine",src,id,chapter_ult_factor("march") if buff("march")>0 and proc else 1,6)
		if type=="permafrost" and proc and target.hp>0 and target.slowTime>0 and target.frostLock-s.time<=EPS:
			add_control(target,"freeze",src,id,witch_freeze(lv,special(id),rank_control(shot.rank)))
			target.frostLock=s.time+F.FROST_RELOCK
			event("frostBreak",plus(path_point(target.progress),{"hero":id,"rank":shot.rank}))
	if type=="refraction" and proc and e.hp>0:
		var length=dist(point,shot.origin)
		var k=46.0/(length if length else 1.0)
		var start_at={"x":clampf(point.x+(point.x-shot.origin.x)*k,24,696),"y":clampf(point.y+(point.y-shot.origin.y)*k,72,734)}
		s.shots.append(plus(shot,{"uid":s.nextId,"proc":false,"reflected":true,"damage":amount*aurora_echo(lv),
			"origin":start_at,"from":start_at,"to":point,"delay":.06,"life":.24,"total":.24}))
		s.nextId+=1
	var fx=plus(point,{"hero":id,"form":shot.get("form"),"angle":g.angle,"rank":shot.rank,"shape":h.shape,"origin":shot.origin,"on":e.uid})
	if id=="gold_dragon": fx.opening=shot.get("opening",false)
	if sun: fx.sunR=sun
	event("impact",fx)
	if bell: event("bell",plus(point,{"rank":shot.rank,"boss":bool(e.boss!=null),"radius":F.CINDERELLA.radius}))
	if type=="accelerate" and proc and shot.count%3==0:
		var caster=find_unit(shot.source)
		var recipients=[]
		var scale=magician_echo(lv,special(id),rank_support(shot.rank))
		if caster:
			for n in ADJ[s.board.find(caster)]:
				var ally=s.board[n]
				if ally and ally.disabled<=0 and attack(ally,n,scale):
					recipients.append(plus(cell_point(n),{"uid":ally.uid}))
		if recipients: event("supportPulse",{"hero":id,"targets":recipients})
	if h.shape in ["chain","bounce"] or type=="gust":
		var others=around(e,180 if type=="gust" else h.radius).filter(func(x):return x.uid!=e.uid)
		others.sort_custom(func(a,b):
			var da=absf(a.progress-e.progress)
			var db=absf(b.progress-e.progress)
			return da<db if da!=db else a.uid<b.uid)
		var prism=1+RV.prism.chain*relic_scale("prism") if has_relic("prism") else 1
		var from=point
		var last=e.uid
		for target in others.slice(0,(2 if type=="chain" else 1)+shot.get("extraChain",0)):
			normal_hit(target,amount*shot.get("chainRatio",.65)*prism,shot,seen)
			var to=path_point(target.progress)
			event("chain",{"from":from,"to":to,"color":h.color,"hero":id,"on":[last,target.uid]})
			from=to
			last=target.uid
	match type:
		"burn":
			for t in area: add_status(t,"burn",src,id,amount*F.BURN.attack,F.BURN.attackSeconds,null,crit)
		"venom":
			if proc:
				for t in area:
					add_poison(t,src,id,1,7,amount,crit)
					add_status(t,"burn",src,id,amount*F.BURN.attack,F.BURN.attackSeconds,null,crit)
		"joker":
			if proc:
				for t in area:
					if s.jokerColor in ["red","chaos"]: add_status(t,"burn",src,id,amount*F.JOKER.burn,F.BURN.attackSeconds,null,crit)
					if s.jokerColor in ["blue","chaos"]: add_slow(t,src,F.JOKER.slow,2.4)
					if s.jokerColor in ["green","chaos"]: add_poison(t,src,id,1,7,amount,crit)
					if s.jokerColor in ["white","chaos"]: add_status(t,"divine",src,id,1,6)
					if s.jokerColor in ["black","chaos"]: add_status(t,"exposure",src,id,F.JOKER.exposure,4)
		"slow","chrono","gravity","permafrost":
			slow_targets(area,id,src,shot.rank)
		"poison":
			add_poison(e,src,id,1,7,amount,crit)
		"abyss":
			if proc:
				for t in area:
					add_slow(t,src,.25*rank_control(shot.rank),2)
					add_poison(t,src,id,1,8,amount,crit)
		"stun":
			if shot.count%3==0:
				for t in area: add_control(t,"stun",src,id,guardian_stun(lv,special(id),rank_control(shot.rank)))
		"expose":
			var exposure=((.15 if e.boss else .08)+lv*.02)*special(id)*rank_control(shot.rank)
			add_status(e,"exposure",src,id,minf(F.DAMAGE_TAKEN_CAP,exposure),4)
	if h.shape=="zone": make_zone(shot,point)
	_impact_relics(shot,point)

func attack(u: Dictionary,index: int,extra=0.0) -> bool:
	if charging(u): return false
	var id=u.hero
	var h=unit_hero(u)
	var ground=id=="flame_sage"
	var e=null
	if ground:
		if not s.enemies.any(func(x):return x.hp>0): return false
	else:
		if id!="avalanche_maid":
			e=find_enemy(u.target)
			if e and e.hp>0:
				var pt=path_point(e.progress)
				var at=cell_point(index)
				if dist(pt,at)>h.range or (h.shape=="cross" and not geometry_contains(attack_geometry(h,at,pt),pt)):
					e=null
			else: e=null
		if not e: e=choose_target(u)
		if not e: return false
	var stats=combat_stats(u,index)
	var ratio=extra if extra>0 else 1
	var shot=fire(u,index,e,path_point(roll(s)*PATH_LENGTH) if ground else null,stats,ratio,extra>0,false)
	var info={"index":index,"hero":id,"rank":u.rank,"from":shot.from,"to":shot.to,"origin":shot.origin,
		"shape":h.shape,"form":shot.form,"attackType":h.attack}
	if shot.get("gift",false): info.gift=true
	if extra: info.extra=true
	if id=="gold_dragon": info.opening=gold_opening()
	if id=="zeke" and personal_trait(u,index,false).active: info.fury=true
	event("attack",info)
	if buff("echo")>0:
		var target=null if ground else find_enemy(shot.target)
		fire(u,index,target if target else e,shot.to if ground else null,stats,
			ratio*F.ULT_BUFF.echo.ratio*buff_scale("echo")*spotlight_factor("echo",u),true,true)
	return true

func fire(u: Dictionary,index: int,e,ground,stats: Dictionary,ratio,bonus: bool,echo: bool) -> Dictionary:
	var h=unit_hero(u)
	var counts=not (bonus and u.hero=="time_magician")
	var clock_step=0
	if counts and u.hero=="cinderella" and best_unit("cinderella")==u:
		clock_step=3 if buff("midnight")>0 else 1
	var bell=clock_step>0 and u.get("clock",0)+clock_step>=12
	if bell:
		for x in s.enemies:
			if x.boss and x.hp>0:
				e=x
				break
	var at=cell_point(index)
	var to=ground if ground else path_point(e.progress)
	var angle=angle_to(at,to)
	if not echo:
		u.aim=angle
		u.facing=attack_direction(at,to)
	var from={"x":at.x+cos(angle)*9,"y":at.y+5+sin(angle)*6}
	if counts: u.attacks+=1
	if not bonus: u.pose=.3
	if clock_step: u.clock=(u.get("clock",0)+clock_step)%12
	var travel=dist(to,from)/(1400.0 if h.id=="great_detective" else 650.0)
	if h.shape in ["cleave","pulse","cross"]: travel=.12
	elif h.shape=="beam": travel=.2
	if echo: travel+=.14
	var shot={"uid":s.nextId,"source":u.uid,"target":e.uid if e else null,"hero":u.hero,"form":unit_form(u),
		"proc":counts,"damage":stats.damage*ratio,"rank":u.rank,"count":u.attacks,"origin":at,"from":from,
		"to":to,"life":travel,"total":travel,"crit":unit_crit(u,index)}
	s.nextId+=1
	if ground: shot.ground=true
	if u.hero=="lightning_sage":
		shot.chainRatio=stats.chainRatio
		shot.extraChain=stats.extraChain
	if counts and u.hero=="santa" and u.attacks%4==0: shot.gift=true
	if u.hero=="gold_dragon": shot.opening=gold_opening()
	if bell:
		shot.bell=true
		shot.bellPower=stats.damage
	s.shots.append(shot)
	return shot

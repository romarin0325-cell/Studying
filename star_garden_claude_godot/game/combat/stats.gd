class_name FieldStats
extends "res://combat/board.gd"
## Placement, ultimate and relic bonuses are separate families. Tooltips and the
## shot snapshot go through the same functions. Never roll crit during a peek.

static func pct(v: float) -> String:
	return String.num(v*100,1).trim_suffix(".0")+"%"

static func sec(v: float) -> String:
	return String.num(v,1).trim_suffix(".0")+"초"

static func rank_support(rank_no: int) -> float:
	return 1.0+.2*(rank_no-1)

static func rank_control(rank_no: int) -> float:
	return 1.0+.1*(rank_no-1)

static func siren_aura(lv,k,sup) -> float:
	return (.15+lv*.03)*k*sup

static func dragon_aura(lv,k,sup) -> float:
	return (.2+lv*.03)*k*sup

static func guardian_stun(lv,k,ctl) -> float:
	return (.7+lv*.05)*k*ctl

static func magician_echo(lv,k,sup) -> float:
	return (.6+lv*.05)*sup*k

static func witch_freeze(lv,k,ctl) -> float:
	return (.6+lv*.06)*k*ctl

static func aurora_echo(lv) -> float:
	return .75+lv*.03

static func santa_gift(lv) -> float:
	return 2+lv*.2

static func execute_threshold(k: float) -> float:
	return minf(.5,.4+(k-1)*.2)

static func queen_income(rank_no: int,_wave: int,lv = 0) -> int:
	return (9+lv)*rank_no

static func fortune_factor(gold_after: int,lv = 0) -> int:
	return 7+lv+mini(5,maxi(0,gold_after)/40)

func dividend() -> int:
	var gold := 0
	for u in s.board:
		if u and u.hero=="queen": gold += queen_income(u.rank,s.wave,training("queen"))
	return mini(F.QUEEN_CAP,gold)

func storm_execute_chance(rank_no: int) -> float:
	return minf(1,.01+.001*(rank_no-1)+.01*(special("storm_sage")-1))

func winter_duration(u) -> float:
	return duration(F.WINTER_COURT.seconds*special("frost_witch")*rank_control(u.rank))

func sun_radius() -> float:
	return F.SUNFLOWER.radius[mini(F.SUNFLOWER.max,s.sunlight)]

func crush_radius() -> float:
	return F.CRUSH.radius*(1.0+training("behemoth")*F.CRUSH.trainingRadius)

func apple_multiplier() -> float:
	return 1.0+F.APPLEBOMB.bloom*s.toffeeBlooms

func joker_bit(color: String) -> int:
	return 1<<F.JOKER.colors.find(color)

func joker_ready() -> bool:
	return s.jokerColor!="chaos" and s.jokerSeen==F.JOKER.all

func rumi_dream(u) -> bool:
	return u!=null and u.hero=="rumi" and u.rank>=F.RUMI_DREAM.rank

func skill_cost(id: String) -> int:
	var chaos = id=="joker" and (s.jokerColor=="chaos" or joker_ready())
	return (F.JOKER.chaosCost if chaos else H[id].skill.cost)+s.oathMods.get("skillCost",0)

func skill_name(id: String) -> String:
	return F.JOKER_NAMES.chaos if id=="joker" and (s.jokerColor=="chaos" or joker_ready()) else H[id].skill.name

func active_skill(id: String):
	var key = F.ACTIVE_SKILLS.get(id,"")
	var rem = buff(key)
	if rem<=0: return null
	return {"key":key,"remaining":rem,"total":maxf(rem,s.buffTotals.get(key,rem))}

func cast_lock(id: String):
	if s.oathMods.get("oncePerWave",false) and id in s.castWave:
		return {"kind":"spent","reason":"이번 웨이브에 이미 썼습니다."}
	if id=="gold_dragon" and s.goldCharge:
		return {"kind":"charge","reason":"힘을 모으는 중입니다.","remaining":maxf(0,s.goldCharge.ends-s.time),"total":F.GOLD_DRAGON.charge}
	if id=="miracle_larva" and pending_miracles().is_empty():
		return {"kind":"evolution","reason":"우화할 라바·코쿤이 없습니다."}
	var u = best_unit(id)
	if not u: return null
	if rumi_dream(u):
		var rem := 0.0
		for v in s.volleys:
			if v.kind=="dream": rem=maxf(rem,v.life)
		if rem>0: return {"kind":"dream","remaining":rem,"total":F.RUMI_DREAM.phases.back().at}
		return null
	if H[id].skill.type in F.PURE_BUFFS:
		var active = active_skill(id)
		if active: return plus(active,{"kind":"buff"})
	return null

func unit_crit(u: Dictionary,index = -2):
	if not s.crit: return null
	var strength := 0.0
	if index==-2: index=s.board.find(u)
	if index>=0:
		for i in ADJ[index]:
			var a = s.board[i]
			if miracle_form(a)=="miracle_wing" and not a.get("cursed",false):
				strength = maxf(strength,.2*rank_support(a.rank)*special("miracle_larva"))
	var aura = strength*(2 if u.hero=="behemoth" and not u.get("cursed",false) and u.disabled<=0 else 1)
	var extra = F.DEATHHAND.critDamage if u.hero=="demon_king" and not u.get("cursed",false) else 0.0
	return {"chance":clampf(s.crit.chance+aura,0,1),"damage":s.crit.damage+extra}

func night_rabbit_targets() -> int:
	var kinds = {}
	for u in s.board:
		if u and u.hero in ["snow_rabbit","silver_rabbit"]: kinds[u.hero] = true
	return 9+2*kinds.size()

func harmony_strength(index: int) -> Dictionary:
	var kinds = {}
	if index>=0:
		for i in ADJ[index]:
			var a = s.board[i]
			if a and a.hero!="harmonious": kinds[a.hero] = true
	var n = kinds.size()
	var lv = training("harmonious")
	var scale = special("harmonious")*rank_support(s.board[index].rank if index>=0 and s.board[index] else 1)
	return {"count":n,"damage":n*(.06+lv*.005)*scale,"speed":n*(.05+lv*.002)*scale}

func harmony_field() -> Dictionary:
	if buff("harmony")<=0: return {"damage":0,"speed":0}
	var lv = training("harmonious")
	var scale = special("harmonious")*buff_scale("harmony")
	return {"damage":(F.ULT_BUFF.harmony.power+lv*.02)*scale,"speed":(F.ULT_BUFF.harmony.speed+lv*.02)*scale}

func support_aura(index: int) -> bool:
	if index<0: return false
	for i in ADJ[index]:
		var a = s.board[i]
		if not a or a.get("cursed",false): continue
		if H[a.hero].trait.type in ["powerAura","hasteAura"] or a.hero=="harmonious" or miracle_form(a)=="miracle_wing" or (a.hero=="cure_master" and a.disabled<=0):
			return true
	return false

func lightning_group(index: int, u: Dictionary) -> int:
	if index<0 or not s.board[index] or s.board[index].uid!=u.uid: return 0
	var seen = {}
	var pending = [index]
	while pending:
		var i = pending.pop_back()
		if seen.has(i) or not s.board[i] or s.board[i].hero!="lightning_sage": continue
		seen[i]=true
		for n in ADJ[i]:
			if not seen.has(n) and s.board[n] and s.board[n].hero=="lightning_sage": pending.append(n)
	return seen.size()

func personal_trait(u: Dictionary, index = -2, detail = true) -> Dictionary:
	var tr = {"damageMultiplier":1.0,"speedBonus":0.0,"chainRatio":.65,"extraChain":0,
		"key":null,"active":false,"label":""}
	if index==-2: index=s.board.find(u)
	var cursed = u.get("cursed",false)
	match u.hero:
		"gold_dragon":
			var blocked = cursed and not charging(u)
			tr.key="gold-opening"
			tr.active=not blocked and gold_opening()
			if tr.active: tr.damageMultiplier=1.0+F.GOLD_DRAGON.bonus
			tr.label="저주 · 특성 무효" if blocked else ("강화 · 공격력 +100%" if tr.active else "개전 강화 종료")
		"demon_king":
			tr.key="critDamage"
			tr.active=not cursed
			tr.label="저주 · 특성 무효" if cursed else "치명타 피해 +50%p"
		"miracle_larva":
			tr.key="evolution"
			tr.form=miracle_form(u)
			tr.active=not cursed and tr.form in ["miracle_wing","abyss_wing"]
			if detail:
				if cursed: tr.label="저주 · 특성 무효"
				elif tr.form=="miracle_wing": tr.label="인접 치명타 확률 +%sp"%pct(.2*rank_support(u.rank)*special(u.hero))
				elif tr.form=="abyss_wing": tr.label="감속 %s · 중독 1중첩"%pct(minf(.8,.25*rank_control(u.rank)*special(u.hero)))
				else: tr.label="우화 가능"
		"lightning_sage":
			var n=lightning_group(index,u)
			tr.key="lightning"
			tr.size=n
			tr.active=n>=2
			tr.label="번개 연결 없음"
			if tr.active:
				var bonus=F.LIGHTNING_LINK[str(mini(n,5))]
				tr.damageMultiplier=1.0+bonus
				tr.chainRatio=.70 if n==2 else (.75 if n==3 else .80)
				tr.extraChain=int(n>=4)
				if detail: tr.label="번개 연결 %d기 · 공격력 +%s"%[n,pct(bonus)]
		"star_boy","time_ruler":
			var age=maxi(0,s.wave-u.get("birthWave",s.wave))
			var star=u.hero=="star_boy"
			tr.key="wave-age"
			tr.age=age
			tr.active=age!=1
			tr.damageMultiplier=([1.5,1.0,.75] if star else [.75,1.0,1.5])[mini(2,age)]
			if detail: tr.label="%s · %s 웨이브 %s"%["별의 주기" if star else "시간의 흐름",["등장","다음","이후"][mini(2,age)],pct(tr.damageMultiplier)]
		"aurora":
			var n=0
			for ally in s.board:
				if ally and ally.hero=="aurora": n+=1
			tr.key="even-formation"
			tr.count=n
			tr.active=n>=2 and n%2==0
			tr.damageMultiplier=1.5 if tr.active else 1.0
			if detail: tr.label="아우로라 %d기 · "%n+("공격력 +50%" if tr.active else "짝수 보너스 미발동")
		"cinderella":
			var top=best_unit("cinderella")
			tr.key="cinderella"
			tr.uid=top.uid if top else null
			tr.active=tr.uid==u.uid
			tr.clock=u.get("clock",0)
			if tr.active: tr.damageMultiplier=F.CINDERELLA.top
			if detail:
				var left=ceili((12-tr.clock)/(3.0 if buff("midnight")>0 else 1.0))
				tr.label="진짜 신데렐라 · 공격력 +50%% · 종까지 %d회"%left if tr.active else "진짜 신데렐라 아님"
		"zeke":
			tr.key="last-quarter"
			tr.active=s.enemies.any(func(e):return e.hp>0 and e.progress>=PATH_LENGTH*.75)
			tr.damageMultiplier=1.4 if tr.active else 1.0
			tr.label="광폭 · 공격력 +40%" if tr.active else "광폭 미발동"
		"flame_sage":
			tr.key="wildfire"
			tr.active=true
			tr.zoneDamageMultiplier=1.3
			tr.zoneRadiusMultiplier=1.3
			tr.zoneDurationMultiplier=1.3
			tr.label="경로 위 무작위 · 화염장 +30%"
		"avalanche_maid":
			tr.key="random-target"
			tr.active=true
			tr.label="무작위 표적 고정 · 기본 공격력 +50%"
		"storm_sage":
			tr.key="storm-execute"
			tr.active=true
			tr.executeChance=storm_execute_chance(u.rank)
			if detail: tr.label="일반 적 명중마다 즉사 "+pct(tr.executeChance)
		"underdog":
			tr.key="underdog"
			tr.active=s.deck.all(func(id):return H[id].rarity=="C" and not H[id].hidden)
			tr.damageMultiplier=1.0+F.UNDERDOG.bonus if tr.active else 1.0
			tr.label="커먼 편성 · 공격력 +100%" if tr.active else "커먼 편성 미충족"
		"toffee_apple":
			tr.key="toffee-bloom"
			tr.stacks=s.toffeeBlooms
			tr.active=tr.stacks>0
			tr.damageMultiplier=apple_multiplier()
			if detail: tr.label="애플봄 %d회 · 공격력 +%s"%[tr.stacks,pct(tr.damageMultiplier-1)] if tr.active else "애플봄 0회"
		"sunflower":
			tr.key="sunlight"
			tr.sunlight=mini(F.SUNFLOWER.max,s.sunlight)
			tr.active=tr.sunlight>0
			tr.radius=sun_radius()
			if detail: tr.label="햇빛 %d/%d · "%[tr.sunlight,F.SUNFLOWER.max]+("폭발 반경 %d"%tr.radius if tr.active else "폭발 없음")
		"joker":
			tr.key="joker"
			tr.active=true
			tr.color=s.jokerColor
			if detail:
				var n=0
				for c in F.JOKER.colors:
					if s.jokerSeen & joker_bit(c): n+=1
				tr.label="카오스 · 화상·감속·중독·성광·노출" if tr.color=="chaos" else "%s · %d/5색"%[F.JOKER_NAMES[tr.color],n]
		"antropy":
			tr.key="antropy"
			tr.active=true
			tr.label="디버프 무효"
		"cure_master":
			tr.key="cure"
			tr.active=true
			var n=ADJ[index].filter(func(i):return s.board[i]!=null).size() if index>=0 else 0
			if detail: tr.label="자체 무적 · 오라 %d명"%n if n>0 and not cursed and u.disabled<=0 else "자체 무적"
	return tr

# Frozen 2.35^(rank-1) factors to the last binary digit. Native pow differs
# by one ULP on ranks 4–6, enough to reverse two equivalent merge orders.
const RANK_POWER := [1.0,2.35,5.522500000000001,7305894126757610/562949953421312.0,30.498006250000003,71.67031468750001]

func power(u: Dictionary, tr = null) -> float:
	if tr==null: tr=personal_trait(u,-2,false)
	return (unit_hero(u).damage*RANK_POWER[u.rank-1]*(1.0+training(u.hero)*F.TRAINING_STEP)
		*s.meta.get(u.hero,{}).get("power",1)*(1.0+s.relicAttack)*(1.0+s.globalAttack)
		*(1.25 if s.surgeWave==s.wave else 1.0)*tr.damageMultiplier)

func spotlight_factor(key: String, u: Dictionary) -> float:
	if not has_relic("spotlight") or not s.buffSpotlight.has(key): return 1
	return 1.0+RV.spotlight.top*relic_scale("spotlight") if u.uid==s.buffSpotlight[key] else RV.spotlight.rest

func spotlight_target():
	var winner = null
	var highest := -1.0
	for i in CELLS:
		var u = s.board[i]
		if not u: continue
		var dmg = combat_stats(u,i).damage
		if dmg>highest:
			winner=u
			highest=dmg
	return winner

func combat_stats(u: Dictionary,index = -2,detail = false) -> Dictionary:
	if index==-2: index=s.board.find(u)
	var h = unit_hero(u)
	var tr = personal_trait(u,index,detail)
	var bonuses := []
	var power_mod = {"aura":0.0,"ult":0.0,"relic":0.0}
	var speed_mod = {"aura":0.0,"ult":0.0,"other":tr.speedBonus}
	var add_power = func(group, label, v):
		if group=="relic": power_mod.relic+=v
		else: power_mod[group]=maxf(power_mod[group],v)
		if detail: bonuses.append("%s +%d%% 공격력"%[label,roundi(v*100)])
	var add_speed = func(group, label, v):
		if group=="other": speed_mod.other+=v
		else: speed_mod[group]=maxf(speed_mod[group],v)
		if detail: bonuses.append("%s +%d%% 공격 속도"%[label,roundi(v*100)])
	if detail:
		if tr.label: bonuses.append(tr.label)
		if s.globalAttack: bonuses.append("전투 축복 +%d%% 공격력"%roundi(s.globalAttack*100))
		if s.surgeWave==s.wave: bonuses.append("새벽검 +25% 공격력")
	var kinds = {}
	var dragon = 0
	var siren = 0
	var harmony = {"count":0,"damage":0,"speed":0}
	if index>=0:
		for i in ADJ[index]:
			var a = s.board[i]
			if not a: continue
			kinds[a.hero]=true
			if a.get("cursed",false): continue
			var type=H[a.hero].trait.type
			if type=="powerAura": dragon=maxi(dragon,a.rank)
			if type=="hasteAura": siren=maxi(siren,a.rank)
			if a.hero=="harmonious":
				var hs=harmony_strength(i)
				if hs.damage>harmony.damage: harmony=hs
	if dragon: add_power.call("aura","고대 용의 가호",dragon_aura(training("ancient_dragon"),special("ancient_dragon"),rank_support(dragon)))
	if harmony.count:
		add_power.call("aura","조화 %d종"%harmony.count,harmony.damage)
		add_speed.call("aura","조화 %d종"%harmony.count,harmony.speed)
	if buff("harmony")>0:
		var field=harmony_field()
		var spot=spotlight_factor("harmony",u)
		add_power.call("ult","디저트 앙상블",field.damage*spot)
		add_speed.call("ult","디저트 앙상블",field.speed*spot)
	if has_relic("guild") and support_aura(index): add_power.call("relic",R.guild.name,RV.guild.power*relic_scale("guild"))
	if has_relic("constellation") and kinds.size()>=3:
		add_power.call("relic",R.constellation.name,(RV.constellation.four if kinds.size()>=4 else RV.constellation.three)*relic_scale("constellation"))
	if has_relic("banner") and kinds.is_empty() and index>=0: add_power.call("relic",R.banner.name,RV.banner.power*relic_scale("banner"))
	if has_relic("crown") and u.rank>=3: add_power.call("relic",R.crown.name,RV.crown.power*relic_scale("crown"))
	if has_relic("sprout") and u.rank<=2: add_power.call("relic",R.sprout.name,RV.sprout.power*relic_scale("sprout"))
	if has_relic("alchemy") and u.has("mergedWave") and u.mergedWave<=s.wave and s.wave<u.mergedWave+RV.alchemy.waves:
		add_power.call("relic",R.alchemy.name,RV.alchemy.power*relic_scale("alchemy"))
	if has_relic("tide") and s.gauge>=RV.tide.gauge: add_power.call("relic",R.tide.name,RV.tide.power*relic_scale("tide"))
	if has_relic("dream_crystal") and u.hero=="rumi": add_power.call("relic",R.dream_crystal.name,RV.dream_crystal.rumi*relic_scale("dream_crystal"))
	if buff("awaken")>0: add_power.call("ult","각성",F.ULT_BUFF.awaken.power*buff_scale("awaken")*spotlight_factor("awaken",u))
	if buff("radiance")>0: add_power.call("ult","여신강림",F.ULT_BUFF.radiance.power*buff_scale("radiance")*spotlight_factor("radiance",u))
	if unit_form(u)=="trauma":
		add_power.call("ult","트라우마",F.TRAUMA.power)
		add_speed.call("ult","트라우마",F.TRAUMA.speed)
	if u.hero=="cinderella" and buff("midnight")>0 and tr.active: add_speed.call("ult","자정의 기적",F.CINDERELLA.haste)
	if siren: add_speed.call("aura","세이렌의 노래",siren_aura(training("siren"),special("siren"),rank_support(siren)))
	if u.hero=="behemoth" and not u.get("cursed",false) and u.disabled<=0:
		power_mod.aura*=2
		speed_mod.aura*=2
		if detail: bonuses.append("오라 2배")
	if s.oathMods.has("aura"):
		power_mod.aura*=s.oathMods.aura
		speed_mod.aura*=s.oathMods.aura
	if buff("haste")>0: add_speed.call("ult","가속",F.ULT_BUFF.haste.speed*buff_scale("haste")*spotlight_factor("haste",u))
	if buff("march")>0: add_speed.call("ult","은빛 행진",F.ULT_BUFF.march.speed*buff_scale("march")*spotlight_factor("march",u))
	if buff("festive")>0: add_speed.call("ult","성야의 선물",F.ULT_BUFF.festive.speed*buff_scale("festive")*spotlight_factor("festive",u))
	if has_relic("tempo_bell") and s.wave>1:
		add_speed.call("other",R.tempo_bell.name,minf(RV.tempo_bell.cap,RV.tempo_bell.perWave*(s.wave-1)*relic_scale("tempo_bell")))
	if has_relic("chorus") and s.board.filter(func(a):return a and a.hero==u.hero).size()>=RV.chorus.count:
		add_speed.call("other",R.chorus.name,RV.chorus.speed*relic_scale("chorus"))
	if u.hero=="night_rabbit":
		var count=(night_rabbit_targets()-9)/2
		if count: add_speed.call("other","토끼 연계",count*.2)
	var multiplier=(1+power_mod.aura)*(1+power_mod.ult)*(1+power_mod.relic)
	if s.rule=="moonlit" and index in s.moonlit:
		multiplier*=1+trail_rules.moonlit.power
		if detail: bonuses.append("%s +%d%% 공격력"%[trail_rules.moonlit.name,roundi(trail_rules.moonlit.power*100)])
	var speed=(1+speed_mod.other)*(1+speed_mod.aura)*(1+speed_mod.ult)
	var cadence = F.ZONE_CADENCE if H[u.hero].shape=="zone" and u.hero!="flame_sage" else 1.0
	var cooldown = h.interval*cadence/speed
	if detail:
		var crit=unit_crit(u,index)
		if crit: bonuses.append("치명타 %s · 피해 %s"%[pct(crit.chance),pct(crit.damage)])
	return {"damage":power(u,tr)*multiplier,"interval":cooldown+F.ATTACK_WINDUP,"cooldown":cooldown,"range":h.range,
		"radius":h.radius*tr.get("zoneRadiusMultiplier",1),"chainRatio":tr.chainRatio,"extraChain":tr.extraChain,"bonuses":bonuses}

func gold_breath_power(u: Dictionary,delay = 5.0) -> float:
	# Only forecast timer decay for the inspection panel. The actual firing
	# frame reads the live board again, including any intervening upgrades.
	var saved = s
	s = s.duplicate()
	s.waveTime += delay
	s.board = s.board.duplicate(true)
	for a in s.board:
		if a:
			a.disabled=maxf(0,a.disabled-delay)
			if a.uid==u.uid: a.cursed=false
	s.buffs=s.buffs.duplicate()
	for key in s.buffs: s.buffs[key]=maxf(0,s.buffs[key]-delay)
	var future = find_unit(u.uid)
	var amount = combat_stats(future if future else u).damage
	s=saved
	return amount

func reduction_target(u: Dictionary):
	var pick = null
	for i in CELLS:
		var ally=s.board[i]
		if not ally or ally.uid==u.uid: continue
		if not pick or ally.rank<pick.ally.rank or (ally.rank==pick.ally.rank and ally.uid<pick.ally.uid):
			pick={"ally":ally,"i":i}
	return pick

func remember_apple_base(u):
	if u: s.appleBase=combat_stats(u).damage/apple_multiplier()
	elif s.appleBase<=0 and s.bombs: s.appleBase=s.bombs[0].damage/F.APPLEBOMB.factor/apple_multiplier()

func refresh_apples():
	if s.bombs.is_empty(): return
	var source = null
	for a in s.board:
		if a and a.hero=="toffee_apple" and (not source or a.rank>source.rank): source=a
	remember_apple_base(source)
	if s.appleBase<=0: return
	var amount=s.appleBase*apple_multiplier()*F.APPLEBOMB.factor
	var crit=unit_crit(source) if source else null
	for bomb in s.bombs:
		bomb.damage=amount
		if source:
			if crit: bomb.crit=crit.duplicate()
			else: bomb.erase("crit")

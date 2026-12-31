extends "res://combat/tactics.gd"
## Pure presentation queries for live training, adjacent auras and ultimates.
## Never advance either RNG or expire statuses while constructing a preview.

static func training_power(id,level):
	return snappedf(H[id].damage*(1.+level*F.TRAINING_STEP),.01)

static func training_bonus(id,lv):
	match id:
		"frost_witch":return "감속 대상 빙결 %.2f초 · 보스 절반"%witch_freeze(lv,1,1)
		"harmonious":return "조화 1종당 공격력 +%s · 공격 속도 +%s · 앙상블 +%d%%"%[pct((6+lv*.5)*.01),pct((5+lv*.2)*.01),roundi(F.ULT_BUFF.harmony.power*100)+lv*2]
		"aurora":return "환영탄 공격력 %d%%"%roundi(aurora_echo(lv)*100)
		"doom":return "필살기 기본 %d배"%(7+lv)
		"queen":return "성급당 배당 %dG"%queen_income(1,1,lv)
		"siren":return "인접 공격 속도 +%d%%"%roundi(siren_aura(lv,1,1)*100)
		"ancient_dragon":return "인접 공격 +%d%%"%roundi(dragon_aura(lv,1,1)*100)
		"snow_rabbit":return "감속 %d%%"%roundi((F.SNOW_RABBIT.slow+lv*F.SNOW_RABBIT.trainingSlow)*100)
		"guardian":return "세 번째 공격 기절 %.2f초"%guardian_stun(lv,1,1)
		"great_detective":return "일반 노출 +%d%% · 보스 +%d%%"%[8+lv*2,15+lv*2]
		"time_ruler":return "장판 감속 %d%%"%(25+lv*3)
		"santa":return "선물 폭탄 공격력 %d%%"%roundi(santa_gift(lv)*100)
		"time_magician":return "인접 추가 공격 공격력 %d%%"%roundi(magician_echo(lv,1,1)*100)
		"behemoth":return "오라 2배 · 필살기 범위 +%d%%"%roundi(lv*F.CRUSH.trainingRadius*100)
	return ""

static func _slow(v):return pct(minf(.8,v))
static func _taken(v):return pct(minf(F.DAMAGE_TAKEN_CAP,v))

static func _trait_values(id,k,lv,sup,ctl,live):
	match id:
		"snow_rabbit":return [["35%",_slow((F.SNOW_RABBIT.slow+lv*F.SNOW_RABBIT.trainingSlow)*ctl*k)]]
		"siren":return [["15%",pct(siren_aura(lv,k,sup))]]
		"great_detective":return [["8%",_taken((.08+lv*.02)*k*ctl)],["15%",_taken((.15+lv*.02)*k*ctl)]]
		"guardian":return [["0.7초",sec(guardian_stun(lv,k,ctl))]]
		"ancient_dragon":return [["20%",pct(dragon_aura(lv,k,sup))]]
		"phantom":return [["25%",_slow(.25*ctl*k)]]
		"luna":return [["40%",pct(execute_threshold(k))]]
		"time_magician":return [["60%",pct(magician_echo(lv,k,sup))]]
		"time_ruler":return [["25%",_slow((.25+lv*.03)*ctl*k)]]
		"galaxy_whale":return [["40%",_slow(.4*ctl*k)]]
		"harmonious":return [["+6%","+"+pct((.06+lv*.005)*k*sup)],["+5%","+"+pct((.05+lv*.002)*k*sup)]]
		"frost_witch":return [["40%",_slow(.4*ctl*k)],["0.6초",sec(witch_freeze(lv,k,ctl))]]
		"storm_sage":return [["1%",pct(.01*k)]]
		"joker":return [["20%",_slow(F.JOKER.slow*k)]]
		"aurora":return [["75%",pct(aurora_echo(lv))]] if live else []
		"santa":return [["범위와 피해가 2배","범위가 2배, 피해가 "+String.num(santa_gift(lv),2).trim_suffix(".0")+"배"]] if live else []
	return []

static func scaled_tokens(id,k):
	var basic=_trait_values(id,k,0,1.,1.,false)
	var skill=[]
	var buffs=F.ULT_BUFF
	match id:
		"great_detective":skill=[["35%",_taken(.35*k)]]
		"aurora":skill=[["50%",pct(minf(1.,.5*k))]]
		"snow_rabbit":skill=[["2초",sec(2*k)],["50%",_slow(.5*k)]]
		"frost_witch":skill=[["6초",sec(6*k)],["50%",_slow(.5*k)]]
		"storm_sage":skill=[["1.5초",sec(1.5*k)],["60%",_slow(.6*k)]]
		"guardian":skill=[["1.5초",sec(1.5*k)],["3초",sec(3*k)]]
		"lightning_sage":skill=[["1.2초",sec(1.2*k)]]
		"time_ruler":skill=[["6초 동안",sec(6*k)+" 동안"],["2초",sec(2*k)]]
		"siren","ancient_dragon","silver_rabbit","santa","jasmine","harmonious","rumi":
			var seconds=buffs[F.ACTIVE_SKILLS[id]].seconds
			skill=[[sec(seconds),sec(seconds*k)]]
		"time_magician","cinderella","venom":skill=[["10초",sec(10*k)]]
		"luna":skill=[["40%",pct(execute_threshold(k))]]
		"phantom":skill=[["25%",_taken(.25*k)]]
		"cure_master":skill=[["4초",sec(4*k)]]
		"avalanche_maid":skill=[["50%",_slow(.5*k)]]
		"galaxy_whale":skill=[["60%",_slow(.6*k)]]
	return {"trait":basic,"skill":skill}

func live_trait_tokens(u):
	var k=special(u.hero)
	var sup=rank_support(u.rank)
	var ctl=rank_control(u.rank)
	match miracle_form(u):
		"miracle_wing":return [["20%p",pct(.2*k*sup)+"p"]]
		"abyss_wing":return [["25%",_slow(.25*k*ctl)]]
	if u.hero=="storm_sage":return [["1%",pct(storm_execute_chance(u.rank))]]
	return _trait_values(u.hero,k,training(u.hero),sup,ctl,true)

func unit_economy(u):
	if u.hero=="doom":return "합성 시 %dG 즉시 환급"%(F.DOOM_REFUND*u.rank)
	if u.hero=="queen":return "웨이브 종료 시 +%dG · 크림슨 퀸 합계 최대 %dG"%[queen_income(u.rank,s.wave,training("queen")),F.QUEEN_CAP]
	return unit_hero(u).trait.text

func given_effects(u,index):
	if u.get("cursed",false):return ["저주받아 효과 없음"]
	var near=0
	for i in ADJ[index]:
		if s.board[i] and not s.board[i].get("cursed"):near+=1
	var terms=live_trait_tokens(u)
	var n=terms[0][1] if terms else ""
	match u.hero:
		"siren":return ["인접 %d명 공격 속도 +%s"%[near,n]]
		"ancient_dragon":return ["인접 %d명 공격력 +%s"%[near,n]]
		"harmonious":
			var h=harmony_strength(index)
			return ["인접 %d명 · 조화 %d종 · 공격력 +%s · 공격 속도 +%s"%[near,h.count,pct(h.damage),pct(h.speed)]]
		"time_magician":return ["인접 %d명 · 3타마다 추가 공격 %s"%[near,n]]
		"great_detective":return ["맞은 적 받는 피해 +%s (보스 +%s)"%[n,terms[1][1]]]
		"guardian":return ["3타마다 기절 "+n]
		"frost_witch":return ["감속 %s · 느려진 적 빙결 %s"%[n,terms[1][1]]]
		"snow_rabbit","time_ruler","phantom","galaxy_whale":return ["감속 "+n]
		"storm_sage":return ["일반 적 명중마다 즉사 "+n]
		"queen","doom":return [unit_economy(u)]
		"luna":return ["처형 기준 체력 "+n]
		"behemoth":return ["오라 2배"]
	return []

static func digits(n) -> String:
	var text=str(roundi(n))
	for i in range(text.length()-3,0,-3):text=text.insert(i,",")
	return text

static func _whole(v):return digits(v*100)+"%"
static func _crowd(radius,n):
	return "적이 가장 밀집한 반경 %s의 %s"%[str(radius),("적 %d명"%n if n else "적")]

func _view(e):
	if not e.has("statusEffects"):
		return {"burn":e.get("burnTime",0)>0,"controlled":maxf(e.get("controlTime",0),maxf(e.get("stun",0),e.get("freeze",0)))>0,"divine":e.get("divine",0) if e.get("divineTime",0)>0 else 0}
	var v={"burn":false,"controlled":false,"divine":0}
	for status in e.statusEffects:
		if status.until-s.time<=1e-9:continue
		match status.type:
			"burn":v.burn=true
			"freeze","stun":v.controlled=true
			"divine":v.divine+=status.amount
	return v

func _bonus(n,total,hint):
	return {"on":n>0,"label":("강화" if n==total else "강화 %d명"%n) if n else "강화 미발동","hint":"" if n else hint}

func _alive_boss(list):
	for e in list:
		if e.boss and e.hp>0:return e
	return null

func _vs_boss(list,seconds,kind="stun"):
	var b=_alive_boss(list)
	if b and aura_mods(b).control.has(kind):return "(보스 면역)"
	var repeat=F.ULT_CONTROL_REPEAT if b and b.get("ultControl",0)-s.time>1e-9 else 1.
	return "(보스 %s)"%sec(seconds*F.BOSS_CONTROL_SCALE*repeat) if b else ""

func _pushed(list,distance):
	return digits(distance)+"만큼"+("(보스 %s)"%digits(distance*F.BOSS_PUSH_SCALE) if _alive_boss(list) else "")

func _overlap(out,key,fields):
	var names=[]
	for row in [["awaken","ancient_dragon"],["radiance","jasmine"],["haste","siren"],["march","silver_rabbit"],["festive","santa"],["harmony","harmonious"]]:
		var k=row[0]
		if k==key or buff(k)<=0:continue
		for stat in fields:
			var value=F.ULT_BUFF[k].get(stat,0)*buff_scale(k)
			if k=="harmony":value=harmony_field()["damage" if stat=="power" else "speed"]
			if value>0:names.append("%s(%s +%s)"%[H[row[1]].skill.name,"공격력" if stat=="power" else "공격 속도",_whole(value)])
	if names:out.append("지금 걸린 %s와 겹치면 더 큰 쪽만 적용됩니다."%", ".join(names))

func _freed_count(out):
	var n=s.board.filter(func(a):return a and (a.get("disabled",0)>0 or a.get("cursed",false))).size()
	if n:out.append("지금 기절·저주 상태인 동료 %d명."%n)

func _buff_amount(v,target):
	if target:
		return "%s(최고 공격력 %s 1기), %s(나머지)"%[_whole(v*(1+RV.spotlight.top*relic_scale("spotlight"))),H[target.hero].name,_whole(v*RV.spotlight.rest)]
	return _whole(v)

func _poison_extras(targets):
	var amounts=[]
	for e in targets:
		var effects=[]
		if e.has("statusEffects"):effects=e.statusEffects.filter(func(a):return a.until-s.time>1e-9)
		elif e.get("poison",0)>0 and e.get("poisonTime",0)>0:
			var power_value=H.mushroom_king.damage*s.meta.get("mushroom_king",{}).get("power",1)*(1+s.relicAttack)
			effects=[{"type":"poison","amount":e.poison,"until":s.time+e.poisonTime,"power":power_value}]
		var stacks=0
		var extra=0.
		for info in select_poison(effects):
			stacks+=info.stacks
			extra+=info.stacks*info.effect.power*F.POISON_POWER_RATIO*maxf(0.,info.effect.until-s.time)
		if stacks>=20:amounts.append(roundi(.3*extra*poison_amp()))
	return amounts

func _quake_info(group,near,k,scale):
	var stun=(3. if near else 1.5)*k*scale
	return "%s 밀쳐내며 %s간%s 기절시킵니다"%[_pushed(group,(320 if near else 160)*k),sec(stun),_vs_boss(group,stun)]

## 필살기를 썼을 때 실제로 쓰이는 공격력. 별빛을 먼저 치르므로, 별빛이 많을 때 강해지는 유물은 치른 뒤의 값으로 셈한다.
func paid_damage(id,u):
	var before=[s.gauge,s.gold]
	var spent=s.gauge if H[id].skill.type=="starfall" else skill_cost(id)
	s.gold-=H[id].skill.get("goldCost",0)
	s.gauge-=spent
	if has_relic("lantern"):add_gauge(spent*RV.lantern.refund*relic_scale("lantern"))
	if s.sandStore>0:add_gauge(s.sandStore)
	var power=combat_stats(u).damage
	s.gauge=before[0]
	s.gold=before[1]
	return power

func cast_preview(id):
	var u=best_unit(id)
	if not u:return null
	var h=H[id]
	var dream=rumi_dream(u)
	var type="dream" if dream else h.skill.type
	var base=paid_damage(id,u)
	var k=special(id)
	var scale=rank_control(u.rank)
	var foes=s.enemies.filter(func(e):return e.hp>0)
	var out=[]
	var info={"rank":u.rank,"lines":out}
	var boost=null
	var b=F.ULT_BUFF
	var hit=func(v):return digits(v*base)+" 피해"
	var dur=func(v,key=""):return sec(duration(v*k,key))
	var target=spotlight_target() if not dream and F.ACTIVE_SKILLS.get(id,"") in b and has_relic("spotlight") else null
	var burn_rate=base*F.BURN.skill*(1+RV.ember.burn*relic_scale("ember") if has_relic("ember") else 1)
	var burn_text="%d초간 화상(초당 %s 피해)"%[F.BURN.skillSeconds,digits(burn_rate)]
	var poison_text=func(stacks):return "12초간 중독 %d중첩(중첩당 초당 %s 피해)"%[stacks,digits(base*F.POISON_POWER_RATIO*poison_amp())]
	match type:
		"miracle_eclose":
			var n=pending_miracles().size()
			info.name=h.skill.name
			if n:out.append_array(["라바·코쿤 %d기가 각각 50%% 확률로 미라클윙 또는 어비스윙으로 우화합니다."%n,"성급과 훈련은 유지됩니다."])
			else:out.append("우화할 라바·코쿤이 없습니다.")
			boost={"on":n>0,"label":"우화 %d기"%n if n else "우화 없음","hint":""}
		"deathhand":
			info.name=h.skill.name
			var hand=F.DEATHHAND
			var counts=area_targets(hand.radius).targets.map(func(e):return debuff_types(e).size())
			var low=counts.min() if counts else 0
			var high=counts.max() if counts else 0
			var damage_range=digits(base*(hand.base+hand.perDebuff*low))
			if low!=high:damage_range+="~"+digits(base*(hand.base+hand.perDebuff*high))
			out.append("%s에게 %s 피해를 줍니다."%[_crowd(hand.radius,counts.size()),damage_range])
			var n=str(low) if low==high else "%d~%d"%[low,high]
			boost={"on":high>0,"label":"강화 %s종"%n if high else "강화 미발동","hint":"" if high else "디버프가 걸린 적에게는 효과가 강화되어 1종마다 %s 피해를 더 줍니다."%digits(base*hand.perDebuff)}
		"dream":
			var phases=F.RUMI_DREAM.phases
			var total=phases.reduce(func(v,e):return v+e.factor,0)
			info.name=F.RUMI_DREAM.name
			out.append("적 전체에게 %s를 %d번 준 뒤 마지막에 %s를 줍니다(합계 %s)."%[hit.call(phases[0].factor),phases.size()-1,hit.call(phases.back().factor),hit.call(total)])
		"echo":out.append("%s간 모든 동료가 기본 공격 시 공격력 %s의 추가 공격을 1회 더 가합니다."%[dur.call(b.echo.seconds,"echo"),_buff_amount(b.echo.ratio*scale*chapter_ult_factor("echo"),target)])
		"haste","awaken","march","gift","goddess","harmony":
			var key=F.ACTIVE_SKILLS[id]
			var field=b[key]
			var chapter_scale=chapter_ult_factor(key)
			var span=dur.call(field.seconds,key)
			if type=="gift":out.append("전장이 가득 차 편성된 동료 중 무작위 1명이 1성으로 대기열에 들어갑니다." if free_cell()<0 else "편성된 동료 중 무작위 1명을 전장에 1성으로 소환합니다.")
			if type=="goddess":out.append("적 전체에게 %s를 주고 모든 동료의 기절과 저주를 해제합니다."%hit.call(5))
			if key=="harmony":
				var offset=training(id)*.02
				out.append("%s간 모든 동료의 공격력이 %s, 공격 속도가 %s 증가합니다."%[span,_buff_amount((field.power+offset)*k*scale*chapter_scale,target),_buff_amount((field.speed+offset)*k*scale*chapter_scale,target)])
				_overlap(out,key,["power","speed"])
			elif key in ["awaken","radiance"]:
				out.append("%s간 모든 동료의 공격력이 %s 증가합니다."%[span,_buff_amount(field.power*scale*chapter_scale,target)])
				if type=="goddess":_freed_count(out)
				_overlap(out,key,["power"])
			else:
				var suffix=" 증가하며, 기본 공격 시 6초간 성광 %d중첩을 부여합니다."%int(chapter_ult_factor("march")) if key=="march" else " 증가합니다."
				out.append("%s간 모든 동료의 공격 속도가 %s"%[span,_buff_amount(field.speed*scale*chapter_scale,target)]+suffix)
				_overlap(out,key,["speed"])
		"glassfall":
			out.append("적 전체에게 %s를 줍니다."%hit.call(F.CINDERELLA.ult))
			out.append("%s간 진짜 신데렐라의 공격 속도가 %s 증가하고, 4번째 기본 공격마다 자정의 종을 울립니다."%[dur.call(10),_whole(F.CINDERELLA.haste)])
		"trauma":
			out.append("적 전체에게 %s를 줍니다."%hit.call(4))
			out.append("%s간 전장의 시간의마술사가 트라우마로 변신해 공격력이 %s, 공격 속도가 %s 증가합니다."%[dur.call(10,"trauma"),_whole(F.TRAUMA.power),_whole(F.TRAUMA.speed)])
		"ice_court":
			var winter=sec(winter_duration(u))
			out.append("적 전체에게 %s를 주고 %s간 %s 감속과 노출(받는 피해 +%s)을 부여합니다."%[hit.call(9),winter,_whole(minf(.8,F.WINTER_COURT.slow*scale*k)),_whole(F.WINTER_EXPOSURE)])
			out.append("%s 동안 적이 쓰러지면 주변 일반 적을 %s간 빙결시킵니다."%[winter,sec(F.WINTER_COURT.killFreeze)])
		"starfall":out.append("별빛 %d을 모두 소모해 체력이 가장 높은 적에게 %s를 줍니다."%[floori(s.gauge),hit.call(F.STARFALL_FACTOR*s.gauge)])
		"mirror":out.append("체력이 가장 높은 적에게 5초간 거울을 걸고, 끝날 때 %s와 그동안 대상이 받은 피해의 %s를 추가로 줍니다."%[hit.call(12),_whole(mirror_ratio(u))])
		"royal":
			var enemy=highest_hp()
			var view=_view(enemy) if enemy else null
			var hot=view!=null and (view.burn or view.divine>=3)
			boost=_bonus(int(hot),1,"대상이 화상 또는 성광 3중첩 상태이면 강화되어 %s가 됩니다."%hit.call(48))
			out.append("체력이 가장 높은 적에게 %s를 줍니다."%hit.call(48 if hot else 24))
		"freeze":
			var delay=2*k*scale
			out.append("적 전체에게 %s를 주고 %s간%s 빙결시키며, %d초간 %s 감속시킵니다."%[hit.call(3),sec(delay),_vs_boss(foes,delay,"freeze"),F.SNOW_RABBIT.seconds,_whole(minf(.8,F.SNOW_RABBIT.skillSlow*scale*k))])
		"avalanche","combust":
			var ice=type=="avalanche"
			var condition="기절·빙결" if ice else "화상"
			var high=hit.call(12 if ice else 10)
			var n=foes.filter(func(e):return _view(e)["controlled" if ice else "burn"]).size()
			boost=_bonus(n,foes.size(),"%s 상태인 적에게는 효과가 강화되어 %s를 줍니다."%[condition,high])
			var onset="%s 상태인 %d명에게 %s, 나머지에게 %s"%[condition,n,high,hit.call(4)] if n>0 and n<foes.size() else "적 전체에게 "+(high if n else hit.call(4))
			out.append(onset+"를 주고 "+("4초간 %s 감속시킵니다."%_whole(minf(.8,.5*k)) if ice else burn_text+"을 부여합니다."))
		"dragon":out.append("%s에게 %s를 주고 %s을 부여합니다."%[_crowd(180,area_targets(180).targets.size()),hit.call(14),burn_text])
		"inferno":
			boost=_bonus(int(crisis()),1,"코어 생명력이 절반 미만이면 강화되어 %s가 됩니다."%hit.call(14))
			out.append("적 전체에게 %s를 주고 %s을 부여합니다."%[hit.call(14 if crisis() else 7),burn_text])
		"plague":
			var amounts=_poison_extras(foes)
			boost=_bonus(amounts.size(),foes.size(),"이미 중독 20중첩 이상인 적에게는 효과가 강화되어 기존 중독의 남은 피해 30%를 즉시 추가로 줍니다.")
			out.append("적 전체에게 %s를 주고 %s을 부여합니다."%[hit.call(3),poison_text.call(8)])
			if amounts:
				var val="기존 중독의 남은 피해 30%%인 %s 피해를"%digits(amounts[0]) if amounts.min()==amounts.max() else "각자 기존 중독의 남은 피해 30%를"
				out.append("이미 중독 20중첩 이상인 %d명에게 %s 즉시 추가로 줍니다."%[amounts.size(),val])
		"expose":out.append("적 전체에게 %s를 주고 10초간 노출(받는 피해 +%s)을 부여합니다."%[hit.call(3),_whole(detective_exposure(u))])

		"quake":
			var late=foes.filter(func(e):return e.progress>=PATH_LENGTH*2./3.)
			var rest=foes.filter(func(e):return e.progress<PATH_LENGTH*2./3.)
			boost=_bonus(late.size(),foes.size(),"코어 근처(경로 마지막 1/3)의 적에게는 효과가 강화되어 %s만큼 밀쳐내며 %s간 기절시킵니다."%[digits(320*k),sec(3*k*scale)])
			if late and rest:
				out.append("적 전체에게 %s를 줍니다."%hit.call(F.QUAKE_FACTOR))
				out.append("코어 근처 %d명을 %s."%[late.size(),_quake_info(late,true,k,scale)])
				out.append("나머지를 %s."%_quake_info(rest,false,k,scale))
			else:out.append("적 전체에게 %s를 주고 %s."%[hit.call(F.QUAKE_FACTOR),_quake_info(foes,not late.is_empty(),k,scale)])
		"nightmare":
			out.append("적 전체에게 %s를 주고 %s 밀쳐냅니다."%[hit.call(4),_pushed(foes,220*k)])
			out.append("6초간 노출(받는 피해 +%s)과 %s을 부여합니다."%[_whole(minf(F.DAMAGE_TAKEN_CAP,.25*k*scale)),poison_text.call(4)])
		"rewind":
			var stun=2*k*scale
			var back=6*k
			var boss_text="(보스 %s)"%sec(back*F.BOSS_PUSH_SCALE) if _alive_boss(foes) else ""
			out.append("적 전체를 %s 동안 이동하는 거리만큼%s 되돌리고 %s를 주며, %s간%s 기절시킵니다."%[sec(back),boss_text,hit.call(3),sec(stun),_vs_boss(foes,stun)])
		"vortex","singularity":
			var slow="4초간 %s 감속시킵니다"%_whole(minf(.8,.6*k))
			if type=="vortex":
				var stun=1.5*k*scale
				out.append("적 전체를 앞쪽으로 끌어당겨 %s를 주고 %s간%s 기절시키며, %s."%[hit.call(5),sec(stun),_vs_boss(foes,stun),slow])
			else:
				var marks=foes.map(func(e):return _view(e).divine)
				var low=marks.min() if marks else 0
				var high=marks.max() if marks else 0
				var factor=func(n):return F.WHALE.factor*(1.+F.WHALE.perMark*n)
				var count=marks.filter(func(m):return m>0).size()
				boost=_bonus(count,foes.size(),"성광 상태인 적에게는 효과가 강화되어 성광을 모두 소모하고 1중첩당 %s를 더 줍니다."%hit.call(F.WHALE.factor*F.WHALE.perMark))
				var range_text=digits(base*factor.call(low))+"~" if low!=high else ""
				out.append("적 전체를 앞쪽으로 끌어당겨 %s%s%s를 주며, %s."%["성광을 모두 소모하고 " if high else "",range_text,hit.call(factor.call(high)),slow])
		"execute":
			var order=foes.duplicate()
			order.sort_custom(func(a,e):
				if (a.boss!=null)!=(e.boss!=null):return a.boss!=null
				return a.maxHp>e.maxHp if a.maxHp!=e.maxHp else a.uid<e.uid)
			var first=order.slice(0,5)
			var threshold=execute_threshold(k)
			var low=first.filter(func(e):return float(e.hp)/e.maxHp<=threshold).size()
			var high=first.size()-low
			var rate=_whole(threshold)
			boost=_bonus(low,first.size(),"체력 %s 이하인 적에게는 효과가 강화되어 %s를 줍니다."%[rate,hit.call(30)])
			if not first:out.append("보스를 우선으로 최대 5명에게 %s를 줍니다."%hit.call(16))
			elif low and high:out.append("체력 %s 이하 %d명에게 %s, 나머지 %d명에게 %s를 줍니다."%[rate,low,hit.call(30),high,hit.call(16)])
			else:out.append("보스를 우선으로 %d명에게 %s를 줍니다."%[first.size(),hit.call(30 if low else 16)])
			out.append("적을 처치할 때마다 대상 1명을 추가합니다(추가 최대 5명 · 기본 대상 포함 총 최대 10명).")
		"flurry":
			var count=night_rabbit_targets()
			out.append("가장 앞선 적 %d명에게 %s를 줍니다(최대 %d명)."%[mini(count,foes.size()),hit.call(9),count] if foes else "가장 앞선 적부터 최대 %d명에게 %s를 줍니다."%[count,hit.call(9)])
		"thunder":
			var stun=1.2*k*scale
			out.append("적 전체에게 %s를 주고 %s간%s 기절시킵니다."%[hit.call(F.THUNDER_FACTOR),sec(stun),_vs_boss(foes,stun)])
		"fortune":out.append("적 전체에게 %s를 줍니다."%hit.call(fortune_factor(s.gold-h.skill.get("goldCost",0),training(id))))
		"dividend":
			out.append("적 전체에게 %s를 주고 즉시 %dG를 획득합니다."%[hit.call(4),F.QUEEN_TAX])
			var gold=roundi(wave_income()*.5)
			out.append("이번 웨이브 종료 시 추가 골드 %dG는 이미 적용 중입니다."%gold if s.edictWave==s.wave else "이번 웨이브 종료 시 %dG를 추가로 획득합니다."%gold)
		"crush":out.append("무작위 적과 그 주변에 %s초 간격으로 %d회, 각 %s를 줍니다."%[str(F.CRUSH.gap),F.CRUSH.hits,hit.call(F.CRUSH.factor)])
		"bigshow":out.append("적 전체에게 %s를 주고 모든 동료를 %s초간 기절시킵니다."%[hit.call(F.UNDERDOG.factor),str(F.UNDERDOG.stun)])
		"solarflare":
			var n=mini(F.SUNFLOWER.max,s.sunlight)
			out.append("햇빛 %d중첩을 모두 소모해 적 전체에게 %s를 줍니다."%[n,hit.call(F.SUNFLOWER.base+F.SUNFLOWER.per*n)])
		"roulette":
			if s.jokerColor=="chaos" or joker_ready():
				info.name=skill_name(id)
				info.cost=skill_cost(id)
				out.append("적 전체에게 %s를 줍니다(카오스 유지)."%hit.call(F.JOKER.chaosRoulette) if s.jokerColor=="chaos" else "적 전체에게 %s를 주고 카오스가 되어, 이후 기본 공격 시 5가지 디버프를 모두 부여합니다."%hit.call(F.JOKER.chaosRoulette))
			else:out.append("적 전체에게 %s를 주고 %s을 뺀 네 색 중 하나로 무작위로 바꿉니다."%[hit.call(F.JOKER.roulette),F.JOKER_NAMES[s.jokerColor].split(" · ")[0]])
		"applebomb":
			out.append("경로 위 무작위 위치에 사과 폭탄을 설치합니다(지금 %d/%d개)."%[s.bombs.size(),F.APPLEBOMB.max])
			out.append("적이 다가오면 폭발해 반경 %d 범위에 %s를 줍니다."%[F.APPLEBOMB.radius,hit.call(F.APPLEBOMB.factor)])
			out.append("시전한 토피애플이 %s초간 기절합니다."%str(F.APPLEBOMB.stun))
		"requiem":
			out.append("적 전체의 모든 디버프를 해제하고 %s를 줍니다."%hit.call(F.REQUIEM.factor))
			var n=foes.filter(func(e):return debuff_count(e)>0).size()
			if n:out.append("지금 디버프가 걸린 적 %d명."%n)
		"lemonade":
			out.append("모든 동료의 기절과 저주를 해제하고 %s간 무적 상태로 만듭니다."%dur.call(F.LEMONADE.seconds*chapter_ult_factor("lemonade")))
			_freed_count(out)
		"armageddon":
			var pick=reduction_target(u)
			if not pick:out.append("소멸할 동료가 없습니다.")
			else:
				var title="%s %d성"%[H[pick.ally.hero].name,pick.ally.rank]
				out.append(title+"은 무적이라 소멸하지 않습니다." if invincible(pick.i) else "지금 소멸하는 동료: "+title+".")
			out.append("%s에게 %s를 줍니다."%[_crowd(F.ARMAGEDDON.radius,area_targets(F.ARMAGEDDON.radius).targets.size()),hit.call(F.ARMAGEDDON.factor)])
		"ultimate_breath":
			var g=F.GOLD_DRAGON
			var remaining=maxf(0,s.goldCharge.ends-s.time) if charging(u) else g.charge
			var opening=s.waveTime+remaining<g.opening-1e-9
			var projected=gold_breath_power(u,remaining)
			var count=area_targets(g.radius).targets.size()
			boost=_bonus(int(opening),1,"웨이브 시작 후 %d초 안에 쓰면 강화되어 %s 피해가 됩니다."%[g.opening-g.charge,digits(projected*(1+g.bonus)*g.factor)])
			out.append("%s 뒤 %s에게 %s 피해를 줍니다."%[sec(remaining),_crowd(g.radius,count),digits(projected*g.factor)])
			out.append("힘을 모으는 동안 기본 공격을 하지 않습니다.")
		"venomplague":
			out.append("적 전체에게 %s를 주고 %s을 부여합니다."%[hit.call(F.VENOM_PLAGUE.factor),poison_text.call(F.VENOM_PLAGUE.stacks)])
			out.append("%s간 적이 받는 화상·중독 피해가 %s배가 됩니다."%[dur.call(F.VENOM_PLAGUE.seconds),str(1.+F.VENOM_PLAGUE.amp).trim_suffix(".0")])
		_:out.append(h.skill.text)
	if boost:info.boost=boost
	return info

class_name GardenEconomy
extends "res://core/almanac.gd"
## Shared reward and cost rules. Unlock thresholds use the retained milestone
## of old accounts. Reward curves use the stage actually reached.

const Battle = preload("res://combat/battle.gd")
const SAVE_KEY := Edition.SAVE_KEY
const STAGE_REV := Edition.STAGE_REV

static func calendar(now: int) -> Dictionary:
	var day=Time.get_date_string_from_unix_time((now+9*HOUR)/1000)
	var periods={}
	for kind in ["pickup","guardian","draft","event","rush"]: periods[kind]=period(kind,now)
	var pool=hero_pool("UR",false)
	return {"day":day,"week":periods.draft.id,"weekNo":periods.draft.index,"month":periods.rush.id,
		"guardian":hidden[posmod(periods.guardian.index,hidden.size())],"pickup":pool[posmod(periods.pickup.index,pool.size())],"periods":periods}

static func guardian_slots(id: String,now: int,count=2) -> Array:
	var slots=[]
	if not id in hidden: return slots
	var p=period("guardian",now)
	var offset=posmod(hidden.find(id)-p.index,hidden.size())
	if not PUBLIC:
		for i in count:
			var idx=p.index+offset+i*hidden.size()
			slots.append({"start":_month_start(idx),"end":_month_start(idx+1)})
		return slots
	var span=G.TEMPO.guardianHours*HOUR
	for i in count:
		var at=p.start+(offset+i*hidden.size())*span
		slots.append({"start":at,"end":at+span})
	return slots

static func fmt(n) -> String:
	var num=str(floori(absf(n)))
	var i=num.length()-3
	while i>0:
		num=num.insert(i,",")
		i-=3
	return ("-" if n<0 else "")+num

static func _price(amount: float) -> int:
	return ceili(amount) if is_finite(amount) and amount<=SAFE_INT else SAFE_INT+1

static func duplicate_cost(enhance):
	return _price(pow(T.duplicateGrowth,enhance))

static func enhance_multiplier(e) -> float:
	return 1+T.enhanceStep*e

static func special_multiplier(e) -> float:
	return 1+T.specialStep*floori(float(e)/T.specialEvery)

static func level_cost(level) -> int:
	return _price(T.levelCostBase*pow(T.levelCostGrowth,level-1))

static func relic_level(entry) -> int:
	return entry.enhance+1 if entry and entry.owned else 0

static func relic_scale(lv) -> float:
	return 1+G.RELIC_LEVEL_STEP*maxi(0,lv-1)

static func relic_cost(grade,enhance) -> int:
	var list=G.RELIC_COST_STEP
	var last=list.size()-1
	var at=maxi(0,enhance)
	var base=list[at] if at<=last else list[last]+14*(at-last)
	return maxi(1,roundi(base*G.RELIC_COST_MULT.get(grade,1)))

static func relic_phase(enhance: int) -> String:
	return "early" if enhance<4 else ("mid" if enhance<9 else "late")

static func relic_points(id: String,entry) -> float:
	return G.COLLECTION_WEIGHT[R[id].rarity]*(relic_level(entry)+G.COLLECTION_OWN_BONUS) if entry and entry.owned else 0.0

static func collection_points(relics) -> float:
	var n=0.0
	for id in R: n+=relic_points(id,relics.get(id))
	return n

static func collection_bonus(relics) -> float:
	return collection_points(relics)/G.COLLECTION_POINTS_PER_PERCENT/100.0

static func legacy_crit_cost(lv) -> float:
	return ceil(400*pow(1.09,mini(lv,27))*pow(1.15,maxi(0,mini(lv,38)-27))*pow(1.2,maxi(0,lv-38)))

static func _resampled_cost(lv) -> int:
	var a=lv*38.0/30
	var b=(lv+1)*38.0/30
	var price=0.0
	for i in range(floori(a),ceili(b)):
		price+=maxf(0,minf(b,i+1)-maxf(a,i))*legacy_crit_cost(i)
	return _price(price-1e-8)

static func crit_bed_cost(lv) -> int:
	if lv<30: return _resampled_cost(lv)
	var b=T.beds.crit
	var tail=legacy_crit_cost(b.resampleFrom+lv-b.knee2)*b.afterSoftCapPrice
	var t=minf(1,(lv-b.knee2+1.0)/b.priceTransition)
	var blend=t*t*(3-2*t)
	var anchor=_resampled_cost(b.knee2-1)/(legacy_crit_cost(b.resampleFrom-1)*b.afterSoftCapPrice)
	return _price(tail*pow(anchor,1-blend)-1e-8)

static func bed_cost(id,lv) -> int:
	if id=="crit": return crit_bed_cost(lv)
	var b=T.beds[id]
	var rise=b.get("rise",b.knee)
	var k=b.get("knee2",SAFE_INT)
	return _price(b.base*pow(b.growth,mini(lv,rise))*pow(b.steep,maxi(0,mini(lv,k)-rise))*pow(b.get("steep2",b.steep),maxi(0,lv-k)))

static func bed_open(id,cleared) -> bool:
	return cleared>=T.beds[id].unlock

static func bed_effect(id,lv):
	match id:
		"rose": return .01*lv
		"spring": return 120+lv
		"seed": return 2*lv
		"crit": return .05+.005*lv
		"critDamage": return 1.5+.02*lv
		"stardust": return .01+.01*lv
	return 0

static func crit_stats(beds,cleared) -> Dictionary:
	return {"chance":bed_effect("crit",beds.get("crit",0) if bed_open("crit",cleared) else 0),
		"damage":bed_effect("critDamage",beds.get("critDamage",0) if bed_open("critDamage",cleared) else 0)}

static func stardust_bonus(beds,cleared) -> float:
	return bed_effect("stardust",beds.get("stardust",0)) if bed_open("stardust",cleared) else 0.0

static func hero_multiplier(entry,beds) -> float:
	return (1+bed_effect("rose",beds.get("rose",0)))*enhance_multiplier(entry.enhance)

static func combat_power(id,entry,beds,relic_bonus=0.0) -> int:
	if not H.has(id) or not entry or not entry.owned: return 0
	return roundi(G.POWER_BASE*G.POWER_RARITY[H[id].rarity]*G.POWER_FACTOR.get(id,1)*hero_multiplier(entry,beds)*
		(1+relic_bonus)*(1+G.POWER_SPECIAL_SHARE*(special_multiplier(entry.enhance)-1)))

static func power_of(p,id) -> int:
	return combat_power(id,p.heroes[id],p.beds,collection_bonus(p.relics))

static func team_power(p,deck=null) -> int:
	var total=0
	var bonus=collection_bonus(p.relics)
	for id in (deck if deck!=null else p.deck): total+=combat_power(id,p.heroes[id],p.beds,bonus)
	return total

static func dispatch_slots(cleared) -> int:
	var slots=0
	for stage in G.DISPATCH_UNLOCK_STAGES:
		if cleared>=stage: slots+=1
	return slots

static func dispatch_reward(power,cleared) -> Dictionary:
	var base=(32+20*(log(1+power/500.0)/log(2.0)))*(1+level_of(cleared)*T.dispatchStageStep)
	return {"dust":floori(base*T.dispatchDust),"dreams":maxi(1,floori(base*T.dispatchDreams))}

static func dispatch_dust(dust,beds,cleared) -> int:
	return floori(dust*(1+stardust_bonus(beds,cleared)))

static func stage_reward(stage) -> int:
	var lv=level_of(stage)
	var base=T.firstClearBase+T.firstClearStep*lv
	return roundi(base*minf(3,1+lv/15.0)*span_at(stage)) if PUBLIC else base

static func stage_dust(stage,won,first,wave=0) -> int:
	if not PUBLIC:return 40+8*level_of(stage) if won else 12
	var dust=60+16*level_of(stage)
	return (roundi(dust*3*span_at(stage)) if first else dust) if won else roundi(dust*mini(wave,5)/6.0*.5)

static func idle_reward(p,now) -> int:
	var elapsed=clampi(now-p.idleAt,0,T.idleHours*HOUR)
	return floori(elapsed/float(HOUR)*(T.idleDustPerHour+level_of(p.cleared)*T.idleDustStep)*(1+stardust_bonus(p.beds,unlock_stage(p))))

static func relic_tier(draws) -> int:
	return maxi(0,floori(log(1+draws*(T.relicThresholdGrowth-1)/T.relicThresholdBase)/log(T.relicThresholdGrowth)+1e-12))

static func relic_threshold(tier) -> int:
	return _price(T.relicThresholdBase*(pow(T.relicThresholdGrowth,tier)-1)/(T.relicThresholdGrowth-1))

static func relic_rates_at(q: float) -> Array:
	var ur=.0005+.0195*q
	var sr=.0045+.1355*q
	var r=.035+.255*q
	return [1-r-sr-ur,r,sr,ur]

static func relic_tier_rates(tier) -> Array:
	return relic_rates_at(float(tier)/(tier+T.relicProbabilityHalf))

static func relic_rates(draws) -> Array:
	return relic_tier_rates(relic_tier(draws))

static func rate_index(rates,value) -> int:
	var acc=0.0
	for i in rates.size():
		acc+=rates[i]
		if value<acc: return i
	return rates.size()-1

static func late_open(cleared) -> bool:
	return cleared>=C.LATE_UNLOCK_STAGE

static func hero_pool(grade,opened=true) -> Array:
	if opened: return roster[grade].duplicate()
	return roster[grade].filter(func(id):return not id in C.LATE_COMPANIONS)

static func draw_character(p,seasonal,guardian,pickup=null,opened=true,min_sr=false,boost=false) -> String:
	var v=roll(p)
	var rates=T.heroRates
	if boost:
		rates=T.heroRates.duplicate()
		rates[0]-=rates[3]
		rates[3]*=2
	var rarity=C.RARITIES[rate_index(rates,v)]
	if min_sr: rarity="SR" if v<rates[2]/(rates[2]+rates[3]) else "UR"
	if rarity=="UR" and seasonal and roll(p)<.5 and (opened or guardian not in C.LATE_COMPANIONS): return guardian
	if rarity=="UR" and not seasonal and pickup and roll(p)<.5: return pickup
	return rand_item(p,hero_pool(rarity,opened))

static func draw_relic(p,draws) -> String:
	var grade=C.RARITIES[rate_index(relic_rates(draws),roll(p))]
	return rand_item(p,R.keys().filter(func(id):return R[id].rarity==grade))

static func basket_ms() -> int:
	return int(T.basketHours*HOUR)

static func basket_state(p,now) -> Dictionary:
	var elapsed=maxi(0,now-p.basket.at)
	var ready=mini(T.basketMax,elapsed/basket_ms())
	var full=ready>=T.basketMax
	return {"ready":ready,"full":full,"nextIn":0 if full else basket_ms()-elapsed%basket_ms(),"next":p.basket.next}

static func bond_need(level) -> int:
	return 0 if level>=G.BOND_MAX else G.BOND_STEPS[level]

static func gift_points(id,gift) -> int:
	return G.FAVORITE_POINTS if G.FAVORITE[id]==gift else G.GIFT_POINTS

static func add_bond(entry,points) -> int:
	var before=entry.bond
	entry.bondXp+=points
	while entry.bond<G.BOND_MAX and entry.bondXp>=bond_need(entry.bond):
		entry.bondXp-=bond_need(entry.bond)
		entry.bond+=1
	if entry.bond>=G.BOND_MAX:
		entry.bond=G.BOND_MAX
		entry.bondXp=0
	return entry.bond-before

static func light_star(library):
	if library.index>=G.CONSTELLATIONS.size(): return null
	var c=G.CONSTELLATIONS[library.index]
	library.stars+=1
	var stars=library.stars
	var total=c.stars.size()
	var completed=c.id if stars==total else null
	if completed:
		library.unlocked.append(completed)
		library.index+=1
		library.stars=0
	return {"constellation":c.id,"stars":stars,"of":total,"completed":completed}

## A single-draw probability breakdown. The rate-up choice and the ordinary
## UR pool are separate branches, and the featured companion is in both.
static func distribution(p,banner,now,min_sr=false):
	var relic=banner=="relic"
	var seasonal=banner=="season"
	var open_=late_open(unlock_stage(p))
	var c=calendar(now)
	var weights=relic_rates(p.relicDraws) if relic else T.heroRates.duplicate()
	var has_guardian=open_ or c.guardian not in C.LATE_COMPANIONS
	if min_sr and not relic:
		var high=weights[2]+weights[3]
		weights=[0.,0.,weights[2]/high,weights[3]/high]
	var options={}
	for i in C.RARITIES.size():
		var grade=C.RARITIES[i]
		var pool=R.keys().filter(func(id):return R[id].rarity==grade) if relic else hero_pool(grade,open_)
		var chance=weights[i]
		if grade=="UR" and not relic and (not seasonal or has_guardian):
			chance*=.5
			options[c.guardian if seasonal else c.pickup]=chance
		for id in pool:
			options[id]=options.get(id,.0)+chance/pool.size()
	return options

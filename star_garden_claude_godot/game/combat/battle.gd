class_name GardenBattle
extends "res://combat/readout.gd"
## Public entry point. All commands are the same ones available to a player.
## The auto adviser considers skill costs, remaining HP, board synergy and risk.

const FOLLOW_UP := ["deathhand","royal","execute","fortune","inferno","combust","thunder","ice_court","dragon","crush","flurry","singularity","vortex","glassfall","goddess","trauma","nightmare","dividend","starfall"]
const DANGER := ["seal","storm","stun1","judgement","thunder"]
const STEP := .05
var auto_in := 0.0

func start(params: Dictionary = {}) -> Dictionary:
	_reset_brain()
	_aura_time=-1
	_aura_count=-1
	_bosses=[]
	return super.start(params)

func restore_run(raw,rules=5) -> bool:
	if not super.restore_run(raw,rules): return false
	_reset_brain()
	return true

func _reset_brain():
	_memory.clear()
	_base_values.clear()
	auto_in=0.0

func tick(auto=false,holding=false):
	var before=s.phase
	step(STEP)
	if before!="reward" and s.phase=="reward": auto_in=-.5
	auto_in+=STEP
	if auto and not holding and auto_in>=.32:
		auto_play()
		auto_in=0

func auto_play():
	_ensure_memory()
	_base_values.clear()
	if s.phase=="reward":
		choose_reward(_pick_blessing())
		return
	if s.phase not in ["combat","intermission"]: return
	_update_memory()
	var gold=_gold_value()
	var merge=_best_merge(gold)
	if merge:
		move(merge.from,merge.to)
		return
	var id=_pick_skill(gold)
	if id and cast(id).ok: return
	_spend()

func _pick_skill(gold) -> String:
	if s.phase!="combat": return ""
	var live=s.enemies.filter(func(e):return e.hp>0)
	if not live: return ""
	var dps=maxf(1,_memory.dps)
	var best=null
	var efficient=null
	var economy=""
	for id in s.deck:
		if rule_cast_warning(id) or not best_unit(id) or s.gauge<skill_cost(id) or s.gold<H[id].skill.get("goldCost",0) or cast_lock(id): continue
		var value=_skill_value(id,gold,live,dps)
		if value<=0: continue
		var type=H[id].skill.type
		var cost=s.gauge if type=="starfall" else skill_cost(id)
		var op={"id":id,"v":value,"rate":value/cost}
		if not efficient or op.rate>efficient.rate: efficient=op
		if not best or value>best.v: best=op
		if not economy and type in ["dividend","gift"]: economy=id
	if not best: return ""
	var boss=live.any(func(e):return e.boss!=null)
	var boss_wave=boss or s.queue.any(func(q):return q.kind=="boss")
	var next_boss=s.mode=="main" and (s.wave+1)%3==0
	var danger=live.any(func(e):return e.progress>PATH_LENGTH*(.55 if e.boss else .72))
	if s.telegraph and s.telegraph.pattern=="starlust" and s.gauge>=s.gaugeMax-1: return best.id
	if danger and best.v>=dps*1.5 or s.gauge>=s.gaugeMax-8: return best.id
	if s.mode!="monthly" and s.wave<=2 and not boss_wave and economy: return economy
	if boss: return efficient.id if efficient.v>=dps*2.5 else ""
	if boss_wave or next_boss: return ""
	return efficient.id if s.gauge>=s.gaugeMax*.8 and efficient.v>=dps*4 else ""

func _family(attr: String,gain: float) -> float:
	var current=0.0
	var ids=["awaken","radiance","harmony"] if attr=="power" else ["haste","march","festive","harmony"]
	for id in ids:
		if buff(id)>0: current=maxf(current,F.ULT_BUFF[id][attr]*(buff_scale(id) if s.rule=="temple" else 1.0))
	return (1+maxf(gain,current))/(1+current)-1

func _follow(id,gold,live,dps) -> float:
	var best=0.0
	for other in s.deck:
		if other==id or H[other].skill.type not in FOLLOW_UP or not best_unit(other): continue
		if s.gauge-skill_cost(id)<skill_cost(other) or s.gold<H[other].skill.get("goldCost",0): continue
		best=maxf(best,_skill_value(other,gold,live,dps)*.6)
	return best

func _freed(rem) -> float:
	var total=0.0
	for i in CELLS:
		var a=s.board[i]
		if not a or not (a.get("cursed",false) or a.disabled>0): continue
		total+=_value(plus(a,{"cursed":false}),i)*_memory.scale*minf(8,rem if a.get("cursed",false) else a.disabled)
	return total

func _prevented(only_thunder: bool) -> float:
	if not s.telegraph or not s.telegraph.pattern in DANGER: return 0.0
	if only_thunder and (s.telegraph.pattern!="thunder" or not s.enemies.any(func(e):return e.hp>0 and e.get("judging",false))): return 0.0
	var total=0.0
	for i in s.telegraph.cells:
		if not s.board[i]: continue
		if invincible(i) if s.telegraph.pattern=="judgement" else immune(i): continue
		total+=_value(s.board[i],i)
	return total*_memory.scale*4

func _evolution(rem) -> float:
	var pending=pending_miracles()
	if not pending: return 0.0
	var before=_original(range(CELLS))
	var saved=pending.map(func(a):return a.form)
	var projected=0.0
	for sample in 4:
		for j in pending.size(): pending[j].form="miracle_wing" if (j+sample)%4<2 else "abyss_wing"
		projected+=_projected(range(CELLS))/4.0
	for j in pending.size(): pending[j].form=saved[j]
	return maxf(0,projected-before)*_memory.scale*minf(minf(30,maxf(8,rem)),_time_left())

func _skill_value(id,gold,live,dps) -> float:
	var h=H[id]
	var u=best_unit(id)
	if not u: return -INF
	var type=h.skill.type
	var index=s.board.find(u)
	var p=combat_stats(u,index).damage
	var hp=0.0
	var current=0.0
	var strongest=null
	for e in live:
		hp+=e.hp+e.shield
		current+=e.hp
		if not strongest or e.maxHp>strongest.maxHp: strongest=e
	for q in s.queue: hp+=q.hp
	var rem=hp/dps
	var scale=rank_control(u.rank)
	var m=_memory
	var ub=F.ULT_BUFF
	var misty=s.rule=="mist"
	var hit=func(f,e):
		return minf(f*p*(1+e.takenBonus+(h.get("bossDamage",1)-1 if e.boss else 0))*(mist_factor(e.progress) if misty else 1.0),e.hp+e.shield)
	var strike=func(f):
		var sum=0.0
		for e in live: sum+=hit.call(f,e)
		return sum
	var control=func(seconds):
		var sum=0.0
		for e in live:
			if e.progress>PATH_LENGTH*(.5 if e.boss else .62):
				sum+=minf(e.hp,dps*seconds*(e.progress/PATH_LENGTH))
		return sum*(1+maxf(0,14-s.health)/6.0)+dps*seconds*.15*minf(1,live.size()/4.0)
	var gain=func(percent,seconds):return dps*percent*minf(rem,seconds)
	var total=0.0
	match type:
		"ultimate_breath":
			if rem<F.GOLD_DRAGON.charge+F.GOLD_DRAGON.flight: return 0.0
			var factor=gold_breath_power(u)/maxf(1e-9,p)*F.GOLD_DRAGON.factor
			for e in area_targets(F.GOLD_DRAGON.radius).targets: total+=hit.call(factor,e)
			return maxf(0,total-_value(u,index)*m.scale*F.GOLD_DRAGON.charge)
		"deathhand":
			for e in area_targets(F.DEATHHAND.radius).targets: total+=hit.call(deathhand_factor(e),e)
			return total
		"miracle_eclose": return _evolution(rem)
		"echo":
			if not rumi_dream(u): return gain.call(ub.echo.ratio*scale*chapter_ult_factor("echo"),ub.echo.seconds)
			for phase in F.RUMI_DREAM.phases: total+=phase.factor
			return strike.call(total)
		"haste","march","awaken":
			var key="power" if type=="awaken" else "speed"
			var b=ub[type]
			return gain.call(_family(key,b[key]*scale*chapter_ult_factor(type)),b.seconds)+(dps*.04*minf(8,rem) if type=="march" else 0)
		"harmony":
			var power_gain=_family("power",ub.harmony.power*chapter_ult_factor("harmony"))
			var speed_gain=_family("speed",ub.harmony.speed*chapter_ult_factor("harmony"))
			return gain.call((1+power_gain)*(1+speed_gain)-1,ub.harmony.seconds)
		"goddess":
			return strike.call(5)+gain.call(_family("power",ub.radiance.power*scale*chapter_ult_factor("radiance")),ub.radiance.seconds)+_freed(rem)
		"trauma":
			for i in CELLS:
				if s.board[i] and s.board[i].hero=="time_magician": total+=_value(s.board[i],i)*m.scale*(2.1*1.35-1)*minf(10,rem)
			return strike.call(4)+total
		"glassfall": return strike.call(F.CINDERELLA.ult)+_value(u,index)*m.scale*1.9*minf(10,rem)
		"gift": return _summon_value()*m.scale*_time_left()+gain.call(_family("speed",ub.festive.speed*scale*chapter_ult_factor("festive")),ub.festive.seconds)
		"dividend": return strike.call(4)+(F.QUEEN_TAX+(wave_income()*.5 if s.edictWave!=s.wave else 0))*gold
		"fortune":
			var cost=h.skill.get("goldCost",0)
			return strike.call(fortune_factor(s.gold-cost,training(id)))-cost*gold
		"expose":
			var ex=detective_exposure(u)
			return strike.call(3)+(dps*ex*minf(10,rem) if current>dps*4 else 0)+_follow(id,gold,live,dps)*ex
		"mirror":
			var share=.75 if strongest.boss else 1.0/live.size()
			return minf(strongest.hp,12*p+mirror_ratio(u)*(dps*5*share+_follow(id,gold,live,dps)*share))
		"royal":
			var empowered=strongest.burnTime>0 or strongest.divine>=3 and strongest.divineTime>0
			return hit.call(48 if empowered else 24,strongest)
		"starfall": return hit.call(F.STARFALL_FACTOR*s.gauge,strongest) if s.gauge>=s.gaugeMax-2 else 0.0
		"execute":
			var order=live.duplicate()
			order.sort_custom(func(a,b):
				if (a.boss!=null)!=(b.boss!=null): return a.boss!=null
				if a.maxHp==b.maxHp: return a.uid<b.uid
				return a.maxHp>b.maxHp)
			for e in order.slice(0,5):
				total+=hit.call(30 if float(e.hp)/e.maxHp<=execute_threshold(special("luna")) else 16,e)
			return total
		"inferno": return strike.call(14 if crisis() else 7)+strike.call(.6)*1.5
		"combust":
			for e in live: total+=hit.call(10 if e.burnTime>0 else 4,e)
			return total+strike.call(.6)*1.5
		"plague":
			for e in live: total+=minf(e.hp,8*p*.1*12)
			return strike.call(3)+total
		"thunder": return strike.call(F.THUNDER_FACTOR)+control.call(1.2*scale)+_prevented(true)
		"ice_court":
			for e in live: total=maxf(total,e.takenBonus)
			var secs=winter_duration(u)
			return strike.call(9)+control.call(F.WINTER_COURT.slow*scale*secs)+gain.call(maxf(0,F.WINTER_EXPOSURE-total),secs)
		"solarflare":
			var n=mini(F.SUNFLOWER.max,s.sunlight)
			if n<2: return 0
			var lost=_value(u,index)*m.scale*minf(rem,24)*.1*n
			return maxf(0,strike.call(F.SUNFLOWER.base+F.SUNFLOWER.per*n)*(1.0 if n>=3 else .6)-lost)
		"roulette": return strike.call(F.JOKER.chaosRoulette if joker_ready() or s.jokerColor=="chaos" else F.JOKER.roulette)
		"bigshow": return maxf(0,strike.call(F.UNDERDOG.factor)-dps*F.UNDERDOG.stun)
		"applebomb","crush":
			var apple=type=="applebomb"
			if apple and s.bombs.size()>=F.APPLEBOMB.max: return 0
			var radius=F.APPLEBOMB.radius if apple else crush_radius()
			var factor=F.APPLEBOMB.factor if apple else F.CRUSH.factor
			for e in live:
				var sum=0.0
				for t in within(path_point(e.progress),radius): sum+=hit.call(factor,t)
				total+=sum
			if apple: return total/live.size()*.75-_value(u,index)*m.scale*F.APPLEBOMB.stun
			return total/live.size()*F.CRUSH.hits
		"requiem":
			var marked=0
			for e in live:
				if (e.statusEffects+e.slowEffects).any(func(x):return x.until-s.time>EPS): marked+=1
			return maxf(0,strike.call(F.REQUIEM.factor)-minf(dps*1.2,dps*.12*marked))
		"lemonade": return _prevented(false)+_freed(rem)
		"armageddon":
			var pack=area_targets(F.ARMAGEDDON.radius).targets
			if pack.size()<3 and not pack.any(func(e):return e.boss!=null): return 0
			var victim=null
			var pos=-1
			for i in CELLS:
				var a=s.board[i]
				if not a or u.uid==a.uid: continue
				if not victim or a.rank<victim.rank or (a.rank==victim.rank and a.uid<victim.uid):
					victim=a
					pos=i
			var lost=_value(victim,pos)*m.scale*minf(24,rem)*.15 if victim and not invincible(pos) else 0.0
			for e in pack: total+=hit.call(F.ARMAGEDDON.factor,e)
			return total-lost
		"venomplague":
			for e in live: total+=minf(e.hp,(e.burn+status_state(e).poisonDps)*F.VENOM_PLAGUE.seconds*F.VENOM_PLAGUE.amp)
			return strike.call(F.VENOM_PLAGUE.factor)+total
		"freeze":
			return strike.call(3)+control.call(F.SNOW_RABBIT.freeze*scale+F.SNOW_RABBIT.skillSlow*scale*F.SNOW_RABBIT.seconds)+_prevented(true)
		"avalanche":
			for e in live: total+=hit.call(12 if e.controlTime>0 else 4,e)
			return total+control.call(2)
		"dragon":
			for e in area_targets(180).targets: total+=hit.call(14,e)+hit.call(.6*5*.5,e)
			return total
		"flurry":
			var order=live.duplicate()
			order.sort_custom(func(a,b):return a.progress>b.progress if a.progress!=b.progress else a.uid<b.uid)
			for e in order.slice(0,night_rabbit_targets()): total+=hit.call(9,e)
			return total
		"vortex": return strike.call(5)+control.call(1.5*scale+2.4)*1.2+_prevented(true)
		"singularity":
			for e in live: total+=hit.call(F.WHALE.factor*(1+F.WHALE.perMark*e.divine),e)
			return total+control.call(1)+_prevented(true)
		"quake": return strike.call(F.QUAKE_FACTOR)+control.call(2.5*scale)+_prevented(true)
		"nightmare": return strike.call(4)+control.call(2)+dps*.25*minf(6,rem)*.6
		"rewind": return strike.call(3)+control.call(6)+_prevented(true)
	return strike.call(3)

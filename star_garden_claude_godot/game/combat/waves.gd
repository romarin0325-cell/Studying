class_name WaveBook
extends "res://core/almanac.gd"
## Wave composition is separated from timing so both draft previews and live
## battles use the same budget. Boss HP is rounded twice on the main route.
const WEIGHT := {"grunt":1.0,"armor":3.5,"runner":.65,"wisp":.9,"boss":32.0}
const SPEED := {"grunt":49.0,"armor":39.0,"runner":82.0,"wisp":67.0,"boss":34.0}
const CHALLENGE_HP := {"weekly":.44,"oath":.31,"twin":.30}
const BEND := .33
const MODES := ["main","weekly","monthly","oath","twin"]

static func enemy_kind(i: int, w: int) -> String:
	if i%7 == 6 and w >= 3: return "armor"
	if i%5 == 4 and w >= 2: return "runner"
	if i%9 == 8 and w >= 5: return "wisp"
	return "grunt"

static func last_wave(mode: String) -> int:
	match mode:
		"oath": return E.OATH_WAVES
		"twin": return E.TWIN_WAVES
		"main": return F.MAIN_WAVES
	return C.CHALLENGE_WAVES

static func band_hp(t: Dictionary, progress: float) -> float:
	var position=t.from+(t.to-t.from)*pow(progress,BEND)
	return stage_hp(position) if PUBLIC else 1.+2.5*(position-1.)/8.

static func challenge_base(wave: int, tier: String, mode: String) -> Dictionary:
	var t = C.TIERS.get(tier,C.TIERS.easy)
	var waves = E.OATH_WAVES if mode == "oath" else C.CHALLENGE_WAVES
	var progress = (mini(wave,waves)-1.0)/(waves-1)
	var k = progress*11.0/(C.CHALLENGE_WAVES-1) if mode=="oath" else progress
	if not PUBLIC:progress=k
	var old = 2.0 + 10.0*pow(k,BEND)
	var late = pow(k,t.get("lateAt",BEND))
	var base = F.WAVE_BASE_HEALTH*pow(1.34,old-1)*band_hp(t,progress)*(1.0+t.late*late)*pow(1.25,maxi(0,wave-waves))
	return {"base":base,"oldWave":old}

## curve 1은 1.1.0까지의 스테이지 체력표다. 그때 저장한 진행 중 전투에만 쓴다.
static func wave_plan(wave: int, chapter = 0, mode = "main", tier = "easy", legacy = null, curve = 2) -> Dictionary:
	var t = C.TIERS.get(tier,C.TIERS.easy)
	var queue = []
	var old: float = wave*2
	var interval := .65
	var health_budget := 0
	if mode == "monthly":
		health_budget = roundi(t.rush*exp(4.75*pow((wave-1.)/(C.CHALLENGE_WAVES-1),.6)))
		queue.append({"kind":"boss","hp":health_budget})
	elif mode in ["oath","weekly"]:
		var info = challenge_base(wave,tier,mode)
		old = info.oldWave
		var count = roundi((12+roundi(old)*2)*minf(.9,.64+(old/2-1)*.025))
		for i in count:
			var kind = enemy_kind(i,ceili(old/2))
			queue.append({"kind":kind,"hp":roundi(info.base*WEIGHT[kind])})
		if wave%3==0:
			queue.insert(mini(6,count),{"kind":"boss","hp":roundi(info.base*32*F.BOSS_HEALTH_SCALE*t.boss)})
		var k = (mini(wave,C.CHALLENGE_WAVES)-1.0)/(C.CHALLENGE_WAVES-1)
		var grow = 1.0 + t.get("weeklyLate",0)*pow(k,6) if mode=="weekly" else 1.0
		for enemy in queue:
			enemy.hp = roundi(enemy.hp*grow)
			health_budget += enemy.hp
	else:
		var hp: float
		if mode == "twin":
			hp = band_hp(t, (wave-1.0)/(E.TWIN_WAVES-1)) if PUBLIC else chapters[E.TWIN_STAGE.get(tier,E.TWIN_STAGE.easy)-1].hp
		else:
			hp = previous_hp(legacy) if legacy!=null else chapters[chapter].hp if curve>1 else chapters[chapter].get("hp_first",chapters[chapter].hp)
		var base = F.WAVE_BASE_HEALTH*pow(1.34,old-1)*hp
		var original_count: int = 12+wave*4
		var count = roundi(original_count*minf(.9,.64+(wave-1)*.025))
		var weight := 0.0
		for i in original_count:
			var kind = enemy_kind(i,wave)
			health_budget += roundi(base*WEIGHT[kind])
			if i < count:
				queue.append({"kind":kind})
				weight += WEIGHT[kind]
		var assigned := 0
		for i in count:
			var e = queue[i]
			e.hp = health_budget-assigned if i == count-1 else roundi(health_budget*WEIGHT[e.kind]/weight)
			assigned += e.hp
		if wave == 3 or wave == 6:
			var bh = roundi(roundi(base*32)*F.BOSS_HEALTH_SCALE)
			queue.insert(mini(6,count),{"kind":"boss","hp":bh})
			health_budget += bh
	if mode!="monthly":
		interval = maxf(.46,1.05-(old-1.0)*.06)
	return {"sequence":queue,"interval":interval,"healthBudget":health_budget}

static func weekly_boss(chapter: int, wave: int, met = 9) -> String:
	return C.BOSS_ORDER[(chapter + wave/3 - 1 + C.BOSS_ORDER.size()*9) % clampi(met,1,C.BOSS_ORDER.size())]

static func monthly_boss(wave: int, met = 9) -> String:
	return C.BOSS_ORDER[(wave-1)%clampi(met,1,C.BOSS_ORDER.size())]

static func coming_boss(state: Dictionary, wave: int) -> String:
	match state.mode:
		"monthly": return monthly_boss(wave,state.met)
		"weekly": return weekly_boss(state.chapter,wave,state.met)
		"oath","twin":
			if state.lineup and wave >= 3 and wave/3 <= state.lineup.size():
				return state.lineup[wave/3-1]
	return chapter_for(state).bosses[0]

static func make_enemy(state: Dictionary, ticket: Dictionary) -> Dictionary:
	var kind = ticket.kind
	var boss = coming_boss(state,state.wave) if kind=="boss" else null
	var mods = state.oathMods
	var scale_hp = mods.get("hp",1)*(CHALLENGE_HP.get(state.mode,1) if PUBLIC else 1.)
	if state.mode=="monthly":scale_hp*=F.RUSH_BOSS_HP.get(boss,1.)
	var hp = roundi(ticket.hp*scale_hp*(mods.get("bossHp",1) if boss else 1))
	var e = {
		"uid":state.nextId,"kind":kind,"boss":boss,"hp":hp,"maxHp":hp,"progress":0.0,
		"speed":SPEED[kind]*1.1*mods.get("speed",1),"slow":0,"slowTime":0,"slowEffects":[],
		"statusEffects":[],"stun":0,"freeze":0,"controlTime":0,"burn":0,"burnTime":0,"burnOwner":null,
		"poison":0,"poisonTime":0,"exposed":0,"exposeTime":0,"takenBonus":0,"hit":0,
		"skillIn":7.5,"channel":0,"channelHp":0,"dotFlash":0,"divine":0,"divineTime":0,
		"frostStacks":0,"frostTime":0,"rage":0,"shield":0,"ccImmune":0,"frostLock":0,"dawn":0,"ultControl":0
	}
	state.nextId += 1
	return e

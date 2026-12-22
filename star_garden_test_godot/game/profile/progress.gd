class_name GardenProgress
extends "res://profile/formation.gd"
## Profile defaults and derived views. Periods are calculated on the fixed
## Korea Standard Time calendar and cannot regress when the device clock does.

static func no(message="요청을 처리할 수 없습니다.") -> Dictionary:
	return {"ok":false,"message":message}

static func entry(owned: bool) -> Dictionary:
	return {"owned":owned,"level":1,"enhance":0,"copies":0,"bond":0,"bondXp":0}

static func fresh_ftue(legacy=false) -> Dictionary:
	return {"legacy":legacy,"done":[],"seen":[],"skipped":false,"tours":[]}

static func fresh_beginner(now) -> Dictionary:
	return {"count":1,"last":calendar(now).day,"claimed":[],"tasks":[],"did":[],"choice":null,"closed":false}

static func fresh_daily(now) -> Dictionary:
	return {"day":calendar(now).day,"combat":false,"merges":0,"idle":false,"free":false,"relicFree":false,"bouquet":false,"accel":false,"claimed":[]}

static var course={}
static var bank={}
static var lessons={}

static func curriculum() -> Dictionary:
	if HAS_STUDY and not course:
		course=read_table("course")
		for kind in ["concept","term"]:
			for lesson in course.lectures if kind=="concept" else course.terms:
				lessons[lesson.id]=lesson
				for q in lesson.quizzes:
					q.kind=kind
					q.parent=lesson.id
					bank[kind+":"+q.id]=q
	return course

static func question(kind,id):
	if not HAS_STUDY or not kind is String or not id is String:return null
	curriculum()
	return bank.get(kind+":"+id)

static func fresh_study() -> Dictionary:
	var study={"wrong":[],"solved":[],"library":{"index":0,"stars":0,"unlocked":[],"day":""}}
	if HAS_STUDY:study.quizRev=2
	return study

static func plain_profile(now=-1) -> Dictionary:
	if now<0: now=xp_millis()
	var heroes={}
	var relics={}
	var beds={}
	for id in H: heroes[id]=entry(id in C.DEFAULT_DECK)
	for id in R: relics[id]={"owned":false,"enhance":0,"copies":0}
	for id in G.BED_IDS: beds[id]=0
	return {"version":1,"schemaRevision":1,"revision":0,"dreams":600,"dust":180,"cleared":0,"ftue":fresh_ftue(),"beginner":fresh_beginner(now),
		"firstTen":false,"eventSeen":"","eventFlip":false,"trial":false,"beds":beds,"bedRev":4,"relicRev":2,"stageRev":STAGE_REV,
		"deck":C.DEFAULT_DECK.duplicate(),"partner":"great_detective","heroes":heroes,"relics":relics,"equipped":[],"dispatches":[],
		"draws":0,"relicDraws":0,"pity":{"normal":0,"season":0},"rng":0x13579bdf,"history":[],"idleAt":now-T.idleHours*HOUR,
		"clockAt":now,"petDay":"","memories":{},"weekly":null,"weeklyRuns":0,"weeklyBest":null,"monthly":null,
		"gifts":{"candy":0,"letter":0,"bouquet":0},"basket":{"at":now,"next":0},"lobby":null,"noticeLate":[],"perfect":[],
		"monthlyBest":null,"monthlyLifetime":null,"monthlyClaim":null,"daily":fresh_daily(now),"study":fresh_study(),
		"settings":{"sound":true,"auto":true,"reduced":false,"cutin":true,"quality":"standard"},"active":null,"results":[]}

static func safe_now(p,now) -> int:
	return maxi(p.clockAt,floori(now))

static func feature_open(p,id) -> bool:
	return p.ftue.legacy or not id in G.UNLOCKS or unlock_stage(p)>=G.UNLOCKS[id] or id in p.ftue.seen

static func newly_opened(p) -> Array:
	if p.ftue.legacy: return []
	return G.UNLOCKS.keys().filter(func(id):return feature_open(p,id) and not id in p.ftue.seen)

static func tour_open(p,id) -> bool:
	return not p.ftue.legacy and id in G.TOUR_IDS and feature_open(p,id) and not id in p.ftue.tours

static func ftue_next(p) -> String:
	if p.ftue.legacy or p.ftue.skipped: return ""
	for id in G.FTUE_STEPS:
		if not id in p.ftue.done: return id
	return ""

static func ur_choices(p) -> Array:
	return hero_pool("UR",late_open(unlock_stage(p))).map(func(id):return {"id":id,"owned":p.heroes[id].owned})

# Public tasks grant both rewards together. The full game separately records
# login days and achievements, including claims made on a later day.
static func _calendar_beginner(p) -> Dictionary:
	var b=p.beginner
	var active=b!=null and not b.closed
	var count=b.count if b else 0
	var days=[]
	for d in G.BEGINNER_DAYS:
		var n=d.day
		var id=d.task.id
		var unlocked=n<=count
		var done=p.cleared>=int(id.substr(5)) if id.begins_with("clear") else (b!=null and id in b.did)
		var login=b!=null and n in b.claimed
		var task=b!=null and n in b.tasks
		var l=active and unlocked and not login
		var a=active and unlocked and done and not task
		days.append({"day":n,"big":d.get("big",false),"unlocked":unlocked,"done":done,"claimed":login and task,
			"claimable":l or a,"login":{"reward":d.login,"claimed":login,"claimable":l},
			"task":plus(d.task,{"done":done,"claimed":task,"claimable":a}),"reward":d.login if l else d.task.reward})
	return {"active":active,"count":count,"days":days,"choice":b.choice if b else null}

static func beginner_state(p) -> Dictionary:
	if not PUBLIC:return _calendar_beginner(p)
	var b=p.beginner
	var active=b!=null and not b.closed
	var count=G.BEGINNER_DAYS.size() if b else 0
	if b:
		for d in G.BEGINNER_DAYS:
			if d.day not in b.claimed or d.day not in b.tasks:
				count=d.day
				break
	var days=[]
	for d in G.BEGINNER_DAYS:
		var day=d.day
		var id=d.task.id
		var unlocked=day<=count
		var claimed=b!=null and day in b.claimed and day in b.tasks
		var done=b!=null and day in b.tasks
		if id.begins_with("clear"): done=done or unlock_stage(p)>=int(id.substr(5))
		else: done=done or b!=null and id in b.did
		var reward=plus(d.login,d.task.reward)
		if d.login.has("dreams") and d.task.reward.has("dreams"): reward.dreams+=d.login.dreams
		days.append({"day":day,"big":d.get("big",false),"unlocked":unlocked,"done":done,"claimed":claimed,
			"claimable":active and unlocked and done and not claimed,"task":{"id":id,"text":d.task.text},"reward":reward})
	return {"active":active,"count":count,"days":days,"choice":b.choice if b else null}

static func late_notices(p) -> Array:
	if not late_open(unlock_stage(p)): return []
	return C.LATE_COMPANIONS.filter(func(id):return id not in hidden and id not in p.noticeLate)

static func mission_done(daily,id) -> bool:
	return daily.merges>=5 if id=="merge" else daily.get(id,false)

static func weekly_state(p,now) -> Dictionary:
	var own=p.weekly==calendar(now).week
	var runs=p.weeklyRuns if own else 0
	return {"runs":runs,"left":E.WEEKLY_ENTRIES-runs,"best":p.weeklyBest if own else null}

static func weekly_stage(p,now) -> int:
	return posmod(calendar(now).weekNo,maxi(1,met_bosses(p)))+1

static func weekly_reward(tier,wave,won) -> int:
	return roundi((100+25*mini(wave,C.CHALLENGE_WAVES)+(100 if won else 0))*C.TIERS.get(tier,C.TIERS.easy).reward)*T.challengeRewardScale

static func monthly_reward(record) -> int:
	var table=E.MONTHLY_REWARDS
	var base=table.base+table.perBoss*mini(record.round,C.CHALLENGE_WAVES)+(table.clear if record.round>=C.CHALLENGE_WAVES else 0)
	return roundi(base*C.TIERS.get(record.get("tier","easy"),C.TIERS.easy).reward)*T.challengeRewardScale

static func better_record(a,b) -> bool:
	if not b: return true
	var x=C.TIER_IDS.find(a.get("tier","easy"))
	var y=C.TIER_IDS.find(b.get("tier","easy"))
	return x>y or x==y and (a.round>b.round or a.round==b.round and a.damage>b.damage)

static func better_month(a,b) -> bool:
	return not b or monthly_reward(a)>monthly_reward(b) or monthly_reward(a)==monthly_reward(b) and better_record(a,b)

static func current_record(p,now):
	return p.monthlyBest if p.monthlyBest and p.monthlyBest.period==calendar(now).month else null

static func monthly_paid(p,now) -> int:
	if p.monthly!=calendar(now).month: return 0
	return monthly_reward(p.monthlyClaim) if p.monthlyClaim else SAFE_INT

static func monthly_due(p,now) -> int:
	var record=current_record(p,now)
	return maxi(0,monthly_reward(record)-monthly_paid(p,now)) if record else 0

static func request_state(p,now) -> Dictionary:
	var r=p.get("requests")
	if not r is Dictionary: return {"next":now,"active":[],"claimed":[],"after":[],"read":[]}
	return r.duplicate(true)

static func request_goal(id) -> int:
	var goal=Q[id].goal
	return 1 if goal.type=="rank" else goal.n

static func new_feats() -> Dictionary:
	return {"won":false,"casts":{},"bosses":0,"flags":[],"ranks":{}}

static func observe(feats,s,batch):
	var ids={}
	for u in s.board:
		if u:
			ids[u.hero]=true
			feats.ranks[u.hero]=maxi(feats.ranks.get(u.hero,0),u.rank)
	var ash=false
	var sacrifice=false
	for e in batch:
		match e.type:
			"skill":
				feats.casts[e.hero]=feats.casts.get(e.hero,0)+1
				if e.hero=="ash": ash=true
				if e.hero=="night_rabbit" and "silver_rabbit" in ids and "snow_rabbit" in ids and "moonlit" not in feats.flags: feats.flags.append("moonlit")
			"kill":
				if e.boss: feats.bosses+=1
			"reduce":
				if e.get("by")=="ash": sacrifice=true
	if ash and not sacrifice and not "spared" in feats.flags: feats.flags.append("spared")
	feats.won=s.phase=="victory"

static func valid_feats(feats) -> bool:
	if not feats is Dictionary or not feats.get("won") is bool or not is_natural(feats.get("bosses")): return false
	if not feats.get("casts") is Dictionary or not feats.get("flags") is Array or not feats.get("ranks",{}) is Dictionary: return false
	for id in feats.casts:
		if not id in H or not is_natural(feats.casts[id]): return false
	for flag in feats.flags:
		if flag not in E.REQUEST_FLAGS: return false
	for id in feats.get("ranks",{}):
		if not id in H or not is_natural(feats.ranks[id],C.MAX_RANK) or feats.ranks[id]<1: return false
	return true

static func apply_requests(p,deck,feats) -> Array:
	var done=[]
	if not p.get("requests"): return done
	var owned=func(id):return p.heroes.has(id) and p.heroes[id].owned
	for task in p.requests.active:
		if task.done or not task.id in Q or not owned.call(Q[task.id].hero): continue
		var goal=Q[task.id].goal
		var target=request_goal(task.id)
		var add=0
		match goal.type:
			"clear":
				var ids=goal.get("with",[])
				if not ids is Array: ids=[ids]
				if not feats.won or not ids.all(func(x):return owned.call(x) and x in deck): continue
				if goal.has("rarities") and not deck.all(func(x):return owned.call(x) and H[x].rarity in goal.rarities): continue
				add=1
			"casts":
				if owned.call(goal.hero): add=feats.casts.get(goal.hero,0)
			"bosses":
				if owned.call(goal.with) and goal.with in deck: add=feats.bosses
			"flag":
				if goal.flag in feats.flags and (goal.flag!="moonlit" or ["night_rabbit","snow_rabbit","silver_rabbit"].all(owned)): add=1
			"rank":
				if owned.call(goal.hero) and feats.get("ranks",{}).get(goal.hero,0)>=goal.n: add=1
		if add<=0: continue
		task.count=mini(target,task.count+add)
		if task.count>=target:
			task.done=true
			done.append(task.id)
	return done

# Tester-only factory. Reopening a save must not undo a tester's lower stage,
# lower wallet balance, tutorial flags or chosen first-day configuration.
static func create_profile(now=-1) -> Dictionary:
	var p=plain_profile(now)
	p.godotEdition=Edition.ID
	p.cleared=C.MAIN_STAGES
	p.ftue=fresh_ftue(true)
	p.beginner=null
	p.firstTen=true
	p.dreams=99999
	p.dust=99999
	p.noticeLate=C.LATE_COMPANIONS.duplicate()
	p.settings.auto=false
	p.eventSeen=period("event",p.clockAt).id
	test_roster(p,true)
	seed_review(p)
	return p

static func test_roster(p,defaults=false):
	for id in H:
		var h=p.heroes[id]
		if defaults or not h.owned:
			h.bond={"star_boy":6,"siren":3,"snow_rabbit":8}.get(id,10)
			h.bondXp=0
		h.owned=true
	for id in R:
		var r=p.relics[id]
		if defaults or not r.owned:
			r.enhance={"C":6,"R":4,"SR":3,"UR":1}[R[id].rarity]
			r.copies={"C":20,"R":8,"SR":5,"UR":3}[R[id].rarity]
		r.owned=true
	for k in p.gifts:p.gifts[k]=maxi(p.gifts[k],30)

static func seed_review(p):
	var course_=curriculum()
	for kind in ["concept","term"]:
		for item in (course_.lectures if kind=="concept" else course_.terms).slice(0,3):
			var q=item.quizzes[0]
			if p.study.wrong.any(func(w):return w.kind==kind and w.id==q.id):continue
			p.study.wrong.append({"kind":kind,"id":q.id,"choice":(q.answer+1)%q.choices.size(),"at":0})
	p.study.wrong=p.study.wrong.slice(maxi(0,p.study.wrong.size()-60))
	p.study.library.day=""
	p.daily.accel=false

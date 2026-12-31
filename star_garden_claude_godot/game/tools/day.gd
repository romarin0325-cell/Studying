extends SceneTree
## 새 계정으로 하루를 사는 봇. 원작 배포판의 scripts/day-sim.mjs와 같은 생활 규칙을 쓴다.
## 실제 명령(P.command)과 실제 전투 엔진, 게임 안 자동 전투로 메인 별길을 오른다.
## godot --headless --path game --script res://tools/day.gd -- player=0 [plan=dedicated] [rule=1] [hp=파일] [edge=1.0]
## verbose=1: 새 스테이지에 도전할 때마다 편성과 결과를 한 줄씩(F) 남긴다.
## edge: 손으로 배치하는 사람의 이점을 흉내 내는 공격력 배율. 1.0이면 게임 안 자동 전투 그대로다.
const P=preload("res://profile/journal.gd")
const HOUR=3600000
const PLANS={"dedicated":[[0,1.5],[3,4.5],[7,9]],"marathon":[[0,3],[4,7],[8,11]],"day2":[[0,1.5],[3,4.5],[7,9],[24,25.5],[27,28.5],[31,33]]}
const RELIC_SHARE=.35
var opt={"player":"0","plan":"dedicated","rule":"1","edge":"1","speed":"2","overhead":"25","last":"36"}
var p
var now=0
var start=0
var tries={}
var fails=0
var battles=0
var pulls=0
var relic_pulls=0
var seen={"draft":"","rush":"","oath":""}

func _initialize():
	for a in OS.get_cmdline_user_args():
		var at=a.find("=")
		if at>0:opt[a.substr(0,at)]=a.substr(at+1)
	if opt.has("hp"):
		# 체력표는 파일 경로로도, 숫자 배열 그대로도 받는다. 잘못된 값이면 멈춰 서지 않고 바로 끝낸다.
		var table=JSON.parse_string(opt.hp if opt.hp.begins_with("[") else FileAccess.get_file_as_string(opt.hp))
		if not table is Array or table.size()!=P.chapters.size():
			printerr("ERROR hp 표를 읽지 못했습니다: "+str(opt.hp).left(80))
			quit(1)
			return
		for i in table.size():P.chapters[i].hp=float(table[i])
	# retry=10 처럼 재도전 보너스의 상한 횟수를 바꿔 본다. 0이면 보너스가 없다.
	if opt.has("retry"):P.G.RETRY.max=int(opt.retry)
	for one in opt.player.split(","):live(int(one))
	quit()

func ok(action,args={}) -> Dictionary:
	return P.command(p,action,args,now)

func power(id) -> int:
	return P.combat_power(id,p.heroes[id] if p.heroes[id].owned else {"owned":true,"enhance":0},p.beds)

func pick_ur() -> String:
	var list=P.ur_choices(p).filter(func(x):return P.H[x.id].shape!="pulse")
	list.sort_custom(func(a,b):
		if a.owned!=b.owned:return not a.owned
		return P.combat_power(a.id,{"owned":true,"enhance":0},p.beds)>P.combat_power(b.id,{"owned":true,"enhance":0},p.beds))
	return list[0].id

func chores():
	for day in range(1,8):
		var d=P.beginner_state(p).days[day-1]
		if not d.claimable:continue
		var args={"day":day}
		if d.reward.get("choice"):args.choice=pick_ur()
		ok("beginnerClaim",args)
	ok("pet")
	if P.feature_open(p,"garden"):
		ok("basket")
		for g in ["bouquet","letter","candy"]:
			while p.gifts[g]>0 and p.heroes[p.partner].bond<P.G.BOND_MAX and ok("gift",{"id":p.partner,"gift":g}).ok:pass
	ok("idle")
	for d in p.dispatches.duplicate():
		if d.end<=now:ok("claimDispatch",{"slot":d.slot})
	for slot in P.dispatch_slots(p.cleared):
		if p.dispatches.any(func(d):return d.slot==slot):continue
		var list=p.heroes.keys().filter(func(id):return p.heroes[id].owned and not p.dispatches.any(func(d):return d.hero==id))
		if not list:break
		list.sort_custom(func(a,b):return power(a)>power(b))
		if not ok("dispatch",{"slot":slot,"id":list[0]}).ok:break
	if not p.firstTen and p.cleared>=1:ok("draw",{"banner":"normal","count":10,"first":true})
	if not p.get("guardianTen",false) and P.feature_open(p,"season"):ok("draw",{"banner":"season","count":10,"first":true})
	ok("draw",{"banner":"normal","count":1,"free":true})
	if P.feature_open(p,"relic"):ok("draw",{"banner":"relic","count":1,"free":true})
	for id in ["combat","merge","idle"]:ok("daily",{"id":id})
	for guard in 300:
		var turn=P.feature_open(p,"relic") and p.relicDraws<(p.draws+p.relicDraws)*RELIC_SHARE
		var r=null
		if turn and p.dreams>=800:r=ok("draw",{"banner":"relic","count":10})
		elif p.dreams>=1000:r=ok("draw",{"banner":"normal","count":10})
		if r==null or not r.ok:break
		if turn:relic_pulls+=10+r.bonus.size()
		else:pulls+=10+r.bonus.size()
	if p.pity.normal>=200:
		var pool=P.hero_pool("UR",P.late_open(p.cleared))
		var pick=pool[0]
		for id in pool:
			if not p.heroes[id].owned:
				pick=id
				break
		ok("pityClaim",{"banner":"normal","id":pick})
	for id in p.heroes:
		while p.heroes[id].owned and ok("enhance",{"kind":"hero","id":id}).ok:pass
	for id in p.relics:
		while p.relics[id].owned and ok("enhance",{"kind":"relic","id":id}).ok:pass
	if not p.active:
		var party=P.auto_party(p,"main",p.cleared+1)
		# 진 뒤에는 패배 화면의 추천 편성을 누르는 사람처럼 움직인다.
		if tries.get(p.cleared+1,0)>0:
			var best=P.advice(p,p.cleared+1,party.ids,party.relics)
			if best:party=best
		ok("deck",{"ids":party.ids})
		ok("relics",{"ids":party.relics})
	if P.feature_open(p,"garden"):
		for guard in 600:
			var best=""
			for id in P.G.BED_IDS:
				if P.bed_open(id,p.cleared) and (not best or P.bed_cost(id,p.beds[id])<P.bed_cost(best,p.beds[best])):best=id
			if not best or not ok("bed",{"id":best}).ok:break

func fight() -> Dictionary:
	var b=P.create_battle(p)
	if opt.rule=="0":b.s.rule=""
	var edge=float(opt.edge)
	if edge!=1.:
		for id in b.s.meta:b.s.meta[id].power*=edge
	var n=0
	var trace=opt.get("trace","0")!="0" and p.active.mode=="main" and p.active.stage==int(opt.trace)
	var notes=[]
	var wave=0
	while b.s.phase not in ["victory","defeat"] and n<36000:
		b.tick(true)
		if trace:
			if b.s.wave!=wave:
				wave=b.s.wave
				notes.append("%d웨이브 코어%d"%[wave,b.s.health])
			for e in b.s.events:
				if e.type=="leak":notes.append(("보스 %d%%"%roundi(e.left*100.) if e.boss else "적 %d%%"%roundi(e.left*100.)))
		b.s.events.clear()
		n+=1
	battles+=1
	if trace:print("T,%s,%s,%d초 | %s | %s"%[opt.player,"승" if b.s.phase=="victory" else "패",roundi(n*.05)," ".join(notes),str(b.s.stats.byHero)])
	now+=roundi((n*.05/float(opt.speed)+float(opt.overhead))*1000)
	return {"won":b.s.phase=="victory","round":b.cleared_rounds(),"merges":mini(999,b.s.stats.merges),"seconds":roundi(n*.05),
		"perfect":b.s.phase=="victory" and b.s.stats.leaks==0,"health":b.s.health}

func main(stage) -> Dictionary:
	var begin=ok("begin",{"mode":"main","stage":stage})
	assert(begin.ok,str(begin))
	var first=stage==p.cleared+1
	var strength=P.team_power(p)
	var mult=0.
	for id in p.active.deck:mult+=log(p.active.snapshot.meta[id].power)
	var r=fight()
	if first:tries[stage]=tries.get(stage,0)+1
	ok("settle",{"token":p.active.token,"won":r.won,"round":r.round,"merges":r.merges,"perfect":r.perfect})
	if first and opt.get("verbose","0")=="1":
		print("F,%s,%d,%d,%s,%d,%.3f,%s"%[opt.player,stage,tries[stage],"승" if r.won else "패 %d웨이브"%r.round,strength,exp(mult/5.),"+".join(p.deck)])
	if first and r.won:
		var urs=p.deck.filter(func(id):return P.H[id].rarity=="UR").size()
		print("C,%s,%d,%.1f,%d,%d,%.3f,%d,%d,%d,%d,%d"%[opt.player,stage,(now-start)/60000.,tries[stage],strength,exp(mult/5.),urs,pulls,relic_pulls,int(r.perfect),r.health])
	return r

func challenge(mode):
	var tier="easy"
	for t in P.C.TIER_IDS:
		if p.cleared>=P.C.TIERS[t].unlock:tier=t
	var args={"mode":mode,"tier":tier}
	if mode=="oath":args.oaths=["afterglow","heavy"]
	if not ok("begin",args).ok:return
	if mode=="weekly":
		while p.active.draft.size()<5:
			var o=p.active.offers
			ok("draft",{"index":1 if o.size()>1 and power(o[1].id)>power(o[0].id) else 0})
	var r=fight()
	ok("settle",{"token":p.active.token,"won":r.won,"round":r.round,"merges":r.merges,"damage":0,"seconds":r.seconds})

func live(index):
	start=int(Time.get_unix_time_from_datetime_string("2026-11-23T00:30:00"))*1000
	now=start
	p=P.create_profile(start)
	p.rng=(0x9e3779b9*(index+1))&0xffffffff
	tries={}
	fails=0
	battles=0
	pulls=0
	relic_pulls=0
	seen={"draft":"","rush":"","oath":""}
	opt.player=str(index)
	for session in PLANS[opt.plan]:
		now=maxi(now,start+int(session[0]*HOUR))
		var end=start+int(session[1]*HOUR)
		while now<end:
			chores()
			if p.cleared>=P.C.TIERS.easy.unlock:
				var c=P.calendar(now)
				if P.feature_open(p,"draft") and seen.draft!=c.week:
					seen.draft=c.week
					challenge("weekly")
					continue
				if P.feature_open(p,"monthly") and seen.rush!=c.month:
					seen.rush=c.month
					challenge("monthly")
					continue
				var s=P.season(now).id
				if P.feature_open(p,"event") and P.event_open("oath",now) and seen.oath!=s:
					seen.oath=s
					challenge("oath")
					continue
			if p.cleared>=mini(P.C.MAIN_STAGES,int(opt.last)):
				now=end
				break
			if fails<2:
				var r=main(p.cleared+1)
				fails=0 if r.won else fails+1
			else:
				for k in 4:
					if now<end:main(maxi(1,p.cleared))
				chores()
				fails=0
				if not main(p.cleared+1).won:fails=2
		print("M,%d,%.1f,%d,%d,%d,%d,%d,%d"%[index,session[1],p.cleared,P.team_power(p),battles,pulls,relic_pulls,p.beds.rose])
	for stage in tries:
		if stage>p.cleared:print("W,%d,%d,%d"%[index,stage,tries[stage]])

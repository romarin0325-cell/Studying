extends "res://tools/flow_check.gd"
## 새 기록에서 시작해 실제 단추를 눌러 가며 마지막 스테이지까지 오르는 완주 시험.
##   godot --path game --fixed-fps 30 --disable-vsync --script res://tools/marathon.gd -- profile=fresh size=390x844 out=폴더 bright climb:36
## 첫 안내, 홈의 출격, 자동 편성, 전투의 자동·배속, 보상 고르기, 결과와 해금 창은 모두 눌러서 지나간다.
## 소환, 강화, 물 주기 같은 살림은 day.gd의 봇과 같은 규칙으로 명령을 보낸다. 지면 시계를 몇 시간 돌린다.
## 전투마다 한 줄(M)을 적는다: 스테이지, 결과, 전투 시간, 홈으로 돌아온 뒤의 노드 수, 떠도는 노드, 메모리, 텍스처.
## 홈에서 잰 값이 전투를 거듭할수록 늘기만 하면 새는 것이다. 처음 보는 창은 그림으로 남긴다.
const FORWARD=["advance","skip","finish","done","next","confirm","claim","close"]
var kinds={}
var fights=0
var lost=0
var stuck_at=0
var dead_ends=[]

## 첫 전투의 안내를 다 받은 뒤 저장하고 나왔을 때, 홈의 안내에서 전투로도 소환으로도 갈 수 있는지 본다.
func rejoin():
	Engine.max_fps=0
	for guard in 40:
		if "auto" in app.store.value.ftue.done:break
		await walk(3,"r%02d_"%guard,3.,300)
	check("첫 전투 안내를 마침","auto" in app.store.value.ftue.done and app.run!=null)
	for way in ["이어하기","소환 먼저"]:
		for guard in 60:
			if not app.guide.active and app.run and not app.stack:break
			await walk(1,"r_%s_"%way,1.,60)
		await tap("pause")
		await frames(20)
		await tap("leave")
		await frames(20)
		await tap("save_leave")
		await frames(110)
		check(way+": 저장하고 홈으로",app.run==null and app.store.value.active!=null and app.top().page_id=="home")
		check(way+": 홈 안내가 뜸",app.guide.active and app.guide.id=="rejoin",str(app.guide.id))
		await snap("rejoin_"+way.replace(" ","_"))
		var goal=app.by_key("depart")
		var at=goal.get_global_rect().get_center()
		if way=="소환 먼저":
			var node=app.guide.overlay.find_children("*","BaseButton",true,false).filter(func(q):return q.is_visible_in_tree() and words(q).any(func(n):return n is Label and n.text=="소환 먼저"))
			check(way+": 단추가 있음",node.size()>0)
			if node.is_empty():return
			at=node.back().get_global_rect().get_center()
		await motion(at)
		await mouse(at,true)
		await frames(2)
		await mouse(at,false)
		await frames(150)
		if way=="이어하기":check("이어하기를 누르면 전투로",app.run!=null and app.top().page_id=="battle",app.top().page_id)
		else:check("소환 먼저를 누르면 소환으로",app.top().page_id=="summon",app.top().page_id)
		await snap("rejoin_end_"+way.replace(" ","_"))

func perform(op):
	if op=="rejoin":
		await rejoin()
		return
	if not op.begins_with("climb:"):
		await super.perform(op)
		return
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var last=int(op.get_slice(":",1))
	var limit=int(op.get_slice(":",2)) if op.get_slice_count(":")>2 else 220
	var began=Time.get_ticks_msec()
	while app.store.value.cleared<last and fights<limit and dead_ends.size()<4:
		await step(last)
	print("M_END 클리어 %d  전투 %d  패배 %d  막힘 %d  걸린 시간 %.1f분"%[app.store.value.cleared,fights,lost,dead_ends.size(),(Time.get_ticks_msec()-began)/60000.])
	var seen_=kinds.keys()
	seen_.sort()
	print("M_SHEETS ",seen_.map(func(k):return "%s×%d"%[k,kinds[k]]))
	check("스테이지 %d까지 완주"%last,app.store.value.cleared>=last,"막힌 곳 "+str(dead_ends))

func step(last):
	Engine.max_fps=0
	var g=app.guide
	if g.active:
		await walk(24,"g%03d_"%fights,3.,200)
		return
	# 안내를 받던 전투가 남아 있으면 그 전투부터 끝낸다.
	if app.run:
		await battle_()
		return
	await pass_sheets()
	if g.active:return
	life()
	app.go("home",{},true)
	await frames(36)
	if g.active:return
	await pass_sheets()
	if g.active:return
	if app.by_key("depart")==null:
		await dead("홈에 출격이 없음")
		return
	await tap("depart")
	await frames(12)
	if g.active:return
	if app.top().page_id=="prepare":
		if app.by_key("auto_prepare"):await tap("auto_prepare")
		if g.active:return
		if app.by_key("begin"):await tap("begin")
	if app.run==null:
		await frames(60)
		if app.run==null and not g.active:await dead("출격이 시작되지 않음: "+app.top().page_id)
		if app.run==null:return
	await battle_()

func battle_():
	var s=app.run.s
	var stage_=int(s.chapter)+1
	fights+=1
	var used=0
	var idle=0
	while used<16000:
		await frames(4)
		used+=4
		if app.run==null:break
		if app.guide.active:
			await walk(16,"g%03d_"%fights,3.,60)
			continue
		if app.stack:
			var kind=app.top().page_id
			if kind=="result":break
			await note_(kind)
			if kind=="reward":await tap("reward_"+app.run.s.reward[0])
			else:await forward()
			continue
		if app.entry_delay>0. or app.veiled():continue
		if not app.store.value.settings.auto and app.by_key("auto") and app.P.feature_open(app.store.value,"auto"):await tap("auto")
		elif app.speed<2 and app.by_key("speed"):await tap("speed")
		# 자동이 아직 열리지 않은 첫 스테이지에서는 직접 소환한다.
		elif not app.store.value.settings.auto:
			idle+=1
			if idle%10==0 and app.by_key("summon_battle"):await tap("summon_battle")
	if app.run!=null:
		await dead("전투가 끝나지 않음 %d스테이지 %s"%[stage_,app.run.s.phase])
		return
	await frames(80)
	var r=app.last_result
	if not r.get("won",false):lost+=1
	app.clock_override=app.now()+int(float(r.get("seconds",0))*500.)+25000
	if not r.get("won",false):app.clock_override=app.now()+4*3600000
	await pass_sheets()
	app.go("home",{},true)
	await frames(50)
	print("M,%d,%s,%d초,노드 %d,떠돎 %d,메모리 %.0fMB,텍스처 %.0fMB,화면메모리 %.0fMB,전투력 %d"%[stage_,"승" if r.get("won",false) else "패",roundi(r.get("seconds",0)),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		OS.get_static_memory_usage()/1048576.,Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,app.P.team_power(app.store.value)])

func note_(kind):
	kinds[kind]=kinds.get(kind,0)+1
	if kinds[kind]==1:
		await frames(70)
		await snap("sheet_%02d_%s"%[kinds.size(),kind])

func forward():
	for key in FORWARD:
		var node=app.by_key(key)
		if node and node.is_visible_in_tree():
			await tap(key)
			return true
	app.back()
	await frames(20)
	return false

func pass_sheets():
	var guard=0
	while app.stack and not app.guide.active and guard<14:
		guard+=1
		await note_(app.top().page_id)
		await forward()
	if guard>=14:await dead("창이 닫히지 않음: "+(app.top().page_id if app.top() else ""))

func dead(why):
	dead_ends.append(why)
	print("M_DEAD ",why)
	await snap("dead_%d"%dead_ends.size())
	app.close(true)
	await frames(10)

func ok(action,args={}):
	return app.act(action,args,false)

func life():
	var P=app.P
	var p=app.store.value
	if p.active:return
	var power=func(id):return P.combat_power(id,p.heroes[id] if p.heroes[id].owned else {"owned":true,"enhance":0},p.beds)
	for day in range(1,8):
		var d=P.beginner_state(p).days[day-1]
		if not d.claimable:continue
		var args={"day":day}
		if d.reward.get("choice"):args.choice=P.ur_choices(p)[0].id
		ok("beginnerClaim",args)
	ok("pet")
	if P.feature_open(p,"garden"):ok("basket")
	ok("idle")
	for d in p.dispatches.duplicate():
		if d.end<=app.now():ok("claimDispatch",{"slot":d.slot})
	if not p.firstTen and p.cleared>=1:ok("draw",{"banner":"normal","count":10,"first":true})
	if not p.get("guardianTen",false) and P.feature_open(p,"season"):ok("draw",{"banner":"season","count":10,"first":true})
	ok("draw",{"banner":"normal","count":1,"free":true})
	if P.feature_open(p,"relic"):ok("draw",{"banner":"relic","count":1,"free":true})
	for id in ["combat","merge","idle"]:ok("daily",{"id":id})
	for guard in 300:
		p=app.store.value
		var turn=P.feature_open(p,"relic") and p.relicDraws<(p.draws+p.relicDraws)*.35
		var r=null
		if turn and p.dreams>=800:r=ok("draw",{"banner":"relic","count":10})
		elif p.dreams>=1000:r=ok("draw",{"banner":"normal","count":10})
		if r==null or not r.ok:break
	p=app.store.value
	for id in p.heroes:
		while app.store.value.heroes[id].owned and ok("enhance",{"kind":"hero","id":id}).ok:pass
	for id in p.relics:
		while app.store.value.relics[id].owned and ok("enhance",{"kind":"relic","id":id}).ok:pass
	p=app.store.value
	var party=P.auto_party(p,"main",p.cleared+1)
	ok("deck",{"ids":party.ids})
	ok("relics",{"ids":party.relics})
	if P.feature_open(p,"garden"):
		for guard in 600:
			p=app.store.value
			var best=""
			for id in P.G.BED_IDS:
				if P.bed_open(id,p.cleared) and (not best or P.bed_cost(id,p.beds[id])<P.bed_cost(best,p.beds[best])):best=id
			if not best or not ok("bed",{"id":best}).ok:break

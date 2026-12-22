extends SceneTree
const Archive=preload("res://state/archive.gd")
var a=Archive.new()
var counts={}
var errors=[]
var cases={}
var suite=""
var total=0
var ref
func same(x,y):
	if x is Dictionary:
		if not y is Dictionary or x.size()!=y.size():return false
		for k in x:
			if not y.has(k) or not same(x[k],y[k]):return false
		return true
	if x is Array:
		if not y is Array or x.size()!=y.size():return false
		for i in x.size():
			if not same(x[i],y[i]):return false
		return true
	if x is float or x is int:return (y is float or y is int) and x==y
	return is_same(x,y) or (x is String and y is String and x==y)
func check(got,want,reason):
	counts[suite]=counts.get(suite,0)+1
	total+=1
	if not same(got,want):
		var item={"group":suite,"test":reason,"got":str(got).left(630),"expected":str(want).left(630)}
		if errors.size()<8:print("MISMATCH ",item)
		errors.append(item)

func section(s):
	suite=s
	var data=ref[s]
	cases[s]=data.size()
	return data

func initial(raw={}):
	a.adopt(a.normalize({"campaign":raw.merged({"version":8})}))

func _initialize():
	seed(720)
	ref=JSON.parse_string(FileAccess.get_file_as_string("res://../work/profile-reference.json"))
	for sample in section("profiles"):
		var original=sample.raw.duplicate(true)
		var save=a.normalize(sample.raw)
		check(save.is_empty(),sample.get("invalid",false),"reject invalid")
		check(sample.raw,original,"no source mutation")
		if sample.get("invalid") or not save:continue
		for k in sample.profile:check(save.campaign.get(k),sample.profile[k],"profile."+k)
		check(save.best,sample.best,"best table")
		check(save.settings.mode,sample.mode,"difficulty")
		check(a.normalize(JSON.parse_string(JSON.stringify(save))),save,"idempotent")
	for row in section("calendar"):
		a.override_day=row.day
		check(a.monday(),row.week,row.day+" local Monday")
		check(a.event(),row.event,row.day+" event")
		check(a.available_today(),row.heroes,row.day+" heroes")
	for row in section("awards"):
		initial()
		var route=int(row.route)
		var g={"heroIndex":0,"weaponIndex":1,"mode":row.mode,"challenge":route==6,"difficulty":a.data.DIFFICULTIES[a.MODES.find(row.mode)],"score":189820}
		a.settle(g,route,row.date,true)
		var second=a.settle(g,route,row.date,true)
		check(second.count,0,"weekly duplicate")
		check(second.shards,0,"abyss duplicate")
		for k in ["claims","clears","tickets"]:check(a.p[k],row[k],row.mode+" "+row.date+" "+str(route)+" "+k)
		check(a.p.achievementClaims,row.achievements,"achievements")
		check(a.p.dreamShards,row.balance,"shards")
		check(a.raw.best.get(row.mode+"-"+str(route)),null if route==6 else 189820,"best score")
	for row in section("shop"):
		initial({"dreamShards":row.money})
		check(a.buy(row.item),row.ok,"shop result")
		check(a.p,row.p,"balance and inventory "+row.item)
	for row in section("draws"):
		initial({"tickets":[{"kind":"artifact","source":"shop"}],"dreamShards":a.CAP-1 if row.prev==2 else 7,"owned":a.relics.keys() if row.prev else []})
		var r=a.get_relic(row.good,row.value,row.sample)
		check(r.item.id,row.id,"relic "+str(row.value))
		check(r.duplicate,row.duplicate,"duplicate")
		check(r.refund,row.refund,"refund")
		check(a.p.dreamShards,row.balance,"resulting balance")
		check(a.p.tickets,[],"ticket consumed once")
	for row in section("costumes"):
		initial(row.start)
		var r=a.get_costume(row.tier,row.choice,row.sample)
		check(not r.is_empty(),row.ok,"purchase")
		check(a.p,row.profile,row.choice+" state")
		check(r.refund,row.refund,"refund")
	for row in section("questions"):
		var q=a.quizzes[int(row.index)] if row.kind=="grammar" else a.question(row.kind,int(row.index),int(row.sub))
		check(q.id,row.id,"identifier")
		check(q.prompt,row.prompt,q.id+" prompt")
		check(q.answer,row.answer,q.id+" key")
		if row.kind=="vocab":
			check(q.options.size(),4,"four answers")
			check(q.options.count(q.answer),1,"unique answer")
		else:check(q.options,row.options,"option order")
		if row.kind=="grammar":check(q.lectureId,row.lecture,"linked lesson")
		if row.kind=="collocation":check(q.explanation,row.explanation,"translation")
	initial()
	for row in section("review"):
		a.override_day=row.date
		var fixed=ref.questions[int(row.i)]
		var q=a.question(fixed.kind,int(fixed.index),int(fixed.sub))
		var result=a.answer(q,row.answer,row.again)
		check([result.correct,result.reward],[row.right,row.bonus],"grading and daily")
		check([a.p.learning.total,a.p.learning.correct],[row.total,row.correct],"learning totals")
		check(a.p.learning.mistakes.map(func(m):return m.id),row.ids,"variant deletion")
		check(a.p.dreamShards,row.balance,"review balance")
	suite="disk"
	var folder=ProjectSettings.globalize_path("res://../work/savechecks/%d"%Time.get_ticks_usec()).simplify_path()
	var path=folder+"/astral-bloom-v1.json"
	a.load_file(folder)
	initial({"dreamShards":30})
	check(a.commit(),true,"first write")
	check(a.buy("artifact"),true,"second write")
	var next=Archive.new()
	next.load_file(folder)
	check(next.raw,a.raw,"load from disk")
	check(a.read_backup(FileAccess.get_file_as_string(path+".bak")).campaign.dreamShards,30,"old generation")
	check(a.restore(a.read_backup(FileAccess.get_file_as_string(path+".bak"))),true,"restore")
	check(a.p.dreamShards,30,"restored balance")
	var candidates=Array(DirAccess.get_files_at(folder)).filter(func(f):return f.begins_with("before-"))
	check(candidates.size(),1,"preserved previous version")
	check(a.read_backup(FileAccess.get_file_as_string(folder+"/"+candidates[0])).campaign.dreamShards,25,"recover recent version")
	check(a.read_backup('{"settings":{"apiKey":"dummy"}}'),{},"credential field")
	check(a.read_backup('{"version":8}'),{},"bare campaign")
	check(a.read_backup('{"campaign":{"version":9}}'),{},"later version")
	check(a.read_backup('{"campaign":[]}'),{},"corrupt")
	var f=FileAccess.open(path,FileAccess.WRITE)
	var future='{"campaign":{"version":9,"dreamShards":23}}'
	f.store_string(future)
	f.close()
	next.load_file(folder)
	check(next.locked,true,"write lock")
	check(next.buy("artifact"),false,"spend blocked")
	next.raw.campaign.dreamShards=0
	check(next.commit(),false,"commit blocked")
	check(FileAccess.get_file_as_string(path),future,"no overwrite")
	check(next.restore(a.normalize(ref.profiles[2].raw)),true,"explicit restore unlocks")
	check(next.p.learning.mistakes,[{"id":"vocab:1"}],"legacy ID retained")
	check(next.reviewable(),[],"incomplete entries do not enter practice")
	check(next.locked,false,"write permission after restore")
	next.directory=path+"/unwritable"
	next.p.dreamShards=100
	check(next.commit(),false,"failed operation")
	check(next.p.dreamShards,5,"in-memory rollback")
	suite="limits"
	a.directory=""
	initial({"randomResetTickets":1})
	a.override_day="2026-12-22"
	check(a.use_reset(),false,"reset with uses left")
	for i in 3:
		var n=a.draw_random()
		check(n>=0 and n<9,true,"draw allowed")
	check(a.draw_random(),-1,"fourth draw blocked")
	check(a.use_reset(),true,"ticket")
	check(a.remaining(),3,"recharged")
	a.draw_random()
	a.override_day="2026-12-23"
	check(a.remaining(),3,"midnight")
	for i in 209:
		a.answer(a.question("vocab",i),"wrong")
	check(a.p.learning.mistakes.size(),200,"mistake retention")
	check(a.p.learning.mistakes[0].id,"vocab:208","newest first")
	var report={"checks":total,"failures":errors.size(),"cases":cases,"checks_per_section":counts,"errors":errors.slice(0,24),"reference":"archived web save.js, meta.js, learning.js, original save.test.mjs fixture. Disk and limit checks local."}
	var file=FileAccess.open(ProjectSettings.globalize_path("res://../proof/profiles.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print("PROFILE ",total," FAIL ",errors.size()," ",counts)
	quit(0 if errors.is_empty() else 1)

extends SceneTree
## Run against each PCK. All writable state is synthetic and in memory.
const P=preload("res://profile/journal.gd")
const AT=1797894000000
var j
var errors=0
var checks=0

func check(condition,label):
	checks+=1
	if not condition:errors+=1
	print("PASS " if condition else "FAIL ",label)
	return condition

func grant(op,data={}):
	var reply=j.transact("lab",{"op":op,"data":data},AT)
	check(reply.ok and P.validate_profile(j.value) and P.parse_profile(j.backup_text())!=null,"round-trip "+op)
	if not reply.ok:print(reply)
	return reply.ok

func _initialize():
	j=P.new(":memory:",AT)
	var p=j.value
	var before=j.backup_text()
	check(P.PUBLIC and P.C.MAIN_STAGES==36 and P.H.size()==42 and P.R.size()==30,"public 36 / 42 / 30")
	var wrong=p.duplicate(true)
	if P.TESTER:wrong.erase("godotEdition")
	else:wrong.godotEdition="claude_tester_36"
	check(not j.import_backup(P.encode(wrong),AT).ok and j.backup_text()==before,"reject other save with no state change")
	if P.TESTER:
		tester()
	else:
		check(p.cleared==0 and p.dreams==600 and p.dust==180 and not p.trial,"public start")
		check(not j.transact("lab",{"op":"wallet"},AT).ok and j.backup_text()==before,"reject tester grant")
		check(not j.has_method("laboratory") and not ResourceLoader.exists("res://ui/test_tools.gd"),"tester code absent")
	summary()

func summary():
	print("PROFILES ",P.Edition.ID," checks=",checks," failures=",errors)
	quit(1 if errors else 0)

func tester():
	var p=j.value
	check(p.cleared==36 and p.dreams==99999 and p.dust==99999 and p.heroes.values().all(func(h):return h.owned),"unlocked")
	check(p.heroes.siren.bond==3 and p.heroes.star_boy.bond==6 and p.heroes.snow_rabbit.bond==8,"gift scenarios")
	check(p.relics.values().all(func(r):return r.owned and r.copies>=3 and r.enhance>0) and p.gifts.values().min()==30,"relics and gifts")
	check(j.has_method("laboratory") and ResourceLoader.exists("res://ui/test_tools.gd"),"tester code present")
	grant("wallet")
	grant("dreams")
	grant("dust")
	check(j.value.dreams==209999 and j.value.dust==1109999,"wallet deltas")
	grant("edit",{"stage":0,"dreams":9999999,"dust":9999998})
	grant("wallet")
	check(j.value.dreams==9999999 and j.value.dust==9999999 and P.unlock_stage(j.value)==0,"caps and lower stage")
	var saved=j.backup_text()
	for edit in [{"stage":37,"dreams":1,"dust":1},{"stage":8,"dreams":-1,"dust":2},{"stage":8,"dreams":1,"dust":10000000}]:
		check(not j.transact("lab",{"op":"edit","data":edit},AT).ok and j.backup_text()==saved,"invalid edit atomic")
	grant("stage24")
	check(j.value.cleared==24,"stardust threshold")
	grant("stage36")
	grant("spares")
	grant("elite")
	grant("bond")
	check(j.value.heroes.values().all(func(h):return h.enhance==15 and h.bond==P.G.BOND_MAX and h.copies==30),"team and memorials")
	grant("base")
	j.value.beds.rose=8
	grant("dawn")
	check(j.value.beds.stardust==49 and j.value.beds.crit==30 and j.value.beds.critDamage==25,"dawn caps")
	grant("bare")
	check(j.value.beds.rose==8 and j.value.beds.stardust==0,"dawn reset preserves first garden")
	grant("event")
	check(j.value.eventFlip and P.active_event(AT,true)!=P.active_event(AT,false),"event swap")
	grant("request")
	if not check(j.value.get("requests",{}).get("active",[]).size()>0,"request arrival"):return
	if not check(j.transact("dispatch",{"id":"siren","slot":0},AT).ok,"dispatch before hour"):return
	var old=j.value
	grant("hour")
	check(j.value.basket.at==old.basket.at-P.HOUR and j.value.idleAt==old.idleAt-P.HOUR and j.value.dispatches[0].end==old.dispatches[0].end-P.HOUR and j.value.requests.active[0].at==old.requests.active[0].at-P.HOUR and j.value.requests.next==old.requests.next-P.HOUR,"one hour local timers")
	grant("dispatch")
	check(j.value.dispatches[0].end==AT,"dispatch ready")
	grant("rest")
	grant("first")
	j.value.daily.free=true
	j.value.petDay=P.calendar(AT).day
	grant("day")
	check(not j.value.daily.free and j.value.petDay=="","daily reset")
	grant("board")
	grant("team")
	for mode in ["weekly","monthly"]:
		var reply=j.transact("begin",{"stage":1,"mode":mode},AT)
		check(reply.ok,"begin "+mode)
		grant("week" if mode=="weekly" else "month")
		check(not j.value.active and not j.value[mode],"closed "+mode)
	j.value.twin={"records":{}}
	j.value.oath={}
	grant("season")
	check(not j.value.has("oath") and not j.value.has("twin"),"clear both seasons")
	check(j.transact("begin",{"stage":12,"mode":"main"},AT).ok,"main 12")
	var b=P.create_battle(j.value)
	for i in 90:b.tick(false)
	check(j.save_run(b.serialize()),"save active battle")
	# Compare the journal's decoded persisted values. JSON normalizes floats in snapshots.
	old=P.parse_profile(j.backup_text())
	grant("trial")
	check(j.value.trial and j.value.cleared==0 and not j.value.active,"fresh trial")
	var backup=j.backup_text()
	j=P.new(":memory:",AT)
	check(j.import_backup(backup,AT).ok and j.value.trial,"restart during trial")
	check(not j.transact("lab",{"op":"trial"},AT).ok,"no nested trial")
	grant("onboarding")
	grant("roster")
	grant("dust")
	grant("return")
	old.revision=j.value.revision
	check(j.value==old,"full test account restored")
	check(j.value.active and P.decode(P.resume_battle(j.value).serialize())==P.decode(b.serialize()),"restored battle")
	check(not j.transact("lab",{"op":"edit","data":{"stage":5,"dust":1,"dreams":1}},AT).ok,"cannot lower stage mid-run")
	grant("cancel")
	grant("reset")
	check(not j.value.trial and j.value.cleared==36 and j.value.dust==99999 and not j.value.active,"clean reset")

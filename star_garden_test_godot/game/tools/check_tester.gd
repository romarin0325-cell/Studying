extends SceneTree
const P=preload("res://profile/journal.gd")
var failures=0
var total=0
const AT=1797894000000
func verify(label,v):
	total+=1
	if not v:
		print("FAIL ",label)
		failures+=1
func _initialize():
	var path=":memory:"
	var journal=P.new(path,AT)
	var p=journal.value
	verify("tester",P.TESTER and p.godotEdition=="tester")
	verify("default",P.validate_profile(p) and p.cleared==108 and p.dreams==99999 and p.dust==99999)
	verify("owned",P.available(p).size()==42 and p.relics.values().filter(func(e):return e.owned).size()==30)
	for op in ["edit","wallet","roster","bond","spares","elite","base","dawn","bare","dispatch","rest","event","event","board","day","request","week","month","season","first","review","gallery","course","cancel","onboarding","new","reset"]:
		var r=journal.transact("lab",{"op":op,"data":{"stage":6,"dreams":999,"dust":0}},AT)
		if not r.ok:print("ERROR ",op," ",r)
		verify(op,r.ok)
		p=journal.value
		verify("restore "+op,P.parse_profile(P.encode(p))!=null)
		if op=="edit":verify("lower",p.cleared==6 and p.dreams==999 and p.dust==0 and not P.feature_open(p,"event"))
		if op=="new":verify("trial",p.cleared==0 and not p.firstTen and p.trial and p.beginner.count==1)
		if op=="day":verify("advanced login",p.beginner.count==2)
		if op=="event":verify("flip",p.eventFlip==true or p.eventFlip==false)
		if op=="reset":verify("default restored",p.cleared==108 and p.dreams==99999 and P.available(p).size()==42)
	for n in [0,1,5,17,54,60,89,90,107,108,12]:
		var n_={"stage":n,"dust":9999999,"dreams":n}
		var r=journal.transact("lab",{"op":"edit","data":n_},AT)
		verify("exact stage "+str(n),r.ok and journal.load_current(AT) and journal.value.cleared==n and journal.value.dreams==n)
	var stream=journal.backup_text()
	verify("bounds",not journal.transact("lab",{"op":"edit","data":{"stage":109,"dust":0,"dreams":1}},AT).ok and stream==journal.backup_text())
	print("TESTER checks=",total," failures=",failures)
	quit(1 if failures else 0)

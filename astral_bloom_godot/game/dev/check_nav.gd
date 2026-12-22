extends SceneTree
## Compare the bot's independently computed targets to a web trace.
## The trace is read AFTER move(). These numbers never steer the pilot.
const Bench=preload("res://dev/bench.gd")
const Nav=preload("res://dev/navigator.gd")
const DT=1./60.
var start=0
var diffs=0
var runs=0
var ticks=0
var results=[]
var checks=0
func _initialize():
	var args=OS.get_cmdline_user_args()
	start=Time.get_ticks_msec()
	for h in 9:
		if args.has("quick") and h!=0:continue
		if args.has("hero") and int(args[args.find("hero")+1])!=h:continue
		for w in 2:
			if args.has("quick") and w:continue
			var prefix=Bench.TAPES+"%d-%d"%[h,w]
			var batch=JSON.parse_string(FileAccess.get_file_as_string(prefix+".json"))
			var xy=FileAccess.get_file_as_bytes(prefix+".bin").to_float64_array()
			for row in batch.cases:
				trial(h,w,row,xy)
				if args.has("quick") and runs>=3:break
			print("DODGE ",h,"-",w," ticks ",ticks," changed ",diffs," seconds ",(Time.get_ticks_msec()-start)/1000.)
	var path="res://../proof/steering.json" if args.is_empty() else "res://../work/nav-quick.json"
	var f=FileAccess.open(path,FileAccess.WRITE)
	var summary={"runs":runs,"ticks":ticks,"different":diffs,"checks":checks,"seconds":(Time.get_ticks_msec()-start)/1000.,"results":results,"source":"GDScript generates movement from current game objects. Compare each target against the archived web simulation, plus final stats. Per coordinate tolerance 0.0001."}
	f.store_string(JSON.stringify(summary,"  "))
	f.close()
	print("COMPLETE ",runs," ",diffs," / ",ticks," frames")
	quit(0 if diffs==0 else 1)

func trial(hero,w,row,xy):
	var g=Bench.setup_boss(hero,w,int(row.stage),int(row.card),int(row.seed))
	var pilot=Nav.new()
	if g.weapon in ["melee","orbit"]:pilot.prefer_y=.4
	var start_tick=int(row.start)*2
	var intro=int(row.intro)
	var before
	var barrier=false
	var broken=0
	var first=[]
	var peak=0.
	var discrepancy=0
	var time0=Time.get_ticks_usec()
	for tick in intro+1800:
		g.power=3
		if tick==intro:
			before=[g.stats.damage,g.stats.deaths,g.graze,g.stats.cancelled]
			g.player.invincible=0.
			barrier=g.player.barrier
		if tick>=intro:g.player.lives=3
		pilot.move(g)
		var k=start_tick+tick*2
		var error=maxf(absf(g.player.targetX-xy[k]),absf(g.player.targetY-xy[k+1]))
		peak=maxf(peak,error)
		if error>.0001:
			if not first:first=[tick,g.player.targetX,g.player.targetY,xy[k],xy[k+1]]
			discrepancy+=1
		if tick<intro:g.player.invincible=1.
		g.update(DT)
		if tick>=intro:
			if barrier and not g.player.barrier:broken+=1
			barrier=g.player.barrier
	var elapsed=(Time.get_ticks_usec()-time0)*.001
	var after=[g.stats.damage,g.stats.deaths+broken,g.graze,g.stats.cancelled]
	var ending=[g.seed,g.bullets.size(),g.player.x,g.player.y]
	var matching=true
	for j in 4:
		if absf(after[j]-before[j]-row.stats[j])>.0001 or absf(ending[j]-row.end[j])>.0001:matching=false
	if not matching or discrepancy:
		diffs+=1
		if diffs<=6:print("DIFF ",hero," ",w," ",row.stage," ",row.seed," ",discrepancy," ",first," ",matching)
	runs+=1
	ticks+=pilot.ticks
	checks+=pilot.ticks*2+8
	results.append({"hero":hero,"weapon":w,"zone":row.stage,"seed":row.seed,"ticks":pilot.ticks,"deviated":discrepancy,"first":first,"maximum_error":peak,"summary_matches":matching,"ms":elapsed})
	g.release()

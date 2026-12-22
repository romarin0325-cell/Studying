extends SceneTree
const Bench=preload("res://dev/bench.gd")
func _initialize():
	var root="res://../"
	var canned=JSON.parse_string(FileAccess.get_file_as_string(root+"work/baseline/shooter/lab/lab-data.json"))
	var bench=Bench.new()
	var args=OS.get_cmdline_user_args()
	var full=not args.has("quick")
	var heroes=[]
	var started=Time.get_ticks_msec()
	for i in canned.heroes.size():
		if args.has("one") and i!=0:continue
		heroes.append(bench.measure(i,canned.heroes[i],full))
	var result={"source":"Git 9f748e4a shooter/lab/lab-data.json","assay":"Native GDScript, 60 ticks/s. Development only. No relics. Stationary P1..5 and distance 100/260/450, moving, five targets, ultimates. Battle uses recorded target coordinates only from original dodge bot. 3 cards x 5 seeds x 30s per weapon, P3, fixed life and boss HP per source lab.","hero_count":heroes.size(),"units":heroes,"duration_seconds":(Time.get_ticks_msec()-started)*.001,"trials":bench.trials,"ticks":bench.ticks,"checks":bench.checks,"mismatches":bench.issues,"seeds":canned.seeds,"arenas":canned.arenas,"battles":bench.samples}
	var path=root+("work/balance-dev.json" if args else "proof/balance.json")
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"  ",false,true))
	f.close()
	print("BALANCE ",bench.checks," checks, ",bench.trials," trials, ",bench.ticks," ticks, ",bench.issues.size()," mismatch, ",result.duration_seconds,"s")
	quit(0 if bench.issues.is_empty() else 1)

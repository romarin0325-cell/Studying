extends "res://dev/harness.gd"
## Interleaved recording only. The web reference runs separately, outside this process.
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.mode="normal"
	app.sound.sync(ar.prefs)
	var input=JSON.parse_string(FileAccess.get_file_as_string(folder+"duet/plan.json"))
	var audit=[]
	var cuts=[]
	var start=0
	await flush(5)
	start=Engine.get_process_frames()
	var produced=0
	expect(tag=="540x960","matching capture sizes")
	for s in input.scenes:
		var g
		if s.get("menu"):
			app.select_hero(int(s.h))
			if not produced:ui.changed=app.age-1.
			app.weapon=int(s.w)
		else:
			app.hero=int(s.h)
			app.weapon=int(s.w)
			app.stage_id=int(s.z)
			app.seed_no=int(input.seed)-1
			app.begin_run()
			g=app.game
			expect(g.height==800 and g.mode=="normal","same field")
			if s.phase>=-1:
				g.startStage(int(s.z),2)
				g.spawnBoss()
				g.setMaxPower()
				if s.phase>=0:
					g.phase="boss"
					g.declareCard(int(s.phase))
		var frame_id=Engine.get_process_frames()+1
		cuts.append({"name":s.name,"first":frame_id,"tick":produced})
		print("PAIR ",frame_id," / ",produced," ",s.name)
		for i in int(s.n):
			if g:
				if i%5==0:
					var pos=s.moves[i/5]
					g.move(pos[0],pos[1])
				if i==s.bomb:expect(g.bomb(),"cast "+s.name)
				g.update(1./60.)
				app.animate_flight(1./60.)
				app.dispatch_events()
				if i%10==9 or i+1==s.n:
					audit.append([produced+1,g.phase,g.seed,g.score,g.player.lives,g.bombs,g.power,g.kills,g.graze,g.bullets.size(),g.enemies.size(),g.stats.shots,g.stats.hits,roundi(g.player.x*100),roundi(g.player.y*100),g.stats.deaths])
			produced+=1
			await flush(1)
		if g:expect(not g.finished and ui.page=="flight","continuous gameplay "+s.name)
	expect(produced==input.frames and Engine.get_process_frames()-start==produced,"one simulation tick per produced video frame")
	var file=FileAccess.open(folder+"duet/native.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"height":800,"frames":produced,"cuts":cuts,"sample":audit,"checks":checks,"issues":failed},"  "))
	file.close()
	out.append({"cuts":cuts,"frames":produced})
	finish("paired")

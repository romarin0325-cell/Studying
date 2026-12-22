extends SceneTree
const Studio=preload("res://dev/studio.gd")
var lab
var checks=[]
var failures=0
var short=false
var output="res://../proof/"
var closing=false

func _initialize():
	auto_accept_quit=false
	root.title="Astral Bloom   /   전투 실험실"
	root.min_size=Vector2i(960,600)
	lab=Studio.new()
	root.add_child(lab)
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.close_requested.connect(finish)
	if OS.get_cmdline_user_args().has("audition"):
		call_deferred("audition")
	elif OS.get_cmdline_user_args().has("census"):
		call_deferred("compare_census")
	elif OS.get_cmdline_user_args().has("inspect"):
		short=OS.get_cmdline_user_args().has("short")
		call_deferred("verify")

func wait_for(n=2):
	for i in n:await RenderingServer.frame_post_draw

func finish():
	if closing:return
	closing=true
	lab.shutdown()
	var start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<270:await process_frame
	quit(1 if failures else 0)

func snap(id):
	await wait_for()
	var path=output+"lab-"+id+".png"
	root.get_texture().get_image().save_png(path)
	print("SCREEN ",id)

func expect(ok,why):
	checks.append([why,ok])
	if not ok:print("FAIL ",why);failures+=1
	return ok

func pointer(x,down):
	var e=InputEventMouseButton.new()
	e.pressed=down
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=lab.safe.position+lab.zoom*x
	e.global_position=e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func hit(code):
	await wait_for(1)
	for a in lab.areas:
		if a[0]!=code:continue
		var pt=a[1].get_center()
		var target=lab.hit(pt)==code
		for down in [true,false]:pointer(pt,down)
		await wait_for()
		return expect(target,"tap "+code)
	return expect(false,"target "+code)

func step(n):
	for i in n:
		lab.advance()
		if i%10==0:
			lab.paint_steps(10)
			await wait_for(1)
	lab.paint_steps(0)
	await wait_for()

func compare_checks():
	var prior=lab.snapshot()
	await hit("swap")
	expect(lab.choice[0]==prior.choice[1] and lab.skin[1]==prior.skin[0],"swap keeps costumes paired")
	await hit("swap")
	await hit("classic")
	var left=lab.lanes[0]
	var right=lab.lanes[1]
	expect(lab.comparison and left.older and not right.older and left.history.visible and right.stage.visible,"two native renderers")
	expect(lab.choice==[0,0] and lab.zone==10 and lab.trial==4,"source lab comparison defaults")
	expect(lab.rng_seed==41 and lab.mode_id()=="normal","default preview seed and difficulty")
	expect(not left.stage.visible and left.arena.material==null and right.arena.material!=null,"compositor isolation")
	expect(left.game.player.y==750. and right.game.player.y==750.,"same home")
	await step(247)
	await snap("classic")
	expect(left.game.bullets.size()>0 and right.game.bullets.size()>0,"two live boss patterns")
	await hit("card/2")
	await hit("zone/1")
	await hit("card/1")
	await hit("find/0")
	await hit("pilot/15")
	expect(lab.choice==[15,15] and left.arm==1 and right.arm==1 and left.hero==7 and right.hero==7,"shared selection")
	await hit("sound/0")
	expect(lab.early_score.enabled and lab.early_score.song.playing and lab.mixer.muted and lab.early_score.song_key=="card1","classic boss mix")
	await step(165)
	await hit("bomb")
	await step(36)
	expect(left.game.stats.bombs==1 and right.game.stats.bombs==1,"historic simultaneous bloom")
	await snap("classic-cast")
	await hit("sound/1")
	expect(not lab.early_score.enabled and not lab.early_score.song.playing and not lab.mixer.muted and lab.mixer.song=="1-boss","present boss mix")
	await hit("trial/0")
	await hit("sound/0")
	await hit("zone/10")
	expect(lab.early_score.song_key=="wave0","earlier weekly reuses regional chart")
	expect(left.game.boss.y==370. and right.game.boss.y==370.,"same 380-unit start")
	expect(left.game.seed==41 and right.game.seed==41,"same seed in both engines before the first shot")
	await step(160)
	# Independent samples at 160 / 60 s from the two archived JavaScript games.
	expect(absf(left.game.boss.x-329.95522831935807)<1.e-6 and absf(left.game.boss.y-180.4997500527024)<1.e-6,"earlier boss continues its sine path")
	expect(right.game.boss.x==225. and right.game.boss.y==370.,"current boss stays in place")
	expect(absf(left.game.stats.damage-600.1128)<1.e-6 and absf(right.game.stats.damage-743.75)<1.e-6,"historic station damage for P3 hero 7-B")
	expect(left.game.bullets.is_empty() and right.game.bullets.is_empty(),"attacks off in both battles")
	await hit("find/0")
	await hit("pilot/1")
	await step(180)
	await snap("classic-station")
	await hit("trial/3")
	await hit("zone/0")
	await step(399)
	await snap("classic-wave")
	expect(left.game.phase=="wave" and right.game.phase=="wave","both waves")
	var center=lab.frameset[0].position+lab.frameset[0].size*Vector2(.35,.48)
	pointer(center,true)
	pointer(center,false)
	await step(1)
	for v in lab.lanes:expect(v.manual_left==89 and absf(v.game.player.targetX-157.5)<.1,"timed manual control in comparison")
	await hit("sound/-1")
	await hit("play")
	expect(lab.snapshot()==prior and left.stage.visible and left.arena.material!=null,"settings and rendering restore")
	await hit("classic")
	expect(lab.choice==[1,1] and lab.zone==0 and lab.trial==3,"comparison selections remembered")
	await hit("table")
	await hit("sort/11")
	expect(lab.stat_column==11 and lab.stats[0].single==lab.stats[0].ultimate.single,"one-target ultimate")
	await hit("sort/12")
	expect(lab.stat_column==12 and lab.stats[0].crowd_ult==lab.stats[0].ultimate.crowd,"five-target ultimate")
	await snap("classic-table")
	await hit("play")

func audition():
	lab.movie=true
	await wait_for(8)
	lab.execute("classic")
	var samples=[]
	for part in 4:
		lab.execute("sound/-1")
		if part==2:
			lab.trial=3
			lab.zone=1
			lab.choice=[14,14]
		lab.execute("reset")
		lab.execute("sound/"+str(part%2))
		var records=[]
		for i in 360:
			if i==210:lab.execute("bomb")
			lab.advance()
			lab.paint_steps(1)
			if (i+1)%30==0:
				var state=[]
				for v in lab.lanes:
					var g=v.game
					state.append([g.seed,g.stats.damage,g.stats.shots,g.stats.bombs,g.stats.deaths,g.bullets.size(),g.player.x,g.player.y])
				records.append(state)
			await wait_for(1)
		if part%2==1:expect(samples[-1].battle==records,"audio switch leaves both replay states identical "+str(part))
		samples.append({"trial":lab.trial,"zone":lab.zone,"weapon":lab.choice[0],"listen":lab.listen,"battle":records})
		print("PART ",part," ",lab.trial," listening ",lab.listen," ",records[-1])
	var f=FileAccess.open(output+"lab-audition.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"labels":["seed","damage","shots","bombs","deaths","bullets","x","y"],"sample_interval":30,"ticks":1440,"checks":checks,"failures":failures,"parts":samples},"  "))
	f.close()
	lab.execute("sound/-1")
	print("AUDITION DONE ",checks.size()," FAIL ",failures)
	finish()

func compare_census():
	lab.movie=true
	await wait_for(8)
	lab.execute("classic")
	for kind in [0,3,4]:
		lab.trial=kind
		for i in (36 if kind==4 else 18):
			var hero=i%18
			lab.choice=[hero,hero]
			lab.zone=int(i/3) if kind==4 else (i*5)%12
			lab.card=i%3
			lab.reset()
			for k in 385:
				if k==171 and kind!=4:lab.execute("bomb")
				lab.advance()
				if k in [0,45,120,189,221,264,302,384]:
					lab.paint_steps(6)
					await wait_for()
			for v in lab.lanes:
				expect(v.frames==385,"mode %d index %d lane %d"%[kind,i,v.side])
				expect(v.game.stats.shots>0 or v.game.stats.damage>0 or v.game.weapon in ["melee","orbit","laser"],"active %d %d %d"%[kind,i,v.side])
			if i%6==5:print("GROUP ",kind," ",i+1)
	var data={"checks":checks.size(),"failures":failures,"steps":checks}
	var f=FileAccess.open(output+"lab-classic-census.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  "))
	f.close()
	print("HISTORY DONE ",checks.size()," FAIL ",failures)
	finish()

func verify():
	lab.movie=true
	await wait_for(10)
	expect(lab.stats.size()==18,"table present")
	await compare_checks()
	if short:
		print("COMPARE DONE ",checks.size()," FAIL ",failures)
		finish()
		return
	await step(315)
	for i in 2:
		var sample=lab.stats[lab.choice[i]]
		expect(lab.lanes[i].dps()>0 and is_equal_approx(round(lab.lanes[i].first_hit*100./60.)/100.,sample.firstHit),"first impact matches P3 "+sample.label)
	await snap("duel")
	await hit("find/1")
	await snap("weapons")
	await hit("pilot/3")
	await hit("distance/100")
	await step(160)
	expect(lab.lanes[1].first_hit>0,"melee reaches at 100")
	await hit("table")
	await hit("sort/5")
	await snap("table")
	await hit("side/1")
	await hit("assign/0")
	await hit("play")
	expect(lab.choice==[0,0],"weapon table assignment")
	await hit("outfit/0")
	await hit("trial/2")
	await step(148)
	expect(lab.lanes[0].game.enemies.size()==5,"five stationary targets")
	expect(lab.lanes[0].game.stats==lab.lanes[1].game.stats,"same stats in different outfits")
	expect(lab.lanes[0].art.actor(0)!=lab.lanes[1].art.actor(0) and lab.skin[1]==-1,"independent textures")
	await snap("skins")
	await hit("outfit/0")
	await hit("outfit/0")
	await hit("find/1")
	await hit("pilot/3")
	await hit("trial/1")
	await hit("power/5")
	await step(75)
	expect(lab.lanes[0].game.enemies[0].x!=225. and lab.lanes[1].game.power==5,"moving target at P5")
	await hit("power/3")
	await hit("trial/3")
	await hit("mode")
	await hit("seed")
	await hit("speed/1")
	await hit("sound/0")
	await step(219)
	expect(lab.lanes[0].game.mode=="hard" and lab.rng_seed==97 and lab.rate==1,"difficulty speed seed")
	expect(not lab.mixer.muted and lab.mixer.song=="0-stage","A sound")
	await hit("sound/-1")
	await hit("pause")
	var before=lab.lanes[0].frames
	await hit("step")
	expect(lab.stopped and lab.lanes[0].frames==before+1,"step once")
	var at=lab.frameset[1].position+lab.frameset[1].size*Vector2(.75,.34)
	pointer(at,true)
	pointer(at,false)
	await hit("step")
	for v in lab.lanes:expect(v.manual_left==89 and absf(v.game.player.targetX-337.5)<.1 and absf(v.game.player.targetY-306)<.1,"shared targeting")
	await hit("pause")
	await hit("mode")
	await hit("mode")
	await hit("mode")
	for n in 4:await hit("seed")
	await hit("speed/2")
	await hit("trial/4")
	await hit("zone/7")
	await hit("card/1")
	await step(318)
	await snap("boss")
	expect(lab.lanes[1].game.boss.card==1 and lab.lanes[1].game.bullets.size()>0,"boss stage 7")
	await hit("bomb")
	await step(46)
	await snap("cast")
	expect(lab.lanes[0].game.stats.bombs==1 and lab.lanes[1].game.stats.bombs==1,"simultaneous ultimates")
	await hit("avoid")
	await hit("reset")
	await hit("trigger/1")
	expect(lab.lanes[0].game.stats.bombs==0 and lab.lanes[1].game.stats.bombs==1 and not lab.avoid,"one ultimate")
	expect(lab.ar.directory=="" and lab.lanes[0].archive.directory=="" and lab.lanes[1].archive.directory=="","no profile on disk")
	lab.movie=false
	await hit("speed/0")
	await wait_for(20)
	expect(lab.lanes[0].frames in range(4,8),"quarter playback")
	await hit("speed/3")
	var f0=lab.lanes[0].frames
	await wait_for(25)
	expect(lab.lanes[0].frames-f0==50,"double playback")
	await hit("pause")
	f0=lab.lanes[0].frames
	await wait_for(10)
	expect(lab.lanes[0].frames==f0,"frozen")
	await hit("step")
	expect(lab.lanes[0].frames==f0+1,"frozen and step")
	var data={"checks":checks.size(),"failures":failures,"steps":checks}
	var f=FileAccess.open(output+"lab-"+str(root.size.x)+"x"+str(root.size.y)+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  "))
	f.close()
	print("LAB DONE ",checks.size()," FAIL ",failures)
	finish()

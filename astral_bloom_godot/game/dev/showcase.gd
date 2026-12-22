extends "res://dev/harness.gd"
## Deterministic staging for camera, boss declaration and HUD reviews. No production entry.
var movie=false
var frame_no=0
var cuts=[]
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.mode="normal"
	app.sound.sync(ar.prefs)
	movie=app.args.has("movie")
	if app.args.has("portraits"):
		await inspect_portraits()
		finish("portraits")
		return
	if movie:
		await reel()
	else:
		await inspect_cues()
		if app.args.has("short"):
			app.quit_after_silence()
			return
	out.append({"cuts":cuts,"frames":frame_no,"method":"explicit encounter setup, fixed 60-tick engine, live rendering"})
	finish("movie" if movie else "cues")

func encounter(h,w,zone):
	app.hero=h
	app.weapon=w
	app.stage_id=0
	app.seed_no=40
	app.begin_run()
	var g=app.game
	if zone>=0:
		g.startStage(zone,2)
		g.spawnBoss()
		g.setMaxPower()
		ui.cues.clear()
	return g

func tick():
	var g=app.game
	g.update(1./60.)
	app.animate_flight(1./60.)
	app.dispatch_events()
	frame_no+=1

func roll(n):
	for i in n:
		tick()
		await flush(1)

func inspect_portraits():
	app.sound.muted=true
	await flush(10)
	for pair in [[0,"rumi"],[7,"duet"],[8,"form"],[0,"sun"]]:
		ar.p.equipped=["sun"] if pair[1]=="sun" else ar.START.duplicate()
		ar.p.owned=ar.p.equipped.duplicate()
		var g=encounter(pair[0],0,1)
		await roll(55)
		g.phase="boss"
		g.declareCard(2)
		await roll(9)
		if pair[1]=="rumi":await shot("panel-boss")
		await roll(95)
		expect(g.bomb(),"cast "+pair[1])
		await roll(8)
		await shot("panel-"+pair[1])
		await roll(20)
		await shot("cast-"+pair[1])

func inspect_cues():
	app.sound.muted=true
	app.mark_boot("before-flush")
	await flush(5)
	app.mark_boot("after-flush")
	var g=encounter(0,0,-1)
	app.mark_boot("encounter")
	await roll(34)
	app.mark_boot("simulation")
	if app.args.has("short"):return
	await shot("cue-01-entry")
	await roll(96)
	g.move(380,g.height-76)
	await roll(18)
	expect(g.player.x>365 and g.player.y>g.height-90,"pilot under hot zone")
	await shot("cue-02-under-button")
	for zone in [0,1,5,10,11]:
		g=encounter(7 if zone==10 else zone%9,1,zone)
		await roll(55)
		if zone==0 or zone==10:await shot("cue-03-alarm-%02d"%zone)
		g.phase="boss"
		g.declareCard(zone%3)
		await roll(27)
		await shot("cue-04-phase-%02d"%zone)
		await roll(98)
		expect(g.bomb(),"cast "+str(zone))
		await roll(24)
		await shot("cue-05-bloom-%02d"%zone)
		if zone==0:
			await roll(115)
			g.breakCard("kill")
			await roll(24)
			await shot("cue-06-break")
	for victory in [true,false]:
		g=encounter(0,0,0)
		app.start_id=0
		g.score=526410 if victory else 27055
		g.kills=96
		g.bestCombo=83
		g.graze=21
		g.stats.deaths=0 if victory else 6
		g.stats.spellsCaptured=3 if victory else 0
		g.spellBonusTotal=35270 if victory else 0
		g.timeBonus=15000 if victory else 0
		g.rankBonus=4000 if victory else 0
		g.scoreBonus=32144 if victory else 0
		app.finish(victory)
		await flush()
		await shot("cue-07-victory" if victory else "cue-08-defeat")
	app.go_home()
	await flush(3)

func cut(label):
	cuts.append({"name":label,"physics_tick":frame_no,"movie_frame":Engine.get_process_frames()})
	print("CUT ",cuts[-1])
func reel():
	await flush(6)
	cut("Home")
	await flush(76)
	await click("hero/1","home",true)
	await flush(70)
	await click("weapon/1","home")
	await flush(40)
	await click("go","flight",true)
	var g=app.game
	cut("Luna, first stage")
	for i in 596:
		if i%5==0:g.move(225+119*sin(float(i)/44.),g.height*(.72+.053*sin(i*.038)))
		if i==366:
			keypress(KEY_SPACE,true)
			keypress(KEY_SPACE,false)
		tick()
		await flush(1)
	cut("Prism, Rumi")
	g=encounter(0,0,0)
	for i in 594:
		if i%4==0:
			var x=80 if i<230 else 225+130*sin(i*.019)
			g.move(x,g.height*.75+52*cos(i*.03))
		tick()
		await flush(1)
	for test in [[4,1,3,0,310,481],[2,1,11,2,182,392],[7,1,2,1,143,376]]:
		cut("stage %d card %d hero %d"%[test[2],test[3],test[0]])
		g=encounter(test[0],test[1],test[2])
		g.phase="boss"
		g.declareCard(test[3])
		for i in test[5]:
			if i%5==0:g.move(225+107*sin(i*.017),g.height*.73+43*cos(i*.037))
			if i==test[4]:
				keypress(KEY_SPACE,true)
				keypress(KEY_SPACE,false)
			tick()
			await flush(1)
	cut("end")
	expect(ui.page=="flight","movie runs to final cut")


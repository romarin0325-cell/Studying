extends "res://dev/harness.gd"
## Live captures for the separate local viewer. Set the encounter once, then send movement and Space.
const Navigator=preload("res://dev/navigator.gd")
const WHERE=[0,2,1,4,10,8,9,11,3,7,6,5,11,0,10,3,6,1,5,4]
const PHASE=[1,2,2,1,2,2,1,2,0,2,1,2,2,0,2,1,1,2,0,1]
const SEGMENTS=[[0,10],[10,20],[20,38],[38,56]]
const CAST_AT=189
var total=0
var commands=[]

func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.mode="normal"
	ar.prefs.sound=true
	ar.prefs.music=true
	app.sound.sync(ar.prefs)
	var index=0
	for i in SEGMENTS.size():
		if app.args.has("part"+str(i)):index=i
	await flush(12)
	expect(tag=="540x1080" and Engine.physics_ticks_per_second==60,"540 x 1080 native movie")
	for k in range(SEGMENTS[index][0],SEGMENTS[index][1]):
		await encounter(k)
		if failed:break
		if app.args.has("one"):break
	var f=FileAccess.open(folder+"tape-"+str(index)+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(commands,"",false,true))
	f.close()
	print("BOOK FRAMES ",total)
	finish("screenbook"+str(index))

func encounter(key):
	var solo=key<20
	var z=WHERE[key] if solo else int((key-20)/3)
	var card=PHASE[key] if solo else (key-20)%3
	var h=int(key/2) if key<18 else 0
	var w=key%2 if key<18 else 0
	ar.p.equipped=["sun"] if key==18 else (["holyflame"] if key==19 else ar.START.duplicate())
	ar.p.owned=ar.p.equipped.duplicate()
	app.hero=h
	app.weapon=w
	app.stage_id=z if z<6 else 0
	app.seed_no=1471
	app.art.prepare_stage(z)
	app.begin_run()
	var g=app.game
	g.startStage(z,2)
	g.spawnBoss()
	if solo:g.setMaxPower()
	g.phase="boss"
	g.declareCard(card)
	var bot=Navigator.new()
	if g.weapon in ["melee","orbit"]:bot.prefer_y=.36
	var duration=480 if solo else 600
	var record={"key":key,"first":Engine.get_process_frames()+1,"ticks":duration,"hero":h,"weapon":w,"actor":g.hero.name,"gear":g.hero.weapons[w].name,"skill":app.bomb_info()[0],"zone":z,"dungeon":g.dungeon.name,"boss":g.dungeon.boss,"phase":card,"spell":g.stageSpells[card].name,"artifacts":ar.p.equipped.duplicate(),"initial_power":g.power,"card_hp":g.boss.hp,"cast_input":CAST_AT if solo else -1}
	expect(g.mode=="normal" and g.height==900 and g.heroIndex==h and g.weaponIndex==w and g.stageIndex==z,"selected loadout "+str(key))
	print("SCENE ",key," from ",record.first," ",record.actor," ",record.gear," / ",record.boss," ",record.spell)
	var tape=[]
	var samples=[]
	var max_bullets=0
	var density=[]
	var signs=[]
	var active={}
	var first_peak=0
	for i in duration:
		bot.move(g)
		tape.append([g.player.targetX,g.player.targetY])
		if solo and i==CAST_AT:
			keypress(KEY_SPACE,true)
			keypress(KEY_SPACE,false)
		g.update(1./60.)
		app.animate_flight(1./60.)
		app.dispatch_events()
		if g.bullets.size()>max_bullets:
			max_bullets=g.bullets.size()
			first_peak=i
		density.append(g.bullets.size())
		if (i+1)%60==0:
			samples.append([i+1,g.phase,g.bossPattern,g.score,g.stats.damage,g.stats.shots,g.stats.deaths,g.stats.bombs,g.bullets.size(),g.graze,g.player.x,g.player.y,g.seed,g.stats.hits,g.stats.cancelled,g.stats.spellsCaptured,g.lasers.size(),g.hazards.size(),g.power,g.bombs,g.player.lives,g.shots.size(),g.enemies.size(),g.timeStop])
		total+=1
		await flush(1)
		var b=ui.banner
		if b and b.get("style") in ["spell","bloom"]:
			if active.get("style")!=b.style or active.get("title")!=b.title:
				active={"title":b.title,"style":b.style,"begin":i,"rail":b.rail,"min_gap":g.height,"pilot_over_title":0}
				signs.append(active)
			active.end=i
			var cy=g.player.y-app.lens.position.y+g.height*.5
			var gap=absf(b.rail*g.height-cy)
			active.min_gap=minf(active.min_gap,gap)
			if gap<64. and ui.now-b.start>.06 and ui.now-b.start<b.duration-.09:active.pilot_over_title+=1
	expect(Engine.get_process_frames()+1-record.first==duration,"complete frames "+str(key))
	expect(g.stats.bombs==(1 if solo else 0),"hero command "+str(key))
	expect(not g.finished and not app.paused and ui.page=="flight","live until cut "+str(key))
	record.peak_bullets=max_bullets
	record.signs=signs
	record.density=density
	record.peak_frame=first_peak
	record.sample=samples
	record.end_stats=g.stats.duplicate(true)
	commands.append(tape)
	out.append(record)
	app.release_game()

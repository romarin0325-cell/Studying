extends "res://dev/harness.gd"
var effects={}
var attacks={}
var kinds={}
var max_b=0
var key=""
var counts={}
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.sound=false
	app.sound.sync(ar.prefs)
	var page_count=0
	var ticks=0
	for k in range(56):
		var is_cast=k<20
		if app.args.has("cast") and not is_cast:continue
		if app.args.has("bosses") and is_cast:continue
		var zone=0 if is_cast else (k-20)/3
		var card=0 if is_cast else (k-20)%3
		var h=k/2 if k<18 else 0
		var w=k%2 if k<18 else 0
		app.hero=h
		app.weapon=w
		ar.p.equipped=["leaf","mirror","blessing"] if k==4 else (["sun"] if k==18 else (["holyflame"] if k==19 else ar.START.duplicate()))
		ar.p.owned=ar.p.equipped.duplicate()
		app.stage_id=0
		app.seed_no=40
		app.begin_run()
		var g=app.game
		g.startStage(zone,2)
		g.spawnBoss()
		g.phase="boss"
		g.declareCard(card)
		g.setMaxPower()
		app.stage.phase_light=1.
		ui.tint=Color(g.hero.color)
		ui.banner={}
		ui.cues.clear()
		key="pilot-%02d-%d"%[h,w] if k<18 else ("override-%02d"%k if is_cast else "boss-%02d-%d"%[zone,card])
		print("GALLERY ",key," ",g.weapon," ",g.stageSpells[card].name)
		var maxshots=0
		var high=0
		var bomb_tick=115
		for i in (395 if is_cast else 626):
			ticks+=1
			g.player.invincible=20
			if g.boss:g.boss.hp=g.boss.maxHp
			if i%31==0:
				var m=g.boss
				g.move(clampf(m.x+sin(i*.02)*42,85,365) if m else 225,g.height*(.38 if g.weapon=="melee" else .78)+10*cos(i*.025))
			if i==bomb_tick and is_cast:
				expect(g.bomb(),"bomb "+key)
			g.update(1./60.)
			maxshots=max(maxshots,g.shots.size())
			high=max(high,g.bullets.size())
			max_b=max(max_b,g.bullets.size())
			if i%22==0:
				for f in g.effects:effects[f.type]=true
				for s in g.shots:attacks[s.type]=true
				for b in g.bullets:kinds[b.kind]=true
			if i%20==0 or i in [100,167,286,338,525,601]:
				ui.cues.clear()
				ui.banner={}
				app.stage.clock=g.realTime-.016
				app.stage.bloom_flash=clampf(1.-1.65*(i-bomb_tick)/60.,0.,1.) if is_cast and i>=bomb_tick else 0.
				app.stage.paint(.016)
				await flush(1)
				if is_cast and (i==100 or i==167 or i==286 and k%2==0):
					await shot(key+"-%d"%i)
				elif not is_cast and i in [338,525]:
					await shot(key+"-%d"%i)
		counts[key]=[maxshots,high]
		page_count+=1
		app.release_game()
	out.append({"samples":page_count,"ticks":ticks,"peak":max_b,"effects":effects.keys(),"shots":attacks.keys(),"kinds":kinds.keys(),"peaks":counts})
	ui.page="home"
	finish("gallery"+("-cast" if app.args.has("cast") else ("-bosses" if app.args.has("bosses") else "")))

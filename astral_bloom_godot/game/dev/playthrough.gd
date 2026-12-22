extends "res://dev/harness.gd"
func fingerprint(g,tick):
	var sum=0.
	for b in g.bullets:sum+=b.x+b.y
	return [tick,g.phase,g.stageIndex,g.room,g.score,g.player.lives,g.power,g.graze,g.kills,g.stats.shots,g.stats.hits,roundi(g.stats.damage*100),g.enemies.size(),g.bullets.size(),g.lasers.size(),g.hazards.size(),g.stats.cancelled,g.bombs,g.seed,roundi(sum*100),roundi(g.player.x*100),roundi(g.player.y*100),g.stats.deaths,g.stats.bombs,roundi(g.totalTime*1000),g.stats.spellsCaptured]
func run(host):
	setup(host)
	ar.raw.tutorial=true
	ar.commit()
	await flush()
	var recording=app.args.has("film_play")
	var mode="playthrough"
	if app.args.has("marathon"):mode="marathon"
	var marathon=mode=="marathon"
	var assisted=app.args.has("assist")
	var rooms=21 if marathon else 3
	if assisted:mode+="-assisted"
	await click("routes","routes")
	await click("mode/0")
	await click("route/6" if marathon else "route/0")
	await click("home","home")
	await click("go","flight")
	var g=app.game
	var tape={"opts":{"stage":0,"hero":app.hero,"weapon":app.weapon,"seed":app.seed_no,"height":g.height,"challenge":marathon,"artifacts":g.artifacts.duplicate(),"mode":g.mode},"commands":[],"sample":[]}
	var pilot=preload("res://dev/pilot.gd").new()
	var ticks=0
	var room=0
	var points=0
	var metrics=[]
	var last=""
	var before=0
	while room<rooms and ticks<185000:
		if ui.page=="flight":
			var state=g.phase+str(g.bossPattern)
			if last!=state:
				last=state
				print(mode," ",room," ",state," ",ticks," ",g.player.lives," ",g.power," ",g.bombs," ",g.score)
				if not recording and g.phase in ["warning","boss"] and room==2:
					app.stage.paint(.016)
					await flush()
			if ticks>before+13000:break
			if assisted:g.player.invincible=20
			var record=(ticks%3 if g.phase=="boss" else ticks%5)==0
			var old_cast=pilot.bombs
			pilot.drive(g,ticks)
			if record:tape.commands.append([ticks,"move",g.player.targetX,g.player.targetY,pilot.bombs>old_cast])
			g.update(1./60.)
			if recording:app.animate_flight(1./60.)
			ticks+=1
			if ticks%10==0 or g.phase in ["quiz","defeat"]:tape.sample.append(fingerprint(g,ticks))
			app.dispatch_events()
			if recording:await flush(1)
			elif ticks%90==0 or app.paused:
				app.stage.clock=g.realTime
				app.stage.paint(1./60.)
				await flush(1)
		elif ui.page=="offer":
			await flush()
			if ui.task=="revive":
				tape.commands.append([ticks,"revive"])
				out.append({"revive":room+1,"score":g.score})
				await click("accept","question")
				await pick()
				await click("continue","flight")
				continue
			expect(g.phase=="quiz","room quiz")
			expect(ui.list_kind==["vocab","collocation","grammar"][room%3],"quiz category")
			expect(g.stageIndex==int(room/3) and g.room==room%3,"correct stage")
			before=ticks
			room+=1
			metrics.append({"stage":room,"ticks":ticks,"deaths":g.stats.deaths,"score":g.score,"power":g.power,"lives":g.player.lives,"relics":g.artifacts.size()})
			if room<=3:await shot(mode+"-offer"+str(room))
			await click("accept","question")
			await pick()
			if room%3:
				await click("continue","reward")
				if room==1:await shot(mode+"-reward")
				var heal="life" if g.player.lives<g.maxLife and (g.player.lives<=1 or g.bombs>=(2 if g.stageIndex>=4 else 1)) else "bomb"
				tape.commands.append([ticks,"complete",heal])
				await click("heal_"+heal,"flight")
			elif room<rooms:
				await click("continue","challenge")
				var rewards=ui.proposal.ids
				if room==3:await shot("rewards3")
				expect(rewards.size()==3,"three distinct choices")
				print("CHOICES ",rewards)
				var chosen=rewards[0]
				for id in rewards:
					if id not in ["shield","supernova","burningcore","nail","rainbowring","holysword","cursedsword"]:chosen=id
				for id in ["blessing","steelshield","phoenixfeather","leaf","mirror","eye","cloak","slipper","chocolate","pendant","core","crystal","silver","rainbowring","dew","holy","dragon","spellbook","mask"]:
					if id in rewards:chosen=id;break
				tape.commands.append([ticks,"choose",chosen,rewards.duplicate()])
				var old=g.artifacts.size()
				await click("take/"+chosen,"flight")
				expect(g.artifacts.size()==old+1 and chosen in g.artifacts and not chosen in ar.p.owned,"challenge-only artifact")
			else:
				tape.commands.append([ticks,"complete","score"])
				points=g.score
				await click("continue","result")
		else:break
	expect(room==rooms and g.phase=="victory" and g.finished,"reached final room")
	print("END ",g.phase," ",room,"/",rooms," ticks ",ticks," ",g.stats)
	if g.phase=="victory":
		expect(ui.result.won and ui.result.count==1 and ar.p.tickets.size()==1,"settled one ticket")
		expect(g.scoreBonus==floori(points*.1+.5),"final 10 percent")
		expect(ar.p.clears.get("0:0:easy:"+str(6 if marathon else 0),false),"history")
		expect(ar.p.owned.size()==3 and ar.p.equipped.size()==3,"inventory not changed")
		if marathon:expect(g.artifacts.size()==9,"3 to 9")
		if recording:await flush(186)
		await shot(mode+"-victory")
		app.finish(true)
		expect(ar.p.tickets.size()==1,"double event guarded")
	elif ui.page=="result":await shot(mode+"-lost")
	out.append({"ticks":ticks,"rooms":metrics,"assisted_invulnerability":assisted,"method":"fixed step 60 Hz; scripted pilot chooses move and bomb, real menus via Input events","stats":g.stats,"score":g.score})
	tape.final=fingerprint(g,ticks)
	tape.final_loadout=g.artifacts.duplicate()
	var f=FileAccess.open(folder+"commands-"+mode+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(tape,"",false,true))
	f.close()
	finish(mode+"-film" if recording else mode)

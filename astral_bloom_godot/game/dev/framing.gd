extends "res://dev/harness.gd"
## Screen geometry and active playback. No alterations to the recorded fight.
const Navigator=preload("res://dev/navigator.gd")
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.mode="normal"
	ar.prefs.sound=false
	app.sound.sync(ar.prefs)
	await flush(6)
	for height in [720.,787.,800.,900.,974.,1080.]:
		var smallest=height
		var paths=0
		var held=0
		var readout=0
		var initial_min=height
		for k in ["bloom","spell","stage","enemy","break"]:
			for pos in range(0,int(height)+1):
				for shift in [0.,-64.,64.,-132.,132.,-360.,360.]:
					var desired=clampf(pos+shift,0.,height)
					var ratio=ui.banner_ratio(k,pos,desired,height)
					var center=height*ratio
					paths+=1
					var gap=absf(center-pos)
					if shift==0.:smallest=minf(smallest,gap)
					if gap>=135.:readout+=1
					initial_min=minf(initial_min,gap)
					if center>=182. and center<=height-165.:held+=1
		expect(smallest>=140.,"still core and panel separation "+str(height))
		expect(readout==paths and initial_min>=minf(157.,height*.2)-.00001,"all start positions separated "+str(height))
		expect(held==paths,"HUD margin "+str(height))
		out.append({"height":height,"probes":paths,"min_stationary_gap":smallest,"min_all_starts":initial_min,"hud_safe":held,"initial_gap_min_135":readout})
	for k in [3,17]:await sequence(k)
	finish("framing")

func sequence(key):
	app.hero=int(key/2)
	app.weapon=1
	app.stage_id=4 if key==3 else 1
	app.seed_no=1471
	app.begin_run()
	var g=app.game
	g.startStage(app.stage_id,2)
	g.spawnBoss()
	g.setMaxPower()
	g.phase="boss"
	g.declareCard(1 if key==3 else 2)
	var nav=Navigator.new()
	nav.prefer_y=.36
	var elapsed=0
	var same=true
	var unseen=g.height
	var gap=g.height
	var initial=0.
	var snap_y=0.
	var actor=0.
	for tick in 246:
		nav.move(g)
		if tick==189:
			keypress(KEY_SPACE,true)
			keypress(KEY_SPACE,false)
			initial=ui.banner.get("rail",0.)
		g.update(1./60.)
		app.animate_flight(1./60.)
		app.dispatch_events()
		await flush(1)
		if tick<189:continue
		if ui.banner.get("style")=="bloom":
			same=same and ui.banner.get("rail",0.)==initial
			var cy=g.player.y-app.lens.position.y+g.height*.5
			elapsed+=1
			unseen=minf(unseen,absf(.36*g.height-cy))
			gap=minf(gap,absf(initial*g.height-cy))
			if tick==227:
				snap_y=initial*g.height
				actor=cy
				if app.args.has("capture"):
					app.get_viewport().get_texture().get_image().save_png(folder+"review-"+tag+"/clearance-"+str(key)+".png")
	expect(elapsed>45 and same,"stable active cue "+str(key))
	expect(gap>=135. and snap_y>0,"live clearance "+str(key))
	out.append({"key":key,"height":g.height,"visible_ticks":elapsed,"previous_min_gap":unseen,"min_gap":gap,"anchor_ratio":initial,"frame_227_center_y":snap_y,"frame_227_pilot_y":actor})
	app.release_game()

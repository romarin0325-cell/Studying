extends "res://dev/harness.gd"
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.sound=false
	app.sound.sync(ar.prefs)
	for id in ar.data.DUNGEONS.size():
		app.stage_id=0
		app.seed_no=40
		app.begin_run()
		var g=app.game
		g.startStage(id,0)
		app.stage.refresh()
		var view=app.stage.get_node("Passage")
		expect(view.motif and view.motif.resource_path==view.profile[str(id)].art,"landmark "+str(id))
		for n in 651:
			if n%40==1:g.move(225+sin(n*.01)*138,g.height*.78)
			g.player.invincible=10.
			g.update(1./60.)
			if n%32==0 or n in [373,650]:
				app.stage.clock=g.realTime
				app.stage.paint(.1)
				await flush(1)
			if n in [373,650]:
				ui.banner={}
				ui.cues.clear()
				await shot("route-%02d-%d"%[id,n])
		expect(view.visible and g.phase=="wave","landmark reach "+str(id))
		ar.prefs.effects=false
		app.stage.paint(1./60.)
		await flush()
		expect(not view.visible,"hide on reduced detail")
		ar.prefs.effects=true
		app.release_game()
	ui.page="home"
	finish("route-preview")

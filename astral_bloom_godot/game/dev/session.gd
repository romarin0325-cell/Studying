extends RefCounted
## Editor-only automation. The export presets omit this folder.
var app
func snap(label):
	for f in 4:await app.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img=app.get_viewport().get_texture().get_image()
	var file=ProjectSettings.globalize_path("res://../proof/"+label+".png")
	img.save_png(file)
	print("CAPTURE ",label," ",img.get_size())

func run(host):
	app=host
	var args=app.args
	if args.has("portrait_hd") or args.has("phone_hd") or args.has("wide_hd"):
		var window=app.get_window()
		var expected=Vector2i(1080,1920) if args.has("portrait_hd") else (Vector2i(1080,2340) if args.has("phone_hd") else Vector2i(1920,1080))
		window.borderless=true
		window.size=expected
		for i in 4:await RenderingServer.frame_post_draw
		var measured=app.get_viewport().get_texture().get_image().get_size()
		print("SURFACE expected ",expected," window ",window.size," viewport ",app.get_viewport().size," actual ",measured)
		if measured!=expected:
			app.quit_after_silence(4)
			return
	for test in ["menu","lessons","impact","route_preview","mobile","controls","performance","screenbook","framing","showcase","playthrough","gallery","practice","recovery","paired","controller","signals"]:
		if args.has(test):
			var runner=load("res://dev/"+test+".gd").new()
			await runner.run(app)
			return
	app.sound.muted=true
	if args.has("shots"):
		await shots_qa()
		return
	await app.get_tree().create_timer(.65).timeout
	if args.has("home"):
		await snap("godot-"+str(int(app.size.x))+"-home")
		app.select_hero(1)
		await app.get_tree().create_timer(.42).timeout
		await snap("godot-"+str(int(app.size.x))+"-luna")
	app.quit_after_silence()
func shots_qa():
	var archive=app.archive
	var ui=app.ui
	var stage=app.stage
	archive.adopt(archive.normalize({}))
	archive.override_day="2026-12-22"
	archive.directory=""
	ui.p=archive.p
	app.sound.muted=true
	app.random_pick=false
	app.hero=0
	app.weapon=0
	app.stage_id=0
	app.set_sky()
	await app.get_tree().create_timer(.45).timeout
	var tag="godot-"+str(int(app.size.x))+"-"
	await snap(tag+"home")
	app.hero=1
	app.weapon=1
	app.set_sky()
	await app.get_tree().create_timer(.55).timeout
	await snap(tag+"luna")
	app.hero=0
	app.weapon=0
	app.set_sky()
	for item in ["routes","relics","wardrobe","shop","library","achievements","help"]:
		app.action(item)
		ui.changed=app.age-1.
		ui.enter=app.age-1.
		await snap(tag+item)
		app.go_home()
	var captures=[]
	for test in [["wave",0,0,0,-1,790,-1],["prism",0,0,0,0,304,-1],["bloom",0,0,0,0,325,215],["eclipse",1,1,2,1,287,227],["night",6,1,1,2,265,165]]:
		if app.size.x>800 and test[0]!="prism":continue
		app.hero=test[1];app.weapon=test[2];app.stage_id=test[3]
		app.seed_no=40
		app.begin_run()
		var game=app.game
		var card=test[4]
		if card>=0:
			game.startStage(app.stage_id,2)
			game.spawnBoss()
			game.phase="boss"
			game.declareCard(card)
			game.setMaxPower()
		for i in test[5]:
			if card>=0:
				game.player.invincible=20
				game.boss.hp=game.boss.maxHp
			if i==test[6]:game.bomb()
			if i%45==0 and card<0:game.move(60+((i/45*59)%330),game.height*.73)
			game.update(1./60)
			if i>=test[5]-65:stage.paint(1./60.)
		stage.clock=game.realTime
		stage.phase_light=1. if game.boss else 0.
		ui.banner={}
		ui.cues.clear()
		stage.paint(0.)
		print("SIM ",test[0]," ",game.phase," ",game.time," ",game.bullets.size()," ",game.score," ",game.height)
		captures.append({"id":test[0],"hero":app.hero,"weapon":app.weapon,"stage":app.stage_id,"card":card,"ticks":test[5],"bomb_at":test[6],"state":[game.stageIndex,game.heroIndex,game.weaponIndex,game.phase,game.time,game.bullets.size(),game.score,game.height]})
		await snap(tag+test[0])
	var record=FileAccess.open("res://../proof/"+tag+"run.json",FileAccess.WRITE)
	record.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"seed":41,"profile":"empty","samples":captures},"  "))
	record.close()
	app.release_game()
	app.quit_after_silence()


extends "res://dev/harness.gd"
var id=0
var seconds=6.
var trace=false
var time_marks=[0,0,0,0,0]
func marker(idx):time_marks[idx]=Time.get_ticks_usec()
func relative(stamp):
	var offset=[]
	for at in time_marks:offset.append(snappedf((at-stamp)*.001,.01))
	return offset
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.mode="normal"
	app.sound.sync(ar.prefs)
	if app.args.has("quick"):seconds=2.8
	if app.args.has("baseline"):tag+="-initial"
	if app.args.has("kernel"):tag+="-kernel"
	if app.args.has("light"):ar.prefs.effects=false;tag+="-light"
	if app.args.has("uncap"):tag+="-open"
	if app.args.has("retake"):tag+="-b"
	if app.args.has("default_video"):
		tag+="-vsync"
		AudioServer.set_bus_mute(0,true)
	if app.args.has("solo"):tag+="-solo"
	await flush(24)
	var device=RenderingServer.get_video_adapter_name()
	var dims=app.get_viewport().size
	print("PERF ",device," ",dims," limit ",Engine.max_fps)
	var rows=[]
	var scenes=["menu","wave","laser","dense","bloom","cap500"]
	trace=app.args.has("trace_bloom")
	if trace:
		tag+="-trace"
		tree.process_frame.connect(marker.bind(1))
		ui.draw.connect(marker.bind(2))
		app.stage.draw.connect(marker.bind(3))
		RenderingServer.frame_pre_draw.connect(marker.bind(4))
		print("TRACE ms draw start / process / HUD begin / Stage begin / render")
		if app.args.has("isolate"):scenes=["bloom","bloom"]
	for k in scenes:
		rows.append(await sample(k))
	app.go_home()
	print("PERF FINISH ",tag)
	write("fps",{"engine":Engine.get_version_info().string,"adapter":device,"cpu":OS.get_processor_name(),"window":str(dims),"actual_arena_px":str(app.arena.size),"logical_size":str(Vector2(ui.W,ui.H)),"driver":RenderingServer.get_current_rendering_method(),"limit":Engine.max_fps,"effects":ar.prefs.effects,"vsync":DisplayServer.window_get_vsync_mode(),"master_muted":AudioServer.is_bus_mute(0),"refresh_reported":DisplayServer.screen_get_refresh_rate(),"audio":AudioServer.get_driver_name(),"os":OS.get_name(),"measure":"post_draw timestamps, warm-up excluded, independently from screen captures","warmup_seconds":1.25,"source":"Windows Godot editor runtime","actual_size":str(Vector2i(app.get_viewport().get_texture().get_size())),"portrait_request":app.args.has("portrait_hd") or app.args.has("phone_hd"),"screen_time_utc":Time.get_datetime_string_from_system(true),"results":rows})
	app.quit_after_silence()

func prepare(k):
	if k=="menu":return
	app.hero=1 if k=="bloom" else 0
	app.weapon=0
	app.stage_id=0
	app.seed_no=40
	app.begin_run()
	var g=app.game
	if k!="wave":
		var zone={"laser":0,"dense":3,"cap500":2,"bloom":1}[k]
		g.startStage(zone,2)
		g.spawnBoss()
		g.phase="boss"
		g.declareCard(0 if k in ["laser","dense"] else 2)
		g.setMaxPower()
		g.player.invincible=20
		for i in (180 if k=="laser" else 300):
			g.boss.hp=g.boss.maxHp
			g.update(1./60)
		app.stage.phase_light=1.
		ui.banner={}
		ui.cues.clear()
	else:
		for i in 615:g.update(1./60)
		ui.banner={}
		g.player.invincible=20
	app.stage.paint(.016)
	
func sample(k):
	var before=Time.get_ticks_usec()
	prepare(k)
	var setup_ms=(Time.get_ticks_usec()-before)/1000.
	var g=app.game
	var values=[]
	var peak=0
	var peak_draws=0
	var avg_bullets=0.
	var start=Time.get_ticks_usec()
	var t=0.
	var last=start
	var next_bloom=.23
	var max_mem=0.
	var max_tex=0.
	var physics_time=0.
	var biggest=0.
	var generated=0
	var avg_physics=0.
	var warmup=1.25
	var prev=app.art.cache.size()
	while t<seconds+warmup:
		if k!="menu":
			g.player.invincible=20
			if g.boss:g.boss.hp=g.boss.maxHp
			g.move(225+124*sin(t*1.36),g.height*.77+53*cos(t*2.))
			if k=="bloom" and t-warmup>=next_bloom:
				g.bomb()
				next_bloom+=3.15
			if k=="cap500":
				var missing=500-g.bullets.size()
				for j in missing:
					var v=(generated+j)
					g.shoot(g,36+(v*87)%380,122+v*49%(int(g.height)-212),sin(v*2.41)*2.,37,{"kind":["star","petal","rice","orb"][v%4],"color":["#ffa7aa","#e2c5ff","#aaffff"][v%3]})
				generated+=missing
		if trace:marker(0)
		await RenderingServer.frame_post_draw
		var stamp=Time.get_ticks_usec()
		if t>=warmup:
			var ms=(stamp-last)*.001
			values.append(ms)
			if trace and (ms>28. or (k=="bloom" and abs(t-warmup-.23)<.035)):
				print("TRACE ",k," at ",fmt(t-warmup)," dt ",fmt(ms)," ms ",relative(last)," extra textures ",app.art.cache.size()-prev," banner ",ui.banner.get("style","-")," physics ",fmt(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)," process ",fmt(Performance.get_monitor(Performance.TIME_PROCESS)*1000.))
			prev=app.art.cache.size()
			if g:
				peak=max(peak,g.bullets.size())
				avg_bullets+=g.bullets.size()
			peak_draws=max(peak_draws,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			max_mem=max(max_mem,Performance.get_monitor(Performance.MEMORY_STATIC))
			max_tex=max(max_tex,Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
			avg_physics+=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.
		last=stamp
		t=(stamp-start)/1e6
	if k!="menu":
		app.release_game()
		ui.page="home"
	var n=values.size()
	var avg=values.reduce(func(a,b):return a+b,0.)/n
	values.sort()
	var result={"case":k,"frames":n,"seconds":fmt(avg*n/1000.),"fps":fmt(1000./avg),"median_ms":fmt(values[n/2]),"p95_ms":fmt(values[ceili(n*.95)-1]),"p99_ms":fmt(values[ceili(n*.99)-1]),"worst_ms":fmt(values[-1]),"over20ms":values.filter(func(ms):return ms>20).size(),"over25ms":values.filter(func(ms):return ms>25).size(),"over34ms":values.filter(func(ms):return ms>34).size(),"over50ms":values.filter(func(ms):return ms>50).size(),"peak_bullets":peak,"mean_bullets":fmt(avg_bullets/n),"peak_draw_calls":peak_draws,"max_engine_mb":fmt(max_mem/1048576.),"max_texture_mb":fmt(max_tex/1048576.),"physics_mean_ms":fmt(avg_physics/n),"incl_seed_ms":fmt(setup_ms)}
	print("METRIC ",k," ",result.fps,"fps p95 ",result.p95_ms,"ms peak ",peak," draw ",peak_draws," mem ",result.max_engine_mb," tex ",result.max_texture_mb)
	return result
func fmt(v):
	return snappedf(float(v),.01)

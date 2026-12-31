extends SceneTree
## Run from the selected 36-stage game directory, with this script's absolute path.
## --fixed-fps 60 --disable-vsync --audio-driver Dummy --script ... -- compare <out>
## Only an in-memory account is used. No rule is active in the three-way comparison.
const Game=preload("res://scenes/Garden.tscn")
const P=preload("res://profile/journal.gd")
const AT=1797894000000
const SEED=20270101
const DECK=["guardian","gold_dragon","red_dragon","luna","zeke"]
const ROAD=[146.,225.,284.,335.,449.,656.,838.,1030.,1284.,1440.,1660.,1880.,2040.]
var app
var out
var mode
var data
var failed=0
var layer_
var run_
var frames_log
var last_us=0

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()<2:
		quit(2)
		return
	mode=args[0]
	out=args[1]
	data=args[2] if args.size()>2 else ""
	if not out.is_absolute_path() or out.begins_with("user://"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	root.unfocusable=true
	root.position=Vector2i(-5600,-4400)
	launch.call_deferred()

func account():
	var p=P.create_profile(AT)
	p.ftue=P.fresh_ftue(true)
	p.firstTen=true
	p.eventSeen=P.period("event",AT).id
	p.beginner.did=["greet","relic","gift"]
	p.settings.auto=false
	p.settings.cutin=false
	p.settings.reduced=false
	p.dust=1900000
	p.dreams=12840
	p.cleared=36
	p.noticeLate=P.C.LATE_COMPANIONS.duplicate()
	for id in P.H:
		var a=p.heroes[id]
		a.owned=true
		a.level=12
		a.enhance=1
		a.copies=6
		a.bond=10
	for id in p.beds:p.beds[id]=8
	p.deck=DECK.duplicate()
	p.equipped=[]
	p.partner="luna"
	return p

func check(condition,label):
	if not condition:
		failed+=1
		print("FAIL ",label)
	else:print("PASS ",label)

func wait_frames(count):
	for i in count:await process_frame

func launch():
	seed(SEED)
	app=Game.instantiate()
	app.clock_override=AT
	app.fixture=account()
	app.show_title=false
	app.bright=data!="night"
	if mode in ["compare","bench"] and P.C.has("CHAPTER_RULES"):P.C.CHAPTER_RULES=[]
	root.add_child(app)
	print("RUN ",mode," seed=",SEED," size=",root.size," store=",ProjectSettings.globalize_path("user://"))
	await wait_frames(45)
	check(app.store._memory_only,"memory profile")
	if not app.store._memory_only:
		quit(3)
		return
	if mode=="gallery":await gallery()
	if mode=="screens":await screens()
	if mode=="maps":
		await maps(int(data))
		await wait_frames(155)
	if mode=="bench":
		frames_log=FileAccess.open(out.path_join("frames.csv"),FileAccess.WRITE)
		frames_log.store_line("test,frame,us,nodes,objects,static_bytes,video_bytes")
		await water()
	if mode in ["bench","compare"]:
		await begin(12)
		if mode=="compare":
			for id in ["gold_dragon","guardian"]:await attack(id)
			for id in ["red_dragon","gold_dragon","luna","zeke"]:await ultimate(id)
			populate("",true)
			for i in 120:
				await process_frame
				if i in [14,40,108]:await capture("dense_%03d"%i)
		else:
			populate("",true)
			await sample("dense",900)
			await sample("sustain",1800)
			frames_log.close()
	print("DONE failures=",failed)
	run_=null
	layer_=null
	await app.finish_exit()
	quit(1 if failed else 0)

func begin(stage):
	var result=app.act("begin",{"mode":"main","stage":stage,"deck":DECK.duplicate(),"relics":[]})
	check(result.ok,"begin %d"%stage)
	app.store.value.active.seed=SEED
	last_us=Time.get_ticks_usec()
	app.resume()
	app.speed=1
	run_=app.run
	if mode=="bench":
		await sample("cold",120)
		await sample("warm",240)
	else:await wait_frames(126)
	layer_=app.base
	print("CASE stage=",stage," speed=",app.speed," deck=",run_.s.deck," seed=",run_.s.seed," field=",layer_.field.size," rule=",run_.s.get("rule",""))

func populate(id,dense=false,cell=7):
	var s=run_.s
	s.board.fill(null)
	for k in ["enemies","shots","zones","finishers","volleys","bombs","events","castWave"]:
		if s.has(k):s[k].clear()
	s.time=8.
	s.waveTime=8.
	s.nextId+=1000
	s.gauge=200
	s.gold=500
	s.phase="combat"
	s.spawnIn=999.
	s.queue=[{"kind":"grunt","hp":100,"spawnIn":999.}]
	s.rng=SEED
	s.critRng=SEED
	app.accumulator=0.
	app.slow_motion=0.
	app.hit_stop=0.
	for i in (25 if dense else 1):
		var u=run_.make_unit(DECK[i%5] if dense else id,3)
		u.born=-1.
		u.cooldown=i*.018 if dense else 99.
		s.board[i if dense else cell]=u
	for i in (52 if dense else ROAD.size()):
		var foe=run_.spawn_enemy({"kind":"grunt","hp":9000000})
		foe.progress=float(i)*39.+40. if dense else ROAD[i]
		foe.speed=0.
		if id=="luna" and i<4:foe.hp=1.
	run_.drain()
	layer_.update_hud()

func attack(id):
	populate(id)
	await wait_frames(16)
	app.accumulator=0.
	check(run_.attack(run_.s.board[7],7),"attack "+id)
	app.events()
	await series(id+"_attack",[1,3,5,7,9,12,17,23])
	await wait_frames(55)

func ultimate(id):
	populate(id,false,17)
	await wait_frames(18)
	app.accumulator=0.
	layer_.manual=id
	check(app.command(run_.cast(id)),"cast "+id)
	layer_.manual=""
	var moments=[5,13,19,24,31,43,58,76]
	if id=="gold_dragon":moments=[12,29,59,272,287,293,298,302,307,313,319,327,334,342,357,373,389]
	await series(id+"_cast",moments)
	await wait_frames(120)

func series(label,moments):
	for i in range(1,moments.back()+1):
		await process_frame
		if i in moments:await capture("%s_%03d"%[label,i])

func capture(label):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var fp=out.path_join(label)
	if img.get_format()>=Image.FORMAT_RF:
		img.convert(Image.FORMAT_RGBAH)
		var f=FileAccess.open(fp+".half",FileAccess.WRITE)
		f.store_32(img.get_width())
		f.store_32(img.get_height())
		f.store_buffer(img.get_data())
		f.close()
	else:img.save_png(fp+".png")
	print("SHOT ",label," frame=",Engine.get_process_frames()," sim=",run_.s.time if run_ else 0.," shots=",run_.s.shots.size() if run_ else 0)

func water():
	app.go("garden",{},true)
	await wait_frames(80)
	var before=app.store.value.beds[app.base.selected]
	await sample("water",360)
	check(app.store.value.beds[app.base.selected]-before==40,"40 pours at 9-frame intervals")
	app.go("home",{},true)
	await wait_frames(50)

func sample(label,count):
	if label!="cold":last_us=Time.get_ticks_usec()
	var elapsed=[]
	for i in count:
		if label=="water" and i%9==0:app.base.grow()
		await process_frame
		var now=Time.get_ticks_usec()
		var us=now-last_us
		last_us=now
		elapsed.append(us)
		frames_log.store_line("%s,%d,%d,%d,%d,%d,%d"%[label,i,us,get_node_count(),Performance.get_monitor(Performance.OBJECT_COUNT),OS.get_static_memory_usage(),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)])
	elapsed.sort()
	print("STATS ",label," n=",count," p95_us=",elapsed[ceili(count*.95)-1]," p99_us=",elapsed[ceili(count*.99)-1]," max_us=",elapsed.back()," >33ms=",elapsed.filter(func(n):return n>33333).size()," static=",OS.get_static_memory_usage())

func gallery():
	var a=preload("res://ui/art.gd")
	var board=ColorRect.new()
	board.size=root.get_visible_rect().size
	board.color=Color("213452")
	root.add_child(board)
	var n=0
	for key in P.C.BOSSES:
		var x=12.+(n%3)*420.
		var y=15.+(n/3)*260.
		for cfg in [[Vector2(108,108),1.22,Vector2(.52,.52)],[Vector2(272,108),2.25,Vector2(.60,.46)],[Vector2(122,121),3.1,Vector2(.45,.46)]]:
			var r=TextureRect.new()
			r.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			r.texture=a.bust("boss-"+key,cfg[0],cfg[1],cfg[2])
			r.size=cfg[0]
			r.position=Vector2(x,y) if cfg[1]<2 else Vector2(x+117,y) if cfg[1]<3 else Vector2(x+117,y+114)
			board.add_child(r)
		var medallion=TextureRect.new()
		medallion.texture=a.boss(key)
		medallion.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		medallion.position=Vector2(x,y+118)
		medallion.size=Vector2(108,108)
		board.add_child(medallion)
		var wave=TextureRect.new()
		var script=load("res://ui/rounds.gd")
		wave.size=Vector2(112,93)
		wave.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		if script.has_method("wave_portrait"):
			wave.texture=script.wave_portrait(key,wave.size)
		else:
			var ts=Vector2(medallion.texture.get_size())
			var span=ts.x*.74
			var tall=span*98./112.
			wave.texture=a.cover(a.cut(medallion.texture,Rect2((ts.x-span)*.5,ts.y*.36-tall*.5,span,tall)),wave.size)
		wave.position=Vector2(x+250,y+112)
		board.add_child(wave)
		var tag=Label.new()
		tag.position=Vector2(x+246,y+210)
		tag.text=key
		board.add_child(tag)
		n+=1
	check(n==9,"boss compositions")
	await wait_frames(4)
	await capture("boss")
	board.queue_free()

func maps(stage):
	await begin(stage)
	if stage==1:
		check(app.command(run_.summon(7)),"summon for detail")
		await wait_frames(16)
		var initial=run_.s.gauge
		layer_.pick(7)
		layer_.detail(true)
		await wait_frames(26)
		check(run_.s.gauge==initial and app.top().page_id=="skill_info","info only")
		await capture("info")
		app.close()
		await wait_frames(25)
		if app.paused:layer_.pause()
		check(layer_.playing(),"return to battle")
	populate("red_dragon")
	var s=run_.s
	var region=s.rule
	var rule=P.trail_rules[region]
	s.oathMods.regen=0. # Isolate the single command cost from per-tick gauge recovery.
	s.waveTime=.1
	s.board[12]=run_.make_unit("gold_dragon",3)
	s.board[12].cooldown=99.
	s.board[0]=run_.make_unit("guardian",3)
	s.board[0].cooldown=99.
	s.gauge=s.gaugeMax
	await wait_frames(28)
	check(region==["empire","temple","ruins","canyon"][int((stage-1)/9)],"chapter")
	await capture(region)
	if region=="empire":
		var fx=layer_.field.effects
		var n=fx.floats.size()
		run_._open_rule(2)
		app.events()
		check(fx.floats.size()==n,"no zero gain")
		s.gauge=s.gaugeMax-.2
		run_._open_rule(3)
		app.events()
		check(fx.floats.size()==n+1 and fx.floats.back().text=="별빛 +0.2","fractional gain")
		await wait_frames(14)
		await capture("starlight")
		await controls()
		return
	if region=="temple":return
	s.waveTime=rule.first-rule.warning-.08
	await wait_frames(32)
	check(run_.rule_status().warning,"warning")
	await capture("warning")
	var boss=run_.spawn_enemy({"kind":"boss","hp":9000000,"boss":"poseidon"})
	boss.boss="poseidon"
	boss.progress=1010.
	run_._warn(boss,"seal","가로줄 기절",8.)
	app.events()
	await wait_frames(18)
	check(s.telegraph and run_.rule_status().warning,"boss and chapter")
	await capture("simultaneous")
	s.waveTime=rule.first-.09
	await wait_frames(13)
	await capture("impact")
	if region=="canyon":
		check(run_.rule_status().cells==[7,11,12,13,17],"five marked cells")
		check(s.board[7].disabled>0 and s.board[12].disabled>0 and s.board[0].disabled<=0,"targeted occupants")
		return
	var id="red_dragon"
	check(run_.rule_status().active and run_.rule_cast_warning(id)!="","unsafe cast")
	layer_.reserve_cast(id)
	var saved=s.gauge
	var cost=run_.skill_cost(id)
	await wait_frames(28)
	check(layer_.next_cast==id and s.gauge==saved,"reservation held")
	await capture("reserved")
	s.waveTime=rule.first+rule.active-.09
	await wait_frames(21)
	check(layer_.next_cast=="" and s.gauge==saved-cost,"single release after sleep")
	await capture("released")
	s.waveTime=rule.first+rule.every+.3
	s.gauge=s.gaugeMax
	await wait_frames(12)
	layer_.reserve_cast(id)
	layer_.cast_now(id)
	check(s.board[7].disabled>0. and layer_.next_cast=="" and s.gauge==s.gaugeMax-cost,"manual cast + backlash once")
	await wait_frames(16)
	await capture("backlash")

func controls():
	var s=run_.s
	var id="red_dragon"
	s.gauge=0.
	layer_.cast_now(id)
	check(s.gauge==0. and run_.cast_problem(id)!=null,"insufficient")
	var cost=run_.skill_cost(id)
	s.gauge=s.gaugeMax
	s.board[7].disabled=1.
	var allowed=run_.cast_problem(id)==null
	layer_.cast_now(id)
	print("CAST gauge=",s.gauge," max=",s.gaugeMax," cost=",cost," playing=",layer_.playing()," top=",app.top().page_id," paused=",app.paused," queue=",layer_.next_cast)
	check(s.gauge==s.gaugeMax-(cost if allowed else 0),"stun per combat, allowed="+str(allowed))
	s.board[7].disabled=0.
	await wait_frames(90)
	check(layer_.playing(),"ready to cast again")
	s.gauge=s.gaugeMax
	app.store.value.settings.cutin=true
	layer_.cast_now("gold_dragon")
	var after=s.gauge
	print("CAST top=",app.top().page_id," gold=",after," busy=",layer_.cut_busy()," stop=",app.hit_stop," lead=",layer_.omen.lead," problem=",run_.cast_problem("gold_dragon"))
	check(after==s.gaugeMax-run_.skill_cost("gold_dragon") and layer_.cut_busy(),"one cast with cut-in")
	layer_.cast_now(id)
	check(layer_.next_cast==id and s.gauge==after,"no double spending during cut-in")
	s.gauge=s.gaugeMax # Supply the second cost while the cut-in is open.
	await wait_frames(115)
	check(layer_.next_cast=="" and s.gauge==s.gaugeMax-cost,"one cast after cut-in")
	app.store.value.settings.cutin=false
	s.gauge=s.gaugeMax
	layer_.cast_now("gold_dragon")
	check(run_.cast_lock("gold_dragon") and s.gauge==s.gaugeMax,"no recast during charge")

func snap_page(label,delay=37):
	await wait_frames(delay)
	await capture(label)

func screens():
	app.go("collection",{"peek":"cinderella"},true)
	await snap_page("collection")
	app.open("hero",{"id":"cinderella"})
	await snap_page("hair")
	var before=app.store.value.heroes.cinderella.enhance
	app.top().enhance()
	await snap_page("growth",14)
	check(app.store.value.heroes.cinderella.enhance==before+1,"enhancement")
	app.close()
	app.open("bond",{"id":"luna"})
	await snap_page("bond")
	app.close()
	app.go("collection",{"tab":"album","peek":"luna"},true)
	await snap_page("album",50)
	app.open("memory",{"id":"luna"})
	await snap_page("luna",52)
	check(app.top().has_memory("luna") and app.top().tex!=null,"unlocked Luna illustration")
	app.close()
	app.go("summon",{},true)
	await snap_page("summon")
	for id in ["red_dragon","gold_dragon"]:
		app.open("reveal",{"items":[{"id":id,"fresh":true}],"state":"spot","time":1.50})
		await snap_page("reveal_"+id,23)
		app.close()
	app.go("adventure",{},true)
	await snap_page("adventure")
	app.open("formation")
	await snap_page("formation")
	app.close()
	if P.trail_rules.has("ruins"):
		for i in 4:
			app.open("trail",{"cycle":i})
			await snap_page("guide"+str(i))
			app.close()
	var result=app.act("begin",{"mode":"weekly","tier":"easy","deck":DECK.duplicate()})
	check(result.ok and P.pending_draft(app.store.value.active),"draft")
	if not result.ok:return
	var stage=app.store.value.active
	for pair in [["gold_dragon","doom"],["joker","guardian"],["silver_rabbit","luna"]]:
		for i in 2:stage.offers[i].id=pair[i]
		app.go("draft",{},true)
		await snap_page("draft_"+pair[0],50)
		var scales=[]
		var feet=[]
		for item in app.base.cards:
			var id=item[3]
			var box=app.base.A.box(app.base.A.region.figures[id])
			var k=item[1].size.x/box.size.x
			scales.append(k)
			feet.append(item[1].position.y+(480.-box.position.y)*k)
			check(absf(item[1].size.y/box.size.y-k)<.001 and item[1].position.x>=6. and item[1].get_rect().end.x<=item[0].size.x-6.,"aspect and bounds "+id)
		check(absf(scales[0]-scales[1])<.001 and absf(feet[0]-feet[1])<.25,"shared scale and feet "+str(pair))

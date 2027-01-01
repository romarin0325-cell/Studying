extends SceneTree
## Run from the selected 36-stage game directory, with this script's absolute path.
## --fixed-fps 60 --disable-vsync --audio-driver Dummy --script ... -- compare <out>
## Only an in-memory account is used. No rule is active in the three-way comparison.
const Game=preload("res://scenes/Garden.tscn")
# Older public builds have no chapter API. Resolve it only in the relevant probes.
var P=preload("res://profile/journal.gd")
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
var requested=Vector2i.ZERO

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()<2:
		quit(2)
		return
	mode=args[0]
	out=args[1]
	data=args[2] if args.size()>2 and not args[2].begins_with("size=") else ""
	var actual=OS.get_cmdline_args()
	var index=actual.find("--resolution")
	var size_arg=actual[index+1] if index>=0 and index+1<actual.size() else ""
	if args[args.size()-1].begins_with("size="):size_arg=args[args.size()-1].trim_prefix("size=")
	if size_arg.contains("x"):
		requested=Vector2i(int(size_arg.get_slice("x",0)),int(size_arg.get_slice("x",1)))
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
	# Windows may clamp the initial command line size to its work area.
	if requested!=Vector2i.ZERO:
		if root.size!=requested:
			root.size=requested
			root.position=Vector2i(-5600,-4400)
			await process_frame
		check(root.size==requested,"requested viewport "+str(requested))
	seed(SEED)
	app=Game.instantiate()
	app.clock_override=AT
	app.fixture=account()
	app.show_title=false
	app.bright=data!="night"
	if mode in ["compare","bench","basics"] and P.C.has("CHAPTER_RULES"):P.C.CHAPTER_RULES=[]
	root.add_child(app)
	print("RUN ",mode," seed=",SEED," size=",root.size," store=",ProjectSettings.globalize_path("user://"))
	await wait_frames(45)
	check(app.store._memory_only,"memory profile")
	if not app.store._memory_only:
		quit(3)
		return
	if mode=="basics":await basics()
	if mode=="hazard":await hazard()
	if mode=="gallery":await gallery()
	if mode=="chains":await chain_check()
	if mode=="dragons":await dragon_check()
	if mode=="screens":await screens()
	if mode=="inputs":
		preload_check()
		matrix_check()
		await garden_input()
		await number_test()
	if mode=="maps":
		await maps(int(data))
		await wait_frames(300 if int(data)==10 else 155)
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
			await sample("sustain",3600 if data=="long" else 1800)
			frames_log.close()
	print("DONE failures=",failed)
	run_=null
	layer_=null
	await app.finish_exit()
	quit(1 if failed else 0)

func begin(stage):
	var deck=DECK.duplicate()
	if mode=="basics" and data=="range":deck=["guardian","gold_dragon","lightning_sage","siren","frost_witch"]
	if mode=="basics" and data=="arc":deck=["zeke","ancient_dragon","luna","galaxy_whale","great_detective"]
	if mode=="hazard":deck[1]="ancient_dragon" # No wave-time-dependent Gold opening.
	if mode=="maps" and stage==10:
		deck[0]="siren"
		deck[4]="cure_master"
	var result=app.act("begin",{"mode":"main","stage":stage,"deck":deck,"relics":[]})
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
		var u=run_.make_unit(s.deck[i%5] if dense else id,3)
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
	if requested!=Vector2i.ZERO and img.get_size()!=requested:check(false,"capture dimensions "+label+" "+str(img.get_size()))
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
	var presses=[]
	var first=run_.s.time if run_ else 0.
	for i in count:
		if label=="water" and i%9==0:
			var t0=Time.get_ticks_usec()
			app.base.grow()
			presses.append(Time.get_ticks_usec()-t0)
		await process_frame
		var now=Time.get_ticks_usec()
		var us=now-last_us
		last_us=now
		elapsed.append(us)
		frames_log.store_line("%s,%d,%d,%d,%d,%d,%d"%[label,i,us,get_node_count(),Performance.get_monitor(Performance.OBJECT_COUNT),OS.get_static_memory_usage(),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)])
	if presses:
		var f=FileAccess.open(out.path_join("pours.csv"),FileAccess.WRITE)
		f.store_line("pour,us")
		for i in presses.size():f.store_line("%d,%d"%[i,presses[i]])
		f.close()
		presses.sort()
		print("TIME grow n=",presses.size()," p50_us=",presses[19]," p95_us=",presses[37]," p99_us=",presses[39])
	if label in ["dense","sustain"]:
		print("CASE ",label," start=",first," end=",run_.s.time," foes=",run_.s.enemies.size()," allies=",run_.s.board.size()-run_.s.board.count(null))
		check(not app.write_failed and run_.s.time>first+count/120.,"live simulation "+label)
	elapsed.sort()
	print("STATS ",label," n=",count," p95_us=",elapsed[ceili(count*.95)-1]," p99_us=",elapsed[ceili(count*.99)-1]," max_us=",elapsed.back()," >33ms=",elapsed.filter(func(n):return n>33333).size()," static=",OS.get_static_memory_usage())

# Cover every attack geometry with the same two parties in all three editions.
# These actors use real cooldowns after their staggered entry. Only the targets
# are pinned, so an edition cannot gain an advantage by clearing the lane early.
func basics():
	await begin(12)
	var s=run_.s
	check(s.get("rule","")=="","matched neutral chapter")
	for id in s.deck:
		populate(id)
		s.gauge=s.gaugeMax
		for foe in s.enemies:foe.hp=foe.maxHp
		await wait_frames(16)
		app.accumulator=0.
		if not run_.attack(s.board[7],7):
			check(false,"attack "+id)
			continue
		var shot=s.shots.back()
		var end=maxi(3,ceili(shot.total/.05)*3)
		print("BASIC ",id," shape=",P.H[id].shape," target=",shot.target," from=",shot.origin," to=",shot.to," duration=",shot.total)
		app.events()
		await series(id,[1,maxi(2,roundi(end*.42)),end-1,end+3,end+9,end+16])
		await wait_frames(75)
	for dense in [false,true]:
		var label="dense" if dense else "normal"
		populate(s.deck[0],dense)
		s.gauge=s.gaugeMax
		if not dense:
			s.board.fill(null)
			var slots=[6,7,13,17,21]
			for i in slots.size():
				var u=run_.make_unit(s.deck[i],3)
				u.born=-1.
				u.cooldown=i*.063
				s.board[slots[i]]=u
		layer_.update_hud()
		var samples=range(1,37)
		samples.append_array([51,84,120,166])
		await series(label,samples)
		var counts={}
		for u in s.board:
			if u:counts[u.hero]=counts.get(u.hero,0)+u.attacks
		print("MIX ",label," time=",s.time," attacks=",counts," foes=",s.enemies.size()," allies=",25-s.board.count(null))
		check(counts.size()==5 and counts.values().min()>0,"all five firing "+label)
		check(not app.write_failed and s.stats.skills==0,"live basic attacks only "+label)
		await wait_frames(80)

# Two separate processes per pair. Same arena, stagger, enemies, Poseidon
# telegraph and manual Red Dragon cast. Offset waveTime once to compare
# an idle interval with one uninterrupted warning, impact and recovery.
func hazard():
	var stage=int(data.get_slice("-",0))
	var live=data.ends_with("-live")
	await begin(stage)
	populate("",true)
	var s=run_.s
	var rule=P.trail_rules[s.rule]
	s.gauge=s.gaugeMax
	s.waveTime=rule.first-rule.warning-1.2 if live else .1
	var boss=run_.spawn_enemy({"kind":"boss","hp":9000000,"boss":"poseidon"})
	boss.boss="poseidon"
	boss.progress=1010.
	boss.speed=0.
	run_._warn(boss,"seal","가로줄 기절",9.)
	app.events()
	var phases={}
	var disabled=0
	var overlaps=0
	var elapsed=[]
	var samples=[]
	var first=s.time
	var prev=Time.get_ticks_usec()
	for i in 456:
		if i==219:
			layer_.manual="red_dragon"
			check(app.command(run_.cast(layer_.manual)),"one Red Dragon cast")
			layer_.manual=""
		await process_frame
		var now=Time.get_ticks_usec()
		var us=now-prev
		prev=now
		var state=run_.rule_status()
		var stunned=0
		for u in s.board:
			if u.disabled>0.:stunned+=1
		disabled=maxi(disabled,stunned)
		if s.telegraph and (state.warning or state.active or stunned):overlaps+=1
		phases[state.phase]=phases.get(state.phase,0)+1
		elapsed.append(us)
		samples.append("%s,%d,%d,%.3f,%.3f,%s,%d,%d,%d,%d,%d,%d"%[
			data,i,us,s.time,s.waveTime,state.phase,int(s.telegraph!=null),stunned,s.shots.size(),s.enemies.size(),OS.get_static_memory_usage(),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)])
	var log_file=FileAccess.open(out.path_join("hazard.csv"),FileAccess.WRITE)
	log_file.store_line("test,frame,us,sim_s,wave_s,phase,boss,disabled,shots,foes,static_bytes,video_bytes")
	for row in samples:log_file.store_line(row)
	log_file.close()
	elapsed.sort()
	print("HAZARD ",data," n=",elapsed.size()," phases=",phases," max_disabled=",disabled," overlap_frames=",overlaps," p95_us=",elapsed[ceili(.95*elapsed.size())-1]," p99_us=",elapsed[ceili(.99*elapsed.size())-1]," max_us=",elapsed.back())
	check(not app.write_failed and s.time-first>6. and s.enemies.size()==53 and s.stats.skills==1,"whole encounter")
	if live:
		check(phases.get("warning",0)>100 and overlaps>120,"simultaneous warning and boss")
		check(disabled==(25 if stage==19 else 5),"observed backlash or thunder")
		check((stage==28 or phases.get("active",0)>160) and run_.rule_status().phase=="idle","hazard resolved")
	else:check(phases.size()==1 and phases.has("idle") and disabled==0,"quiet comparison")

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

func dragon_check():
	await begin(12)
	var fx=layer_.field.effects
	var actors=layer_.field.actors
	var witness=load(get_script().resource_path.get_base_dir().path_join("breath_layers.gd"))
	check(witness!=null,"paint observers")
	if not witness:return
	fx.front.queue_free()
	fx.over.queue_free()
	fx.front=fx.layer(witness.Red,20)
	fx.over=fx.layer(witness.Gold,22)
	for side in [-1,1]:
		populate("red_dragon",false,12)
		var s=run_.s
		s.gauge=s.gaugeMax
		var uid=s.board[12].uid
		s.board[4]=run_.make_unit("red_dragon",1)
		s.board[4].cooldown=99.
		for foe in s.enemies:foe.progress=1950. if side<0 else 845.
		await wait_frames(18)
		# Rightward cast is issued before a pose exists at the new cell.
		var slot=12 if side<0 else 17
		if slot!=12:
			# Queue both combat events before the renderer consumes this batch.
			check(run_.move(12,slot).ok,"move immediately before cast")
			check(actors.poses[uid].index==12 and s.board[slot].uid==uid,"cast between movement and redraw")
		check(app.command(run_.cast("red_dragon")),"red cast "+str(side))
		var spells=fx.skills.filter(func(a):return a.kind=="dragon")
		check(spells.size()==1,"one red spell")
		if not spells:continue
		var event=spells[0]
		check(event.get("caster",-1)==uid and signf(event.main.x-event.origin.x)==side,"red caster UID and direction "+str(side))
		var matched=0
		var samples=0
		var intake=0
		var max_error=0.
		var moved=0.
		var pull=0.
		var push=0.
		var first=Vector2.ZERO
		var other_still=true
		for i in 42:
			if i==12:check(layer_.drop_unit(slot,slot+1),"move while breathing")
			await process_frame
			await RenderingServer.frame_post_draw
			var sprite=actors.busy[uid]
			var span=float(run_.textures["unit-red_dragon"].get("span",sprite.texture.get_width()/float(sprite.hframes)))
			var jaw=sprite.transform*(Vector2(side*.1,-.426)*span)
			if i==0:first=jaw
			moved=maxf(moved,jaw.distance_to(first))
			var recoil=(sprite.position.x-actors.poses[uid].cell.x)*side
			if i>=7 and i<12:pull=minf(pull,recoil)
			if i>=24:push=maxf(push,recoil)
			if fx.pose(s.board[4],4)!=null:other_still=false
			if i<30 and sprite.frame==(2 if side<0 else 3) and event.has("mouth"):
				if event.mouth.distance_to(jaw)<.01 and actors.poses[uid].mouth.distance_to(jaw)<.01:matched+=1
			if fx.front.intake_at==fx.front.clock and jaw.distance_to(fx.front.intake)<.05:intake+=1
			# After contact the trailing end leaves the jaw by design.
			if fx.front.drawn_at==fx.front.clock and fx.front.clock-event.birth<=event.peak+.045:
				samples+=1
				max_error=maxf(max_error,jaw.distance_to(fx.front.nozzle))
			if i==29:await capture("red_left" if side<0 else "red_right")
		print("RED side=",side," uid=",uid," caster=",event.get("caster",-1)," mouth_matches=",matched," travel=",moved," pull=",pull," push=",push," intake=",intake," painted=",samples," max_error=",max_error)
		check(matched==30 and moved>60.,"red follows rendered mouth across move "+str(side))
		check(pull< -3. and push>5. and other_still,"red recoil only on caster "+str(side))
		check(intake>=12 and samples>=9 and intake+samples>=22 and max_error<.05,"red intake and painted nozzle "+str(side))
		await wait_frames(140)
	for side in [-1,1]:
		populate("gold_dragon",false,12)
		var s=run_.s
		s.gauge=s.gaugeMax
		for foe in s.enemies:foe.progress=1950. if side<0 else 845.
		await wait_frames(18)
		check(app.command(run_.cast("gold_dragon")),"gold cast "+str(side))
		check(s.goldCharge!=null and s.goldCharge.source==s.board[12].uid,"gold charge UID")
		var counts={"rise":0,"fall":0}
		var max_error=0.
		var oriented=true
		fx.over.used_bitmap=false
		for i in 410:
			await process_frame
			if s.goldCharge!=null:continue
			await RenderingServer.frame_post_draw
			var layer=fx.over
			var rings=fx.rings.filter(func(r):return r.kind=="breathOut")
			if not rings:continue
			var breath=rings[0]
			var age=layer.clock-breath.birth
			if age>breath.meta.flight+.05:break
			if layer.drawn_at!=layer.clock:continue
			# Both tails detach after arrival; compare the rooted emission only.
			if layer.drawn_leg=="rise" and age>breath.meta.flight*.42*.56:continue
			counts[layer.drawn_leg]+=1
			oriented=oriented and layer.direction==side
			var origin=actors.poses[s.board[12].uid].cell-Vector2(0.,78.) if layer.drawn_leg=="rise" else layer.gold_sky(breath.meta.dest)
			# The .13 s falling tail starts peeling away after its first quarter.
			if layer.drawn_leg=="fall" and age>breath.meta.flight:
				origin=origin.lerp(breath.meta.dest,smoothstep(.0325,.13,age-breath.meta.flight))
			max_error=maxf(max_error,origin.distance_to(layer.nozzle))
			if counts[layer.drawn_leg]==(6 if layer.drawn_leg=="rise" else 10):await capture("gold_%s_%s"%["left" if side<0 else "right",layer.drawn_leg])
		print("GOLD side=",side," direction=",fx.over.direction," painted=",counts," max_error=",max_error)
		check(counts.rise>=6 and counts.fall>=10 and oriented and not fx.over.used_bitmap and max_error<.5,"gold charged source and sky descent "+str(side))
		await wait_frames(170)
	await wait_frames(120)
	check(not app.write_failed and layer_.playing(),"live battle, valid memory checkpoints")

func chain_check():
	await begin(12)
	for kills in [0,4,7]:
		populate("luna",false,17)
		var s=run_.s
		for i in s.enemies.size():s.enemies[i].hp=1. if i<kills else s.enemies[i].maxHp
		await wait_frames(18)
		await click_key("skill_luna",true)
		await wait_frames(76)
		var fx=layer_.field.effects
		var item=fx.skills.filter(func(a):return a.id=="luna")
		var cues=fx.floats.filter(func(f):return f.text.begins_with("연쇄 +")).map(func(f):return f.text)
		print("LUNA low=",kills," resolved=",item[0].targets.size() if item else 0," labels=",cues)
		var targets={0:5,4:9,7:10}[kills]
		check(item.size()==1 and item[0].targets.size()==targets,"Luna target count "+str(targets))
		check(cues==([] if kills==0 else ["연쇄 +"+str(targets-5)]),"Luna extension display "+str(kills))
		await capture("chain_"+str(kills))
		await wait_frames(152)

func maps(stage):
	await begin(stage)
	if stage==1:
		check(app.command(run_.summon(7)),"summon for detail")
		await wait_frames(16)
		run_.s.gauge=run_.s.gaugeMax
		var initial=run_.s.stats.skills
		layer_.pick(7)
		await wait_frames(6)
		await click_key("skill_info",true)
		await wait_frames(26)
		check(run_.s.stats.skills==initial and app.top().page_id=="skill_info","info only")
		await capture("info")
		if app.top().page_id=="skill_info" and not app.by_key("cast_now").disabled:
			await click_key("cast_now",true)
			check(run_.s.stats.skills==initial+1,"detail action casts exactly once")
		else:
			app.close()
			check(false,"expected an affordable live skill")

		await wait_frames(25)
		if app.paused:layer_.pause()
		check(layer_.playing(),"return to battle")
		layer_.pick(-1)
		await wait_frames(165) # Do not photograph the previous spell over the map.
	populate("red_dragon")
	var s=run_.s
	var region=s.rule
	var rule=P.trail_rules[region]
	s.oathMods.regen=0. # Isolate the single command cost from per-tick gauge recovery.
	s.waveTime=.1
	s.board[12]=run_.make_unit("gold_dragon",3)
	s.board[12].cooldown=99.
	s.board[0]=run_.make_unit("siren" if region=="temple" else "guardian",3)
	s.board[0].cooldown=99.
	s.gauge=s.gaugeMax
	await wait_frames(28)
	check(region==["empire","temple","ruins","canyon"][int((stage-1)/9)],"chapter")
	var note=layer_.controls.sub.get_child(-1)
	var dims=measure_label(note)
	print("RULE LABEL ",note.text," measured=",dims)
	check(dims[1]<=dims[2],"full rule label")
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
	if region=="temple":
		var preview=" ".join(run_.cast_preview("siren").lines)
		print("PREVIEW ",preview)
		check(preview.contains("84%") and run_.chapter_ult_factor("haste")==2.,"temple live preview with this enhanced Siren")
		await click_key("skill_siren",true)
		await wait_frames(48)
		print("TEMPLE ",layer_.field.effects.floats.map(func(f):return f.text)," casts=",s.stats.skills," factor=",run_.chapter_ult_factor("haste"))
		check(layer_.field.effects.floats.any(func(f):return f.text=="축복 · 전체 버프 ×2"),"temple buff cue")
		await capture("blessing")
		await wait_frames(133)
		s.board[20]=run_.make_unit("cure_master",3)
		s.board[20].cooldown=99.
		s.gauge=s.gaugeMax
		await wait_frames(8)
		await click_key("skill_cure_master",true)
		await wait_frames(50)
		var fx=layer_.field.effects
		check(fx.floats.any(func(f):return f.text=="축복 · 무적 시간 ×2") and s.board[7].invincible>0.,"temple duration cue")
		await capture("protection")
		await wait_frames(145)
		s.gauge=s.gaugeMax
		var count=s.stats.skills
		await click_key("skill_red_dragon",true)
		await wait_frames(52)
		check(s.stats.skills==count+1 and not fx.floats.any(func(f):return f.text.begins_with("축복 ·")),"no direct damage multiplier cue")
		return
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
	var issued=s.stats.skills
	check(layer_.playing() and not layer_.cut_busy() and run_.rule_status().active and run_.cast_problem(id)==null,"manual input ready")
	await click_key("skill_"+id,true)
	print("MANUAL casts=",s.stats.skills-issued," stun=",s.board[7].disabled," gauge=",s.gauge," max=",s.gaugeMax," cost=",cost," pending=",layer_.next_cast," busy=",layer_.cut_busy()," hold=",layer_.held_stopped," failed=",app.write_failed)
	check(s.stats.skills==issued+1 and s.board[7].disabled>0. and layer_.next_cast=="" and s.gauge==s.gaugeMax-cost,"manual cast + backlash once")
	await wait_frames(16)
	await capture("backlash")

func controls():
	var s=run_.s
	var id="red_dragon"
	s.gauge=0.
	var calls=s.stats.skills
	await click_key("skill_"+id,true)
	check(s.gauge==0. and s.stats.skills==calls and run_.cast_problem(id)!=null,"insufficient")
	var cost=run_.skill_cost(id)
	s.gauge=s.gaugeMax
	await click_key("skill_"+id,false,29)
	check(s.gauge==s.gaugeMax and s.stats.skills==calls,"hold previews without casting")
	s.board[7].disabled=1.
	var allowed=run_.cast_problem(id)==null
	await click_key("skill_"+id,true)
	print("CAST gauge=",s.gauge," max=",s.gaugeMax," cost=",cost," playing=",layer_.playing()," top=",app.top().page_id," paused=",app.paused," queue=",layer_.next_cast)
	check(s.gauge==s.gaugeMax-(cost if allowed else 0),"stun per combat, allowed="+str(allowed))
	s.board[7].disabled=0.
	await wait_frames(90)
	check(layer_.playing(),"ready to cast again")
	s.gauge=s.gaugeMax
	app.store.value.settings.cutin=true
	calls=s.stats.skills
	await click_key("skill_gold_dragon",true)
	var after=s.gauge
	print("CAST top=",app.top().page_id," gold=",after," busy=",layer_.cut_busy()," stop=",app.hit_stop," lead=",layer_.omen.lead," problem=",run_.cast_problem("gold_dragon"))
	check(after==s.gaugeMax-run_.skill_cost("gold_dragon") and layer_.cut_busy(),"one cast with cut-in")
	await click_key("skill_"+id,true)
	check(layer_.next_cast==id and s.gauge==after and s.stats.skills==calls+1,"no double spending during cut-in")
	s.gauge=s.gaugeMax # Supply the second cost while the cut-in is open.
	await wait_frames(115)
	check(layer_.next_cast=="" and s.gauge==s.gaugeMax-cost and s.stats.skills==calls+2,"one cast after cut-in")
	app.store.value.settings.cutin=false
	s.gauge=s.gaugeMax
	await click_key("skill_gold_dragon",false)
	check(run_.cast_lock("gold_dragon") and s.gauge==s.gaugeMax and s.stats.skills==calls+2,"no recast during charge")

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

func pointer(pos,down,touch=false):
	var ev=InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
	ev.position=root.get_final_transform()*pos
	ev.pressed=down
	if touch:ev.index=0
	else:
		ev.global_position=ev.position
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func click_key(key,touch=false,duration=2):
	var control=app.by_key(key)
	check(is_instance_valid(control),"button "+key)
	if not is_instance_valid(control):return
	var pos=control.get_global_rect().get_center()
	pointer(pos,true,touch)
	await wait_frames(duration)
	pointer(pos,false,touch)

func move_pointer(pos,down):
	var ev=InputEventMouseMotion.new()
	ev.position=root.get_final_transform()*pos
	ev.global_position=ev.position
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func garden_input():
	app.go("garden",{},true)
	await wait_frames(75)
	var garden=app.base
	var btn=app.by_key("water")
	var pos=btn.get_global_rect().get_center()
	var id=garden.selected
	var initial=app.store.value.beds[id]
	var dust=app.store.value.dust
	var paid=0
	var purchases=0
	var stream_id=0
	for action in ["tap","hold","outside","focus","window","scroll","touch"]:
		move_pointer(pos,false)
		await wait_frames(2)
		var start=app.store.value.beds[id]
		var touch=action=="touch"
		pointer(pos,true,touch)
		var ticks=[]
		var duration=58 if action=="hold" else 34 if action in ["focus","window"] else 5
		for i in duration:
			await process_frame
			if app.store.value.beds[id]>start+ticks.size():
				ticks.append(i+1)
				if is_instance_valid(garden.stream):
					if not stream_id:stream_id=garden.stream.get_instance_id()
					check(stream_id==garden.stream.get_instance_id(),"same water stream")
		match action:
			"outside":
				move_pointer(Vector2(6,6),true)
				await wait_frames(24)
				move_pointer(pos,true)
			"focus":
				btn.release_focus()
			"window":
				garden.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"scroll":
				btn.notification(Control.NOTIFICATION_SCROLL_BEGIN)
		if action in ["outside","focus","window","scroll"]:await wait_frames(24)
		else:await wait_frames(1)
		pointer(pos,false,touch)
		if action=="window":garden.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await wait_frames(3)
		var count=app.store.value.beds[id]-start
		var expected={"tap":1,"hold":4,"outside":0,"focus":1,"window":1,"scroll":0,"touch":1}[action]
		for j in expected:paid+=P.bed_cost(id,initial+purchases+j)
		purchases+=expected
		print("WATER ",action," ticks=",ticks," bought=",count," total=",app.store.value.beds[id]-initial," dust=",app.store.value.dust," expected=",dust-paid)
		check(count==expected and app.store.value.dust==dust-paid,"cost and purchases "+action)
		if action=="hold":
			check(ticks.size()==4 and ticks[0] in [26,27] and ticks[1]-ticks[0]==9 and ticks[2]-ticks[1]==9 and ticks[3]-ticks[2]==9,"hold cadence")
			await capture("water_hold")
		await wait_frames(24)
		check(not garden.holding and app.store.value.beds[id]==start+count and app.store.value.dust==dust-paid,"no late purchase "+action)
	await wait_frames(35)
	check(is_instance_valid(garden.stream) and not garden.stream.visible and not garden.stream.is_processing(),"idle stream asleep")
	app.go("home",{},true)
	await wait_frames(30)

func preload_check():
	var stream=app.stream
	for stage in [1,9,10,18,19,27,28,36]:
		var key=P.rule_of(stage-1)
		var paths=stream.stage_art(stage)
		var site=P.chapters[stage-1]
		var actual=load("res://field/landmarks.gd").place(site,key)
		check(paths[0]==app.base.A.scenery_path(actual) and (not key or paths[1]=="res://art/ui/rule-"+key+".svg"),"warm stage "+str(stage))
		check(stream.stage_rule(stage,"weekly")=="" and stream.stage_rule(stage,"main",{"legacyMainStage":66})=="","non-main and legacy "+str(stage))
		check(stream.stage_rule(stage,"main",{"run":P.encode({"rule":"moonlit"})})=="moonlit","restored active rule "+str(stage))

func measure_label(label):
	var font=label.get_theme_font("font")
	var px=label.get_theme_font_size("font_size")
	var width=font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	return [px,width,label.size.x]

func number_test():
	await begin(1)
	var s=run_.s
	check(app.command(run_.summon(7)),"summon for stats")
	await wait_frames(18)
	var id=s.board[7].hero
	s.gold=800
	layer_.pick(7)
	await snap_page("plain")
	check(layer_.train_hero(id),"train")
	await snap_page("trained")
	var slot=layer_.drawer
	var w=slot.size.x
	var x=roundf(clampf(slot.size.y*.86,84.,112.))+6.
	var room=w-88.-x
	var prior=[]
	for value in [9,99,999,9999,99999,100000,888888,999999]:
		var host=layer_.layer(layer_,Rect2(0,0,w,30))
		host.visible=false
		layer_.unit_stats(host,x,0.,room,false,layer_.fmt(value),"88.88초")
		var power=host.get_child(1)
		var interval=host.get_child(3)
		var a=measure_label(power)
		var z=measure_label(interval)
		var now=[power.position.x,interval.position.x,a[0],z[0]]
		print("WIDTH ",value," display=",power.text," power=",a," interval=",z," room=",room," end=",interval.get_rect().end.x," limit=",w-88.)
		check(a[1]<=a[2] and z[1]<=z[2] and interval.get_rect().end.x<=w-88. and (prior.is_empty() or prior==now),"stable stats "+str(value))
		prior=now
		host.queue_free()
	# The game uses fmt from 100,000. Check the unshortened six-digit string
	# as well, including the two narrowest available number styles.
	for span_ in [180.,190.,220.,room]:
		var host=layer_.layer(layer_,Rect2(0,0,span_,30))
		host.visible=false
		layer_.unit_stats(host,0.,0.,span_,true,"888,888","88.88초")
		var a=measure_label(host.get_child(1))
		var speed=host.get_child(3)
		var z=measure_label(speed)
		var end=speed.get_rect().end.x
		print("SIX span=",span_," raw=888,888 power=",a," interval=",z," end=",end)
		check(a[1]<=a[2] and z[1]<=z[2] and end<=span_,"unabridged six digits "+str(span_))
		host.queue_free()
	layer_.train()
	await snap_page("training")
	check(app.top().page_id=="training","training dialog")
	if app.top().page_id!="training":return
	var sheet=app.top()
	var span=sheet.bw-156.
	prior=[]
	for value in [9,99,999,9999,99999,100000,888888,999999]:
		var host=sheet.layer(sheet,Rect2(0,0,span,60))
		host.visible=false
		sheet.drill_line(host,0.,0.,span,sheet.strength(value),sheet.strength(99999) if value!=999999 else "")
		var first=host.get_child(1)
		var second=host.get_child(-1)
		var a=measure_label(first)
		var z=measure_label(second)
		var now=[first.position.x,a[0]]
		print("TRAIN ",value," display=",first.text," widths=",a," span=",span," end=",second.get_rect().end.x)
		check(a[1]<=a[2] and z[1]<=z[2] and second.get_rect().end.x<=span and (prior.is_empty() or prior==now),"stable training "+str(value))
		prior=now
		host.queue_free()

	for compact in [150.,175.,176.]:
		var host=sheet.layer(sheet,Rect2(0,0,compact,60))
		host.visible=false
		var bottom=sheet.drill_line(host,0.,0.,compact,sheet.strength(99999),sheet.strength(888888))
		var a=measure_label(host.get_child(1))
		var second=host.get_child(-1)
		var z=measure_label(second)
		print("SHORT span=",compact," from=",a," to=",z," end=",second.get_rect().end.x," row=",bottom)
		check(a[1]<=a[2] and z[1]<=z[2] and second.get_rect().end.x<=compact and bottom<=40.,"compact training "+str(compact))
		host.queue_free()

# Exercise every pair with this viewport's own logical draft measurements.
func matrix_check():
	var draft_view=load("res://ui/draft.gd")
	var sy=minf(1.23,app.base.H/897.)
	var wide=app.base.wide
	var width=minf(app.base.W-2.*app.base.margin,770. if wide else 552.)
	var w=minf((width-(22. if wide else 10.))*.5,512.*sy*.69)
	var ids=P.H.keys()
	var pairs=0
	var invalid=0
	for i in ids.size():
		for j in i:
			var offers=[{"id":ids[i]},{"id":ids[j]}]
			var k=0.
			var foot=0.
			for offer in offers:
				var b=draft_view.offer_rect(offer.id,offers,w,324.*sy)
				var src=app.base.A.box(app.base.A.region.figures[offer.id])
				var scale_=b.size.x/src.size.x
				var y=b.position.y+(480.-src.position.y)*scale_
				if b.position.x<9.99 or b.end.x>w-9.99 or b.position.y<48.99 or b.end.y>324.*sy-10.99 or absf(b.size.y/src.size.y-scale_)>.001:invalid+=1
				if k>0. and (absf(k-scale_)>.001 or absf(foot-y)>.01):invalid+=1
				k=scale_
				foot=y
			pairs+=1
	print("MATRIX offers=",pairs," invalid=",invalid," card_width=",w)
	check(pairs>0 and invalid==0,"all draft pairs")

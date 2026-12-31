extends SceneTree
## Off-screen capture desk. The window is placed outside of the desktop and
## every account is held in memory. No player save is opened.
##   godot --path game --script res://tools/shots.gd -- profile=mid size=390x844 out=dir ops...
## ops: +page | +page:{json} | go:key | tap:key | wait:N | shot:name | stage:N | back
##      summon:N | cast:hero | board:hero*rank,hero*rank... | auto:1 | speed:N | burst:name:count:step
const Game=preload("res://scenes/Garden.tscn")
const P=preload("res://profile/journal.gd")
const AT=1797894000000
const HIDE=Vector2i(-5600,-4400)
var app
var out=""
var profile="mid"
var bright=false
var reduced=false
var low=false
var ops=[]
var view=Vector2i(390,844)
var failures=0
var mouse_pos=Vector2.ZERO

func _initialize():
	root.unfocusable=true
	root.position=HIDE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("profile="):profile=a.substr(8)
		elif a.begins_with("size="):
			var s=a.substr(5).split("x")
			view=Vector2i(int(s[0]),int(s[1]))
		elif a.begins_with("out="):out=a.substr(4)
		elif a=="bright":bright=true
		elif a=="reduced":reduced=true
		elif a=="low":low=true
		elif a=="perf":perf=true
		elif a=="noprime":load("res://core/type_cache.gd").disabled=true
		else:ops.append(a)
	launch.call_deferred()

func account():
	var p=P.create_profile(AT)
	p.eventSeen=P.period("event",AT).id
	if profile=="fresh":return p
	p.ftue=P.fresh_ftue(true)
	p.beginner.did=["greet","relic","gift"]
	p.settings.auto=false
	p.settings.reduced=reduced
	if low:p.settings.quality="low"
	p.firstTen=true
	p.dreams=12840
	p.dust=48250
	p.cleared=17 if profile=="mid" else 36 if profile=="late" else 4
	p.idleAt=AT-3*3600000
	var n=0
	for id in P.H:
		var e=p.heroes[id]
		if profile=="early" and n>9 and not e.owned:
			n+=1
			continue
		e.owned=true
		e.level=12+n%14
		e.enhance=n%5
		e.copies=n%4
		e.bond=n%11
		n+=1
	n=0
	for id in P.R:
		var e=p.relics[id]
		if profile=="early" and n>4:break
		e.owned=true
		e.enhance=n%6
		e.copies=n%3
		n+=1
	for id in p.beds:p.beds[id]=8
	p.gifts={"candy":12,"letter":7,"bouquet":4}
	p.deck=["zeke","rumi","jasmine","queen","flame_sage"].filter(func(id):return id in P.H and p.heroes[id].owned)
	for id in P.H:
		if p.deck.size()>=5:break
		if id not in p.deck and p.heroes[id].owned:p.deck.append(id)
	p.partner="rumi" if p.heroes.rumi.owned else p.deck[0]
	p.equipped=P.R.keys().slice(0,3)
	p.noticeLate=P.C.LATE_COMPANIONS.duplicate()
	return p

func launch():
	root.unfocusable=true
	root.position=HIDE
	if root.size!=view:
		root.size=view
		root.position=HIDE
		await process_frame
	if not load("res://game.gd").can_instantiate():
		print("BROKEN SCRIPT")
		quit(2)
		return
	app=Game.instantiate()
	app.fixture=account()
	app.clock_override=AT
	app.show_title=profile=="title"
	app.bright=bright
	root.add_child(app)
	await frames(30)
	# 편집기는 그림을 그릴 때마다 원본 해시를 확인한다. 배포본에는 없는 일이라 잴 때는 끈다.
	if perf or ops.any(func(op):return op.get_slice(":",0) in ["cost","glyphs"]):load("res://ui/expression.gd").checking=false
	if perf:
		list_art("res://art")
		# 실제 게임처럼 파일에 저장한다. 메모리 저장은 주 스레드에서 바로 처리되어 측정을 흐린다.
		if app.store._memory_only and app.store.get("raw") is String:
			var folder=out.path_join("save")
			DirAccess.make_dir_recursive_absolute(folder)
			app.store.path=folder.path_join("perf.json")
			var f=FileAccess.open(app.store.path,FileAccess.WRITE)
			f.store_string(app.store.raw)
			f.close()
			app.store._memory_only=false
			print("PERF 저장 위치 ",app.store.path)
		process_frame.connect(gauge)
		RenderingServer.frame_pre_draw.connect(func():draw_at=Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(func():done_at=Time.get_ticks_usec())
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps=0
	for op in ops:
		gaps.clear()
		await perform(op)
		if perf:report(op)
	print("SHOTS done errors=",failures," size=",root.size)
	await app.finish_exit()
	quit(1 if failures else 0)

var perf=false
var gaps=[]
var last_tick=0
var last_state=[]
var draw_at=0
var done_at=0
var watch_files=[]
var cached={}
func list_art(dir):
	for name in DirAccess.get_directories_at(dir):list_art(dir.path_join(name))
	for name in DirAccess.get_files_at(dir):
		if name.get_extension() in ["png","webp","jpg","svg"]:watch_files.append(dir.path_join(name))

func fresh_files():
	var got=[]
	for path in watch_files:
		var here=ResourceLoader.has_cached(path)
		if here and not cached.has(path):got.append(path.trim_prefix("res://art/"))
		if here:cached[path]=true
		else:cached.erase(path)
	return got

func gauge():
	var now=Time.get_ticks_usec()
	var fresh=fresh_files()
	var here=[Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.,Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)+Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)+Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)]
	if last_tick:
		var gap=(now-last_tick)/1000.
		gaps.append(gap)
		# 눈에 띄는 끊김은 그 프레임에 무엇이 늘었는지 같이 적는다.
		if gap>(24. if Engine.max_fps else 16.) and last_state:
			var s=app.run.s if app.run else null
			print("HITCH %.1fms  (계산 %.1f 그리기 %.1f 표시 %.1f)  자원 %+d  노드 %+d  텍스처 %+.1fMB  파이프라인 %+d  %s"%[gap,(draw_at-last_tick)/1000.,(done_at-draw_at)/1000.,(now-done_at)/1000.,here[0]-last_state[0],here[1]-last_state[1],here[2]-last_state[2],here[3]-last_state[3],"%s wave=%s 남은적=%d"%[s.phase,str(s.get("wave","?")),s.enemies.size()] if s else app.base.page_id])
	if fresh and app and (app.run or last_tick and now-last_tick>24000):print("LOAD ",fresh)
	last_state=here
	last_tick=Time.get_ticks_usec()

## perf 인자를 주면 명령마다 프레임 간격(평균, 99%, 최대)과 가장 긴 끊김의 위치를 적는다.
func report(op):
	if gaps.size()<3:return
	var order=gaps.duplicate()
	order.sort()
	var total=0.
	for g in gaps:total+=g
	print("PERF %-46s n=%4d 평균 %.2fms  99%% %.2fms  최대 %.2fms(%d번째)  그리기 %d  VRAM %dMB"%[op.left(46),gaps.size(),total/gaps.size(),order[int(order.size()*.99)],order[-1],gaps.find(order[-1]),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])

func frames(n):
	for i in n:await process_frame

func perform(op):
	if op.begins_with("+"):
		var body=op.substr(1)
		var args={}
		var at=body.find(":")
		if at>0:
			args=JSON.parse_string(body.substr(at+1))
			body=body.substr(0,at)
			for k in args:
				if args[k] is float:args[k]=int(args[k])
		app.open(body,args)
		await frames(26)
		return
	var part=op.split(":")
	match part[0]:
		"go":
			var body=op.substr(3)
			var args={}
			var at=body.find(":")
			if at>0:
				args=JSON.parse_string(body.substr(at+1))
				body=body.substr(0,at)
			app.go(body,args,true)
			await frames(34)
		"begin":
			app.begin(JSON.parse_string(op.substr(6)))
			await frames(40)
		"tap":await tap(part[1])
		"hours":
			# 시계를 앞으로 돌린다: hours:4 (이벤트와 픽업의 다음 차례를 본다)
			app.clock_override=app.now()+int(part[1])*3600000
			await frames(3)
		"wear":
			# wear:a,b,c  유물 셋을 바꿔 끼운다.
			app.store.value.equipped=Array(part[1].split(","))
			app.top().refresh()
		"guide":await walk(int(part[1]),part[2] if part.size()>2 else "g",float(part[3]) if part.size()>3 else 3.)
		"fps":
			# 실제로 켰을 때처럼 초당 프레임을 묶는다: fps:60. 뒤에서 읽는 그림이 따라올 시간이 생긴다.
			Engine.max_fps=int(part[1])
		"primed":
			# 미리 읽을 그림과 새길 글자가 모두 끝날 때까지 기다린다.
			var from=Time.get_ticks_msec()
			var n0=app.type_cache.remaining()
			var used=Engine.get_process_frames()
			while Time.get_ticks_msec()-from<60000 and (app.type_cache.queue or app.stream.wanted or app.stream.pending):await process_frame
			print("PRIMED 글자 %d자 %.1f초 %d프레임  그림 %d장"%[n0,(Time.get_ticks_msec()-from)*.001,Engine.get_process_frames()-used,app.stream.held.size()])
		"cost":
			# 그림이 모두 올라온 상태에서 화면 하나를 짓는 데 걸리는 시간: cost:summon:8
			var each=[]
			var after=[]
			for i in int(part[2]):
				app.go("home")
				await frames(12)
				var t0=Time.get_ticks_usec()
				app.go(part[1])
				var t1=Time.get_ticks_usec()
				await process_frame
				await process_frame
				after.append((Time.get_ticks_usec()-t1)*.001)
				each.append((t1-t0)*.001)
				await frames(20)
			each.sort()
			after.sort()
			print("COST %-10s 짓기 %.1fms (%.1f~%.1f)  첫 그리기까지 %.1fms"%[part[1],each[each.size()/2],each[0],each[-1],after[after.size()/2]])
		"cleared":
			# 진행도: cleared:36:1,2,3 (뒤는 퍼펙트로 깬 스테이지, all이면 전부)
			var p_=app.store.value
			p_.cleared=int(part[1])
			p_.perfect=[]
			if part.size()>2:p_.perfect=range(1,p_.cleared+1) if part[2]=="all" else Array(part[2].split(",")).map(func(v):return int(v))
			app.go(app.base.page_id)
			await frames(12)
		"nostream":
			# 미리 읽기를 끈다. 화면이 스스로 부르는 그림만 남는다.
			app.stream.release(true)
			app.stream.disabled=true
			list_art("res://art")
		"used":
			# 지금 올라와 있는 그림 목록: nostream 뒤에 used:이름
			var got=[]
			for path in watch_files:
				if ResourceLoader.has_cached(path):got.append(path.trim_prefix("res://art/"))
			print("USED ",part[1]," ",",".join(got))
		"glyphdump":
			# 지금까지 새긴 글자를 글꼴과 크기별로 적는다: glyphdump:이름 (tools/glyphs.py가 모아 content/glyphs.json을 만든다)
			# 화면 배율이 1일 때(1382x864, 430x932)만 뜻이 있다. 글자마다 놓인 자리에 따라 최대 네 벌이 새겨진다.
			if not is_equal_approx(root.get_oversampling(),1.):print("GLYPHDUMP 배율이 1이 아닙니다: ",root.get_oversampling())
			var ts=TextServerManager.get_primary_interface()
			var got={}
			var known={}
			for key in app.A._fonts:
				var rid=app.A._fonts[key].get_rids()[0]
				# 굵기만 같으면 이름이 달라도 한 글꼴이다.
				if rid in known:continue
				known[rid]=true
				for size in ts.font_get_size_cache_list(rid):
					var set_=["","","",""]
					for raw in ts.font_get_glyph_list(rid,size):
						var code=ts.font_get_char_from_glyph_index(rid,size.x,raw&0x7ffffff)
						if code>32:set_[(raw>>27)&3]+=char(code)
					if set_!=["","","",""]:got[key+"/%d/%d"%[size.x,size.y]]=set_
			DirAccess.make_dir_recursive_absolute(out)
			var file=FileAccess.open(out.path_join("glyphs_%s.json"%part[1]),FileAccess.WRITE)
			file.store_string(JSON.stringify(got))
			file.close()
		"glyphs":
			# 글자를 처음 새기는 값이 화면을 여는 데 얼마나 드는지: glyphs:adventure:5
			var sums=[0.,0.]
			for i in int(part[2]):
				for fresh in 2:
					app.go("home")
					await frames(30)
					if fresh:
						for path in app.A.FONTS.values():load("res://fonts/%s.ttf"%path).clear_cache()
						await frames(3)
					var t0=Time.get_ticks_usec()
					app.go(part[1])
					await process_frame
					await process_frame
					sums[fresh]+=(Time.get_ticks_usec()-t0)*.001
			print("GLYPHS %s 새긴 뒤 %.1fms, 처음 새길 때 %.1fms"%[part[1],sums[0]/int(part[2]),sums[1]/int(part[2])])
		"press":
			# 화면의 한 점을 실제로 누른다: press:0.5,0.45 (가로·세로 비율)
			var at=Vector2(float(part[1].split(",")[0]),float(part[1].split(",")[1]))*app.base.size
			await motion(at)
			await mouse(at,true)
			await frames(2)
			await mouse(at,false)
		"tour":
			# 나중에 열리는 안내 하나만 다시 켜고 끝까지 따라간다: tour:garden
			var id=part[1]
			var list=app.P.G.TOUR_IDS.duplicate()
			list.erase(id)
			app.store.value.ftue={"legacy":false,"skipped":false,"done":app.P.G.FTUE_STEPS.duplicate(),"seen":Array(app.P.G.UNLOCKS.keys() if app.P.G.UNLOCKS is Dictionary else app.P.G.UNLOCKS).duplicate(),"tours":list}
			app.guide.reset()
			app.go(app.guide.TOUR_SCREEN[id])
			await walk(app.guide.LENGTHS[id],id+"_",1.,420)
		"lib":
			# 별자리 진행: lib:완성한 수:이번 별자리에서 밝힌 별
			var book=app.store.value.study.library
			book.index=int(part[1])
			book.stars=int(part[2])
			book.unlocked=[]
			for i in book.index:book.unlocked.append(app.P.G.CONSTELLATIONS[i].id)
		"newbook":
			# 이야기책 첫 펼침을 다시 보게 한다: newbook:동료
			if not app.session.has("new_books"):app.session.new_books={}
			app.session.new_books[part[1]]=true
		"spark":
			# 누름 반응: spark:버튼키:시각,시각…
			var pad=app.touch_light
			for moment in part[2].split(","):
				pad.sparks.clear()
				pad.emit(app.by_key(part[1]))
				if pad.sparks:pad.sparks[0].t=float(moment)
				pad.set_process(false)
				pad.queue_redraw()
				await frames(2)
				await snap("spark_"+moment.replace(".",""))
			pad.sparks.clear()
			pad.queue_redraw()
		"wait":await frames(int(part[1]))
		"rec":
			# rec:on … rec:off:이름  → 실제로 섞여 나오는 소리를 wav로 남긴다
			if part[1]=="on":
				AudioServer.add_bus_effect(0,AudioEffectRecord.new())
				AudioServer.get_bus_effect(0,AudioServer.get_bus_effect_count(0)-1).set_recording_active(true)
			else:
				var tape=AudioServer.get_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
				tape.set_recording_active(false)
				tape.get_recording().save_to_wav(out+"/"+part[2]+".wav")
				AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
		"snd":
			# 지금 흐르는 곡과 효과음 집계
			var au=app.audio
			var on=[]
			for k in au.tracks:
				var t=au.tracks[k]
				if t.player.playing:on.append("%s %.1fdB @%.1fs"%[k,t.player.volume_db,t.player.get_playback_position()])
			var last=[]
			for k in au.seen:
				if au.conf.has(k) and au.conf[k].group in ["hero","danger"] and au.current_time*1000.-au.seen[k]<3600.:last.append("%s@-%.2f"%[k,au.current_time-au.seen[k]*.001])
			if last:print("SEEN ",last)
			print("SND ",part[1] if part.size()>1 else ""," 장면=",au.scene," 재생=",on," 덮음=%.2f 줄임=%.1f 효과음=%d 거절=%d"%[au.muffle,au.duck,au.plays,au.rejects])
		"at":
			app.top().seconds=float(part[1])
			await frames(2)
		"shot":await snap(part[1])
		"back":
			app.back()
			await frames(12)
		"close":
			app.close(true)
			await frames(6)
		"stage":
			var r=app.act("begin",{"mode":"main","stage":int(part[1]),"deck":app.store.value.deck,"relics":app.store.value.equipped})
			if not r.ok:
				print("begin failed ",r)
				failures+=1
				return
			app.resume()
			await frames(50)
		"deck":
			app.store.value.deck=Array(part[1].split(","))
		"summon":
			for i in int(part[1]):
				app.run.s.gold=9999
				app.command(app.run.summon())
				await frames(8)
		"star":app.run.s.gauge=minf(float(part[1]),float(app.run.s.gaugeMax))
		"gold":app.run.s.gold=int(part[1])
		"board":
			var b=app.run
			b.s.board.fill(null)
			var spots=[12,7,11,13,17,6,8,16,18,2,22]
			var i=0
			for item in part[1].split(","):
				var bits=item.split("*")
				var u=b.make_unit(bits[0],int(bits[1]) if bits.size()>1 else 1)
				u.born=-1.
				b.s.board[spots[i]]=u
				i+=1
			await frames(8)
		"cast":
			app.run.s.gauge=float(app.run.s.gaugeMax)
			var b=app.run
			var scene_=app.base
			scene_.manual=part[1]
			var r=b.cast(part[1])
			if not r.get("ok",false):print("cast failed ",r)
			app.command(r)
			scene_.manual=""
		"film":
			# film:영웅:초  필살기 한 번을 영상으로 남길 때 쓴다(--write-movie와 함께). 시작과 끝 프레임 번호를 적는다.
			plain_rule=true
			await ultimate(part[1],"",true)
			var from=Engine.get_process_frames()-cast_mark
			await frames(roundi(float(part[2])*30.))
			print("FILM %s %d %d"%[part[1],cast_mark,Engine.get_process_frames()])
			if from<0:print("FILM order error")
		"mark_frame":print("FILM %s %d %d"%[part[1],Engine.get_process_frames(),Engine.get_process_frames()])
		"crowd":
			# crowd:180,200,...  다음 ult에서 적이 서 있을 자리(길 위의 거리)
			crowd=[]
			for v in part[1].split(","):crowd.append(float(v))
		"ult":await ultimate(part[1],part[2] if part.size()>2 else "0.10,0.30,0.50,0.70,0.95,1.35",part.size()<4 or part[3]!="auto")
		"basics":await basics(part[1])
		"stone":
			# 바닥의 돌결, 새김무늬, 나뭇잎 그늘을 끄고 켠다(stone:0, stone:1). 프레임 시간을 비교할 때 쓴다.
			var ground=app.top().field.floor_board
			ground.set_ink("worn",float(part[1]))
			ground.set_ink("leaf_a",ground.shade_*float(part[1]))
		"clock":
			# 이벤트 일정이 열린 때로 시계를 옮긴다(시간 단위).
			app.clock_override+=int(float(part[1])*3600000.)
			await frames(4)
		"mode":await special(part[1],part[2] if part.size()>2 else "easy")
		"health":app.run.s.health=int(part[1])
		"soft":
			# soft[:배율]  원본보다 크게 늘려 그려 흐려 보일 그림을 적는다.
			var least=float(part[1]) if part.size()>1 else 1.3
			for node in app.find_children("*","TextureRect",true,false):
				if not node.is_visible_in_tree() or node.texture==null:continue
				var t=node.texture
				if t is GradientTexture1D or t is GradientTexture2D:continue
				var at=node.get_global_transform_with_canvas()
				var drawn=Vector2(at.x.length()*node.size.x,at.y.length()*node.size.y)*(float(app.get_window().size.x)/app.get_window().get_visible_rect().size.x)
				var own=t.region.size if t is AtlasTexture else t.get_size()
				var path=(t.atlas.resource_path if t is AtlasTexture and t.atlas else t.resource_path)
				var k=maxf(drawn.x/own.x,drawn.y/own.y)
				if k>=least and drawn.x*drawn.y>1200.:print("SOFT %.2f %s %dx%d<-%dx%d"%[k,path.get_file() if path else "(생성)",drawn.x,drawn.y,own.x,own.y])
		"beds":
			# beds:N  온실 화분 여섯 개를 모두 레벨 N으로 맞춘다.
			for id in app.store.value.beds:app.store.value.beds[id]=int(part[1])
			app.top().refresh()
		"settle":
			# settle:won|lost[:코어에 닿은 수]  전투를 끝내고 결과 시트를 바로 연다.
			var state=app.run.s
			state.stats.leaks=int(part[2]) if part.size()>2 else 0
			state.stats.kills=maxi(state.stats.kills,128)
			state.stats.merges=maxi(state.stats.merges,31)
			state.time=214.
			for i in state.deck.size():state.stats.byHero[state.deck[i]]=[52400.,31800.,24600.,9100.,6200.][i]
			state.stats.damage=124100.
			state.enemies.clear()
			state.queue.clear()
			state.phase="victory" if part[1]=="won" else "defeat"
			if part[1]!="won":
				state.health=0
				app.escaped={"id":app.P.chapters[state.chapter].bosses[-1],"left":.23}
			app.complete_wait=-1.
			app.settle()
			await frames(4)
			for k in 40:await frames(3)
		"wave":
			app.run.s.wave=int(part[1])
			app.run.s.queue.clear()
			app.run.s.enemies.clear()
		"open":
			app.run.s.enemies.clear()
			app.run.begin_wave(int(part[1]))
		"pick":
			# pick:영웅  판 위의 그 동료를 눌러 정보 칸을 연다
			for i in app.run.s.board.size():
				if app.run.s.board[i] and app.run.s.board[i].hero==part[1]:
					app.top().pick(i)
					break
			await frames(6)
		"peek":
			app.top().peek(part[1])
			await frames(12)
		"merge":
			var r=app.run.move(int(part[1]),int(part[2])) if app.run.has_method("move") else app.run.drop(int(part[1]),int(part[2]))
			app.command(r)
		"hold":await hold(int(part[1]),int(part[2]))
		"drop":
			await mouse(mouse_pos,false)
			await frames(6)
		"mark":await mark(part[1],part[2] if part.size()>2 else "0.10,0.30,0.60,0.90")
		"foe":await foes(part[1] if part.size()>1 else "")
		"warn":await warn(part[1],part[2] if part.size()>2 else "")
		"burst":
			for i in int(part[2]):
				await snap("%s_%02d"%[part[1],i])
				await frames(int(part[3]))
		"auto":app.store.value.settings.auto=part[1]=="1"
		"speed":app.speed=int(part[1])
		"key":
			var e=InputEventKey.new()
			e.keycode=OS.find_keycode_from_string(part[1])
			e.pressed=true
			Input.parse_input_event(e)
			await frames(4)
		_:
			print("unknown op ",op)
			failures+=1

## ult:영웅:초,초,...  시전자 3성 12번 칸, 동료 넷, 길 위의 적 열하나. 원본 비교 화면과 같은 배치다.
var crowd=[]
func ultimate(id,times,manual=true):
	part_dream=id=="dream"
	if part_dream:id="rumi"
	var ally=["jasmine","siren","queen","zeke","luna"].filter(func(k):return k!=id).slice(0,4)
	app.store.value.deck=[id]+ally
	app.store.value.settings.auto=false
	if app.store.value.active:
		app.run=null
		app.store.value.active=null
	if plain_rule and app.P.C.get("CHAPTER_RULES"):app.P.C.CHAPTER_RULES=[]
	var r=app.act("begin",{"mode":"main","stage":12,"deck":app.store.value.deck,"relics":[]})
	if not r.ok:
		print("begin failed ",r)
		failures+=1
		return
	app.resume()
	await frames(40)
	var b=app.run
	b.s.board.fill(null)
	var spots=[12,6,8,16,18]
	for i in 5:
		var u=b.make_unit(app.store.value.deck[i],(5 if id=="rumi" and part_dream else 3) if i==0 else 2)
		u.born=-1.
		b.s.board[spots[i]]=u
	b.s.enemies.clear()
	b.s.queue=[{"kind":"grunt","hp":60,"spawnIn":999.}] if b.s.queue is Array else b.s.queue
	var road=[180,420,640,800,980,1160,1330,1520,1700,1880,2050]
	# 영상에서는 연출 도중에 적이 코어에 닿아 화면을 가리지 않게 앞쪽에 세우고 걸음을 늦춘다.
	if plain_rule:road=road.map(func(v):return v*.9-40.)
	if crowd:road=crowd
	for i in road.size():
		var foe=b.spawn_enemy({"kind":"runner" if i%4==3 else "grunt","hp":10000000 if i%3==2 else 60})
		foe.progress=float(road[i])
		if plain_rule:foe.speed*=.42
	b.s.phase="combat"
	b.s.gauge=200.
	b.s.gold=400
	b.drain()
	await frames(3)
	for u in b.s.board:
		if u:
			u.cooldown=99.
			u.windup=0.
	var battle=app.top()
	if plain_rule:
		# 영상은 시전 직전 화면을 조금 담는다. 두 판본을 같은 조건으로 찍도록 장 규칙은 끈다.
		await frames(14)
		for u in b.s.board:
			if u:u.cooldown=99.
	cast_mark=Engine.get_process_frames()-14
	if manual:battle.manual=id
	var cast=b.cast(id)
	if not cast.get("ok",false):
		print("cast failed ",id," ",cast)
		failures+=1
	app.command(cast)
	battle.manual=""
	var field=battle.field
	var began=field.clock
	var i=0
	if not times:return
	for moment in times.split(","):
		var due=float(moment)
		while field.clock-began<due:await process_frame
		await snap("%s_%d"%[id,i])
		i+=1

var part_dream=false
var plain_rule=false
var cast_mark=0

## mode:weekly|monthly|oath|twin[:난이도]  특수 모드 전투를 바로 연다.
func special(mode,tier):
	var p=app.store.value
	var args={"mode":mode,"tier":tier,"deck":p.deck}
	# 이벤트는 네 시간마다 바뀐다. 열리는 시각으로 시계를 옮긴다.
	for k in 3:
		if mode in ["oath","twin"] and not app.P.event_open(mode,app.now(),p.eventFlip):app.clock_override=app.now()+4*3600000
	if mode=="oath":args.oaths=[]
	if mode=="twin":
		var owned=p.heroes.keys().filter(func(k):return p.heroes[k].owned and app.P.can_fight(p,k))
		var set_=app.act("twinParty",{"left":{"deck":owned.slice(0,5),"relics":[]},"right":{"deck":owned.slice(5,10),"relics":[]}})
		if not set_.ok:print("twin party failed ",set_)
		args.side="left"
	var r=app.act("begin",args)
	if not r.ok:print("mode failed ",r)
	if mode=="weekly":
		while app.P.pending_draft(app.store.value.active):
			r=app.act("draft",{"index":0})
			if not r.ok:
				print("draft failed ",r)
				break
	app.resume()
	await frames(50)

## basics:영웅 다섯  한 명씩 세워 기본 공격이 날아가는 순간을 찍는다.
func basics(list):
	var team=Array(list.split(","))
	app.store.value.deck=team
	app.store.value.settings.auto=false
	app.act("begin",{"mode":"main","stage":12,"deck":team,"relics":[]})
	app.resume()
	await frames(24)
	app.speed=1
	app.top().herald.stop()
	app.top().board.modulate.a=1.
	var b=app.run
	for id in team:
		b.s.board.fill(null)
		b.s.shots.clear()
		b.s.zones.clear()
		b.s.enemies.clear()
		var u=b.make_unit(id,3)
		u.born=-1.
		b.s.board[12]=u
		b.s.queue=[{"kind":"grunt","hp":60,"spawnIn":999.}]
		for road in [330,420,1300,1390,1480]:
			var foe=b.spawn_enemy({"kind":"grunt","hp":9000000})
			foe.progress=float(road)
		b.s.phase="combat"
		b.drain()
		await frames(30)
		b.s.shots.clear()
		u.cooldown=.05
		var n=0
		while b.s.shots.is_empty() and n<150:
			n+=1
			await process_frame
		for k in 4:
			await frames([2,5,6,8][k])
			await snap("%s_%d"%[id,k])

## hold:출발칸:도착칸  동료를 집어 도착 칸 위에 든 채로 둔다. drop으로 놓는다.
func hold(from,to):
	var field=app.top().field
	var node=field.texture_node
	var spot=func(i):
		var at=field.get_canvas_transform()*preload("res://field/palette.gd").cell(i)
		return node.get_global_transform()*(at*node.size/Vector2(720,780))
	await motion(spot.call(from))
	await mouse(spot.call(from),true)
	await frames(3)
	for k in 8:
		await motion(spot.call(from).lerp(spot.call(to),(k+1)/8.))
	await frames(10)

## guide:최대 단계:이름표:배속  튜토리얼이 가리키는 대로 직접 누르고 끌면서 단계마다 찍는다.
func walk(limit,prefix,fast,patience=2400):
	var g=app.guide
	var idle=0
	var n=0
	var stuck=0
	var before=""
	while n<limit and idle<patience:
		Engine.time_scale=fast if app.run and not g.active and not app.stack else 1.
		await frames(2)
		idle+=2
		if not g.active:
			# 안내가 없는 시트(축복·결과·새 소식)는 가장 앞의 단추로 넘긴다.
			if app.stack and idle>90:
				Engine.time_scale=1.
				var kind=app.top().page_id
				await snap("%s%02d_sheet_%s"%[prefix,n,kind])
				n+=1
				idle=0
				if kind=="reward":await tap("reward_"+app.run.s.reward[0])
				else:
					for key in ["skip","finish","done","confirm","next","begin","claim","close"]:
						if app.by_key(key):
							await tap(key)
							break
			continue
		if g.overlay.delay>0. or g.overlay.source==null:continue
		Engine.time_scale=1.
		await frames(34)
		if not g.active:continue
		idle=0
		var o=g.overlay
		var step=g.id
		stuck=stuck+1 if step==before else 0
		if stuck>3:
			print("GUIDE stuck at ",step)
			failures+=1
			break
		before=step
		guide_box(o,step)
		await snap("%s%02d_%s"%[prefix,n,step.replace("/","_")])
		n+=1
		if o.current_mode=="drag":
			var a=o.source.from
			var z=o.source.to
			await motion(a)
			await mouse(a,true)
			for k in 10:await motion(a.lerp(z,(k+1)/10.),MOUSE_BUTTON_MASK_LEFT)
			await frames(4)
			await mouse(z,false)
		elif o.action!=null:o.accept()
		else:
			var goal=o.source[0] if o.source is Array else o.source
			var at=goal.get_global_rect().get_center()
			await motion(at)
			await mouse(at,true)
			await frames(2)
			await mouse(at,false)
		await frames(26)
	Engine.time_scale=1.
	print("GUIDE steps=",n," done=",app.store.value.ftue.done," cleared=",app.store.value.cleared)

## 길잡이 말풍선(루미의 모자까지)이 가리키는 곳의 단추를 가리는지 적는다.
func guide_box(o,step):
	var card=o.panel.get_global_rect()
	var bob=o.bob.get_parent().get_global_rect()
	var spot=Rect2(o.window.position+o.position,o.window.size)
	var under=[]
	var stack=[app.top()]
	while stack:
		var node=stack.pop_back()
		for c in node.get_children():
			if not c is Control or not c.visible:continue
			stack.append(c)
			var key=str(c.get_meta("action",""))
			if key.is_empty():continue
			var box=c.get_global_rect().intersection(spot)
			if not box.has_area():continue
			var hid=maxf(box.intersection(card).get_area(),box.intersection(bob).get_area())/box.get_area()
			if hid>.02:under.append("%s %d%%"%[key,roundi(hid*100.)])
	print("GUIDEBOX %s 가림 %d%% %s 창 %s 말풍선 %s"%[step,roundi(spot.intersection(card).get_area()/maxf(1.,spot.get_area())*100.),", ".join(under),Rect2i(spot),Rect2i(card)])

## mark:종류:초,초,...  시작·보스 등장·승패·합성·피격 글자를 원하는 순간에 찍는다.
func mark(kind,times):
	var battle=app.top()
	var h=battle.herald
	var now=func():return h.time
	match kind:
		"arrival":h.entrance()
		"alert":
			h.shown.clear()
			h.stop()
			h.incoming(3)
		"win","perfect":
			app.run.s.stats.leaks=0 if kind=="perfect" else 2
			h.conclude(true)
		"lose":h.conclude(false)
		"crown5","crown6":
			var u=app.run.s.board[12]
			u.rank=int(kind.right(1))
			battle.coronation.hail({"rank":u.rank,"hero":u.hero,"to":12})
			now=func():return battle.coronation.clock
		"leak":
			battle.core_hit.hit({"health":app.run.s.health-2,"boss":""})
			now=func():return battle.core_hit.event.age if battle.core_hit.event else 9.
	var i=0
	for moment in times.split(","):
		while now.call()<float(moment):await process_frame
		await snap("%s_%d"%[kind,i])
		i+=1

## foe:보스이름  길 위에 졸개와 보스를 세운다. 이름이 없으면 졸개만 세운다.
func foes(chief):
	var b=app.run
	b.s.enemies.clear()
	var road=[260,470,700,930,1200,1420,1660,1880]
	for i in road.size():
		var foe=b.spawn_enemy({"kind":["grunt","runner","armor","grunt"][i%4],"hp":4000000})
		foe.progress=float(road[i])
		foe.hp=foe.maxHp*(1.-.11*i)
	if chief:
		var boss=b.spawn_enemy({"kind":"boss","hp":9000000,"boss":chief})
		boss.boss=chief
		boss.progress=1010.
		boss.hp=boss.maxHp*.63
	b.s.phase="combat"
	b.drain()
	await frames(6)

func warn(pattern,span):
	var b=app.run
	for e in b.s.enemies:
		if e.boss:
			b._warn(e,pattern,pattern,float(span) if span else 3.5)
			break
	app.command({"ok":true})
	await frames(3)

func snap(label):
	await RenderingServer.frame_post_draw
	var shot=root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out)
	# HDR 2D 화면은 선형 값이다. 그대로 PNG로 저장하면 실제보다 어둡고 진하게 찍힌다.
	# 원본 값을 넘기고 shoot.sh가 sRGB로 바꾼다.
	if shot.get_format()>=Image.FORMAT_RF:
		shot.convert(Image.FORMAT_RGBAH)
		var f=FileAccess.open(out.path_join(label+".half"),FileAccess.WRITE)
		f.store_32(shot.get_width())
		f.store_32(shot.get_height())
		f.store_buffer(shot.get_data())
		f.close()
	else:
		shot.convert(Image.FORMAT_RGB8)
		shot.save_png(out.path_join(label+".png"))
	print("SHOT ",label," ",shot.get_size()," ",app.top().page_id if app.top() else "")

func tap(key):
	var node=app.by_key(key)
	if not is_instance_valid(node):
		print("MISSING ",key," on ",app.top().page_id if app.top() else "none")
		failures+=1
		return
	var at=node.get_global_rect().get_center()
	await motion(at)
	await mouse(at,true)
	await frames(2)
	await mouse(at,false)
	await frames(24)

func motion(pos,mask=0):
	var e=InputEventMouseMotion.new()
	e.button_mask=mask
	e.position=root.get_final_transform()*pos
	e.global_position=e.position
	e.relative=e.position-mouse_pos
	mouse_pos=e.position
	Input.parse_input_event(e)
	await process_frame

func mouse(pos,pressed):
	var e=InputEventMouseButton.new()
	e.position=root.get_final_transform()*pos
	e.global_position=e.position
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
	await process_frame

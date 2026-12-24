extends Node
## Application shell. The save journal, fixed-step run, audio and navigation
## have separate lifetimes. Resizing or rebuilding a view never resubmits a command.
const P=preload("res://profile/journal.gd")
const A=preload("res://ui/art.gd")
const Home=preload("res://ui/home.gd")
const Sheet=preload("res://ui/sheet.gd")
const Page=preload("res://ui/page.gd")
const Arena=preload("res://ui/battle.gd")
const Adventure=preload("res://ui/adventure.gd")
const Draft=preload("res://ui/draft.gd")
const Collection=preload("res://ui/collection.gd")
const Library=preload("res://ui/library.gd")
const Summon=preload("res://ui/summon.gd")
const Garden=preload("res://ui/garden.gd")
const Mentor=preload("res://ui/mentor.gd")
const PAGES={"home":Home,"battle":Arena,"adventure":Adventure,"draft":Draft,"collection":Collection,"library":Library,"summon":Summon,"garden":Garden}
const Departure=preload("res://ui/departure.gd")
const Briefing=preload("res://ui/briefing.gd")
const Result=preload("res://ui/result.gd")
const Pact=preload("res://ui/pact.gd")
const Guidebook=preload("res://ui/guidebook.gd")
const Inspect=preload("res://ui/inspect.gd")
const Bond=preload("res://ui/bond.gd")
const Reading=preload("res://ui/reading.gd")
const Exchange=preload("res://ui/exchange.gd")
const Reveal=preload("res://ui/reveal.gd")
const Quests=preload("res://ui/quests.gd")
const Sprout=preload("res://ui/sprout.gd")
const Announcements=preload("res://ui/dispatches.gd")
const Options=preload("res://ui/settings.gd")
const Study=preload("res://ui/study.gd")
const TestTools=preload("res://ui/test_tools.gd")
const SHEETS={"laboratory":TestTools,"laboratory_confirm":TestTools,"study":Study,"quiz":Study,"lesson":Study,"splash":preload("res://ui/prologue.gd"),"prepare":Departure,"active":Departure,"formation":Departure,"substitute":preload("res://ui/substitution.gd"),"result":Result,
	"postcard":preload("res://ui/postcard.gd"),
	"oath_prepare":Pact,"twin_prepare":Pact,"twin_party":Pact,
	"news":Announcements,"season_news":Announcements,"arrival":Announcements,
	"pace":preload("res://ui/pace.gd"),"credits":preload("res://ui/credits.gd"),"settings":Options,"controls":Options,"copies":Options,"restore":Options,"reset":Options,"recovery":Options,"exit":Options,
	"glossary":Guidebook,"part":Guidebook,"records":Guidebook,"rules":Guidebook,
	"hero":Inspect,"relic":Inspect,"forms":Inspect,"relic_info":Inspect,
	"partners":Bond,"bond":Bond,"request":Bond,"ur":Sprout,"sprout":Sprout,
	"dispatch":Quests,"dispatch_info":Quests,"receipt":Quests,"daily":Quests,"balances":Quests,
	"memory":Reading,"artwork":Reading,"reveal":Reveal,
	"pity":Exchange,"rates":Exchange,"history":Exchange,"late":Exchange,
	"training":Briefing,"reward":Briefing,"unit_info":Briefing,"skill_info":Briefing,"status":Briefing,
	"leave":Briefing,"retire":Briefing,"intel":Briefing}
var store
var view=Vector2(430,930)
var origin=Vector2.ZERO
var wide=false
var tablet_board=false
var bright=false
var reduced:bool:
	get:return store and store.value.settings.reduced
var low:bool:
	get:return store and store.value.settings.quality=="low"
var base:Control
var stack=[]
var blocked=false
var _picker_owns_draw=false
var _picker_generation=0
var clock_override:int=-1
var fixture:Dictionary={}
var prefs=ConfigFile.new()
var prefs_path="user://options.cfg"
var nav_state={}
var seen=[]
var count_down=1.
var old_size=Vector2i.ZERO
var safe_box=Rect2()
var resize_queued=false
var resize_after=0
var notices
var fx_layer
var touch_light
var keypad
var glow:WorldEnvironment
var audio
var safe_mode=false
var run
var feats={}
var speed=2
var paused=false
var write_failed=false
var sync_debt=0.
var unsaved=false
var accumulator=0.
var match_phase=""
var hit_stop=0.
var slow_motion=0.
var entry_delay=0.
const OUTCOME=1.15
var complete_wait=-1.
# The receipt is already durable. The field stays terminal for one more
# frame so file rotation and the first layout of the result never coincide.
var paid_venue=null
var finish_lag=0.
var end_sounded=false
var steps=0
var auto_held=false
var dragging=false
var last_result:Dictionary
var guide_hold=false
var tutorial_run=false
var reward_guide=false
var guide
var suspended=false
var app_hidden=false
# In Godot 4.8 a physical Android Back press produces both a key event
# and a deferred GO_BACK request. Only the request navigates. Android also
# emits a request for each key repeat, which we consume without navigating.
var _android_back_notifications=OS.has_feature("android")
var _back_repeats:=0
var minimized=false
var held_action=""
var session={}
var serial=0
var prepared=false
var show_title=true
var shutting_down=false
var _toast
var _wallet_flights=0
var desktop=OS.has_feature("windows") or OS.has_feature("macos") or (OS.has_feature("linux") and not OS.has_feature("mobile"))
var pace=preload("res://core/pace_meter.gd").new()
var budget=preload("res://core/field_budget.gd").new()
var stream=preload("res://core/stream.gd").new()
var type_cache=preload("res://core/type_cache.gd").new()

var release_input
func _ready():
	if OS.has_feature("android"):
		release_input=preload("res://core/touch_release.gd").new()
		release_input.install()
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	if clock_override>=0:
		store=P.new(":memory:",clock_override)
		if not fixture.is_empty():store.value=fixture.duplicate(true)
	else:
		store=P.new()
		prefs_path=store.path.get_base_dir().path_join("options.cfg")
		prefs.load(prefs_path)
		bright=prefs.get_value("interface","daylight",false)
		seen=prefs.get_value("interface","seen",[])
	# Keep the compatibility canvas in display space. It has no linear
	# 2D pipeline and older phones may not have a half-float color target.
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		get_window().use_hdr_2d=false
	get_window().min_size=Vector2i(320,360)
	get_window().snap_2d_vertices_to_pixel=true
	get_window().snap_2d_transforms_to_pixel=true
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	get_window().size_changed.connect(_changed)
	glow=WorldEnvironment.new()
	glow.environment=Environment.new()
	var env=glow.environment
	env.background_mode=Environment.BG_CANVAS
	env.background_canvas_max_layer=0
	env.glow_bloom=.008
	env.glow_intensity=.5
	env.glow_strength=.88
	env.glow_hdr_threshold=1.14
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	add_child(glow)
	fx_layer=CanvasLayer.new()
	fx_layer.layer=5
	add_child(fx_layer)
	notices=Page.new()
	notices.app=self
	notices.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(notices)
	touch_light=preload("res://ui/touch_light.gd").new()
	fx_layer.add_child(touch_light)
	touch_light.bind(self)
	_apply()
	_layout()
	audio=preload("res://audio/conductor.gd").new()
	add_child(audio)
	audio.bind(self)
	guide=Mentor.new()
	guide.bind(self)
	keypad=preload("res://ui/traversal.gd").new()
	fx_layer.add_child(keypad)
	keypad.bind(self)
	ready_game()

func ready_game():
	prepared=true
	if store.value.beginner and not store.value.beginner.closed and not store.broken:act("tick",{},false)
	go("home",{},true)
	if show_title:open("splash")
	else:check_record()
	if not stream.pressure and DisplayServer.get_name()!="headless":
		preload("res://core/prelight.gd").new().prepare(self)

func finish_intro():
	if not top() or top().page_id!="splash":return
	close()
	check_record()
	var p=store.value
	if not store.warning and not P.ftue_next(p) and not stack:
		base.say(P.lines.PARTNER_LINES[p.partner].talk[0])

func check_record():
	if store.warning:show_failure()
	elif store.restarted:toast("전투 기록을 복구할 수 없어 이번 원정의 첫 웨이브부터 시작해요.")

func _apply():
	budget.clear()
	if audio:audio.apply_settings()
	glow.environment.glow_enabled=get_window().use_hdr_2d and not low and not reduced
	Engine.max_fps=45 if low else 120 if store.value.settings.quality=="high" else 60

func save_prefs():
	if clock_override>=0:return
	prefs.set_value("interface","daylight",bright)
	prefs.set_value("interface","seen",seen)
	if prefs.save(prefs_path)!=OK:toast("화면 설정을 저장할 수 없습니다.")

func now():
	return maxi(store.value.clockAt,clock_override if clock_override>=0 else P.xp_millis())

func screen_bounds(physical):
	var surface=Rect2(Vector2.ZERO,physical)
	if OS.has_feature("mobile"):
		var safe=surface.intersection(Rect2(DisplayServer.get_display_safe_area()))
		if safe.has_area():return safe
	return surface

func _layout(field_open=false):
	var window=get_window()
	old_size=window.size
	var physical=Vector2(old_size)
	if physical.x<=0 or physical.y<=0:return
	var safe=screen_bounds(physical)
	safe_box=safe
	var ratio=safe.size.x/safe.size.y
	wide=ratio>=1.18
	var factor=minf(safe.size.x/1260.,safe.size.y/864.) if wide else minf(safe.size.x/430.,safe.size.y/758.)
	tablet_board=field_open and ratio>=.70 and ratio<1.18
	if tablet_board:
		factor=minf(safe.size.x/996.,safe.size.y/930.) if ratio>=.91 else safe.size.x/900.
	var total=(physical/factor).round()
	window.content_scale_size=Vector2i(total)
	view=total if safe==Rect2(Vector2.ZERO,physical) else (safe.size/factor).floor()
	origin=(safe.position/factor).round()
	notices.position=origin
	notices.size=view
	notices.W=view.x
	notices.H=view.y
	notices.wide=wide

func _changed():
	if not prepared or get_window().size==old_size:return
	resize_queued=true
	resize_after=Time.get_ticks_msec()+65

func resize_views():
	_layout(base and base.page_id=="battle")
	if base:refresh(base)
	for i in stack.size():refresh(stack[i])
	if guide:guide.resize()
	if _toast and is_instance_valid(_toast):_clear_toast()

func fullscreen():
	var w=get_window()
	w.mode=Window.MODE_WINDOWED if is_fullscreen() else Window.MODE_FULLSCREEN

func is_fullscreen():
	return get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]

func top():
	return stack.back() if stack else base

func allows(n):
	var page=top()
	if suspended or blocked or not page:return false
	if guide and guide.active:
		if guide.overlay.is_ancestor_of(n):return true
		if not guide.accepts(n):return false
	return n.is_inside_tree() and (page==n or page.is_ancestor_of(n))

func by_key(key,at=null):
	if at==null and guide and guide.active and key in ["coach_next","coach_skip"]:return by_key(key,guide.overlay)
	var node=top() if at==null else at
	if not node:return null
	if node.get_meta("action","")==key:return node
	for c in node.get_children():
		if not c is Control or not c.visible:continue
		var found=by_key(key,c)
		if found:return found
	return null

func act(cmd,args={},failure=true,at=-1):
	# Narrative visuals follow a committed threshold crossing. Keep them
	# out of the deterministic profile and never consume a draw to play one.
	var locked=[]
	if cmd in ["pet","gift","requestThank","settle"]:
		for id in P.stories:
			if store.value.heroes[id].bond<P.stories[id].unlockBond:locked.append(id)
	var result=store.transact(cmd,args,now() if at<0 else at)
	if result.ok:
		for id in locked:
			if store.value.heroes[id].bond>=P.stories[id].unlockBond:
				if not session.has("new_books"):session.new_books={}
				session.new_books[id]=true
	if not result.ok and failure:
		if store.broken or store.conflict:show_failure.call_deferred()
		else:toast(result.get("message","처리할 수 없습니다."))
	if result.ok and cmd=="setting":_apply()
	return result

func _build(key,data,sheet):
	var dict=SHEETS if sheet else PAGES
	var n=dict[key].new()
	add_child(n)
	n.mount(self,key,data)
	if suspended:n.process_mode=Node.PROCESS_MODE_DISABLED
	return n

func _free_page(n):
	if n and is_instance_valid(n):
		n.remember()
		n.leaving()
		n.visible=false
		n.queue_free()

func go(key,data={},reset=false,announce=true):
	if not PAGES.has(key):
		return
	if key=="garden" and not P.feature_open(store.value,"garden"):
		toast("스테이지 %s 클리어 후 정원이 열려요."%P.G.UNLOCKS.garden)
		return
	serial+=1
	_clear_toast()
	for n in stack:_free_page(n)
	stack.clear()
	var saved=base.page_id if base else ""
	if base:_free_page(base)
	if (saved=="battle")!=(key=="battle"):
		var last_view=view
		_layout(key=="battle")
		if last_view!=view and guide:guide.resize()
	if reset or not nav_state.has(key) or not data.is_empty():
		nav_state[key]=data
	base=_build(key,nav_state[key],false)
	if not reduced and saved!=key:
		base.modulate=Color(.74,.79,.88,1.)
		base.create_tween().tween_property(base,"modulate",Color.WHITE,.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# A destination immediately covered by the result has no independent
	# visit. Let the top sheet schedule its assets and announcements once.
	if announce:_after_navigation()

func open(key,data={},replace=false):
	if not SHEETS.has(key):return
	if run and key not in ["reward","recovery","exit"] and not flush():return
	serial+=1
	_clear_toast()
	if replace and stack:_free_page(stack.pop_back())
	if stack:stack.back().visible=false
	var page=_build(key,data,true)
	stack.append(page)
	if page.has_method("arrive"):page.arrive()
	_after_navigation()
	return page

func close(all=false,owner_sheet=""):
	if stack.is_empty():return
	_clear_toast()
	serial+=1
	var prior=stack.back().page_id
	_free_page(stack.pop_back())
	# A completed picker may also finish its immediate owner. Resume the
	# caller only once so a hidden sheet cannot briefly reclaim focus.
	if owner_sheet and stack and stack.back().page_id==owner_sheet:
		_free_page(stack.pop_back())
	if all:
		for page in stack:_free_page(page)
		stack.clear()
	top().visible=true
	if top().has_method("uncovered"):top().uncovered()
	_after_navigation()
	if guide:guide.on_sheet_end(prior)

func refresh(page=null):
	if page==null:page=top()
	if not is_instance_valid(page) or page.is_queued_for_deletion():return
	var sheet=base!=page
	if sheet and page not in stack:return
	var index=page.get_index()
	var was_visible=page.visible
	page.remember()
	_free_page(page)
	var next=_build(page.page_id,page.vm,sheet)
	next.visible=was_visible
	move_child(next,index)
	if sheet:stack[stack.find(page)]=next
	else:base=next
	_after_navigation()
	return next

func _after_navigation():
	if touch_light:touch_light.clear_hint()
	if guide:guide.visit()
	stream.plan(self)
	type_cache.suggest(self)
	if keypad:keypad.page_changed()

func cue(key,x=360.,weight=1.,tune=1.):
	if audio and store.value.settings.sound:audio.play(key,x,weight,tune)

func _clear_toast():
	if is_instance_valid(_toast):_toast.queue_free()
	_toast=null

func toast(text,duration=2.45):
	if not text:return
	_clear_toast()
	var width=minf(view.x-28,clampf(A.measure(str(text),16,650)+68,174,554))
	var lobby=top()==base and is_instance_valid(base) and base.page_id=="home"
	if lobby and not wide:width=minf(width,view.x-2*base.edge-76.)
	var box=notices.plate(notices,Rect2((view.x-width)*.5,view.y*.15,width,52),"caption")
	var message=notices.para(box,str(text),22,14,width-44,16,A.MILK,650,HORIZONTAL_ALIGNMENT_CENTER,3)
	box.size.y=message.size.y+26
	message.position.y=13
	# A short notice fits clear of most modal frames on a tall display.
	if lobby:box.position=base.place_notice(box.size)
	elif top() is Sheet and top().surface:
		var gap=top().surface.position.y
		if gap>=box.size.y+12.:
			box.position.y=(gap-box.size.y)*.5
	_toast=box
	var tw=box.create_tween()
	if not reduced:
		box.modulate.a=0
		tw.tween_property(box,"modulate:a",1.,.12)
	tw.tween_interval(duration)
	tw.tween_property(box,"modulate:a",0.,.23)
	tw.tween_callback(box.queue_free)

func _process(dt):
	if not prepared or shutting_down:return
	if desktop:
		var hidden_now=get_window().mode==Window.MODE_MINIMIZED
		if hidden_now!=minimized:
			minimized=hidden_now
			update_presence()
	if suspended:return
	if paid_venue!=null:
		show_receipt()
	if budget.mobile:
		if blocked:budget.clear()
		else:budget.observe(Time.get_ticks_usec())
	stream.poll()
	type_cache.idle(self)
	if resize_queued and Time.get_ticks_msec()>=resize_after:
		resize_queued=false
		if get_window().size!=old_size:resize_views()
	if not store.finish_checkpoint() and run:storage_blocked()
	if desktop and not blocked and store._probe!=-1 and store.close_probe(false):
		show_failure()
	if guide:guide.update(minf(dt,.1))
	if run and not suspended and base and base.page_id=="battle":
		update_match(minf(dt,.1))
	count_down-=dt
	if count_down<=0:
		count_down=1.
		if desktop and paid_venue==null and not blocked and not write_failed and top() and top().page_id not in ["splash","recovery"]:
			store.probe_disk()
		if not resize_queued and screen_bounds(Vector2(old_size))!=safe_box:resize_views()
		if base:base.second()
		if stack:top().second()

func _unhandled_key_input(e):
	if not e is InputEventKey:return
	if _android_back_notifications and e.physical_keycode==KEY_BACK:
		if e.pressed and e.echo:_back_repeats+=1
		get_viewport().set_input_as_handled()
		return
	if suspended or blocked or not e.pressed or e.echo:return
	if guide and guide.key_event(e):
		get_viewport().set_input_as_handled()
		return
	match e.keycode:
		KEY_ESCAPE,KEY_BACK:
			back()
		KEY_F11:
			fullscreen()
		_:
			if top() and top().has_method("hotkey") and top().hotkey(e):pass
			elif not stack and not run and e.keycode>=KEY_1 and e.keycode<=KEY_5 and base.page_id!="draft":
				go(["home","collection","adventure","summon","garden"][e.keycode-KEY_1])
			else:return
	get_viewport().set_input_as_handled()

func back():
	if suspended or blocked or not top():return
	if guide and guide.back():return
	if top().back():return
	if stack:close()
	elif base.page_id!="home":go("home")
	else:open("settings")

func _notification(what):
	if not prepared or shutting_down:return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			shutdown()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _back_repeats>0:_back_repeats-=1
			else:back()
		NOTIFICATION_OS_MEMORY_WARNING:
			stream.pressure=true
			stream.release()
		NOTIFICATION_APPLICATION_PAUSED:
			app_hidden=true
			update_presence()
		NOTIFICATION_APPLICATION_RESUMED:
			_restore_picker_draw(_picker_generation)
			app_hidden=false
			update_presence()

func update_presence():
	var away=app_hidden or minimized
	if suspended==away:return
	suspended=away
	pace.gap()
	budget.clear()
	# The controller stays live to detect desktop window restoration.
	# Disable input, incremental purchases and cutscene timers together.
	for branch in [fx_layer,base]+stack:
		if is_instance_valid(branch):
			branch.process_mode=Node.PROCESS_MODE_DISABLED if away else Node.PROCESS_MODE_INHERIT
	if audio:audio.suspend(away)
	if away:
		stream.release()
		if run:
			# Uncommitted input cannot survive the operating system stealing
			# the pointer. Never obscure the only way to close another panel,
			# resume a lesson, or finish a settlement already in flight.
			if base.has_method("cancel_pointer"):
				base.cancel_pointer()
				base.cancel_preview()
			if not stack and complete_wait<0. and not guide_hold and not guide.active and not tutorial_run:
				paused=true
			flush()
		store.finish_checkpoint(true)
	else:
		stream.plan(self)
		count_down=0.
	if run and base.has_method("update_hud"):base.update_hud()

func _exit_tree():
	pace.clear()
	if store:
		store.close_probe()
		store.finish_checkpoint(true)

func shutdown():
	if shutting_down:return
	if run and not flush():return
	finish_exit()

func finish_exit():
	shutting_down=true
	stream.release(true)
	store.close_probe()
	blocked=true
	store.finish_checkpoint(true)
	if audio:
		audio.silence()
		# The audio thread retires playback handles on its next mix block.
		var end=Time.get_ticks_msec()+106
		while Time.get_ticks_msec()<end:await get_tree().process_frame
	get_tree().quit()


func begin(data,until=0):
	if run or not prepared:return
	var mode=data.mode
	# The check and debit use one timestamp, even at the last millisecond.
	var at=now()
	if until and at>=until:
		refresh()
		return
	if mode in ["oath","twin"] and not P.event_open(mode,at,store.value.eventFlip):
		toast("이벤트가 교대했어요. 다시 확인해 주세요.")
		return
	var r=act("begin",data,true,at)
	if r.ok:resume()

func resume():
	var p=store.value
	if not p.active or run:return
	if P.pending_draft(p.active):return go("draft",{},true)
	var entered=Time.get_ticks_usec() if pace.armed else 0
	run=P.resume_battle(p) if p.active.get("run") else P.create_battle(p)
	if not run:
		toast("전투 저장을 복구할 수 없어요. 백업을 확인해 주세요.")
		return
	pace.start(self,entered)
	feats=p.active.get("requestLog",P.new_feats()).duplicate(true)
	accumulator=0.
	sync_debt=0.
	steps=0
	hit_stop=0.
	slow_motion=0.
	paused=false
	auto_held=false
	dragging=false
	guide_hold=false
	tutorial_run=false
	reward_guide=false
	write_failed=false
	complete_wait=-1.
	finish_lag=0.
	end_sounded=false
	entry_delay=.1 if reduced else .54
	match_phase=""
	unsaved=true
	_clear_toast()
	# The run already exists. Prepare its immutable checkpoint while the
	# first HUD is built. flush() still waits for the verified transaction
	# before the first turn or the tutorial is allowed to proceed.
	if not store._memory_only and store._pending==-1 and store.queue_checkpoint(run.serialize(),feats):
		unsaved=false
	go("battle",{},true)
	if flush():guide.first_sortie()

func saving_due():
	if not run or write_failed:return
	if store._pending!=-1:return
	if store.queue_checkpoint(run.serialize(),feats):
		unsaved=false
		sync_debt=.92
	else:storage_blocked()

func flush():
	if not store.finish_checkpoint(true) or (run and unsaved and not store.save_run(run.serialize(),feats)):
		storage_blocked()
		return false
	write_failed=false
	unsaved=false
	sync_debt=.92
	return true

func storage_blocked():
	write_failed=true
	paused=true
	unsaved=true
	show_failure()

func command(result,request_hud=true):
	if not run:return false
	if not result or not result.get("ok",false):
		toast(result.get("reason","지금은 사용할 수 없어요.") if result else "지금은 사용할 수 없어요.",1.6)
		cue("deny")
		return false
	unsaved=true
	sync_debt=minf(sync_debt,.28)
	events()
	if request_hud and base.has_method("update_hud"):base.update_hud()
	return true

func events():
	if not run:return
	var batch=run.drain()
	if not batch:return
	P.observe(feats,run.s,batch)
	if base and base.has_method("event_batch"):base.event_batch(batch)

func beat(stop=0.,slow=0.):
	if reduced:return
	hit_stop=maxf(hit_stop,stop)
	slow_motion=maxf(slow_motion,slow)

func update_match(dt):
	if paused or stack or write_failed:return
	var s=run.s
	var auto=store.value.settings.auto and not auto_held
	if entry_delay>0.:
		entry_delay-=dt
		if entry_delay>0.:return
	if complete_wait>=0.:
		# A previous turn may still own the writer. Save the ending after
		# that job joins, keeping the last hit on screen in the meantime.
		# Zero is still terminal. No further tick or command may run.
		complete_wait=maxf(0.,complete_wait-dt)
		if unsaved:saving_due()
		if complete_wait==0. and not unsaved and not write_failed and store._pending==-1:
			settle()
		return
	if guide_hold:accumulator=0.
	elif hit_stop>0.:hit_stop=maxf(0.,hit_stop-dt)
	else:accumulator+=dt*speed*(.34 if slow_motion>0. else 1.)
	slow_motion=maxf(0.,slow_motion-dt)
	var loops=0
	while accumulator>=.05 and loops<5 and not guide_hold:
		if base.has_method("before_tick"):base.before_tick()
		run.tick(auto,dragging)
		accumulator-=.05
		loops+=1
		steps+=1
		unsaved=true
		if s.phase in ["defeat","victory"]:break
	events()
	sync_debt-=dt
	if s.phase!=match_phase:
		unsaved=true
		sync_debt=0.
		match_phase=s.phase
		if match_phase=="reward":run.auto_in=-.50
	if unsaved and sync_debt<=0.:saving_due()
	if write_failed:return
	if s.phase=="reward" and s.reward and (not auto or (tutorial_run and not reward_guide)):
		open("reward")
	elif s.phase in ["defeat","victory"]:
		# Only the presentation overlaps the verified checkpoint. Settlement
		# remains a separate transaction after the journal accepts this turn.
		if unsaved:saving_due()
		if write_failed:return
		finish_lag=base.core_hit.hold() if base.get("core_hit") else 0.
		complete_wait=.22 if reduced else OUTCOME+finish_lag
		if base.has_method("finale"):base.finale(s.phase=="victory")

func pause_match(value):
	if not run:return
	pace.gap()
	if value or write_failed:
		unsaved=true
		if not flush():return
	paused=value
	dragging=false
	if base.has_method("update_hud"):base.update_hud()

func leave_match():
	if not run:return
	unsaved=true
	if not flush():return
	pace.finish()
	run=null
	feats={}
	guide_hold=false
	paused=false
	go("home",{},true)
	toast("원정을 저장했어요. 홈에서 이어할 수 있어요.")

func settle(abandon=false):
	if paid_venue!=null or not run or not store.value.active:return
	events()
	var s=run.s
	var won=not abandon and s.phase=="victory"
	feats.won=won
	var args={"token":store.value.active.token,"won":won,"round":run.cleared_rounds(),"damage":s.stats.damage,
		"merges":mini(999,s.stats.merges),"seconds":s.time,"perfect":won and s.mode=="main" and s.stats.leaks==0,"feats":feats}
	var started=store.value.active.started
	var result=act("settle",args,false)
	if not result.ok:
		complete_wait=.15
		storage_blocked()
		return
	last_result=P.plus(result,{"won":won,"abandoned":abandon,"stage":s.chapter+1,"round":args.round,"mode":s.mode,
		"side":s.get("side"),"tier":s.tier,"location":run.chapter_for(s).name,"core":s.health,"leaks":s.stats.leaks,"damage":s.stats.damage,"kills":s.stats.kills,"seconds":s.time,
		"byHero":s.stats.byHero.duplicate(),"deck":s.deck.duplicate(),"at":store.value.results.front().at,"started":started})
	paid_venue=run.chapter_for(s)
	pace.finish()
	# A deliberate surrender can be initiated from a modal and does not
	# have a terminal field. Do not leave that dialog live after payment.
	if abandon or complete_wait<0.:show_receipt()

func show_receipt():
	var venue=paid_venue
	paid_venue=null
	run=null
	feats={}
	guide_hold=false
	paused=false
	guide.result(last_result)
	go("adventure",{"mode":last_result.mode,"returning":true},false,false)
	open("result",{"result":last_result,"venue":venue})


func vibrate(ms):
	if OS.has_feature("mobile") and not reduced and prefs.get_value("interface","haptic",true):
		Input.vibrate_handheld(ms)

func show_failure():
	if run:
		if base and base.has_method("cancel_pointer"):
			base.cancel_pointer()
			base.cancel_preview()
		write_failed=true
		paused=true
		unsaved=true
	if top() and top().page_id!="recovery":open("recovery")
	elif top():refresh()

func wall_time():
	return clock_override if clock_override>=0 else P.xp_millis()

func current_backup():
	if not run or not store.value.active:return store.backup_text()
	var copy=store.value.duplicate(true)
	copy.active.run=run.serialize()
	copy.active.requestLog=feats.duplicate(true)
	return P.encode(copy)

func _restore_picker_draw(token):
	if token==_picker_generation and _picker_owns_draw:
		_picker_owns_draw=false
		RenderingServer.render_loop_enabled=true

func _copy_notice(value,ok):
	if top() is Options and top().show_copy_status(value,ok):return
	toast(value,3.)

func pick_copy(exporting):
	if blocked:return
	var target=store.backup_folder()
	if OS.has_feature("mobile") or not DirAccess.dir_exists_absolute(target):target=""
	var mode=DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if exporting else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var name_=P.new_filename(now()) if exporting else ""
	var filters=PackedStringArray(["*.json;별빛 정원 백업;application/json"])
	blocked=true
	_picker_generation+=1
	# Android transfers the Surface to DocumentsUI. Do not submit a Vulkan
	# present during that handover. Engine logic and the result callback keep
	# running. The timer is a fallback for split-screen providers.
	if OS.has_feature("android") and RenderingServer.render_loop_enabled:
		_picker_owns_draw=true
		RenderingServer.render_loop_enabled=false
		get_tree().create_timer(4.0).timeout.connect(_restore_picker_draw.bind(_picker_generation))
	var err=DisplayServer.file_dialog_show("파일로 내보내기" if exporting else "백업 불러오기",target,name_,false,mode,filters,file_chosen.bind(exporting))
	if err!=OK:
		_restore_picker_draw(_picker_generation)
		blocked=false
		_copy_notice("파일 선택창을 열 수 없어요. 기기 내 백업을 이용해 주세요.",false)

func file_chosen(ok,paths,_filter,exporting):
	_restore_picker_draw(_picker_generation)
	blocked=false
	if not ok or paths.is_empty():return
	var file=paths[0]
	if exporting:
		var r=store.write_copy(now(),current_backup(),file)
		if r.ok:cue("confirm")
		_copy_notice("선택한 위치에 백업 파일을 저장했어요." if r.ok else r.message,r.ok)
	else:review_copy(file,"선택한 파일")

func review_copy(file,label):
	var source=P.read_text(file)
	if not source is String:
		toast("백업을 읽지 못했어요. 8 MB 이하의 JSON 파일을 선택해 주세요.")
		return
	review_text(source,label)

func review_text(source,label):
	if run or store.conflict:return show_failure()
	var notes={}
	var account=P.parse_profile(source,notes,wall_time())
	if not account:
		toast("올바른 백업이 아니에요. 현재 기록은 그대로 유지됩니다.",3.)
		cue("deny")
		return
	open("restore",{"text":source,"label":label,"account":account,"restarted":notes.get("runDropped",false)})

func retry_write():
	if flush():
		close()
		pause_match(false)

func reload_profile():
	if not store.load_current(wall_time()):
		pace.clear()
		run=null
		feats={}
		write_failed=false
		go("home",{},true)
		show_failure()
		return
	restart_profile("저장된 최신 기록을 불러왔어요.")

func restart_profile(line):
	pace.clear()
	run=null
	feats={}
	last_result={}
	paid_venue=null
	session={}
	paused=false
	write_failed=false
	unsaved=false
	guide_hold=false
	tutorial_run=false
	nav_state={}
	_apply()
	guide.reset()
	go("home",{},true)
	cue("confirm")
	toast(line)

func quit_anyway():
	if not write_failed and not store.conflict:return shutdown()
	if not shutting_down:finish_exit()

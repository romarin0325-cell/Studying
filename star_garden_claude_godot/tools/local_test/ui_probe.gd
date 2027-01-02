extends SceneTree
## External QA driver only. Instantiate the shipped main scene and send screen events.
const Scene=preload("res://scenes/Garden.tscn")
const P=preload("res://profile/journal.gd")
var app
var out=""
var failures=0
var checks=0
var touch=false

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or args[0].begins_with("user://"):
		quit(2)
		return
	out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	touch=args[1]=="portrait"
	root.unfocusable=true
	root.position=Vector2i(-5600,-4400)
	root.size=Vector2i(390,844) if touch else Vector2i(1280,800)
	go.call_deferred()

func ok(condition,label):
	checks+=1
	if not condition:failures+=1
	print("PASS " if condition else "FAIL ",label)
	return condition

func wait_frames(n):
	for i in n:await process_frame

func shot(label):
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var path=out.path_join(label)
	if img.get_format()>=Image.FORMAT_RF:
		img.convert(Image.FORMAT_RGBAH)
		var f=FileAccess.open(path+".half",FileAccess.WRITE)
		f.store_32(img.get_width())
		f.store_32(img.get_height())
		f.store_buffer(img.get_data())
		f.close()
	else:img.save_png(path+".png")
	print("SHOT ",label," page=",app.top().page_id," size=",img.get_size())

func pointer(pos,down):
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

func tap(key,delay=25):
	var control=app.by_key(key)
	if not ok(is_instance_valid(control),"action "+key+" on "+app.top().page_id):
		await shot("missing_"+key)
		return false
	var page=app.top()
	if "scroll_host" in page and page.scroll_host and page.scroll_host.is_ancestor_of(control):
		page.scroll_host.ensure_control_visible(control)
		await wait_frames(3)
	var pos=control.get_global_rect().get_center()
	print("HIT ",key," xy=",root.get_final_transform()*pos)
	if not touch:
		var motion=InputEventMouseMotion.new()
		motion.position=root.get_final_transform()*pos
		motion.global_position=motion.position
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await wait_frames(2)
	pointer(pos,true)
	await wait_frames(3)
	pointer(pos,false)
	await wait_frames(delay)
	return true

func hotkey():
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.pressed=down
		ev.keycode=KEY_F8
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await wait_frames(2)
	await wait_frames(26)

func go():
	seed(20270102)
	app=Scene.instantiate()
	app.clock_override=1797894000000
	app.bright=true
	root.add_child(app)
	await wait_frames(110)
	ok(app.store._memory_only,"no user save")
	ok(P.TESTER==ResourceLoader.exists("res://ui/test_tools.gd"),"edition resource boundary")
	ok(P.TESTER==app.SHEETS.has("laboratory"),"edition menu boundary")
	await shot("title")
	await tap("start",135)
	print("HOME ",app.top().page_id," activeGuide=",app.guide.active)
	await shot("home")
	if P.TESTER:
		await exercise()
		ok(app.top().page_id=="battle" and checks>=56,"tester exercise reached its final assertion")
	else:
		ok(not app.by_key("lab_tools") and not app.store.transact("lab",{"op":"wallet"}).ok,"no public wallet command")
		await hotkey()
		ok(app.top().page_id!="laboratory" and app.store.value.cleared==0,"public F8 inert")
	print("UI edition=",P.Edition.ID," checks=",checks," failures=",failures)
	await wait_frames(80)
	await app.finish_exit()
	quit(1 if failures else 0)

func exercise():
	var j=app.store
	if not ok(app.top().page_id=="home","no modal after title"):return
	if not await tap("wallet_dreams"):return
	ok(j.value.dreams==109999 and j.value.dust==109999,"wallet tap +10000 once")
	await tap("settings")
	if not await tap("lab_tools"):return
	await shot("editor")
	if not await tap("stage_18"):return
	await tap("dreams_10000")
	await tap("dust_1000")
	await tap("lab_apply")
	await shot("confirm")
	await tap("accept",55)
	print("APPLIED ",j.value.cleared," ",j.value.dreams," ",j.value.dust," top=",app.top().page_id)
	if not ok(j.value.cleared==18 and j.value.dust==1000 and j.value.dreams==10000,"lower progress and both balances"):return
	if app.top().page_id=="arrival":await tap("confirm")
	if not await tap("lab_tools"):return
	await tap("labtab_team")
	await shot("growth")
	await tap("test_elite")
	ok(j.value.heroes.guardian.enhance==15,"+15")
	await tap("labtab_cycle")
	await shot("content")
	await tap("test_event")
	ok(j.value.eventFlip,"event")
	await tap("test_arrival")
	ok(app.top().page_id=="arrival","preview stage 18")
	await tap("confirm")
	await tap("test_late")
	ok(app.top().page_id=="late","preview late notice")
	await tap("close")
	await tap("labtab_reset")
	await shot("account")
	await tap("test_trial")
	await tap("accept",60)
	ok(j.value.trial and j.value.cleared==0,"temporary fresh play")
	await shot("trial")
	if touch:
		# 390 x 844 portrait. Touch the coaching overlay's skip button.
		var pos=root.get_final_transform().affine_inverse()*Vector2(322,554)
		pointer(pos,true)
		await wait_frames(3)
		pointer(pos,false)
		await wait_frames(40)
		if not await tap("lab_tools"):return
	else:await hotkey()
	if not ok(app.top().page_id=="laboratory","touch return via home" if touch else "F8 opens account over tutorial"):return
	await tap("test_return")
	await tap("accept",65)
	if not ok(not j.value.trial and j.value.cleared==18 and j.value.dreams==10000 and j.value.heroes.guardian.enhance==15,"return to prior account"):return
	if app.top().page_id=="arrival":await tap("confirm")
	await tap("lab_tools")
	await tap("labtab_stage")
	if not await tap("test_team"):return
	await tap("accept",135)
	await shot("stages")
	await tap("lab_stage_12")
	await shot("prepare")
	if not await tap("begin",175):return
	if not ok(app.run!=null and j.value.active.stage==12,"enter main stage 12"):return
	await tap("pause")
	await tap("settings")
	if not await tap("lab_tools"):return
	var b=app.run
	var before=b.s.gold
	var count=b.s.board.count(null)
	await tap("lab_gold")
	await tap("lab_mana")
	await tap("rank_3")
	await tap("lab_place_red_dragon",135)
	await shot("battle-tools")
	ok(app.paused and b.s.gold==before+1000 and b.s.gauge==b.s.gaugeMax,"paused grant")
	ok(b.s.board.count(null)==count-1 and b.s.board.any(func(u):return u and u.hero=="red_dragon" and u.rank==3),"one selected 3-star unit")
	var restored=P.resume_battle(P.parse_profile(j.backup_text()))
	ok(restored and P.decode(restored.serialize())==P.decode(b.serialize()),"checkpoint round trip")
	await tap("lab_back")
	await tap("resume")
	await shot("battle")
	ok(not app.paused and app.top().page_id=="battle","return to play")

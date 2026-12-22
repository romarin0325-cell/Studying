extends RefCounted
var app
var ui
var ar
var tree
var out=[]
var checks=0
var failed=0
var folder
var events=0
var tag=""
var snapshots=[]
var leave=false

func setup(host):
	app=host;ui=app.ui;ar=app.archive;tree=app.get_tree()
	ar.adopt(ar.normalize({}))
	ui.p=ar.p
	ar.override_day="2026-12-22"
	app.hero=0;app.weapon=0;app.random_pick=false;app.stage_id=0
	app.set_sky()
	folder=ProjectSettings.globalize_path("res://../work/").simplify_path()+"/"
	tag=str(roundi(app.size.x))+"x"+str(roundi(app.size.y))
	DirAccess.make_dir_recursive_absolute(folder+"review-"+tag)
	seed(41822)

func expect(ok,reason):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",reason," at ",ui.page," visible ",ui.areas.map(func(a):return a[0]))
		out.append({"error":reason,"page":ui.page})
	return ok

func flush(n=2):
	for i in n:await RenderingServer.frame_post_draw

func shot(id):
	if not app.args.has("capture"):return
	ui.ring_at=-3.
	ui.msg_until=-1
	ui.enter=app.age-1.
	ui.changed=app.age-1.
	await flush()
	var path=folder+"review-"+tag+"/"+id+".png"
	var img=app.get_viewport().get_texture().get_image()
	img.save_png(path)
	snapshots.append(id)
	print("SCREEN ",id)

func mark(code):
	for a in ui.areas:
		if a[0]==code:return a[1].get_center()
	return null

func pixel(pt):
	return ui.safe.position+pt*ui.zoom

func send(e):
	events+=1
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func finger(id,position,down):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pixel(position)
	e.pressed=down
	send(e)

func drag(id,position):
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=pixel(position)
	send(e)

func keypress(code,down):
	var e=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	send(e)

func mouse(pt,down,button=1):
	var e=InputEventMouseButton.new()
	e.pressed=down
	e.button_index=button
	e.position=pixel(pt)
	e.global_position=e.position
	send(e)

func click(code,next="",touch=false):
	if app.args.has("film_play"):
		await flush(76 if ui.page in ["question","answer","reward","offer"] else 28)
	var pt=mark(code)
	if pt==null:
		for attempt in [0.,.43,.74,1.]:
			ui.scroll=ui.maxscroll*attempt
			await flush()
			pt=mark(code)
			if pt!=null:break
	if not expect(pt!=null,"target "+code):return false
	if not expect(ui.hit(pt)==code,"hit "+code+" vs "+ui.hit(pt)):return false
	var before=ui.page
	if touch:
		finger(2,pt,true)
		finger(2,pt,false)
	else:
		mouse(pt,true)
		mouse(pt,false)
	await flush()
	out.append({"click":code,"from":before,"to":ui.page,"input":"touch" if touch else "mouse"})
	if next!="":return expect(ui.page==next,code+" -> "+next)
	return true

func press(code):
	keypress(code,true)
	keypress(code,false)
	await flush()

func pick(correct=true):
	var i=ui.q.options.find(ui.q.answer)
	if not correct:i=(i+1)%ui.q.options.size()
	await click("answer/"+str(i),"answer",true)
	expect(ui.answer.correct==correct,"grading")

func write(name,data):
	var f=FileAccess.open(folder+"../proof/"+name+"-"+tag+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  "))
	f.close()

func finish(name):
	print(name," DONE ",checks," FAIL ",failed," EVENTS ",events)
	write(name,{"size":tag,"checks":checks,"failures":failed,"events":events,"steps":out,"captures":snapshots})
	app.release_game()
	app.quit_after_silence(0 if not failed else 1)

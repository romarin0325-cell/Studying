extends RefCounted
## Single pilot controller. Events, not raw OS polling, keep digital releases
## and the loss of the active device deterministic across focus changes.
const PAD={JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN,JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT}
const LANDING={"home":"go","pause":"resume","offer":"accept","answer":"continue","help":"help_ok","result":"home","confirm":"back","random":"random_go","run_items":"back","reward":"heal_life","routes":"home","ability":"back","lecture":"back","entry":"back","shop":"wardrobe","relics":"home","settings":"toggle/sound","library":"practice","wardrobe":"shop","achievements":"home","record":"back","tutor_settings":"back"}
var device=-1
var stick=Vector2.ZERO
var held={}
var active=false
var latch=false
var held_dir=Vector2.ZERO
var wait=0.
var trigger=false
const DEAD=.18

func clear():
	stick=Vector2.ZERO
	held.clear()
	held_dir=Vector2.ZERO
	wait=0.
	trigger=false

func page(ui):
	latch=latch or stick.length()>.35
	clear()
	if active:ui.focus=LANDING.get(ui.page,"")

func lost(id,connected,app):
	if not connected and id==device:
		var controlling=active
		clear()
		device=-1
		active=false
		latch=false
		if controlling and app.running and not app.paused:
			app.pause_play()
			app.toast("패드 연결이 끊겨 일시정지했어요.")

func leave():
	active=false
	latch=false
	clear()

func button_dir():
	var vector=Vector2.ZERO
	for button in PAD:
		if held.has(button):vector+=PAD[button]
	return vector.normalized()

func movement():
	if not active:return Vector2.ZERO
	var digital=button_dir()
	if digital!=Vector2.ZERO:return digital
	var size=stick.length()
	if latch or size<=DEAD:return Vector2.ZERO
	var power=clampf((size-DEAD)/(1.-DEAD),0.,1.)
	# A smooth start allows small tap corrections near the edge of a pattern.
	return stick.normalized()*power*(.68+.32*power)

func precise():
	return active and (held.has(JOY_BUTTON_LEFT_SHOULDER) or held.has(JOY_BUTTON_RIGHT_SHOULDER) or trigger)

func activate(app,id):
	if device!=id:
		clear()
		latch=false
	device=id
	if not active:
		active=true
		if not app.ui.focus:app.ui.focus=LANDING.get(app.ui.page,"")
	app.last_mouse=Vector2(-2048,-2048)
	app.slide=0.

func handle(app,event):
	var ui=app.ui
	var live=ui.page=="flight" and not app.paused
	if event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_TRIGGER_LEFT:
			if event.axis_value>.52:activate(app,event.device)
			if event.device==device:trigger=event.axis_value>.42
			return
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:return
		if not active or event.device!=device:
			if absf(event.axis_value)<(.2 if live else .52):return
			activate(app,event.device)
		if event.axis==JOY_AXIS_LEFT_X:stick.x=event.axis_value
		else:stick.y=event.axis_value
		if stick.length()<.31:latch=false
		if not live and not app.overlay:check_menu(app)
		return
	var code=event.button_index
	if not event.pressed:
		if event.device==device:
			held.erase(code)
			if code in PAD and not live and not app.overlay:check_menu(app)
		return
	if code not in PAD and code not in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_START,JOY_BUTTON_BACK,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:return
	activate(app,event.device)
	if held.has(code):return
	held[code]=true
	if app.overlay:
		if code in [JOY_BUTTON_B,JOY_BUTTON_BACK]:app.close_entry()
		elif code==JOY_BUTTON_A:app.overlay.submit()
		elif app.overlay.entry is TextEdit:
			var dir=-1 if code in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_LEFT_SHOULDER] else 1 if code in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_RIGHT_SHOULDER] else 0
			app.overlay.entry.scroll_vertical+=dir*(3 if code in PAD else 12)
		return
	if live:
		match code:
			JOY_BUTTON_A,JOY_BUTTON_X:app.trigger_bomb()
			JOY_BUTTON_START,JOY_BUTTON_BACK:app.pause_play()
			JOY_BUTTON_Y:
				if not app.rehearsing:app.action("run_items")
		return
	if code in PAD:check_menu(app)
	elif code in [JOY_BUTTON_B,JOY_BUTTON_BACK]:app.back()
	elif code==JOY_BUTTON_START:
		if ui.page=="pause":app.resume_game()
		elif ui.page=="home":app.action("go")
	elif code==JOY_BUTTON_A:
		var idx=index(ui,ui.focus)
		if idx>=0:app.action(ui.focus)
		else:land(ui)
	elif code in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var dir=1 if code==JOY_BUTTON_RIGHT_SHOULDER else -1
		if ui.page=="home":
			var list=app.archive.HEROES+[-1]
			var curr=list.find(-1 if app.random_pick else app.hero)
			ui.focus="hero/"+str(list[posmod(curr+dir,list.size())])
			app.action(ui.focus)
		elif ui.maxscroll>0:
			scroll_page(ui,dir)
		else:tab(ui,dir)

func check_menu(app):
	var dir=button_dir()
	if dir==Vector2.ZERO and not latch and stick.length()>(.42 if held_dir!=Vector2.ZERO else .6):
		dir=stick
	if dir!=Vector2.ZERO:
		dir=Vector2(signf(dir.x),0.) if absf(dir.x)>absf(dir.y) else Vector2(0.,signf(dir.y))
	if dir==held_dir:return
	held_dir=dir
	if dir!=Vector2.ZERO:
		navigate(app.ui,dir)
		wait=.34

func repeat(app,dt):
	if not active or app.overlay or app.ui.page=="flight" or held_dir==Vector2.ZERO:return
	wait-=dt
	if wait<=0.:
		navigate(app.ui,held_dir)
		wait=.115

func index(ui,code):
	for j in range(ui.areas.size()-1,-1,-1):
		if ui.areas[j][0]==code:return j
	return -1

func land(ui):
	if not ui.areas:
		ui.focus=""
		return
	var want=LANDING.get(ui.page,"")
	if index(ui,want)>=0:ui.focus=want
	else:ui.focus=ui.areas[0][0]
	reveal(ui,index(ui,ui.focus))

func tab(ui,dir):
	var keys=[]
	for a in ui.areas:
		if not keys.has(a[0]):keys.append(a[0])
	if not keys:return
	var i=keys.find(ui.focus)
	ui.focus=keys[posmod(i+dir,keys.size()) if i>=0 else (0 if dir>0 else keys.size()-1)]
	reveal(ui,index(ui,ui.focus))

func reveal(ui,i):
	if i<0 or not ui.areas[i][2] or ui.maxscroll<=0:return
	reveal_rect(ui,ui.areas[i][3])

func reveal_rect(ui,r):
	var top=ui.clip_y0+7
	var bottom=ui.clip_y1-7
	var delta=minf(r.position.y-top,0.) if r.position.y<top else maxf(r.end.y-bottom,0.)
	ui.scroll=clampf(ui.scroll+delta,0.,ui.maxscroll)

func scroll_page(ui,dir):
	ui.scroll=clampf(ui.scroll+dir*maxf(72.,(ui.clip_y1-ui.clip_y0)*.72),0.,ui.maxscroll)
	ui.focus=""

# Include destinations outside the scroll mask before the fixed footer.
func route_step(ui,dir):
	var mode="mode/"+str(ui.ar.MODES.find(ui.ar.prefs.mode))
	var order=["back",mode]+ui.route_rows.keys()+["home"]
	if not ui.focus:
		ui.focus="route/"+str(ui.app.stage_id)
		if not ui.route_rows.has(ui.focus):ui.focus=order[2]
	elif ui.focus.begins_with("mode/") and dir.x:
		var n=int(ui.focus.get_slice("/",1))+int(dir.x)
		ui.focus="mode/"+str(clampi(n,0,ui.ar.MODES.size()-1))
	elif dir.y:
		var i=1 if ui.focus.begins_with("mode/") else order.find(ui.focus)
		ui.focus=order[clampi(i+int(dir.y),0,order.size()-1)]
	if ui.focus.begins_with("mode/"):ui.scroll=0.
	elif ui.route_rows.has(ui.focus):reveal_rect(ui,ui.route_rows[ui.focus])

func navigate(ui,dir):
	if ui.page=="routes" and ui.route_rows:
		route_step(ui,dir)
		return
	var cursor=index(ui,ui.focus)
	if cursor<0:land(ui);return
	var row=ui.areas[cursor]
	var from=row[1].get_center()
	var best=-1
	var best_cost=INF
	for i in ui.areas.size():
		var candidate=ui.areas[i]
		if candidate[0]==ui.focus or index(ui,candidate[0])!=i:continue
		var to=candidate[1].get_center()
		var delta=to-from
		var along=delta.dot(dir)
		if along<5.:continue
		var across=absf(delta.dot(dir.orthogonal()))
		var overlap=0.
		if dir.y!=0.:overlap=minf(row[1].end.x,candidate[1].end.x)-maxf(row[1].position.x,candidate[1].position.x)
		else:overlap=minf(row[1].end.y,candidate[1].end.y)-maxf(row[1].position.y,candidate[1].position.y)
		var cost=along+across*(.39 if overlap>4. else 2.5)
		if overlap<=0.:cost+=maxf(0.,across-along)*1.7
		if cost<best_cost:best=i;best_cost=cost
	if best<0:
		if dir.y!=0. and ui.maxscroll>0:
			var prev=ui.scroll
			ui.scroll=clampf(prev+dir.y*maxf(90.,(ui.clip_y1-ui.clip_y0)*.5),0,ui.maxscroll)
			if prev!=ui.scroll:ui.focus=""
		return
	ui.focus=ui.areas[best][0]
	reveal(ui,best)

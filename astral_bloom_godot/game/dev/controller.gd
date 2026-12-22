extends "res://dev/controls.gd"
const FAKE=6
func button(code,down):
	var e=InputEventJoypadButton.new()
	e.device=FAKE
	e.button_index=code
	e.pressed=down
	e.pressure=1. if down else 0.
	send(e)

func tap(code):
	button(code,true)
	button(code,false)
	await flush(2)
	
func axis(which,value):
	var e=InputEventJoypadMotion.new()
	e.device=FAKE
	e.axis=which
	e.axis_value=value
	send(e)

func simulate(ticks):
	for i in ticks:await tree.physics_frame

func chart():
	var pad=app.pad
	var saved=ui.focus
	var sources=["go"]
	var i=0
	var seen=[]
	while i<sources.size():
		var code=sources[i]
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			ui.focus=code
			pad.navigate(ui,dir)
			if ui.focus not in sources:sources.append(ui.focus)
		i+=1
	for a in ui.areas:
		if a[0] not in seen:seen.append(a[0])
	for id in seen:expect(id in sources,"Pad can reach "+id+" from launch")
	out.append({"home_actions":seen,"reachable":sources})
	ui.focus=saved

func run(host):
	setup(host)
	ar.raw.tutorial=true
	ar.directory=""
	var pad=app.pad
	await flush(16)
	chart()
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	expect(app.hero==1 and pad.active,"RB chose guardian")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	expect(app.hero==0 and ui.focus=="hero/0","LB chose guardian")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	expect(ui.focus=="hero/1","right in gallery")
	await tap(JOY_BUTTON_A)
	expect(app.hero==1,"confirm in gallery")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	expect(app.hero==0,"return to Rumi")
	await tap(JOY_BUTTON_START)
	expect(ui.page=="flight","start")
	if not app.game:finish("controller");return
	var g=app.game
	await wait_wave(g)
	var origin=g.player.x
	axis(JOY_AXIS_LEFT_X,.16)
	await simulate(8)
	expect(abs(g.player.x-origin)<.2,"dead zone")
	axis(JOY_AXIS_LEFT_X,.5)
	await simulate(10)
	axis(JOY_AXIS_LEFT_X,0.)
	var half=g.player.x-origin
	var x=g.player.x
	axis(JOY_AXIS_LEFT_X,-1.)
	await simulate(10)
	axis(JOY_AXIS_LEFT_X,0.)
	var full=x-g.player.x
	expect(full>40 and half>6 and half<full*.52,"variable analog response, half=%.2f full=%.2f"%[half,full])
	x=g.player.x
	button(JOY_BUTTON_LEFT_SHOULDER,true)
	button(JOY_BUTTON_DPAD_RIGHT,true)
	await simulate(10)
	var slow=g.player.x-x
	await shot("controller-precision")
	button(JOY_BUTTON_DPAD_RIGHT,false)
	button(JOY_BUTTON_LEFT_SHOULDER,false)
	expect(slow>10 and slow<full*.6,"held precision shoulder")
	axis(JOY_AXIS_TRIGGER_LEFT,.8)
	expect(app.precise(),"trigger precision")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	expect(not app.precise(),"trigger release")
	button(JOY_BUTTON_DPAD_UP,true)
	button(JOY_BUTTON_DPAD_RIGHT,true)
	expect(abs(pad.movement().length()-1.)<.001,"diagonal speed cap")
	var b=g.bombs
	await tap(JOY_BUTTON_X)
	await tap(JOY_BUTTON_A)
	expect(g.bombs==b-1 and g.bombTime>0,"cast during movement, repeat blocked")
	await tap(JOY_BUTTON_START)
	expect(ui.page=="pause" and app.paused,"controller pause")
	button(JOY_BUTTON_DPAD_UP,false)
	button(JOY_BUTTON_DPAD_RIGHT,false)
	expect(pad.movement()==Vector2.ZERO,"transition clears held input")
	var game_time=g.realTime
	await simulate(10)
	expect(g.realTime==game_time,"no ticks in menu")
	await shot("controller-paused")
	await tap(JOY_BUTTON_A)
	expect(ui.page=="flight" and not app.paused,"default focus resume")
	await tap(JOY_BUTTON_Y)
	expect(ui.page=="run_items" and app.paused,"current relics")
	await tap(JOY_BUTTON_B)
	expect(ui.page=="flight" and not app.paused,"back to arena")
	axis(JOY_AXIS_LEFT_X,.91)
	Input.joy_connection_changed.emit(FAKE,false)
	await flush()
	expect(ui.page=="pause" and not pad.active and pad.movement()==Vector2.ZERO,"disconnect stops movement and pauses")
	await tap(JOY_BUTTON_B)
	expect(ui.page=="flight","reconnect B")
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_DPAD_UP)
	expect(ui.focus=="leave","move above resume")
	await tap(JOY_BUTTON_A)
	expect(ui.page=="confirm" and ui.focus=="back","leave dialog defaults to cancel")
	await tap(JOY_BUTTON_B)
	expect(ui.page=="pause","cancel")
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_A)
	expect(ui.page=="home","confirmed leave")
	if ui.page!="home":app.go_home();await flush()
	await tap(JOY_BUTTON_DPAD_LEFT)
	expect(ui.focus=="routes","move left to routes")
	await tap(JOY_BUTTON_A)
	expect(ui.page=="routes","open routes")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	expect(ui.scroll>0,"RB advances list")
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_DPAD_UP)
	await shot("controller-routes")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	expect(ui.scroll<=.01,"LB returns list")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_DPAD_UP)
	var before=ui.focus
	axis(JOY_AXIS_LEFT_X,-.86)
	await flush(2)
	axis(JOY_AXIS_LEFT_X,0.)
	expect(before!=ui.focus,"stick browsing "+before+" to "+ui.focus)
	await press(KEY_TAB)
	expect(not pad.active and ui.focus!="","switch to keyboard")
	await click("settings","settings",true)
	expect(not pad.active and ui.focus=="","touch takeover")
	await tap(JOY_BUTTON_B)
	expect(ui.page=="home","back from settings")
	out.append({"source":"Godot Input.parse_input_event, synthetic device 6 and simulated disconnection signal","units_10_steps":[full,half,slow]})
	finish("controller")

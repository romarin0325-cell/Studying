extends "res://dev/harness.gd"
func run(host):
	setup(host)
	ar.raw.tutorial=true
	await flush()
	await click("relics","relics",true)
	var at=Vector2(ui.W*.5,ui.H*.73)
	finger(0,at,true)
	drag(0,at-Vector2(0,320))
	finger(0,at-Vector2(0,320),false)
	await flush()
	expect(ui.scroll>299,"scroll with drag")
	var last=ui.scroll
	mouse(at,true,MOUSE_BUTTON_WHEEL_UP)
	await flush()
	expect(ui.scroll<last,"scroll with wheel")
	await press(KEY_ESCAPE)
	expect(ui.page=="home","ESC returns home")
	at=Vector2(ui.W*.32,ui.H*.29)
	finger(1,at,true)
	drag(1,at-Vector2(122,0))
	finger(1,at-Vector2(122,0),false)
	await flush()
	expect(app.hero==1,"swipe to available hero")
	await click("hero/0","home",true)
	await click("go","flight",true)
	var g=app.game
	var opening=g.bombs
	await press(KEY_SPACE)
	expect(g.phase=="intro" and g.bombs==opening and not g.hitPlayer(),"intro safety and bomb gate")
	await wait_wave(g)
	var orig=Vector2(g.player.x,g.player.y)
	at=ui.field.get_center()
	var moving=at+Vector2(64,38)
	finger(0,at,true)
	drag(0,moving)
	await flush(3)
	var dx=64*450./ui.field.size.x
	expect(app.point==0 and absf(g.player.targetX-orig.x-dx)<.2,"touch keeps relative position")
	expect(g.player.x>orig.x,"ship followed touch")
	var pos=mark("bomb")
	var B=g.bombs
	finger(3,pos,true)
	finger(3,pos,false)
	drag(0,at+Vector2(-70,-71))
	await flush(3)
	expect(app.point==0 and g.player.targetX<orig.x and g.bombs==B-1,"two-finger movement plus bomb")
	await shot("touch_bloom")
	finger(0,at+Vector2(-70,-71),false)
	await click("pause","pause",true)
	var t=g.realTime
	await flush(5)
	expect(t==g.realTime,"paused simulation")
	await press(KEY_ESCAPE)
	expect(ui.page=="flight" and not app.paused,"ESC resumes")
	await click("sound","flight")
	expect(not ar.prefs.sound and app.sound.muted,"mute")
	await click("sound","flight")
	expect(ar.prefs.sound and not app.sound.muted,"unmute")
	await click("pause","pause")
	await click("restart","confirm")
	await click("replay","flight")
	g=app.game
	await wait_wave(g)
	var x=g.player.x
	keypress(KEY_RIGHT,true)
	for i in 11:await tree.physics_frame
	keypress(KEY_RIGHT,false)
	var fast=g.player.x-x
	expect(fast>45 and fast<95,"right movement "+str(fast))
	x=g.player.x
	keypress(KEY_A,true)
	keypress(KEY_SHIFT,true)
	for i in 11:await tree.physics_frame
	keypress(KEY_A,false)
	keypress(KEY_SHIFT,false)
	var slow=x-g.player.x
	expect(slow<fast*.66 and slow>10,"shift movement "+str(slow))
	B=g.bombs
	await press(KEY_SPACE)
	await press(KEY_SPACE)
	expect(g.bombs==B-1,"one bomb during animation")
	await press(KEY_P)
	expect(ui.page=="pause","P pauses")
	await press(KEY_ESCAPE)
	await flush(12)
	mouse(at,true)
	var motion=InputEventMouseMotion.new()
	motion.position=pixel(at+Vector2(-67,32))
	send(motion)
	mouse(at+Vector2(-67,32),false)
	expect(app.point==-9 and g.player.targetX<x-60,"mouse drag")
	await press(KEY_ESCAPE)
	await click("leave","confirm")
	await click("home","home")
	await click("routes","routes")
	await click("mode/0")
	await click("home","home")
	await click("go","flight")
	g=app.game
	await wait_wave(g)
	g.player.invincible=0
	g.player.lives=1
	g.hitPlayer()
	app.dispatch_events()
	await flush()
	expect(ui.task=="revive" and ui.page=="offer","zero lives")
	await shot("revive")
	await click("accept","question")
	await pick()
	await click("continue","flight")
	expect(g.player.lives==2 and g.reviveRemaining==0 and not g.finished,"revived")
	g.player.lives=1
	g.player.invincible=0
	g.hitPlayer()
	app.dispatch_events()
	await flush()
	await shot("defeat")
	expect(ui.page=="result" and not ui.result.won,"no more revives")
	await click("home","home")
	out.append({"move_fast_units":fast,"move_precision_units":slow,"multi_touch_test":true})
	finish("controls")

func wait_wave(g):
	while g.phase=="intro":await tree.physics_frame
	expect(g.phase=="wave","wait until control enabled")

extends "res://dev/harness.gd"
const DT=1./60.
var view
func begin(h,items=[]):
	app.hero=h
	app.weapon=0
	app.seed_no=40
	ar.p.owned=items.duplicate()
	ar.p.equipped=items.duplicate()
	app.begin_run()
	ui.cues.clear()
	ui.banner={}
	var g=app.game
	g.phase="wave"
	return g

func scene(id):
	view.paint(DT)
	await flush()
	await shot("signal-"+id)

func step(g,n):
	for i in n:
		g.update(DT)
		if i%3==0:view.paint(.05)
	view.paint(0.)
	
func check_haptics():
	var s=app.sound
	var patterns={"hurt":[[0,70],[110,110]],"bomb":[[0,35]],"spellBreak":[[0,20],[50,20]],"bossDefeated":[[0,60],[110,60],[220,140]],"sentinelDefeated":[[0,40],[70,60]],"elite":[[0,18]]}
	ar.prefs.vibration=true
	for kind in patterns:
		s.pulse_pattern(kind,1000)
		var observed=[]
		for i in 400:
			var v=s.advance_haptics(1000+i,false)
			if v>0:observed.append([i,v])
		expect(observed==patterns[kind],"haptic schedule "+kind)
		out.append({"cue":kind,"ms":observed})
	expect(s.haptic_for({"type":"kill","miniboss":true})=="elite","miniboss haptic")
	expect(s.haptic_for({"type":"kill","elite":true})=="elite","elite haptic")
	expect(s.haptic_for({"type":"kill"})=="","regular kill no haptic")
	ar.prefs.vibration=false
	s.pulse_pattern("bomb",0)
	expect(s.advance_haptics(0,false)==0 and s.touches.is_empty(),"haptic toggle cancels")
	
func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.sound=false
	app.sound.sync(ar.prefs)
	check_haptics()
	view=app.stage
	await flush(14)
	var g=begin(0)
	for v in [Vector2(71,319),Vector2(173,209),Vector2(278,379),Vector2(360,305)]:g.plantStar(g,v.x,v.y)
	expect(g.passive.stars.size()==4,"pre constellation")
	await scene("stars")
	g.plantStar(g,124,528)
	expect(g.passive.stars.is_empty() and g.effects.any(func(e):return e.type=="starline"),"fifth triggers starline")
	await scene("starline")
	g=begin(2)
	g.spawnFormation(g,{"kind":"divers"})
	for e in g.enemies:e.hp=8000;e.maxHp=8000
	step(g,99)
	var signals=g.enemies.filter(view.telegraph)
	expect(signals.size()>0,"enemy locks on")
	if signals:
		var e=signals[0]
		var lock=view.xy(e.aimPoint)
		g.move(366,g.player.y-90)
		step(g,12)
		expect(lock==view.xy(e.aimPoint) and lock.distance_to(view.xy(g.player))>50,"warning stays on aimed point")
		await scene("aim")
		step(g,27)
		expect(not view.telegraph(e) and e.get("diving"),"launch removes sights")
	g=begin(0)
	var p=g.player
	g.shoot(g,p.x+14,p.y,0,0,{"kind":"orb","delay":.5})
	view.paint(DT)
	expect(view.get_node("Bullets").near_core==0.,"arming rounds do not trigger ring")
	g.shoot(g,p.x-20,p.y,0,0,{"kind":"orb","color":"#ff548e"})
	view.paint(DT)
	expect(view.get_node("Bullets").near_core>.9,"live round lights proximity ring")
	await scene("danger")
	g=begin(8)
	for i in 143:
		g.move(216+139*sin(i*.021),g.height*.68+94*cos(i*.023))
		step(g,1)
	var prior=view.return_mark()
	expect(prior!=null and prior.distance_to(view.xy(g.player))>=10,"rewind target")
	await scene("anchor")
	g.player.invincible=0
	var hp=g.player.lives
	expect(g.hitPlayer() and g.passive.rewindUsed and g.passive.slide!=null,"rewind triggers")
	step(g,16)
	await scene("rewind")
	step(g,19)
	if prior!=null:expect(prior.distance_to(view.xy(g.player))<3.,"rewind arrives")
	expect(g.player.lives==hp and view.return_mark()==null,"one rewind per room")
	g=begin(8)
	var normal=view.actor_tex
	# This fixture skips the 3 second entry. End its independent spawn shield.
	g.player.invincible=0.
	expect(g.bomb(),"transform")
	expect(g.player.invincible==2 and g.bombTime==10,"two protected seconds in ten seconds of dark form")
	step(g,21)
	expect(view.actor_tex==app.art.get_tex("dark") and view.actor_tex!=normal and g.usesHeroBomb,"dark skin in flight")
	expect(app.art.flight_eyes(g)==Vector2(app.art.marks.dark[0],app.art.marks.dark[1]),"dark face registered")
	await scene("dark-cut")
	ui.banner={}
	step(g,80)
	await scene("dark")
	step(g,59)
	expect(g.bombTime>0 and g.player.invincible<=0,"vulnerable phase")
	step(g,497)
	expect(g.bombTime<=0 and view.actor_tex==normal,"restore original skin")
	for id in ["sun","holyflame"]:
		g=begin(8,[id])
		expect(g.bomb(),"override "+id)
		step(g,11)
		expect(not g.usesHeroBomb and view.actor_tex!=app.art.get_tex("dark"),"override keeps current skin")
	g=begin(0)
	g.startStage(3,2)
	g.spawnBoss()
	g.phase="boss"
	g.declareCard(1)
	step(g,181)
	g.move(81,670)
	step(g,35)
	ui.banner={}
	view.paint(DT)
	var mx=ui.marker_x(g)
	var bx=ui.field.position.x+g.boss.x*ui.field.size.x/450.
	expect(absf(bx-mx)<8. and absf(g.player.x-g.boss.x)>25,"marker tracks boss")
	await scene("boss")
	out.append({"notes":"Controlled states in the editor. Real simulations and draw calls. Haptics schedule tested without a physical motor. Enemy durability raised only for the diver cue. Entry shield cleared for isolated transformation timer and forced rewind."})
	finish("signals")

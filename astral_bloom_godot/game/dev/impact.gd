extends "res://dev/harness.gd"
var first=-1000
var marks=0
var current=0
var collision={}
func on_event(e):
	if e.type=="kill" and first<0 and e.x>155 and e.x<380 and e.y>190:
		first=current
		collision=e
	if e.type=="kill":marks+=1

func run(host):
	setup(host)
	ar.directory=""
	ar.raw.tutorial=true
	ar.prefs.sound=false
	app.sound.sync(ar.prefs)
	var intro=app.args.has("before")
	var phase="raw" if intro else "polished"
	await flush(7)
	app.begin_run()
	var g=app.game
	g.feedback.connect(on_event)
	var n=0
	for i in 2400:
		current=i
		if i%45==0:g.move(80+((i/45*61)%283),g.height*.73)
		g.update(1./60.)
		app.animate_flight(1./60.)
		if i%8==0:await flush(1)
		if first<0:continue
		if i-first in [0,3,7,12,20,32]:
			if not intro and i==first:
				var optics=app.stage.get_node("Aura")
				var digits=app.stage.get_node("Digits")
				var bullets=app.stage.get_node("Bullets")
				expect(optics.strikes.size()>0,"event in additive layer")
				expect(optics.z_index==digits.z_index and optics.get_index()<digits.get_index(),"score over flash")
				expect(digits.z_index<bullets.z_index and bullets.z_index<app.stage.get_node("Sight").z_index,"bullets and core over score")
			await shot("impact-%s-%02d"%[phase,i-first])
			n+=1
		if i>first+36:break
	expect(n==6,"real kill sequence captured")
	expect(g.kills==marks and marks>=1,"event count")
	out.append({"trigger":first,"kills":g.kills,"points":g.score,"stats":g.stats,"rng":g.seed,"collision":collision})
	if not intro:
		var raw="res://../proof/impact-raw-"+tag+".json"
		if FileAccess.file_exists(raw):
			var old=JSON.parse_string(FileAccess.get_file_as_string(raw))
			expect(old.steps[0]==JSON.parse_string(JSON.stringify(out[0])),"same source state and seed")
	finish("impact-"+phase)

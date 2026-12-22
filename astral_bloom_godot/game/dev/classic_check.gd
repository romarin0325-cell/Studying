extends SceneTree
const Original=preload("res://dev/former.gd")
var max_deviation=0.
var fields_tested=0
var errors=0
var failures=[]
var fields=[]
var tick_count=0
var played=0

func play(t):
	var g=Original.new(t.options)
	g.configure(t.scene,int(t.options.stage),int(t.card),3)
	var diff=false
	var problems=0
	for i in int(t.n):
		g.prepare(3)
		if t.scene!="still" and i%120==0:
			var k=int(i/120)
			g.move([225.,94.,340.,156.,283.,195.][k%6],750.-(k%3)*53.)
		if t.scene!="card" and i==225:g.bomb()
		g.update(1./60.)
		tick_count+=1
		if i%60!=59:continue
		var sx=0.
		var sy=0.
		for bullet in g.bullets:
			sx+=bullet.x
			sy+=bullet.y
		var raw=[g.score,g.player.x,g.player.y,g.stats.shots,g.stats.hits,g.stats.damage,g.stats.deaths,g.stats.bombs,g.stats.maxBullets,g.bullets.size(),g.shots.size(),g.enemies.size(),g.kills,g.combo,g.graze,g.power,g.seed,g.phase,sx,sy,g.hazards.size(),g.effects.size()]
		var expected=t.frames[int(i/60)]
		for k in fields.size():
			fields_tested+=1
			if raw[k]==expected[k]:continue
			if typeof(expected[k])==TYPE_FLOAT and raw[k]!=null:
				var change=absf(raw[k]-expected[k])
				max_deviation=maxf(max_deviation,change)
				if change<=.000001:continue
			problems+=1
			if not diff:
				diff=true
				var issue=[t.key,i+1,fields[k],expected[k],raw[k]]
				print("Deviation ",issue)
				failures.append(issue)
	errors+=problems
	g.release()

func _initialize():
	var report=JSON.parse_string(FileAccess.get_file_as_string("res://../work/classic-oracle.json"))
	fields=report.fields
	for t in report.tests:
		if OS.get_cmdline_user_args().has("small") and t.key not in ["card-0-0","card-1-1","card-10-2","weapon-0","weapon-5","wave-2"]:continue
		played+=1
		play(t)
	var output={"commit":"ad9ba240ba8370674fce95af403a58ef14dfeb99","cases":played,"fields":fields,"comparison_interval":60,"tolerance":.000001,"compared":fields_tested,"largest_difference":max_deviation,"ticks":tick_count,"different":errors,"first_by_case":failures}
	if not OS.get_cmdline_user_args().has("small"):
		var f=FileAccess.open("res://../proof/classic-battle.json",FileAccess.WRITE)
		f.store_string(JSON.stringify(output,"  "))
		f.close()
	print("CLASSIC ",played," cases / ",tick_count," ticks / ",fields_tested," compared / ",errors," deviations")
	quit(1 if errors else 0)

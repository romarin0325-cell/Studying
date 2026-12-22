extends SceneTree
const Flight=preload("res://sim/engine.gd")
func _initialize():
	var cases=JSON.parse_string(FileAccess.get_file_as_string("res://../work/reference.json"))
	for c in cases:
		if not c.label in OS.get_cmdline_user_args(): continue
		for k in ["hero","weapon","stage","seed","height"]: c.opts[k]=int(c.opts[k])
		var g=Flight.new(c.opts)
		var card=int(c.card)
		g.startStage(c.opts.stage,int(c.room))
		if card>=0:
			g.spawnBoss()
			g.phase="boss"
			g.declareCard(card)
		if card==-2:
			g.phase="wave"
			g.spawnSentinel()
		if card>=-2: g.setMaxPower()
		var file=FileAccess.open("res://../work/"+c.label+".gd.txt",FileAccess.WRITE)
		for i in int(c.frames):
			if card>=-2:
				g.player.invincible=100
				if g.boss: g.boss.hp=1000000
			if i==c.bomb: g.bomb()
			if i%45==0:g.move(60+((i/45*59)%330),720 if card==-3 else 340+((i/45*97)%370))
			g.update(1.0/60)
			var row=[i,g.phase,g.score,g.stats.hits,g.bullets.size(),g.pickups.size(),g.cancels.size(),g.timers.size(),g.bombTime,g.totalTime,g.seed,g.enemies.map(func(e):return [e.x,e.y,e.hp]),g.shots.map(func(e):return [e.x,e.y,e.life]),g.bullets.map(func(e):return [e.x,e.y])]
			file.store_line(JSON.stringify(row))
		file.close()
	quit()

extends SceneTree
const Flight=preload("res://sim/engine.gd")
func _initialize():
	var cases=JSON.parse_string(FileAccess.get_file_as_string("res://../work/reference.json"))
	var report=[]
	var ticks=0
	for c in cases:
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
		var err=[]
		for i in int(c.frames):
			ticks+=1
			if card>=-2:
				g.player.invincible=100
				if g.boss: g.boss.hp=1000000
			if i==c.bomb: g.bomb()
			if i%45==0: g.move(60+((i/45*59)%330),720 if card==-3 else 340+((i/45*97)%370))
			g.update(1.0/60)
			if i%60==59:
				var sum=0.0
				for b in g.bullets: sum+=b.x+b.y
				var laser_sum=0.
				for laser in g.lasers:
					var seg=g.laserSegment(laser)
					laser_sum+=seg.tx-seg.x+seg.ty-seg.y
				var actual=[g.phase,g.score,g.player.lives,g.power,g.graze,g.kills,g.stats.shots,g.stats.hits,round(g.stats.damage*100),g.enemies.size(),g.bullets.size(),g.lasers.size(),g.hazards.size(),g.stats.cancelled,g.bombs,g.seed,round(sum*100),round(laser_sum*100),round(g.player.x*100),round(g.player.y*100),g.stats.deaths,g.stats.bombs,round(g.totalTime*1000)]
				var expected=c.trace[i/60]
				for j in actual.size():
					if actual[j]!=expected[j]:
						if err.size()<4: err.append([i+1,j,expected[j],actual[j]])
			if err.size()>=4: break
		g.timers.clear()
		g.shots.clear()
		g.effects.clear()
		g.enemies.clear()
		g.bullets.clear()
		g.hazards.clear()
		if err: print(c.label," ",err)
		report.append({"case":c.label,"differences":err})
	print("TOTAL ",report.size(), " TICKS ",ticks, " FAIL ",report.filter(func(x):return not x.differences.is_empty()).size())
	FileAccess.open("res://../proof/simulation.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	quit()

extends "res://sim/engine.gd"
## Optional practice has its own wave plan. It never calls the campaign settlement routines.
var drill=0
var elapsed=0.
var volley=0.
var n=0
var mark=Vector2.ZERO
var origin=Vector2.ZERO
var old_hit=0
var sector=0.
var started_bombs=0
func reset_drill():
	phase="wave"
	phaseTime=0.
	player.invincible=0.
	player.lives=maxLife
	player.barrier=false
	mark=Vector2(118,height*.66)
	origin=Vector2(player.x,player.y)
	plan.clear()
	bombs=maxi(1,maxBombs)
	emit("drill",{"step":0})

func next_drill():
	drill+=1
	elapsed=0.
	volley=0.
	n=0
	started_bombs=stats.bombs
	emit("drill",{"step":drill})
	fxRing(player.x,player.y,"#84f3db",128,.5,3)

func hitPlayer():
	# Let the real damage, graze and invincibility paths run. The rehearsal cannot end in defeat.
	var before=player.lives
	player.lives=maxi(2,player.lives)
	var result=super.hitPlayer()
	player.lives=before
	return result

func advancePlan(dt=null):
	elapsed+=dt
	volley-=dt
	if bombTime<=0:bombs=maxi(1,maxBombs)
	match drill:
		0:
			if mark.distance_to(Vector2(player.x,player.y))<29:
				mark=Vector2(323,height*.73)
				old_hit=stats.deaths
				next_drill()
		1:
			if elapsed<.08:origin=Vector2(player.x,player.y)
			if volley<=0:
				volley=2.9
				var lat=310 if n%2==0 else 131
				mark=Vector2(lat,height*.73)
				old_hit=stats.deaths
				n+=1
				for i in 18:
					if abs((i+.5)*25-lat)<58:continue
					shoot(self,(i+.5)*25,height*.36,PI*.5,height*.23,{"kind":"orb","color":"#ff8699"})
			if volley<.66 and mark.distance_to(Vector2(player.x,player.y))<46 and stats.deaths==old_hit:
				next_drill()
		2:
			if stats.bombs>started_bombs:
				next_drill()
				return
			if volley<=0:
				volley=.54
				sector+=.17
				fan(self,225,height*.34,12,height*.195,.127,PI*.50+.17*sin(sector*3.),{"kind":"crystal","color":"#ffb1cc"})
		3:
			if bombTime<=0 and volley<=0:
				volley=.62
				sector+=.21
				fan(self,225,height*.34,14,height*.175,.129,PI*.5+.16*cos(sector),{"kind":"petal" if n%2==0 else "rice","color":"#eca8ff" if n%2 else "#8de3fc"})
				if n%6==0:spawnFormation(self,{"kind":"snake","side":(-1 if n%12 else 1),"count":5})
				n+=1

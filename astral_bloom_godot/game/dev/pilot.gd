extends RefCounted
## QA only. Chooses a new movement target from short, legal drags. No changes to stats.
var last=Vector2.ZERO
var bombs=0
func drive(g,i):
	if (i%3 if g.phase=='boss' else i%5)!=0:return
	var p=g.player
	var at=Vector2(p.x,p.y)
	var wish=Vector2(225+70*sin(i*.007),g.height*.76)
	if g.boss:wish.x=clampf(g.boss.x,73,377)
	elif g.enemies:
		for e in g.enemies:
			if e.get("elite") or e.get("miniboss"):
				wish.x=clampf(e.x,60,390)
				break
		if g.power<5:
			var near=285.
			for it in g.pickups:
				if it.type!="power":continue
				var a=Vector2(it.x,it.y)
				if a.distance_to(at)<near and a.y>g.height*.55:
					near=a.distance_to(at)
					wish=a
	for zone in g.hazards:
		if zone.kind=="rect" and zone.w>=190 and zone.h>=g.height*.8 and zone.age>zone.warn-.85:
			wish.x=clampf(zone.x-54 if zone.x>=155 else zone.x+zone.w+54,43,405)
		elif zone.kind in ["circle","targetBlast"] and zone.age>zone.warn-.41:
			var v=at-Vector2(zone.x,zone.y)
			if v.length()<zone.radius+28:
				var side=1 if zone.x<225 else -1
				wish.x=clampf(zone.x+side*(zone.radius+42),42,409)
	if p.invincible>.20:
		g.move(wish.x,wish.y)
		return
	var local=[]
	var lasers=[]
	for b in g.bullets:
		var x=Vector2(b.x,b.y)
		if at.distance_squared_to(x)>45000:continue
		var v=Vector2(b.vx,b.vy)
		local.append([x+v*.036,x+v*.091,x+v*.155,p.radius+b.r])
	for e in g.enemies:
		var x=Vector2(e.x,e.y)
		if x.distance_to(at)<120:local.append([x,x,x,p.radius+e.r])
	for l in g.lasers:
		if not l.harmless and l.age>l.warn-.20:lasers.append([g.laserSegment(l),l.width*.46+p.radius])
	var lowest=1e10
	var goal=at
	for j in 19:
		var delta=Vector2.ZERO if j==0 else Vector2.from_angle((j-1)*TAU/12.)*(47 if j<=12 else 16)
		if j>12:delta=Vector2.from_angle((j-13)*TAU/6.)*16
		var end=at+delta
		if end.x<22 or end.x>428 or end.y<g.height*.41 or end.y>g.height-74:continue
		var cost=end.distance_to(wish)*.13+delta.length()*.038+delta.distance_to(last)*.017
		var mid=at.lerp(end,.6)
		for hazard in local:
			var closest=minf(end.distance_squared_to(hazard[1]),minf(mid.distance_squared_to(hazard[0]),end.distance_squared_to(hazard[2])+.001))
			if closest>2500:continue
			var gap=sqrt(closest)-hazard[3]
			if gap<5:cost+=430+50*(5.-gap)
			elif gap<33:cost+=500/(4.+gap*gap)
		if cost>lowest:continue
		for l in lasers:
			var dist=g.pointSegmentDistance(end.x,end.y,l[0])-l[1]
			if dist<12:cost+=570-8*dist
		for h in g.hazards:
			if h.age<h.warn-.22 or h.age>h.warn+h.get("activeDuration",.85):continue
			if h.kind in ["circle","targetBlast"]:
				if not h.get("hit") and Vector2(h.x,h.y).distance_to(end)<h.radius+p.radius+9:cost+=580
			elif h.kind=="rect":
				if Rect2(h.x,h.y,h.w,h.h).grow(p.radius+9).has_point(end):cost+=580
			elif abs((end.y if h.axis=="horizontal" else end.x)-h.x)<h.width*.5+p.radius+12:cost+=580
		if cost<lowest:
			lowest=cost
			goal=end
	if lowest>210 or g.phase=="boss" and g.bombs>=(1 if g.stageIndex>=5 else 4) and g.boss and g.boss.get("cardTime",0)>3.3:
		if g.bomb():bombs+=1
	g.move(goal.x,goal.y)
	last=goal-at

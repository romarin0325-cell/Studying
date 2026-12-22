extends RefCounted
const RangeGame=preload("res://dev/range.gd")
const DT=1./60.
const BASE_Y=690.
const TAPES="res://../work/lab-tapes/"
var checks=0
var ticks=0
var issues=[]
var trials=0
var samples=[]
var origin=""

func check(actual,reference,label,tolerance=.00001):
	checks+=1
	var ok=actual==reference
	if not ok and actual!=null and reference!=null and (actual is int or actual is float):
		ok=absf(actual-reference)<tolerance
	if not ok:
		if issues.size()<7:print("MISMATCH ",origin," ",label," ",actual," expected ",reference)
		issues.append({"test":origin,"key":label,"actual":actual,"expected":reference})

static func dummy(g,x,y,r):
	g.spawnEnemy(x,y,{"hp":1.e9,"r":r,"speed":0,"fire":1.e9,"image":0})

static func shooting(hero,w,power,mode="mid",gap=260.):
	var g=RangeGame.new({"hero":hero,"weapon":w,"height":900,"seed":41})
	g.phase="boss"
	g.power=power
	g.player.invincible=1.e6
	g.player.x=225.;g.player.targetX=225.
	g.player.y=BASE_Y;g.player.targetY=BASE_Y
	if mode=="crowd":
		for a in [[85,420],[155,350],[225,400],[295,340],[365,430]]:dummy(g,a[0],a[1],22)
	else:dummy(g,225,BASE_Y-gap,38)
	return g

static func drive(g,t):
	var e=g.enemies[0]
	e.x=225.+sin(t*1.3)*130.
	e.ox=e.x
	e.tx=e.x

static func trim(v,k=10):return floorf(v*k+.5)/float(k)

func station(hero,w,power,mode,gap):
	var g=shooting(hero,w,power,mode,gap)
	var t=0.
	var before=0.
	var first_hit=null
	for i in 1080:
		t+=DT
		if mode=="moving":drive(g,t)
		g.update(DT)
		if first_hit==null and i<239 and g.stats.damage>0:first_hit=trim((i+1)*DT,100)
		if i==179:before=g.stats.damage
	ticks+=1080
	trials+=1
	var damage=trim((g.stats.damage-before)/15.)
	g.release()
	return [damage,first_hit]

func ultimate(hero,mode):
	var g=shooting(hero,0,3,mode)
	g.player.invincible=0.
	g.ultimate_only=true
	var spec=g.BOMB_SPECS.heroes[g.kit]
	g.bomb()
	for i in ceili((spec.duration+3.)*60.):
		g.update(DT)
		ticks+=1
	trials+=1
	var value=roundi(g.stats.damage)
	g.release()
	return value

static func setup_boss(hero,w,stage,card,rng_seed=41,power=3,mode="normal"):
	var g=RangeGame.new({"hero":hero,"weapon":w,"stage":stage,"height":900,"seed":rng_seed,"mode":mode})
	g.startStage(stage,2)
	g.spawnBoss()
	g.phase="boss"
	g.power=power
	g.player.invincible=0
	g.declareCard(card)
	g.boss.hp=1.e9
	g.boss.maxHp=1.e9
	g.boss.cardHp.fill(1.e9)
	return g

func combat(hero,w):
	var prefix=TAPES+"%d-%d"%[hero,w]
	var body=JSON.parse_string(FileAccess.get_file_as_string(prefix+".json"))
	var points=FileAccess.get_file_as_bytes(prefix+".bin").to_float64_array()
	var stats=[0.,0.,0.,0.]
	var seconds=0.
	var cursor=0
	for row in body.cases:
		origin="%d-%d stage %d seed %d"%[hero,w,row.stage,row.seed]
		var g=setup_boss(hero,w,int(row.stage),int(row.card),int(row.seed))
		var intro=0
		check(cursor/2,row.start,"input cursor")
		while g.bossElapsed<2. and intro<300:
			g.power=3
			g.move(points[cursor],points[cursor+1]);cursor+=2
			g.player.invincible=1.
			g.update(DT)
			intro+=1
		check(intro,row.intro,"warmup")
		if intro!=int(row.intro):cursor=int(row.start+row.intro)*2
		var before=[g.stats.damage,g.stats.deaths,g.graze,g.stats.cancelled]
		g.player.invincible=0.
		var barrier=g.player.barrier
		var broken=0
		for i in 1800:
			g.power=3
			g.player.lives=3
			g.move(points[cursor],points[cursor+1]);cursor+=2
			g.update(DT)
			if barrier and not g.player.barrier:broken+=1
			barrier=g.player.barrier
		var end=[g.seed,g.bullets.size(),g.player.x,g.player.y]
		var after=[g.stats.damage,g.stats.deaths+broken,g.graze,g.stats.cancelled]
		var v=[]
		for j in 4:
			var delta=after[j]-before[j]
			stats[j]+=delta
			v.append(delta)
			check(delta,row.stats[j],["damage","hits","graze","cancelled"][j],.0001)
			check(end[j],row.end[j],["rng","bullets","x","y"][j],.0001)
		samples.append([hero,w,row.stage,row.seed,v])
		trials+=1
		ticks+=intro+1800
		seconds+=30.
		g.release()
	check(cursor,points.size(),"input pairs consumed")
	return {"dps":trim(stats[0]/seconds),"hits":trim(stats[1]/seconds*60.,100),"graze":trim(stats[2]/seconds*60.),"cancelled":trim(stats[3]/seconds*60.)}

func measure(id,ref,full=true):
	var unit={"name":ref.name,"weapons":[]}
	origin="%d ultimate"%id
	unit.ultimate={"single":ultimate(id,"mid"),"crowd":ultimate(id,"crowd")}
	for k in unit.ultimate:check(unit.ultimate[k],ref.ultimate[k],"ultimate."+k)
	for w in 2:
		var original=ref.weapons[w]
		var tag="%d-%d"%[id,w]
		origin=tag
		var v={"name":original.name,"power":[]}
		for p in range(1,6):
			var measure=station(id,w,p,"mid",260.)
			v.power.append(measure[0])
			if p==3:v.firstHit=measure[1]
			check(measure[0],original.power[p-1],"power %d"%p)
		v.mid=v.power[2]
		for k in ["near","boss","moving","crowd"]:
			v[k]=station(id,w,3,k,100 if k=="near" else 450 if k=="boss" else 260)[0]
		for k in ["near","mid","boss","moving","crowd","firstHit"]:check(v[k],original[k],k)
		if full:
			v.battle=combat(id,w)
			origin=tag
			for k in v.battle:check(v.battle[k],original.battle[k],"battle."+k)
		unit.weapons.append(v)
		print("RANGE ",tag," dps ",v.power," ",v.get("battle",{})," mismatches ",issues.size()," ticks ",ticks)
	return unit

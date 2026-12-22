extends RefCounted
## Native counterpart of the web lab's 123-position reading bot. Pure observer
## apart from move(). Scalar doubles keep target coordinates independent of viewport.
const LEAD=[.06,.14,.24,.36,.52,.72]
const STRIDE=19
var xoff=PackedFloat64Array()
var yoff=PackedFloat64Array()
var paths=PackedFloat64Array()
var rays=[]
var prefer_y=.76
var count=0
var p_radius=0.
var speed=1250.
var ticks=0

func _init():
	for r in [0.,14.,30.,52.,80.,120.]:
		for k in (16 if r else 1):
			var angle=k*PI*2./16.
			xoff.append(cos(angle)*r)
			yoff.append(sin(angle)*r)
	for x in range(30,421,30):
		for y in [-110.,0.,110.]:
			xoff.append(x)
			yoff.append(y)
	paths.resize(STRIDE*501)

func sweep(l:Dictionary,t:float,frozen:bool)->float:
	var angle:float=l.angle
	if frozen:return angle
	if t<=l.warn:return angle+l.warnRot*(t-l.age)
	if l.age<l.warn:return angle+(l.warnRot*(l.warn-l.age)+l.rot*(t-l.warn))
	return angle+l.rot*(t-l.age)

func bake(g,y:float)->void:
	var lower=maxf(110.,y-120.)-221.
	var upper=minf(g.height-80.,y+120.)+221.
	var frozen:bool=g.timeStop>0
	var scale0:float=0. if frozen else (.35 if g.frostTime>0 else 1.)
	count=0
	for b:Dictionary in g.bullets:
		var by:float=b.y
		if by<lower or by>upper or b.get("dead"):continue
		var k:int=count*STRIDE
		if k+STRIDE>paths.size():paths.resize(paths.size()+64*STRIDE)
		var stop:bool=b.has("stopAt") and not b.get("released") and b.age>=b.stopAt and b.age<b.releaseAt
		var vx:float=0. if stop else b.vx*scale0
		var vy:float=0. if stop else b.vy*scale0
		var bx:float=b.x
		paths[k]=bx
		paths[k+1]=by
		paths[k+2]=b.r
		paths[k+3]=b.r+p_radius+23.
		var delay:float=b.get("delay",0.)
		var from:int=0
		if delay>0:
			while from<6 and b.age+LEAD[from]<delay:from+=1
		paths[k+4]=from
		paths[k+17]=b.vx
		paths[k+18]=b.vy
		for j in range(from,6):
			var tau:float=LEAD[j]
			paths[k+5+2*j]=bx+vx*tau
			paths[k+6+2*j]=by+vy*tau
		count+=1
	rays.clear()
	for l:Dictionary in g.lasers:
		if l.harmless:continue
		var seg:Dictionary=g.laserSegment(l)
		var start=maxf(l.age,l.warn-.05)
		var stop=minf(l.warn+l.active,l.age+.5)
		var a=sweep(l,start,frozen)
		var b=sweep(l,stop,frozen)
		rays.append([seg,l.warn-l.age,l.age>l.warn+l.active,l.width*.42+p_radius,stop>start,l.length+10.,minf(a,b),maxf(a,b),4000./(1.+maxf(0.,start-l.age)*3.)])

func crossings(g,x:float,y:float,px:float,py:float,dist:float,budget:float)->float:
	var steps=ceili(dist/30.)
	var cost=0.
	for j in range(1,steps):
		var f=j/float(steps)
		var ax=px+(x-px)*f
		var ay=py+(y-py)*f
		var tau=dist*f/speed
		for ray in rays:
			if ray[2] or tau+.03<ray[1]:continue
			if g.pointSegmentDistance(ax,ay,ray[0])<ray[3]+6.:
				cost+=6000.
				break
		for i in count:
			var k=i*STRIDE
			var dx=paths[k]-ax
			if absf(dx)>40.:continue
			if absf(paths[k+1]-ay)>40.:continue
			# Crossings use raw projectile velocity, even while a pattern is slowed.
			var ux=paths[k]+paths[k+17]*tau-ax
			var uy=paths[k+1]+paths[k+18]*tau-ay
			if sqrt(ux*ux+uy*uy)<paths[k+2]+p_radius+3.:cost+=800.
		if cost>=budget:return cost
	return cost

func contacts(g,x:float,y:float)->float:
	var cost=0.
	for r in rays:
		if not r[4]:continue
		var dx:float=x-r[0].x
		var dy:float=y-r[0].y
		var d=sqrt(dx*dx+dy*dy)
		if d>r[5]:continue
		var margin=PI if d<1. else asin(minf(1.,(r[3]+10.)/d))
		var a=atan2(dy,dx)
		var low:float=r[6]-margin
		var high:float=r[7]+margin
		for turn in range(-2,3):
			var ang=a+turn*TAU
			if ang>=low and ang<=high:
				cost+=r[8]
				break
	for h:Dictionary in g.hazards:
		if h.age<h.warn-.55 or h.age>h.warn+h.get("activeDuration",.85):continue
		var inside=false
		if h.kind in ["circle","targetBlast"]:
			var dx:float=x-h.x
			var dy:float=y-h.y
			inside=sqrt(dx*dx+dy*dy)<h.radius+p_radius+8.
		elif h.kind=="rect":
			inside=x>h.x-p_radius-8 and x<h.x+h.w+p_radius+8 and y>h.y-p_radius-8 and y<h.y+h.h+p_radius+8
		else:inside=absf((y if h.axis=="horizontal" else x)-h.x)<h.width*.5+p_radius+8.
		if inside:cost+=5000.
	for e:Dictionary in g.enemies:
		var dx:float=x-e.x
		var dy:float=y-e.y
		if e.hp>0 and sqrt(dx*dx+dy*dy)<e.r+p_radius+16:cost+=3000.
	for f:Dictionary in g.effects:
		if f.type=="detonation" and not f.get("fired"):
			var dx:float=x-f.x
			var dy:float=y-f.y
			if sqrt(dx*dx+dy*dy)<f.radius+10:cost+=5000.
	return cost

func move(g)->void:
	ticks+=1
	var p:Dictionary=g.player
	var px:float=p.x
	var py:float=p.y
	p_radius=p.radius
	speed=maxf(200.,g.hero.get("speed",1250.)+g.loadout.speed)
	var target=g.boss if g.boss and g.boss.hp>0 and g.phase=="boss" else g.nearest(px,py,900)
	var aim:float=target.x if target else 225.
	var H:float=g.height
	bake(g,py)
	var best=INF
	var bx=px
	var by=py
	for index in xoff.size():
		var far=index>=81
		var cx=xoff[index] if far else clampf(px+xoff[index],20.,430.)
		var cy=clampf(py+yoff[index],110.,H-80.)
		var dx=cx-px
		var dy=cy-py
		var distance=g.motion_length(dx,dy)
		var bias=absf(cx-aim)*.05+absf(cy-H*prefer_y)*.03+distance*(.02 if far else .01)
		if bias>=best:continue
		var danger=crossings(g,cx,cy,px,py,distance,best-bias) if distance>40. else 0.
		if danger+bias>=best:continue
		for i in count:
			var k=i*STRIDE
			if absf(paths[k]-cx)>220. or absf(paths[k+1]-cy)>220.:continue
			var r=paths[k+3]
			for j in range(int(paths[k+4]),6):
				var ux=paths[k+5+j*2]-cx
				if absf(ux)>r:continue
				var uy=paths[k+6+j*2]-cy
				if absf(uy)>r:continue
				var d=sqrt(ux*ux+uy*uy)-paths[k+2]-p_radius
				if d<5.:danger+=1000./(1.+LEAD[j]*4.)
				elif d<22.:danger+=(22.-d)*.6
				if danger+bias>=best:break
			if danger+bias>=best:break
		if danger+bias>=best:continue
		danger+=contacts(g,cx,cy)
		if danger+bias<best:
			best=danger+bias
			bx=cx;by=cy
	g.move(bx,by)

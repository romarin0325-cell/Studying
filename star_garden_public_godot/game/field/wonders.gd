extends "res://field/objects.gd"
## Additive layer. World positions are sampled from the actor layer, including
## units that are still visible during the follow-through of a fatal strike.
func lights(item,t):
	var p=item.main
	var f=item.origin
	var c=item.color
	var kind=item.kind
	var at=item.peak
	var k=t/item.life
	var front=rise(t,0.,at)
	var a=gate(t,0.,.13,at+.13,item.life)
	var out=rise(t,at,item.life)
	var boom=gate(t,at-.064,at+.013,at+.064,at+.38)
	var heat=bell(t,.0,at)
	var r=ramp(t,at,item.life)
	var face=f-Vector2(0,111)
	var vol=gate(k,0.,.20,.77,1.)
	if atlas.specs[item.id].emblem[0] in Library.ADD_SHEETS:emblem(item,face,t,157.,.89)
	match kind:
		"flurry","execute":steps(item,t)
		"starfall","royal","mirror":finisher(item,t)
		"freeze","avalanche","ice_court":ice(item,t)
		"rewind","glassfall","trauma":clockwork(item,t)
		"nightmare","requiem","plague","venomplague":thorns(item,t)
		"goddess","miracle_eclose","awaken":pinion(item,t)
		"solarflare":
			var sun=p-Vector2(0,82.*heat)
			sunburst(sun,t,front,heat,AMBER,8+int(item.cue.get("sunlight",0))*2)
			glyph("sun",sun,(183.+129.*out)*front,AMBER,t*.45,a*.80)
			flash(sun,423.,AMBER,.6*boom)
			wave(sun,r,AMBER,530.,.87)
			petals(item,t,33,"petal",AMBER,false)
		"roulette":
			var count=5 if field.s.jokerColor!="chaos" else 10
			var cols=Library.JOKER.values()
			for j in count:
				var angle=j*TAU/count+PI*3.*rise(t,0.,at+.12)
				var angle2=angle+1.
				var hue=cols[j%5]
				var rad=148.*front+out*119.
				arc_cut(p,rad,hue,angle,TAU/count+.12,front,a,11.,1.)
				var off=axis(angle2)
				var pos=p+off*rad
				spark(pos,13.,hue,a,angle)
				if r>0.:ray(pos,p+off*(rad+269.*out),hue,9.*(1.-r),1.-r)
			wave(p,r,c,488.,1.)
		"dragon":
			var dir=f.angle_to_point(p)
			var tip=f.lerp(p,rise(t,at-.22,at+.04))
			var end=gate(t,at-.23,at+.01,at+.22,item.life)
			var v=tip-f
			var width=127.+21.*sin(t*39.)
			var size=Vector2(v.length()*1.48,width)
			mist(f,182.,EMBER,heat)
			ray(f,tip,EMBER,21.,end*.79)
			glyph("breath",(f+tip)*.5,size,EMBER,dir,end)
			glyph("flame",tip-Vector2(0,58.*r),266.*end,AMBER,-.29,end)
			spray(p,item.seed,r,31,322.,EMBER,5.,214.,dir,PI*1.2)
			wave(p,r,AMBER,228.,.56)
		"combust":
			glyph("circle",p,Vector2(368,211)*front,EMBER,-t*.4,a*.86)
			wreath(item,t,p,7,128.,"flame",AMBER,.62)
			glyph("flame",p-Vector2(0,95.*out),Vector2(296,471)*out,EMBER,0.,a*.92)
			spray(p,item.seed,r,30,411.,AMBER,3.,-34.,-PI*.5,PI)
			wave(p,r,EMBER,495.,.81)
		"inferno","armageddon","deathhand":
			var fist=kind=="deathhand"
			var blade=kind=="inferno"
			var shade=VIOLET if fist else EMBER
			if blade:
				var h=p+Vector2(0,-438.+436.*pow(ramp(t,.12,at),3.))
				glyph("pillar",h-Vector2(0,181),Vector2(189,634),AMBER,0.,heat+.52*boom)
				ray(p-Vector2(0,680),p,EMBER,19.,boom)
				wave(p,r,EMBER,633.,.76)
			elif fist:
				arc_cut(p,189.,VIOLET,t+PI,TAU,front,a,5.,.76,-.27)
				for j in 6:
					var ray_pos=p+axis(PI/3.*j+.18)*265.*(1.-front)
					bolt(ray_pos,p,j,t,VIOLET,2.,heat*.64)
				glyph("lily",p,202.*out,BLUSH,-.24,a)
			else:
				var pos=p+Vector2(259,-574)*(1.-pow(ramp(t,.04,at),2.68))
				ray(pos,pos+Vector2(130,-290),EMBER,38.,a*(1.-out))
				glyph("meteor",pos,229.*front,AMBER,1.26,heat)
				wave(p,r,AMBER,267.,.76)
			flash(p,517.,shade,boom*.95)
			glyph("cracks",p,419.*out,shade,-.46,1.-r)
			spray(p,item.seed,r,34,378.,VIOLET if fist else AMBER,5.,186.,-PI*.5,PI*1.28)
			for j in 5:
				var start=at+j*.043
				var v=rise(t,start,start+.54)
				var q=gate(t,start,start+.13,start+.21,item.life)
				var pos=p+Vector2((j-2.)*79.,-117.+abs(j-2)*35.)*v
				glyph("pillar" if fist else "flame",pos,Vector2(116.,(291.-41.*abs(j-2))*v),shade,(j-2.)*.21,q*.84)
		"bigshow","quake","crush":
			var large=kind=="bigshow"
			if large:
				for j in range(-2,3):
					var start=p+Vector2(62.*j,-390.)
					stroke(start,start+Vector2(0,390.*pow(ramp(t,.04,at),2.37)),AMBER,3.,heat)
				sunburst(p,t,front,boom,AMBER,14)
			if kind=="quake":
				for j in 4:
					var angle=j*PI*.5+t*.18
					glyph("root",p+axis(angle)*129.*out,Vector2(316,84)*out,AMBER,angle,a)
			glyph("cracks",p,Vector2(445,356)*out,c,t*.11,a)
			wave(p,r,AMBER if large else c,506. if kind!="crush" else 191.,.87)
			spray(p,item.seed,r,34,297.,c,6.,260.,-PI*.5,PI*1.43)
			spark(p,78.*boom,AMBER,boom)
		"ultimate_breath":
			wreath(item,t,f,6,117.,"dagger",AMBER,.45)
			sunburst(f,t,front,heat,AMBER,8)
			glyph("pillar",f-Vector2(0,104.*front),Vector2(124,384)*front,AMBER,0.,a)
			ring(f+Vector2(0,26),117.*front,AMBER,a,3.,.46)
			spray(f,item.seed,k,39,284.,AMBER,4.,-73.,-PI*.5,PI*.88)
		"vortex","singularity":eddy(item,t)
		"thunder":storms(item,t)
		"dividend","fortune":treasury(item,t)
		"haste","march","echo","dream","gift","lemonade","harmony":allies(item,t)
		"applebomb":
			for bomb in field.s.bombs:
				var pos=D.road(bomb.progress) if bomb.has("progress") else D.lane_point(bomb)
				if bomb!=field.s.bombs.back():continue
				var point=f.lerp(pos,front)-Vector2(0,heat*135.)
				part("effects-applebomb",0,point,68.,a,heat*TAU)
				spark(point-Vector2(0,32),17.,AMBER,a,k*4.)
				wave(point,r,EMBER,114.,.67)
		"expose":
			var len=169.*front
			var lens=p-Vector2(0,39)
			var end=lens+axis(.77)*len
			ring(lens,len*.62,AMBER,a,5.)
			ring(lens,len*.58,PEARL,a,1.6)
			ray(lens.lerp(end,.62),end,AMBER,11.,a)
			glyph("crescent",lens,len*1.13,PEARL,t*.61,a)
			var y=74.+666.*rise(t,.02,at+.42)
			ray(Vector2(24,y),Vector2(696,y),c,5.,a*.64)
			for point in item.targets:
				var pos=focus(point)
				if pos.y<y+30:reticle(pos,41.-15.*out,c,a)

func sunburst(p,t,extent,a,c,count):
	if a<.006:return
	for j in count:
		var from=axis(TAU*j/count+t*.35)
		var r=102.+54.*sin(j*1.72+t)
		var length_=(176.+127.*cos(.5+j))*extent
		ray(p+from*r,p+from*(r+length_),c,3. if j%3 else 9.,a*.82)

func wave(p,k,c,r,q=1.):
	if k<=0. or k>=1.:return
	var size=r*rise(k,.0,.76)
	ring(p,size,c,(1.-k)*.88,6.*(1.-k),q)
	ring(p,size*.94,PEARL,(1.-k)*.67,1.65,q)
	glyph("ring",p,Vector2(size*2.17,size*q*2.17),c,k*PI,(1.-k)*.80)

func reticle(p,r,c,a):
	ring(p,r,c,a*.73,1.35)
	for i in 4:
		var v=axis(i*PI*.5)
		stroke(p+v*(r+7.),p+v*(r-8.),c,3.,a)

func steps(item,t):
	var source=item.origin
	var kind=item.kind
	var at=item.peak
	var c=item.color
	var exec=kind=="execute"
	var moon=source-Vector2(0,142.)
	var drift=rise(t,.0,at)
	var ready=gate(t,0.,at*.73,at+.12,item.life)
	glyph("crescent2" if exec else "moon",moon,(129.+34.*sin(t*7.))*drift,c,-t*.49,ready*.90)
	for j in item.targets.size():
		var entry=item.targets[j]
		var point=focus(entry)
		var when=entry.at
		var k=ramp(t,when-.097,when+.31)
		if k>0 and k<1:
			var progress=ramp(t,when-.097,when+.003)
			var head=source.lerp(point,progress)
			var theta=PI*.32*(-1. if j%2 else 1.)
			var direction=axis(theta)
			var vis=gate(k,.0,.19,.31,1.)
			ray(source,head,c,4.1,(1.-k)*.85)
			spark(point,31.,c,vis,theta)
			glyph("blade",point,Vector2(196.,219.)*swell(k,0.,.32),PEARL,theta+PI*.25,vis)
			if exec:glyph("crescent",point,172.*rise(k,.0,.42),c,theta,vis*.78)
			else:arc_cut(point,84.,c,theta-1.,PI*1.41,rise(k,0.,.7),vis,6.,.81,-.26)
			spray(point,item.seed+j,ramp(k,.2,1.),7,124.,c,2.,14.,-theta,PI*.31)
		source=point

func finisher(item,t):
	var p=focus(item.targets[0]) if item.targets else item.main
	var f=item.origin
	var c=item.color
	var at=item.peak
	var k=t/item.life
	var a=gate(t,0.,at*.57,at,at+.38)
	var reduce=ramp(t,.0,at)
	var hit=gate(t,at-.04,at+.02,at+.12,item.life)
	var r=ramp(t,at,item.life)
	var form={"starfall":4,"royal":0,"mirror":8}[item.kind]
	if item.kind=="mirror":
		ring(p,77.*swell(t,0.,.33),c,a,3.,1.34,.21)
		glyph("mirror",p,216.*swell(t,0.,.42),VIOLET,.16*sin(t*8.),gate(k,.0,.18,.53,1.)*.78)
		part("finishers",form+3,p,Vector2(173,205)*reduce,a,-t*1.6)
		wreath(item,t,p,7,91.,"shard",c,.94)
		spark(p+Vector2(37,-52),16.,c,a,t)
		return
	var theta=-2.50 if p.x>360. else -.64
	var origin=f if item.kind=="royal" else p+Vector2(427*signf(360.-p.x),-553.)
	var heading=origin.angle_to_point(p)
	var peak=pow(reduce,1.85)
	var travel=origin.lerp(p,peak)
	var amt=1.+item.cue.get("spent",60)/240.
	reticle(p,86.-reduce*32.,c,a)
	part("finishers",form,p,177.*reduce,a*.8,k*1.5)
	ray(origin,travel,c,9.*amt,a)
	part("finishers",form+1,travel,Vector2(184.,114.)*amt,a,heading)
	if item.kind=="royal":
		petals(item,t,27,"petal2",BLUSH,false)
		glyph("dagger",travel,111.*reduce,PEARL,heading+PI*.5,a)
		if hit>0:
			for j in [-1,1]:
				var v=axis(j*.64)*147.*rise(r,0.,.3)
				ray(p-v,p+v,c,7.,hit)
			glyph("rose",p,158.*swell(r,.0,.5),c,theta,hit*.86)
	else:
		glyph("meteor",travel,188.*amt,c,heading-.72,a*.72)
		sunburst(p,t,rise(r,0.,.3),hit*.64,AMBER,10)
	part("finishers",form+2,p,271.*swell(r,.0,.31),hit,t*.31)
	spray(p,item.seed,r,29,217.,c,4.,171.,-PI*.5,PI*1.2)

func ice(item,t):
	var at=item.peak
	var snow=item.kind=="freeze"
	var winter=item.kind=="ice_court"
	var c=FROST if snow else item.color
	var p=item.main
	var k=t/item.life
	var a=gate(t,0.,at*.8,at+.18,item.life)
	var r=ramp(t,at,item.life)
	petals(item,t,39 if winter else 24,"rime" if snow else "shard",c)
	if snow:
		var size=188.*swell(t,.0,at)
		glyph("rime",p,size,c,t*.62,a)
		arc_cut(p,170.,c,t,PI*1.88,rise(t,.0,at),a,7.,.64,.30)
	elif winter:
		wreath(item,t,p,7,179.,"rime",SEA)
		glyph("crown",p-Vector2(0,89.*r),224.*swell(k,0.,.38),c,t*.11,a)
		glyph("circle",p,Vector2(341,226)*rise(t,.0,at),c,0.,a*.74)
		wave(p,r,FROST,525.,.86)
	for j in range(0,item.targets.size(),2 if low and item.targets.size()>9 else 1):
		var point=item.targets[j]
		var q=focus(point)
		var progress=ramp(t,point.at-.28,point.at+.47)
		if progress<=.0 or progress>=1.:continue
		var fade=gate(progress,.0,.34,.53,1.)
		var s=107.+42.*rand01(item.seed,j)
		var smash=rise(progress,.36,.80)
		if item.kind=="avalanche":
			var loc=q+Vector2(115.,-334.)*(1.-pow(ramp(progress,0.,.4),1.53))
			ray(loc,loc+Vector2(34,-99),c,5.,fade)
			glyph("spike",loc,124.,FROST,.33+PI,fade*(1.-smash))
			glyph("shatter",q,s*smash,c,j*.57,fade*.93)
		else:
			if snow:glyph("rime",q,89.*smash,c,j*.42+clock,fade)
			else:glyph("spikes",q-Vector2(0,15.*smash),Vector2(s*.61,s*smash),c,.0,fade)
			if j%3==0:spark(q+Vector2(-19,-37),16.,FROST,fade,progress*PI)

func clockwork(item,t):
	var at=item.peak
	var k=t/item.life
	var trauma=item.kind=="trauma"
	var glass=item.kind=="glassfall"
	var c=VIOLET if trauma else FROST if glass else AMBER
	var p=item.main-Vector2(0,41)
	var v=rise(t,0.,at)
	var r=ramp(t,at,item.life)
	var a=gate(t,0.,at*.55,at+.08,item.life)
	var crash=gate(t,at-.062,at+.015,at+.079,at+.39)
	var size=(327.+r*136.)*v
	for j in 2:
		var side=1. if j else -1.
		var loc=p+Vector2(side*183.,78.*side)*v
		glyph("gear",loc,119.*v,c,t*side,a*.61)
	glyph("clock",p,size,c,-.16*(1.-v),a*.79)
	var hand_angle=(1.-pow(ramp(t,.08,at),1.48))*TAU*(1.24 if item.kind=="rewind" else -.75)
	for i in 2:
		var angle=hand_angle if i==1 else hand_angle*.18
		var len=size*(.37 if i else .25)
		var direction=axis(angle-PI*.5)
		glyph("hand",p+direction*len*.41,Vector2(len,len),PEARL,angle,a)
		spark(p+direction*len,13.,c,a,angle)
	for j in 12:
		var ray_dir=axis(j*TAU/12.)
		var rad=size*(.48+.36*rise(r,.0,.57))
		var pt=p+ray_dir*rad
		spark(pt,9.,c,a,t)
		if j%3==0:ray(pt,pt+ray_dir*64.*crash,c,4.,crash)
	wave(p,r,c,569.,1.)
	if glass:
		glyph("slipper",p,173.*swell(t,.0,at),c,-.23+.40*v,a)
		petals(item,t,34,"shard",c)
		glyph("shatter",p,497.*rise(r,0.,.40),c,k*.68,1.-r)
	elif trauma:
		glyph("butterfly",p,177.*v,BLUSH,.12,a)
		for point in item.cue.targets:
			glyph("pillar",D.unit_point(point)-Vector2(0,93),Vector2(110,323)*v,VIOLET,.0,a)
		petals(item,t,27,"butterfly",VIOLET,false)
	else:
		glyph("glass",p,154.*v,AMBER,PI*rise(t,at,at+.47),a)
		for entry in item.targets:
			if not entry.meta.has("from"):continue
			var from=D.lane_point(entry.meta.from)-Vector2(0,22)
			var pt=focus(entry)
			ray(from,pt,c,2.45,a*.67)
			spark(pt,13.,c,crash,t)


func thorns(item,t):
	var at=item.peak
	var p=item.main
	var k=t/item.life
	var a=gate(t,0.,.17,at+.11,item.life)
	var r=ramp(t,at,item.life)
	var c=item.color
	var x=rise(t,0.,at)
	match item.kind:
		"plague":
			cloud(item,t,c)
			for j in 23:
				var v=axis(j*2.40+t*.6)
				var seed_value=rand01(item.seed,j)
				var level=fposmod(seed_value+k,1.)
				var q=p+v*(95.+267.*seed_value)*x-Vector2(0,level*158.)
				var radius=6.+11.*seed_value
				ring(q,radius,c,a*bell(level),2.)
				mist(q,radius*3.8,c,a*bell(level)*.64)
				spark(q-Vector2(radius*.41,radius*.41),5.,PEARL,a)
		"venomplague":
			wreath(item,t,p,7,154.,"lily",c)
			for j in 7:
				var theta=j*TAU/7.+t*.33
				var q=p+axis(theta)*(171.*x+107.*r)
				glyph("vine",q,212.*x,c,theta+.51,a*.71)
			petals(item,t,32,"petal2",c,false)
			cloud(item,t,VIOLET)
			glyph("lily",p,194.*x,c,t*.53,a)
		"nightmare":
			var rise_=Vector2(0,121.*x)
			glyph("moon",p-rise_,181.*x,VIOLET,t*.22,a*.87)
			glyph("crescent2",p-rise_,196.*x,BLUSH,t*.13,a*.71)
			petals(item,t,23,"feather",VIOLET,false)
			for j in 3:
				var angle=TAU*j/3.+t*.54
				arc_cut(p,206.+r*164.,c,angle,PI*.72,x,a,8.,.56,.23)
			cloud(item,t,c)
		"requiem":
			var y=414.-214.*x
			glyph("glass",p,178.*x,c,-k*PI,a)
			for j in 4:
				var d=axis(j*PI*.5+.46+t*.77)
				glyph("petal",p+d*y,Vector2(82,179)*x,c,d.angle()-.73,a)
			ring(p,129.*x,PEARL,a,3.,1.)
			glyph("circle",p,278.*x,VIOLET,t*.36,a)
			sunburst(p,t,x,bell(k),c,9)
			wave(p,r,c,482.)
			for point in item.targets:
				var to=focus(point)
				spark(to-Vector2(0,126.*r),11.,c,a)
				stroke(to,to-Vector2(0,126.*r),c,2.,a*.65)

func pinion(item,t):
	var at=item.peak
	var r=ramp(t,at,item.life)
	var x=rise(t,0.,at)
	var a=gate(t,0.,.18,at+.22,item.life)
	var k=t/item.life
	var p=item.origin-Vector2(0,56.*x)
	var c=item.color
	match item.kind:
		"miracle_eclose":
			petals(item,t,37,"butterfly",c,false)
			for point in item.targets:
				var body=field.actors.poses.get(point.uid)
				if not body or body.id!="miracle_larva":continue
				var color=VIOLET if body.hero.get("form")=="abyss_wing" else AMBER
				glyph("shatter",body.cell,209.*rise(r,.0,.72),color,t*.31,a)
				spray(body.cell,point.uid,r,22,194.,color,2.,-63.)
				wave(body.cell,r,color,155.,.70)
		"awaken":
			for j in 4:
				var angle=j*PI*.5+.43+t*.37
				glyph("root",p+axis(angle)*169.*x,Vector2(284,109)*x,c,angle,a)
			part("ancient-cross",0,p,353.*x,a*.74,.24)
			wave(p,r,c,369.,.58)
			for ally in item.targets:
				var pt=focus(ally)
				glyph("flame",pt-Vector2(0,24.*r),123.*x,c,0.,a*.72)
		"goddess":
			for side in [-1,1]:
				var theta=side*(-.31+.38*sin(k*PI*1.54))
				var point=p+Vector2(side*(113.+33.*x),-62.-35.*sin(k*TAU))*x
				glyph("wing",point,319.*x,FROST,theta,a*.93,side==1)
				glyph("feather",point+Vector2(side*33,33.*r),119.*x,c,-theta,a*.60,side==1)
			ring(p-Vector2(0,117.+r*79.),96.*x,AMBER,a,3.,.27,-.23)
			glyph("circle",p+Vector2(0,58),Vector2(277,115)*x,AMBER,-.11,a)
			glyph("pillar",p-Vector2(0,144),Vector2(151,447)*x,c,0.,a*.45)
			petals(item,t,33,"feather",FROST)
			wave(p,r,PEARL,489.,.96)
			for ally in item.cue.get("allies",[]):
				var point=D.unit_point(ally)
				var br=bell(r)
				spark(point-Vector2(0,47.+41.*r),16.,AMBER,br,clock)
				ring(point+Vector2(0,23),42.,AMBER,br,2.,.42)

func eddy(item,t):
	var at=item.peak
	var vortex=item.kind=="vortex"
	var p=item.main
	var c=item.color
	var r=ramp(t,at,item.life)
	var x=rise(t,.0,at)
	var a=gate(t,.0,.16,at+.12,item.life)
	var k=t/item.life
	if not vortex:
		p=Vector2(360,424).lerp(p,rise(t,.10,at))
		var q=Vector2(-167+392.*k,47.-132.*bell(k))
		glyph("whale",p+q,279.*swell(k,.0,.42),SEA,-.39+k*.48,a*.84)
		glyph("galaxy",p,387.*x,VIOLET,-t*1.73,a*.72)
		for j in range(0,item.targets.size(),2):
			var entry=item.targets[j]
			if not entry.meta.get("harvest",0):continue
			var point=D.lane_point(entry.meta.from)
			var loc=point.lerp(p,x)
			glyph("star",loc,42.,AMBER,x*6.,a)
			ray(point,loc,AMBER,2.8,a*.64)
	else:
		glyph("mist",p,336.*x,c,t*-3.86,a)
		wreath(item,t,p,8,172.,"feather",SEA,.81)
	for j in 4:
		var angle=PI*.5*j-t*4.4
		var rad=186.*x+47.*sin(2.77*t+1.31*j)
		arc_cut(p,rad,c,angle,5.12,x,a*.88,5.,.77,-.35)
		spark(p+axis(angle)*rad,16.,PEARL,a,-angle)
	mist(p,231.,c,bell(k)*.62)
	wave(p,r,c,341.,.73)
	spray(p,item.seed,r,37,367.,AMBER if not vortex else SEA,3.,28.)

func storms(item,t):
	var c=item.color
	var a=gate(t,.0,.19,item.peak+.16,item.life)
	var p=item.origin
	var at=p-Vector2(0,96)
	var ready=bell(t,.0,item.peak)
	glyph("mist",at,231.*a,c,t*2.3,a)
	for j in 3:
		bolt(p+axis(j*TAU/3.+t*5.)*114.,p,item.seed+j,t,c,2.,ready)
	var source=p
	var n=item.targets.size()
	for i in n:
		var point=item.targets[i]
		var q=focus(point)
		var age=t-point.at
		var flash_=gate(age,-.063,.0,.058,.24)
		if flash_>.003:
			bolt(source,q,item.seed+i,t,c,3.6,flash_)
			if i%3==0:bolt(q-Vector2(53.,302.),q,item.seed+i+64,t,c,4.2,flash_)
			spark(q,17.,FROST,flash_,t)
		source=q

func treasury(item,t):
	var doom=item.kind=="fortune"
	var c=item.color
	var k=t/item.life
	var a=gate(t,.0,.18,item.peak+.14,item.life)
	var p=item.main
	var x=rise(t,0.,item.peak)
	var r=ramp(t,item.peak,item.life)
	if doom:
		var q=p-Vector2(0,68)
		glyph("envelope",q,197.*swell(k,.0,.32),c,-.15,a)
		wreath(item,t,p,8,157.,"dagger",AMBER,.68)
		glyph("blade",p,241.*x,PEARL,t*.41,a)
		spray(q,item.seed,r,28,294.,AMBER,3.,90.)
	else:
		wreath(item,t,p,7,187.,"rose",BLUSH)
		glyph("crown",p-Vector2(0,117),153.*x,AMBER,.17*sin(t*8.),a)
		petals(item,t,47,"petal2",BLUSH)
		glyph("rose",p,194.*x,c,k*.83,a*.78)
	for j in (10 if low else 18):
		var dir=axis(j*2.39)
		var begin=p+dir*rand01(item.seed,j)*340.
		var finish=Vector2(595,-30)
		var s=ramp(k,.04+j*.01,.7+j*.015)
		var loc=begin.lerp(p if doom else finish,s)-Vector2(0,125.*bell(s))
		var n=42.+rand01(item.seed+1,j)*26.
		var hue=AMBER if j%3 else c
		glyph("coin",loc,Vector2(n*absf(sin(s*11.4)),n),hue,-s*.55,bell(s)*.87)
		spark(loc+Vector2(-13,12),7.,PEARL,bell(s))

func allies(item,t):
	var c=item.color
	var at=item.peak
	var p=item.main
	var f=item.origin
	var k=t/item.life
	var r=ramp(t,at,item.life)
	var x=rise(t,0.,at)
	var a=gate(t,0.,at*.72,at+.19,item.life)
	match item.kind:
		"march","haste":
			var moon=item.kind=="march"
			var q=f-Vector2(0,64.)
			glyph("moon" if moon else "mist",q,147.*x,c,k*1.6,a)
			for j in 3:
				var gain=ramp(t,.11+j*.12,item.life-.28+j*.12)
				var rad=372.*rise(gain,0.,1.)
				ring(q,rad,c,bell(gain),4.,.59,.18)
				glyph("ring",q,Vector2(rad*2.,rad*1.23),c,.18,bell(gain))
			for j in 6:
				var angle=j*TAU/6.+t*2.
				var pos=q+Vector2(cos(angle),.67*sin(angle))*162.*x
				if moon:glyph("star",pos,48.,FROST,angle,a)
				else:
					var end=pos+Vector2(5,-34)
					ring(pos,8.,c,a,6.,.61,-.53)
					stroke(pos+Vector2(6,-4),end,c,2.,a)
					arc_cut(end+Vector2(7,9),12.,c,-PI*.65,PI*.71,x,a,4.,.81)
		"echo","dream":
			var dream=item.kind=="dream"
			petals(item,t,33,"star",c)
			var q=(p if dream else f)-Vector2(0,47.)
			for j in 3:
				var progress=ramp(k,j*.14,.69+j*.14)
				var rad=(281. if dream else 151.)*rise(progress,0.,1.)
				var hue=[BLUSH,VIOLET,SEA][j]
				glyph("circle",q,rad*1.97,hue,t*(1.-2.*(j%2)),bell(progress)*.77)
				ring(q,rad,hue,bell(progress),3.,1.)
			if dream:wreath(item,t,q,8,205.,"butterfly",BLUSH,.81)
		"gift":
			petals(item,t,29,"rime",PEARL)
			var gift=item.cue.get("gift",-1)
			var q=D.cell(gift) if gift>=0 else f
			var pos=q-Vector2(0,289.*(1.-x)+81.)
			glyph("bell",pos,133.*x,AMBER,-.21*sin(t*19.),a)
			spray(q,item.seed,r,22,224.,BLUSH,4.,169.,-PI*.5,PI*1.43)
			wave(q,r,c,287.,.53)
		"lemonade":
			var col=AMBER.lerp(Color("c4ff80"),.43)
			for entry in item.targets:
				var pos=focus(entry)
				ring(pos,51.*x,col,a,2.)
				glyph("crescent",pos,96.*x,col,t*.72,a*.82)
				spark(pos-Vector2(34,33),11.,PEARL,a)
			wave(p,r,col,396.,.78)
		"harmony":
			ring(p,141.*x,BLUSH,a,3.,.51)
			glyph("circle",p,Vector2(329,162)*x,AMBER,t*.18,a*.51)
			petals(item,t,33,"petal2",BLUSH,false)
			spray(p,item.seed,r,29,293.,PEARL,3.,167.,-PI*.5,PI*.94)


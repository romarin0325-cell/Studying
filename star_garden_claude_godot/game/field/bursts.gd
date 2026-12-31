extends "res://field/grammar.gd"
## 소환, 합성, 처치, 지연 타격처럼 한 자리에서 터지는 사건들.
## z가 1이면 바닥에 깔리는 층, 22면 앞 층이다. 사건은 자기 층을 스스로 고른다.
const LEMON=A.LEMON

func _draw():
	if not field:return
	ground=z_index==1
	for r in fx.rings:
		if r.below!=ground:continue
		var age=clock-r.birth
		var k=clampf(age/r.life,0.,1.)
		if reduced:still(r,k)
		else:
			match r.kind:
				"glow":form(HAZE,r.pos,r.sz,r.hue,(1.-k)*(1.-k)*r.meta.power)
				"base","summon","merge","change","ribbon":arrival(r,k,age)
				"level","support","set":rise_mark(r,k,age)
				"kill","crit","sell","leak":impact(r,k,age)
				"bomb","finish","whiff","bell","crater","claw","goldCrater","goldBreathImpact","goldMark","dreamPhase","breathOut":strike(r,k,age)
				_:trouble(r,k,age)

func still(r,k):
	var fade=1.-k*k
	if r.kind in ["column","sigil"]:
		var end=Vector2(0,218) if r.kind=="column" else Vector2(218,0)
		stroke(r.pos-end,r.pos+end,r.hue,4.,fade*.8)
	ring(r.pos,r.sz*.4,r.hue,fade*.8,3.)

# 소환과 합성. 발밑에서 빛이 솟고, 합성은 새로 얻은 별이 하나씩 켜진다.
func arrival(r,k,age):
	var p=r.pos
	var c=r.hue
	var foot=p+Vector2(0,28)
	var up=rise(k,0.,.8)
	match r.kind:
		"base":
			var n=r.sz
			form(HAZE,foot,Vector2(n*1.7,n*.9),c,(1.-k)*.9)
			ring(foot,n*(.18+.42*up),c,1.-k,7.*(1.-k)+1.2,.50)
		"summon","ribbon":
			if ground:
				ring(foot,58.*up,c,1.-k,8.*(1.-k)+1.2,.50)
				glyph("circle",foot,Vector2(116,56)*clampf(swell(k,0.,.4),0.,1.2),c,0.,gate(k,0.,.08,.5,1.))
				column(p+Vector2(0,46),84.*(1.-.5*k),190.,c,gate(k,0.,.06,.24,.72),.8*(1.-.55*k),r.seed)
			for j in 6:
				var f=ramp(k,j*.03,.72+j*.04)
				spark(foot+Vector2((rand01(r.seed,j)-.5)*78.,-96.*f),8.*bell(f),c.lightened(.3),1.)
		"change":
			if ground:return
			pop(p-Vector2(0,10),r.sz*.62,c,ramp(k,0.,.62),r.seed)
			for j in 7:
				var d=axis(j*TAU/7.+r.seed)
				spark(p+d*r.sz*.62*up,8.*(1.-k),c.lightened(.35),1.-k)
		"merge":
			var n=int(r.meta.get("rank",2))
			var tone=LEMON if n<6 else Color("ff9d3c")
			var from=D.cell(r.meta.from)
			if ground:
				streak(from,p,c,20.,ramp(age,0.,.10),ramp(age,.03,.20))
				form(HAZE,foot,Vector2(190,104),c,1.-k)
				for j in 2:ring(foot,(26.+(44.+7.*n)*rise(age,j*.09,.42+j*.09)),c if j else tone,ramp(age,j*.09,j*.09+.03)*(1.-ramp(age,.2+j*.09,.46+j*.09)),9.*(1.-ramp(age,j*.09,.46+j*.09))+1.2,.5)
				if n>=4:column(p+Vector2(0,46),96.*(1.-.5*k),250.,c,gate(k,0.,.05,.3,.8),.8*(1.-.55*k),r.seed)
			pop(p-Vector2(0,6),52.+9.*n,tone,ramp(age,.02,.30),r.seed,.95)
			# 별은 호를 그리며 왼쪽부터 켜진다
			for j in n:
				var at=.06+j*.045
				var f=age-at
				if f<0.:continue
				var a=(j-(n-1)*.5)*.34
				var seat=p+Vector2(sin(a)*78.,-26.-cos(a)*58.)
				var size=30.*clampf(swell(f,0.,.16),0.,1.25)
				var gone_=1.-ramp(k,.74,1.)
				A.ico(self,"star",seat+Vector2(0,1.5),size*1.32,Color(.10,.16,.34,gone_))
				A.ico(self,"star",seat,size,Color(LEMON,gone_))

func rise_mark(r,k,age):
	var p=r.pos
	var c=r.hue
	var foot=p+Vector2(0,28)
	var a=gate(k,0.,.10,.55,1.)
	form(HAZE,foot,Vector2(130,70),c,a*.8)
	ring(foot,54.*rise(k,0.,.8),c,1.-k,5.*(1.-k)+1.2,.5)
	if r.kind!="level":return
	for j in 2:
		var q=p+Vector2(0,22.-62.*rise(k,.0,1.)-j*17.)
		for side in [-1,1]:
			var tip=q
			var wing=q+Vector2(side*20.,14.)
			draw_line(tip,wing,Color(c.r*.4,c.g*.4,c.b*.4,a),9.,true)
			draw_line(tip,wing,Color(c.lightened(.2),a),5.4,true)

func impact(r,k,age):
	var p=r.pos
	var c=r.hue
	match r.kind:
		"kill":
			var big=r.sz>100.
			pop(p,r.sz*(.86 if big else .62),c,ramp(k,0.,.7),r.seed)
			if big:
				ring(p,r.sz*(.4+1.5*rise(k,0.,.9)),c,1.-k,26.*(1.-k)+1.2)
				spray(p,r.seed,k,22,r.sz*1.9,LEMON,5.,60.)
			else:
				# 옅은 연기 셋과 위로 흩어지는 빛 조각
				var f=rise(k,0.,1.)
				ring(p+Vector2(0,r.sz*.16),r.sz*(.22+.44*f),c.lightened(.3),(1.-k)*.9,5.*(1.-k)+.8,.62)
				for j in 3:
					var d=axis(j*TAU/3.+r.seed)
					form(PUFF,p+d*r.sz*.26*f-Vector2(0,r.sz*.12*k),r.sz*(.44+.16*f),Color("dfe5fb"),.50*(1.-ramp(k,.45,1.)),k*.8,fposmod(j*.37+r.seed*.1,1.))
				for j in (3 if low else 7):
					var a=rand01(r.seed,j)
					var q=p+Vector2((a-.5)*r.sz*1.1*f,-r.sz*(.15+.75*rand01(r.seed+3,j))*f)
					spark(q,r.sz*.13*(1.-k*.7),c.lightened(.35) if j%2 else PEARL,1.-ramp(k,.5,1.))
		"crit":
			form(SPARK,p,Vector2(r.sz*1.8,r.sz*.72)*(1.-.5*k),c,1.-k,0.,0.,-.35)
			pop(p,r.sz*.66,c,ramp(k,0.,.8),r.seed,.9)
		"sell":
			for j in 6:
				var f=ramp(k,j*.05,.7+j*.05)
				if f<=0. or f>=1.:continue
				var q=p+Vector2((rand01(r.seed,j)-.5)*96.*f,-88.*f+90.*f*f)
				glyph("coin",q,Vector2(25.*maxf(.2,absf(cos(f*9.+j))),25.),AMBER,0.,1.-ramp(f,.75,1.))
			ring(p+Vector2(0,28),44.*rise(k,0.,.8),AMBER,1.-k,4.,.5)
		"leak":
			if not ground:pop(p,r.sz*.8,c,ramp(k,0.,.5),r.seed)
			ring(p,r.sz*(.3+.9*rise(k,0.,.9)),c,1.-k,18.*(1.-k)+1.2)
			spray(p,r.seed,k,13,r.sz,c,4.,60.)

func strike(r,k,age):
	var p=r.pos
	var c=r.hue
	match r.kind:
		"bomb":
			if ground:
				zone(p,200.,c,1.-ramp(k,.45,1.),1.,bell(k,0.,.4)*.8)
				form(CRACK,p,360.,c,1.-ramp(k,.7,1.),1.,ramp(k,.1,.9))
				return
			part("effects-applebomb",1,p,(300.+130.*rise(k,0.,.28)),1.,.2*k,Color.WHITE,ramp(k,.24,.86))
			ring(p,210.*(.4+.75*rise(k,0.,.7)),c,1.-k,24.*(1.-k)+1.2)
			spray(p,r.seed,k,20,230.,c,5.,120.)
		"finish","whiff":
			var kind=r.meta.get("kind","")
			if r.kind=="whiff":
				form(PUFF,p,r.sz*.9,Color("dfe6f5"),.6,k,.3)
				return
			match kind:
				"echo":
					pop(p,54.,c,ramp(k,0.,.7),r.seed)
					ring(p,56.*rise(k,0.,.9),c,1.-k,5.)
				"starfall":
					if ground:
						ring(p+Vector2(0,20),140.*rise(k,0.,.8),c,1.-k,20.*(1.-k)+1.,.5)
						return
					smite(p,158.,c,ramp(k,-.05,.8),r.seed)
					pop(p,128.,c,ramp(k,0.,.5),r.seed)
					hit_art("fx-hits_a",STAR,p,190.*(.6+.5*rise(k,0.,.25)),1.,0.,ramp(k,.35,.95))
					for j in 9:
						var d=axis(j*TAU/9.+r.seed)
						glyph("star",p+d*150.*rise(k,0.,.9)+Vector2(0,60.*k*k),24.*(1.-k*.4),c,k*7.,1.-ramp(k,.5,1.))
				"mirror":
					smite(p,190.,c,ramp(k,-.05,.7),r.seed)
					prop("glass_shards",p,140.+240.*rise(k,0.,.8),1.-ramp(k,.5,1.),k*.5,ramp(k,.24,.9),false,Vector2(.5,.5),Vector2.ONE,Color(.92,.86,1.15))
					pop(p,150.,c,ramp(k,0.,.45),r.seed)
				"royal":
					ring(p,130.*rise(k,0.,.7),c,1.-k,12.*(1.-k)+1.)
		"bell":
			for j in 3:
				var f=ramp(age,j*.11,.46+j*.11)
				ring(p,18.+130.*rise(f,0.,1.),c,bell(f,-.1,1.),9.*(1.-f)+1.2)
			glyph("bell",p-Vector2(0,46),74.*clampf(swell(k,0.,.24),0.,1.2),AMBER,sin(k*22.)*.35*(1.-k),1.-ramp(k,.7,1.))
			spray(p,r.seed,k,10,120.,c,3.,60.)
		"crater":
			var R=r.meta.radius
			# 세 번 연달아 찍으므로 바닥은 번쩍이지 않고 한 번에 차올랐다가 천천히 식는다.
			# 세 자국이 함께 남아 어디를 몇 번 찍었는지 보인다.
			zone(p,R,c,1.-ramp(k,.70,1.),1.,0.)
			form(CRACK,p,R*2.4,Color("ffcf5a"),1.-ramp(k,.78,1.),rise(age,0.,.12),ramp(k,.1,.9))
			var f=ramp(age,0.,.62)
			if f<1.:tide(p,R*(.5+.60*rise(f,0.,1.)),Color("ffd98c"),1.-f*f,lerpf(46.,14.,f))
		"claw":
			# 부딪힌 순간에서 시작한다. 짧게 눌렸다가 재처럼 흩어진다.
			var press=bell(age,0.,.12)
			var side=int(r.meta.phase)%2==1
			prop("behemoth_claw",p+Vector2(0,40.+10.*press),232.*(1.+.08*press),1.,(.16 if side else -.16),ramp(k,.36,.82),side,Vector2(.5,.92),Vector2(1.+.10*press,1.-.12*press))
			for j in (5 if low else 9):
				var d=axis(-PI*.5+(rand01(r.seed,j)-.5)*2.7)
				var f=ramp(k,0.,.8)
				var q=p+Vector2(0,20)+d*(60.+170.*rand01(r.seed+5,j))*rise(f,0.,1.)+Vector2(0,230.*f*f)
				glyph("shatter",q,34.+20.*rand01(r.seed+2,j),Color("c49a5a"),f*8.+j,1.-ramp(f,.7,1.))
			pop(p,190.,Color("ffd76a"),ramp(age,0.,.24),r.seed)
			# 앞발에 가려도 실제 반경은 보이게, 테두리만 위에 한 번 더 긋는다.
			ring(p,r.meta.radius,Color("f6ffd0"),1.-ramp(age,.34,.60),4.5)
		"goldMark":
			# 숨결이 떨어질 자리. 모으는 동안 다 차오른 원이 그대로 남아 숨결을 맞는다.
			var R=r.meta.radius
			zone(p,R,c,1.-ramp(k,.8,1.),1.,0.)
		"goldCrater":
			# 녹은 금이 고였다가 식는다
			var R=r.meta.radius
			var spread=clampf(swell(age,0.,.22),0.,1.1)
			form(HAZE,p,R*3.,c,1.-ramp(k,.3,.95))
			zone(p,R,c,1.-ramp(k,.45,.8),1.,0.)
			prop("gold_pool",p,R*2.16*spread,1.,r.seed*.7,ramp(k,.52,1.),false,Vector2(.5,.5),Vector2(1.,.94))
			var f=ramp(age,0.,.56)
			if f<1.:tide(p,R*(.4+1.35*rise(f,0.,1.)),Color("ffe08a"),1.-f*f,lerpf(76.,18.,f),.4)
		"goldBreathImpact":
			var R=r.meta.radius
			part("gold-breath",3,p-Vector2(0,R*.16),R*(1.7+1.1*rise(k,0.,.24)),1.,.06*k,Color.WHITE,ramp(k,.30,.86))
			smite(p,R*1.9,c,ramp(k,-.04,.42),r.seed,Vector2(1.,.62))
			for j in (6 if low else 13):
				var d=axis(j*2.399+r.seed)
				var f=ramp(k,.0,.55+.4*rand01(r.seed,j))
				if f<=0. or f>=1.:continue
				var q=p+d*R*(.35+.95*rand01(r.seed+3,j))*rise(f,0.,1.)+Vector2(0,-120.*bell(f)+50.*f*f)
				prop("gold_pool",q,(26.+30.*rand01(r.seed+5,j))*(1.-.45*f),1.,j+f*5.,ramp(f,.66,1.))
		"dreamPhase":
			var last=r.meta.phase==3
			for j in r.meta.targets.size():
				var q=D.lane_point(r.meta.targets[j])-Vector2(0,24)
				var f=age-q.distance_to(p)/2600.
				hit(STAR,q,f,128. if last else 92.,j+r.seed,.50)
				if last and f>=0. and f<.4:pop(q,78.,c,ramp(f,0.,.34),j)
			if last:
				# 컷인에서 본 꿈의 별이 판 가운데에서 부풀었다가 터진다.
				smite(p,372.,Color("ffd05c"),ramp(k,-.05,.66),r.seed+2.)
				prop("dream_star",p,(190.+230.*rise(k,0.,.34))*(1.+.10*bell(k,0.,.18)),1.,.06*sin(k*20.),ramp(k,.26,.68))
				spray(p,r.seed,k,30,420.,Color("ffd0f0"),5.,20.)
		"breathOut":
			# 용이 고개를 젖혔다가 내밀며 실제 입에서 숨결을 뿜는다. 맞은 뒤에도 잠깐 이어지다가 입 쪽부터 끊긴다.
			var to=r.meta.dest
			var flight=r.meta.flight
			var left=to.x<p.x-4.
			var d=(to-p).angle()
			var way=axis(d)
			var draw_=bell(age,-.02,flight*.34)
			var push=rise(age,flight*.26,flight*.46)
			var loose=1.-ramp(k,.72,1.)
			var beat=Vector2(sin(age*67.),cos(age*79.))*2.4*push*loose
			var n=292.*clampf(swell(age,0.,flight*.30),0.,1.15)
			var centre=p-Vector2(0,30.)-way*(18.+34.*draw_-22.*push)+beat
			var jaw=Vector2(.355,-.150 if not left else .150)*n
			var mouth=centre+jaw.rotated(d)
			var line=to-mouth
			var reach_=rise(age,flight*.30,flight)
			var cut=ramp(k,.62,.96)
			if reach_>0. and cut<1.:
				var from=mouth+line*cut*.72
				var span=(line.length()*(1.-cut*.72)+118.)*lerpf(.16,1.,reach_)
				var wide=(1.+.06*sin(age*58.))*r.meta.power*(1.-.42*cut)
				form(HAZE,mouth,210.,c,.9*loose)
				streak(from,from+line.normalized()*span*.9,PEARL,40.*r.meta.power*(1.-cut),1.,0.,1.-cut)
				# 위아래를 번갈아 뒤집어 불길이 일렁이게 한다.
				var turn=fposmod(floorf(age*15.),2.)>.5
				prop("gold_breath",from,span,1.,line.angle()+(PI if turn else 0.),ramp(k,.70,1.),turn,Vector2(.004,.46),Vector2(1.,wide*clampf(300./maxf(span,60.),.72,1.5)))
			prop("gold_dragon",centre,n,1.,d if not left else d-PI,ramp(k,.66,1.),left,Vector2(.5,.5))

# 보스의 방해. 색과 모양이 필살기와 섞이지 않게 짙은 자주와 노랑만 쓴다.
func trouble(r,k,age):
	var p=r.pos
	var c=r.hue
	var up=rise(k,0.,.8)
	var fade=1.-k*k
	match r.kind:
		"ward":
			ring(p,34.+26.*up,c,fade,7.*(1.-k)+1.4)
			glyph("circle",p,96.*clampf(swell(k,0.,.3),0.,1.2),c,k,fade)
		"judgement":
			var hard=1. if r.meta.get("hit",false) else .55
			column(p+Vector2(0,40),92.*hard,760.,c,1.-ramp(k,.12,.6),.8*(1.-.7*k),r.seed)
			pop(p,96.*hard,c,ramp(k,0.,.5),r.seed)
			ring(p+Vector2(0,24),74.*up,c,fade,9.*(1.-k)+1.,.5)
		"curse","reduce":
			for j in 4:form(PUFF,p+axis(j*TAU/4.+k*2.)*26.*up,78.,Color("6b36b8"),.85,k,fposmod(j*.31,1.))
			for j in 3:arc_cut(p,44.-j*7.,c,j*2.+k*8.,PI*1.4,1.,fade,3.4,.8)
		"column":
			var top=p-Vector2(0,250)
			var foot=p+Vector2(0,224)
			if ground:
				form(HAZE,p,Vector2(150.,620.),c,.7*fade)
				return
			if k<.55:
				for j in 2:bolt(top,foot,r.seed+j,age,c,8.*(1.-k),1.-ramp(k,.3,.55))
			for j in 5:hit(BOLT,p+Vector2(0,(j-2)*90.),age-j*.02,92.,r.seed+j,.42)
		"thunderbolt":
			var sky=Vector2(p.x+78.*(rand01(r.seed,0)-.5),24.)
			if ground:
				ring(p+Vector2(0,20),52.*up,c,fade,7.*(1.-k)+1.,.5)
				return
			if k<.55:bolt(sky,p,r.seed,age,c,7.*(1.-k),1.-ramp(k,.3,.55))
			hit(BOLT,p,age,96.,r.seed,.42)
		"sigil":
			var a=p-Vector2(238,0)
			var b=p+Vector2(238,0)
			streak(a,b,c,22.,rise(k,0.,.34),ramp(k,.24,.8))
			for j in 5:
				var f=age-j*.03
				if f>0.:glyph("circle",p+Vector2((j-2)*90.,0),88.*clampf(swell(f,0.,.2),0.,1.2),c,f,1.-ramp(k,.55,1.))
		"pollen","geyser":
			var wind=r.kind=="geyser"
			if ground:
				ring(p+Vector2(0,20),58.*up,c,fade,6.*(1.-k)+1.,.5)
				return
			if wind:column(p+Vector2(0,42),76.,210.*up,c,1.-ramp(k,.35,.85),.8*(1.-.4*k),r.seed)
			for j in (5 if low else 9):
				var ang=TAU*(j/9.+.27*up)
				var q=p+axis(ang)*up*58.-Vector2(0,(62. if wind else 26.)*up)+Vector2(0,70.*k*k)
				if wind:hit_art("fx-hits_a",WATER,q,38.,1.,ang,ramp(k,.4,1.))
				else:glyph("petal",q,Vector2(18.,27.),c,ang+k*4.,1.-ramp(k,.55,1.))
		"heart":
			glyph("rose",p,r.sz*clampf(swell(k,0.,.3),0.,1.2),c,.6*k,fade)
			spray(p,r.seed,k,11,r.sz*.8,c,3.,-35.)

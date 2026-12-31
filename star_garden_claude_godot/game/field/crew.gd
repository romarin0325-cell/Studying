extends "res://field/grammar.gd"
## SR, R, C 동료의 필살기 27종. 공통 문법에 그 동료의 소품 하나씩을 얹는다.

# ---- SR
func act_vortex():
	# 태풍의 눈: 전장의 바람이 통째로 한 점을 향해 돌고, 길 위의 적이 모두 끌려간다
	var c=Color("38c9a0")
	var p=e.main
	cast(c)
	var a=gate(t,.10,.24,e.life-.38,e.life)
	if ground:
		# 전장을 가로지르는 바람길 세 줄기가 돌며 안으로 말려든다.
		form(HAZE,HEART,1040.,Color("0c5a49"),a*.62)
		for j in 3:
			var k=ramp(t,.04+j*.07,e.peak+.14+j*.07)
			form(ORBIT,p,2.22*lerpf(640.-j*96.,72.+j*16.,rise(k,0.,1.)),c,a*(1.-.5*k),fposmod(t*1.05+j/3.,1.),.34)
		current(e.cue.get("well",D.B.PATH_LENGTH),Color("38c9a0"),gate(t,.0,.10,e.peak+.16,e.peak+.44),"shard")
		form(HAZE,p,420.,c,a*.7)
		return
	var spin=sin(t*17.)*.05
	var grow=bloom(.08,.38)
	prop("tornado",p+Vector2(0,44),206.*grow,a,spin,gone(e.life-.46,e.life),false,Vector2(.5,.96),Vector2(1.+.05*sin(t*23.),1.))
	for j in (3 if low else 7):
		var th=t*8.+j*TAU/7.
		glyph("shard",p+Vector2(cos(th)*(70.+16.*sin(j*3.)),-40.-26.*j+sin(th)*18.),Vector2(12,24),c,th,a*.9)
	each(func(q,age,j,_m):hit(WATER,q,age,84.,j,.40,Color(.75,1.15,.9)))

func act_combust():
	# 작열의 문장: 문장이 찍히고 모든 적이 타오른다
	var c=Color("ff8a24")
	cast(c)
	sweep(e.origin,e.peak-.05,c)
	if ground:
		var a=gate(t,.10,.22,e.peak+.30,e.life-.1)
		glyph("circle",HEART,470.*bloom(.08,.36),c,t*.5,a*.9)
		glyph("flame",HEART,190.*bloom(.12,.40),c,0.,a*.95)
		return
	prop("phoenix",HEART-Vector2(0,34.+70.*rise(t,.14,e.peak+.4)),330.*bloom(.14,.40),gate(t,.14,.22,e.peak+.10,e.life-.3),0.,gone(e.peak+.06,e.peak+.52))
	each(func(q,age,j,_m):hit(FLAME,q,age,104.,j,.52,Color.WHITE,true))

func act_thunder():
	# 천둥의 연쇄: 먹구름에서 굵은 벼락 한 줄기가 꽂히고, 맞은 적에게서 옆 적으로 튀며 길을 돈다
	var c=Color("ffd23a")
	var at=e.peak
	cast(c)
	var chain=e.chain
	var foot=focus(e.targets[chain.first]) if chain else HEART
	if ground:
		if chain and t>at:
			form(HAZE,foot+Vector2(0,20),Vector2(420,300),c,1.-ramp(t,at,at+.5))
			form(CRACK,foot+Vector2(0,18),300.,c,1.-ramp(t,e.life-.4,e.life),rise(t,at,at+.10),ramp(t,at+.06,e.life-.2))
			burst_ring(foot+Vector2(0,18),c,at,190.,26.,.46)
		return
	var a=gate(t,.02,.14,at+.34,e.life-.12)
	var seat=Vector2(clampf(foot.x,190.,530.),minf(94.,foot.y-250.))
	for j in 2:
		var side=j*2-1
		prop("cloud",seat+Vector2(side*(150.+4.*sin(t*3.+j)),26.),150.*bloom(.06+.04*j,.30+.04*j),a*.96,0.,gone(e.life-.40,e.life-.1),j==1)
	prop("cloud",seat+Vector2(sin(t*3.)*4.,0),256.*bloom(.02,.24)*(1.+.08*bell(t,at-.10,at+.10)),a,0.,gone(e.life-.40,e.life-.1))
	if not chain:return
	# 굵은 한 줄기. 내리꽂히고 한 번 되비친 뒤 타들어 간다.
	var k=t-at+.05
	if k>=0. and k<.42:
		var top=seat+Vector2(0,24.)
		var span=foot+Vector2(0,20)-top
		var tall=span.length()
		var fall=ramp(k,0.,.05)
		var beat=1.+.22*bell(k,.05,.14)+.16*bell(k,.17,.25)
		prop("thunderbolt",top,tall*.52*beat,1.,span.angle()-PI*.5,ramp(k,.20,.42),k>.13,Vector2(.55,0.),Vector2(1.,.965*fall/beat))
		smite(foot,176.,c,ramp(k,.03,.38),e.seed,Vector2(1.,.80))
		pop(foot,118.,c,ramp(k,.05,.34),e.seed)
	for n in chain.pairs.size():
		var link=chain.pairs[n]
		var age=t-at-link[2]+.05
		if age<0. or age>.34:continue
		var from=focus(e.targets[link[0]])
		var to=focus(e.targets[link[1]])
		var d=to-from
		var reach_=ramp(age,0.,.05)
		var end=from+d*reach_
		# 줄기 모양은 두 번만 바꾼다. 빠르게 바꾸면 화면이 깜박인다.
		var frame=(n+int(age*8.))%3
		hit_art("fx-arcs",frame,(from+end)*.5,Vector2(d.length()*reach_*1.10,clampf(d.length()*.46,54.,104.)*(1.+.25*bell(age,0.,.16))),1.,d.angle(),ramp(age,.14,.34),n%2==1)
	each(func(q,age,j,_m):hit(BOLT,q,age,84.,j,.40),.45)

func act_trauma():
	# 다크신데렐라: 자정의 시계가 뒤집히고 유리 조각이 길을 휩쓴다
	var c=Color("c04cf0")
	cast(c)
	sweep(HEART,e.peak-.02,c)
	var a=gate(t,.05,.20,e.peak+.20,e.life-.25)
	if ground:
		prop("time_clock",HEART,430.*bloom(.05,.34),a,.0,gone(e.peak+.10,e.peak+.62),false,Vector2(.5,.5),Vector2.ONE,Color(.74,.50,.95))
		clock_hands(HEART,430.*.36,c,-PI*.5+sink(t,.10,e.peak,2.)*TAU*2.,-PI*.5+sink(t,.10,e.peak,2.)*TAU*.17,a*(1.-gone(e.peak+.1,e.peak+.5)))
		return
	each(func(q,age,j,_m):
		hit(VOID,q,age,92.,j,.44)
		if age>=0. and age<.34:hit_art("fx-cuts",0,q,96.*(.7+.4*rise(age,0.,.12)),1.-ramp(age,.18,.34),(rand01(j,2)-.5)*2.,ramp(age,.1,.34)))
	var spread=t-e.peak
	if spread>0. and spread<.5:prop("glass_shards",HEART,240.+440.*rise(spread,0.,.5),1.-ramp(spread,.22,.46),spread*.5,ramp(spread,.14,.60),false,Vector2(.5,.5),Vector2.ONE,Color(.80,.55,1.))

func act_awaken():
	# 태고의 약속: 아군 전체 공격력
	var c=Color("ffb22e")
	cast(c)
	var a=gate(t,.06,.20,e.peak+.32,e.life-.18)
	if ground:
		prop("ancient",HEART,400.*bloom(.06,.40),a,0.,gone(e.peak+.26,e.life-.12))
		tide(HEART,90.+330.*rise(t,.22,.92),c,a*(1.-ramp(t,.56,1.06)),44.,.5)
	grace(c,e.peak-.06,atlas.glyphs[e.id].emblem)

func act_nightmare():
	# 깨어나지 않는 밤: 악몽이 덮치고 모든 적이 밀려난다
	var c=Color("8d3df0")
	cast(c)
	sweep(HEART,e.peak-.04,c,34.)
	if ground:
		var pool=gate(t,.05,.25,e.peak+.25,e.life-.2)
		form(HAZE,HEART,860.,Color("3a1470"),pool)
		return
	var a=gate(t,.06,.20,e.peak+.16,e.peak+.52)
	var lunge=sink(t,.18,e.peak,2.6)
	prop("nightmare",Vector2(360,392-34.*rise(t,.05,.3)),(270.+190.*lunge)*bloom(.04,.26),a*.96,0.,gone(e.peak-.02,e.peak+.44))
	each(func(q,age,j,_m):
		if age>=0. and age<.40:hit_art("fx-cuts",2,q,102.*(.72+.36*rise(age,0.,.12)),1.,(.0 if j%2 else 1.3),ramp(age,.12,.40),j%2==1)
		if age>.05:hit(VOID,q,age-.05,66.,j,.34))

func act_lemonade():
	# 레몬 배리어: 아군마다 레몬 방패
	var c=Color("ffd21f")
	cast(c)
	if ground:
		var a=gate(t,.05,.16,e.peak+.2,e.life-.35)
		form(HAZE,HEART,700.*rise(t,.05,.5),c,a*.7)
		ring(HEART,330.*rise(t,.08,.55),c,a,13.*(1.-ramp(t,.08,.6))+2.)
		grace(c,e.peak-.10,null,.03,false)
		return
	var list=kin()
	for j in list.size():
		var p=focus(list[j])
		var age=t-(e.peak-.10+j*.03)
		if age<0.:continue
		var k=swell(age,0.,.26)
		prop("lemon_shield",p-Vector2(0,4),98.*k,.93*gate(age,0.,.05,.62,.98),.25*(1.-k),gone(e.life-.28,e.life-.02))
		if age<.4:spray(p,e.seed+j,ramp(age,0.,.5),5,70.,c,3.,30.)

func act_armageddon():
	# 아마겟돈: 아군 하나를 바쳐 운석을 떨군다
	var c=Color("ff5a26")
	var p=e.main
	cast(c)
	area(p,180.,c,.05,e.peak,.62)
	if ground:
		if t>e.peak:form(CRACK,p,370.,c,1.-ramp(t,e.life-.4,e.life),rise(t,e.peak,e.peak+.14),ramp(t,e.peak+.1,e.life))
		return
	if t<e.peak+.03:
		var k=sink(t,.10,e.peak,2.2)
		var from=p+Vector2(330,-620)
		var now=from.lerp(p,k)
		for j in 4:
			var q=from.lerp(p,maxf(0.,k-.045*(j+1)))
			form(PUFF,q,120.-j*17.,Color("ff7a30"),.75-.15*j,.12*j,fposmod(j*.31,1.))
		part("ash-armageddon",0,now,206.,ramp(t,.10,.16),0.)
	else:
		var k=t-e.peak
		prop("explosion",p,(250.+190.*rise(k,0.,.22)),1.,.12*k,ramp(k,.16,.58))
		spray(p,e.seed,ramp(k,0.,.74),20,220.,c,5.,130.)
	burst_ring(p,c,e.peak,250.,30.)

func act_miracle_eclose():
	# 기적의우화: 고치가 갈라지고 날개가 펴진다
	var c=Color("6fd66a")
	cast(c,false)
	var a=gate(t,.02,.14,e.life-.4,e.life)
	if ground:
		var list=kin()
		for m in list:
			var foot=focus(m)+FEET
			form(HAZE,foot,Vector2(170,90),c,a)
			for j in 2:ring(foot,(22.+60.*rise(t,e.peak+j*.10,e.peak+.45+j*.10)),c,ramp(t,e.peak+j*.1,e.peak+.05+j*.1)*(1.-ramp(t,e.peak+.2+j*.1,e.peak+.55+j*.1)),6.,.5)
		return
	var list=kin()
	for j in list.size():
		var p=focus(list[j])
		if t<e.peak:
			for m in 3:arc_cut(p-Vector2(0,20-m*20),46.-m*5.,c,t*6.+m*2.,PI*1.5,ramp(t,.02,.3),a,3.4,.38)
		elif t<e.peak+.62:
			var k=t-e.peak
			var dark=list[j].meta.get("form","")=="abyss_wing"
			pop(p,96.*(.6+.4*rise(k,0.,.2)),Color("a95cff") if dark else c,ramp(k,0.,.4),j)
			for m in 6:
				var dir=axis(m*TAU/6.+j)
				part("effects-eclose",1 if dark else 0,p+dir*(24.+120.*rise(k,0.,.62))-Vector2(0,54.*k),34.+8.*sin(k*26.+m),1.-ramp(k,.36,.62),dir.angle()*.2)

# ---- R
func act_expose():
	# 완벽한 추리: 돋보기가 길을 훑고 모든 적에게 표식
	var c=Color("ffc23d")
	cast(c)
	sweep(e.origin,e.peak-.06,c,12.)
	if ground:return
	var a=gate(t,.04,.14,e.peak+.26,e.life-.05)
	var k=rise(t,.06,e.life-.1)
	var eye=HEART+Vector2(-190.+380.*k,-70.+34.*sin(k*PI*2.))
	prop("lens",eye,190.*bloom(.04,.24),a,-.25+.3*k,gone(e.life-.26,e.life-.02))
	each(func(q,age,j,_m):
		if age<0.:return
		var n=(1.7-.7*rise(age,0.,.16))
		var al=gate(age,0.,.04,.34,.60)
		for m in 4:
			var d=axis(PI*.25+m*PI*.5)
			var r=34.*n
			draw_polyline(PackedVector2Array([q+Vector2(d.x*r*1.4,d.y*r*1.4*.55),q+d*r*1.4,q+Vector2(d.x*r*1.4*.55,d.y*r*1.4)]),Color(c,al*alpha_gain),4.,true)
		spark(q,13.*bell(age,0.,.3),c,al))

func act_quake():
	# 대륙의 맥동: 땅이 세 번 뛰고 모든 적이 밀려난다
	var c=Color("e29a3c")
	cast(c)
	sweep(e.origin,e.peak-.05,c,34.)
	if ground:
		if t>e.peak-.05:form(CRACK,e.origin+FEET,360.,c,1.-ramp(t,e.life-.4,e.life),rise(t,e.peak-.05,e.peak+.18),ramp(t,e.peak+.1,e.life-.1))
		return
	each(func(q,age,j,_m):hit(ROCK,q+Vector2(0,10),age,96.,j,.50,Color.WHITE,true))

func act_avalanche():
	# 백야의 눈사태: 눈덩이가 길을 한 바퀴 구른다
	var c=Color("7cc6ff")
	cast(c)
	if ground:
		var list=lanes()
		for i in list.size():
			var age=t-(.14+i*.022)
			if age<0. or age>.85:continue
			form(PUFF,list[i][0],Vector2(118,96),Color("cfe8ff"),.9,ramp(age,.25,.85),fposmod(i*.27,1.))
		return
	var run=(t-.14)/.022
	if run>-1. and run<31.:
		var k=clampf(run/30.,0.,1.)
		var at=D.road(k*2220.)-Vector2(0,34)
		var dir=D.B.path_point(k*2220.).angle
		var size=112.+76.*k
		for j in 5:form(PUFF,at-axis(dir)*(26.+j*24.)+Vector2(0,20.+rand01(j,4)*16.),64.-j*6.,Color("e4f2ff"),.95,.1*j,fposmod(j*.37+t,1.))
		prop("snowball",at,size,gate(run,-1.,1.,28.,31.),k*26.)
	each(func(q,age,j,_m):hit(ICE,q,age,86.,j,.44))

func act_gift():
	# 한밤의 선물: 썰매가 하늘을 가로지르며 모두에게 선물을 떨군다. 가장 큰 상자에서는 새 동료가 뛰어나온다
	var c=e.color
	var at=e.peak
	cast(c)
	var slot=int(e.cue.get("gift",-1))
	var seat=D.cell(slot)-Vector2(0,8) if slot>=0 else HEART
	var list=kin()
	var crossing=at+.34
	if ground:
		for j in list.size():
			var foot=focus(list[j])+FEET
			var age=t-landing(foot.x,crossing)
			if age<0. or age>.6 or list[j].to.distance_to(seat)<20.:continue
			form(HAZE,foot,Vector2(118,62),AMBER,gate(age,0.,.05,.3,.6))
			ring(foot,16.+34.*rise(age,0.,.4),AMBER,1.-ramp(age,.12,.46),7.*(1.-ramp(age,0.,.46))+1.,.5)
		if t>at:
			form(HAZE,seat+Vector2(0,34),Vector2(230,130),AMBER,1.-ramp(t,at+.1,at+.7))
			for j in 2:ring(seat+Vector2(0,34),92.*rise(t,at+j*.10,at+.42+j*.10),[AMBER,c][j],ramp(t,at+j*.10,at+.03+j*.10)*(1.-ramp(t,at+.16+j*.10,at+.5+j*.10)),9.,.5)
		return
	# 썰매. 살짝 솟았다가 내려앉으며 지나간다.
	var f=ramp(t,0.,crossing)
	if f>0. and f<1.:
		# 이름표가 왼쪽 위에 남으므로 그 아래를 지난다.
		var ride=Vector2(lerpf(-170.,890.,f),182.-34.*bell(f)+4.*sin(t*13.))
		for j in (4 if low else 9):
			var back=ride-Vector2(96.+j*19.,-34.+5.*sin(t*9.+j)-j*1.5)
			spark(back,8.*(1.-j/10.),AMBER if j%2 else PEARL,1.-j/10.,t*3.+j)
		prop("sleigh",ride,268.,1.,-.05+.10*(f-.5)+.02*sin(t*13.))
	for j in list.size():
		if list[j].to.distance_to(seat)<20.:continue
		var q=focus(list[j])-Vector2(0,40)
		var at_=landing(q.x,crossing)
		present(q,1+j%3,54.,at_,j)
	if t<at+GIFT_OPEN:
		var k=ramp(t,at-.26,at)
		if k>0.:
			var drop=k*k
			var land=bell(t,at,at+.14)
			hit_art("fx-gift_small",0,seat+Vector2(0,26.-380.*(1.-drop)+10.*land),Vector2(112.*(1.+.24*land),112.*(1.-.22*land)),ramp(k,0.,.1),sin(t*9.)*.20*(1.-k))
	else:
		var k=t-at-GIFT_OPEN
		prop("gift",seat+Vector2(0,40),140.*swell(k,-.06,.16),1.,0.,ramp(k,.30,.62),false,Vector2(.5,.98))
		pop(seat,104.,AMBER,ramp(k,0.,.32),e.seed)
		confetti(seat,k,16,e.seed,170.)

# 썰매가 그 자리 위를 지나며 떨군 선물이 닿는 시각
func landing(x,crossing):
	return (clampf(x,120.,600.)+110.)/1060.*crossing+.24

# 작은 선물 상자가 떨어져 머리 위에서 톡 열린다.
func present(p,kind,n,at,seed_value):
	var k=t-at
	if k<-.24 or k>.62:return
	if k<.06:
		var f=ramp(k,-.24,0.)
		var land=bell(k,-.01,.07)
		hit_art("fx-gift_small",kind,p-Vector2(0,maxf(0.,p.y-120.)*(1.-f*f)-6.*land),Vector2(n*(1.+.22*land),n*(1.-.2*land)),ramp(f,0.,.12),(1.-f)*(1.6 if seed_value%2 else -1.6))
		return
	var a=1.-ramp(k,.36,.62)
	pop(p,n*.92,AMBER,ramp(k,.06,.30),seed_value+e.seed)
	stamp(atlas.glyphs[e.id].emblem,p-Vector2(0,14.*rise(k,.06,.3)),n*.86*swell(k,.06,.24),0.,a)
	confetti(p,k-.06,7,seed_value+e.seed,84.)

const PAPER=[Color("ff5a5f"),Color("3cc474"),Color("ffc038"),Color("5fb8ff"),Color("ffffff")]
func confetti(p,k,n,seed_value,reach,tones=PAPER):
	if k<=0. or k>=.62:return
	for j in (ceili(n*.5) if low else n):
		var d=axis(-PI*.5+(rand01(seed_value,j)-.5)*3.3)
		var q=p+d*reach*(.35+.65*rand01(seed_value+7,j))*rise(k,0.,.5)+Vector2(0,190.*k*k)
		var turn=k*11.+j
		form(0,q,Vector2(11.*maxf(.18,absf(cos(turn))),7.),tones[j%tones.size()],1.-ramp(k,.36,.62),0.,0.,turn*.6)

func act_dragon():
	# 용의 숨결: 적이 몰린 곳을 불길로 태운다
	var c=Color("ff5a22")
	var p=e.main
	cast(c)
	area(p,e.cue.get("radius",180.),c,.06,e.peak,.60)
	if ground:
		if t>e.peak:form(CRACK,p,330.,c,1.-ramp(t,e.life-.35,e.life),1.,ramp(t,e.peak+.05,e.life-.1))
		return
	breath_cone(e.origin-Vector2(0,30),p,c,e.peak-.20,e.peak+.34)
	each(func(q,age,j,_m):hit(FLAME,q,age,106.,j,.52,Color.WHITE,true))
	if t>e.peak:
		for j in 6:
			var dir=axis(j*TAU/6.+.4)
			blaze(p+dir*112.+Vector2(0,26),72.,110.,c,ramp(t,e.peak+.16,e.life-.15),j*3.+e.seed,ramp(t,e.peak+j*.02,e.peak+.08+j*.02))

func act_mirror():
	# 퍼펙트플랜: 가장 센 적에게 거울을 겨눈다. 5초 뒤 모인 피해를 되돌린다
	var c=Color("9d86ff")
	cast(c)
	var p=focus(e.targets[0]) if e.targets else e.main
	if ground:return
	lock(p,c,.05,e.peak+.12,66.)
	streak(e.origin-Vector2(0,40),p,c,9.,rise(t,.06,e.peak),rise(t,.18,e.peak+.2))
	var a=gate(t,e.peak-.04,e.peak+.06,e.life-.35,e.life)
	glyph("mirror",p-Vector2(0,74),108.*bloom(e.peak-.04,e.peak+.22),c,sin(t*4.)*.05,a)
	if t>e.peak:pop(p,80.,c,ramp(t,e.peak,e.peak+.4),e.seed)

func act_applebomb():
	# 애플봄: 길 위에 사과 폭탄을 굴려 놓는다. 터지는 연출은 폭발 사건이 맡는다
	var c=Color("ff4f4a")
	cast(c)
	if ground:return
	for j in 6:
		var f=fposmod(t*1.4+j/6.,1.)
		glyph("star",e.origin+axis(j*TAU/6.+t)*(26.+56.*f)-Vector2(0,20),16.*bell(f),c,t*3.,gate(t,0.,.1,.6,.9))
	pop(e.origin-Vector2(0,20),92.,c,ramp(t,e.peak*.4,e.peak+.3),e.seed,gate(t,e.peak*.4,e.peak*.5,e.peak+.1,e.peak+.3))

func act_requiem():
	# 노바레퀴엠: 고딕 장미창이 열리고 약화를 모두 거둬 터뜨린다
	var c=Color("8f7bff")
	cast(c)
	sweep(HEART,e.peak-.04,c)
	var a=gate(t,.03,.16,e.peak+.24,e.life-.15)
	if ground:
		prop("requiem",HEART,470.*bloom(.03,.34),a,t*.12,gone(e.peak+.14,e.life-.1))
		return
	for j in (6 if low else 12):
		var ang=j*TAU/12.+.13
		streak(HEART+axis(ang)*70.,HEART+axis(ang)*460.,c,13.,rise(t,e.peak-.10,e.peak+.14),rise(t,e.peak+.04,e.peak+.36),.8)
	each(func(q,age,j,_m):hit(STAR,q,age,88.,j,.42,Color(.86,.80,1.1)))

func act_deathhand():
	# 데스핸드: 거대한 손이 적이 몰린 곳을 움켜쥔다
	var c=Color("a04cff")
	var p=e.main
	cast(c)
	area(p,180.,c,.06,e.peak,.55)
	if ground:
		form(HAZE,p,440.,Color("2b0f52"),gate(t,.06,.2,e.peak+.2,e.life-.1))
		return
	var a=gate(t,.10,.22,e.peak+.30,e.life-.12)
	if t<e.peak:
		var k=sink(t,.18,e.peak,2.4)
		part("effects-deathhand",0,p-Vector2(0,150.*(1.-k)+30.),(300.-26.*k)*bloom(.10,.30),a,0.)
	else:
		var k=t-e.peak
		part("effects-deathhand",1,p-Vector2(0,30.),282.+40.*bell(k,0.,.16),a,0.,Color.WHITE,ramp(k,.24,.70))
		pop(p,176.,c,ramp(k,0.,.36),e.seed)
	each(func(q,age,j,_m):hit(VOID,q,age,84.,j,.44))

# ---- C
func act_starfall():
	# 소원을 담은 별: 별빛을 전부 써서 큰 별 하나를 떨군다
	var c=Color("ffcf3f")
	cast(c)
	var p=focus(e.targets[0]) if e.targets else e.main
	if ground:return
	lock(p,c,.02,e.peak+.02,62.)
	for j in 7:
		var f=ramp(t,j*.02,.24+j*.02)
		spark(e.origin.lerp(e.origin+axis(-PI*.5+(j-3)*.3)*110.,f),12.*bell(f),c,1.)

func act_freeze():
	# 하얀 숨결: 입김이 퍼져 모든 적이 언다
	var c=Color("7fd4ff")
	cast(c)
	sweep(e.origin,e.peak-.06,c,30.)
	if ground:
		form(RIME,e.origin+FEET,Vector2(900,900),c,gate(t,.12,.2,e.peak+.3,e.life-.02)*.62,rise(t,.10,e.peak+.22)*.84,ramp(t,e.peak+.24,e.life))
		return
	each(func(q,age,j,_m):hit(ICE,q,age,86.,j,.46,Color.WHITE,true))
	drift("rime",Color("dff4ff"),14,.05,e.life,18.)

func act_march():
	# 은빛 행진: 달토끼가 칸을 뛰어다니며 아군 공격 속도를 올린다
	var c=Color("7fa8ff")
	cast(c)
	grace(c,e.peak-.14,atlas.glyphs[e.id].emblem,.05)
	if ground:return
	for j in 2:
		var k=ramp(t,.06+j*.12,e.life-.22+j*.08)
		if k<=0. or k>=1.:continue
		var hop=absf(sin(k*PI*4.))
		var x=-70.+860.*k if j==0 else 790.-860.*k
		prop("moonrabbit",Vector2(x,(330. if j==0 else 556.)-58.*hop),94.,bell(k,-.05,1.05),(.12-.24*fposmod(k*4.,1.))*(1. if j==0 else -1.),0.,j==1)

func act_flurry():
	# 달그림자 도약: 앞선 적부터 차례로 벤다
	var c=Color("9a5cff")
	cast(c)
	if ground:return
	var last=e.origin
	for j in e.targets.size():
		var m=e.targets[j]
		var q=focus(m)
		var age=t-m.at
		streak(last,q,c,8.,ramp(age,-.09,0.),ramp(age,-.03,.10),.9)
		last=q
		if age>=0. and age<.34:
			hit_art("fx-cuts",0,q,112.*(.74+.34*rise(age,0.,.10)),1.,[-.4,2.6,.9,-2.][j%4],ramp(age,.10,.34),j%2==1)

func act_haste():
	# 공명의 아리아: 노래가 파도처럼 번져 아군 공격 속도를 올린다
	var c=Color("3fb4ff")
	cast(c)
	if ground:
		for j in 3:
			var k=ramp(t,.08+j*.15,.72+j*.15)
			ring(e.origin,40.+430.*rise(k,0.,1.),c,bell(k,-.1,1.),7.*(1.-k)+1.6)
	else:
		prop("music",HEART-Vector2(0,30.),560.*bloom(.10,.50),gate(t,.10,.24,e.peak+.36,e.life-.1)*.96,sin(t*2.)*.03,gone(e.peak+.34,e.life-.05))
	grace(c,e.peak-.12,atlas.glyphs[e.id].emblem,.04)

func act_plague():
	# 스포어미스트: 포자 안개가 길을 덮는다
	var c=Color("a6c83a")
	cast(c)
	sweep(e.origin,e.peak-.10,c,12.)
	if ground:
		along(e.origin,e.peak-.10,.85,func(p,_ang,age,i):form(PUFF,p,Vector2(128,110),Color("5fbf4a"),.66,ramp(age,.20,.85),fposmod(i*.31,1.)))
		return
	each(func(q,age,j,_m):
		hit(VENOM,q,age,80.,j,.44)
		if age>=0. and age<.6 and j%2==0:prop("shroom",q+Vector2(0,34),54.*clampf(swell(age,0.,.22),0.,1.2),1.,0.,ramp(age,.34,.60),false,Vector2(.5,.95)))

func act_bigshow():
	# 자이언트킬: 거대한 주먹이 한가운데를 내리찍는다. 우리 편도 휘청한다
	var c=Color("ffb35c")
	var p=HEART
	cast(c)
	sweep(p,e.peak,c,40.)
	if ground:
		if t<e.peak:form(HAZE,p,Vector2(330,200)*ramp(t,.05,e.peak),Color("20140c"),.9)
		else:part("effects-bigshow",1,p+Vector2(0,16),390.,1.,0.,Color.WHITE,ramp(t,e.life-.45,e.life))
		return
	if t<e.peak+.34:
		var k=sink(t,.14,e.peak,2.6)
		part("effects-bigshow",0,p-Vector2(0,640.*(1.-k)+34.),300.,1.,0.,Color.WHITE,ramp(t,e.peak+.10,e.peak+.34))
	if t>e.peak:pop(p,250.,c,ramp(t,e.peak,e.peak+.30),e.seed)
	each(func(q,age,j,_m):hit(ROCK,q+Vector2(0,8),age,90.,j,.46,Color.WHITE,true))

func act_roulette():
	# 레인보우 룰렛: 룰렛이 돌고 멈춘 색으로 모든 적을 친다
	var hues=[Color("ff5a55"),Color("37b6ff"),Color("3fcf7c"),Color("b45cff"),Color("8fa6c8")]
	var wild=e.cue.get("chaos",false)
	var c=Library.JOKER.get(field.s.jokerColor,hues[3]) if t>e.peak and not wild else hues[int(t*22.)%5]
	cast(hues[3])
	sweep(HEART,e.peak,c)
	if ground:
		var spin=rise(t,0.,e.peak)*TAU*2.4
		part("effects-joker-sun",0,HEART,330.*bloom(.02,.24),gate(t,.02,.08,e.peak+.36,e.life-.1),spin,Color.WHITE,gone(e.life-.44,e.life-.05))
		return
	each(func(q,age,j,_m):
		var h=hues[j%5] if wild else c
		if age>=0. and age<.42:
			pop(q,46.,h,ramp(age,0.,.36),j)
			hit(STAR,q,age,82.,j,.42))

func act_solarflare():
	# 솔라플레어: 모은 햇살만큼 해가 커진다
	var c=Color("ffb81f")
	var n=e.cue.get("sunlight",0)
	cast(c)
	sweep(HEART,e.peak-.04,c,34.)
	var size=300.+minf(130.,n*13.)
	if ground:
		prop("sun",HEART,size*bloom(.05,.40),gate(t,.05,.16,e.peak+.3,e.life-.12),t*.6,gone(e.life-.42,e.life-.05))
		return
	for j in (7 if low else 14):
		var ang=j*TAU/14.+t*.35
		streak(HEART+axis(ang)*size*.36,HEART+axis(ang)*620.,c,15.,rise(t,e.peak-.08,e.peak+.16),rise(t,e.peak+.05,e.peak+.42),.72)
	each(func(q,age,j,_m):hit(FLAME,q,age,86.,j,.44,Color(1.15,1.12,.7),true))

# ---- 함께 쓰는 소품
func clock_hands(p,r,c,minute,hour,a):
	for row in [[hour,.60,9.],[minute,.94,6.]]:
		var d=axis(row[0])
		var tip=p+d*r*row[1]
		var side=d.orthogonal()*row[2]
		var tail=p-d*r*.12
		draw_colored_polygon(PackedVector2Array([tail,p+d*r*.18+side*1.35,tip,p+d*r*.18-side*1.35]),Color(.10,.08,.28,a*alpha_gain))
		draw_colored_polygon(PackedVector2Array([tail+d*4.,p+d*r*.18+side*.74,tip-d*6.,p+d*r*.18-side*.74]),Color(c.lightened(.55),a*alpha_gain))
	draw_circle(p,r*.065,Color(.10,.08,.28,a*alpha_gain),true,-1,true)
	draw_circle(p,r*.035,Color(c.lightened(.6),a*alpha_gain),true,-1,true)

# 입에서 뻗어 나가 부딪히는 숨결. 그림의 왼쪽 끝이 입이다.
func breath_cone(from,to,c,at,end,tone=Color.WHITE,wide=1.):
	if t<at or t>end+.16:return
	var d=to-from
	var k=rise(t,at,at+.18)
	var span=d.length()*k+60.*wide
	var gone_=ramp(t,end-.06,end+.16)
	var beat=1.+.05*sin(t*61.)
	streak(from,from+d*k,c,30.*wide,1.,0.,1.-gone_)
	prop("fire_breath",from,span,1.,d.angle(),gone_,false,Vector2(.02,.5),Vector2(1.,beat*wide*clampf(330./maxf(span,60.),.55,1.5)),tone)

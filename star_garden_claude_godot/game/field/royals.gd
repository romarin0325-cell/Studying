extends "res://field/crew.gd"
## UR 15명의 필살기. 한 명씩 따로 짠 안무다. 범위 문법은 같고 소품과 박자가 다르다.
## 큰 소품은 되도록 바닥 층에 그려 우리 편을 오래 가리지 않는다.
const INFERNO=Color("ff5418")
const MOON=Color("8f4dff")
const DIVINE=Color("ffc531")
const CRIMSON=Color("f0285a")
const DREAM=Color("22aef2")
const CHERRY=Color("ff5c9a")
const TOXIN=Color("68cf34")
const EARTH=Color("9ccb3c")
const HOLY=Color("ffb41f")
const HOUR=Color("7466ff")
const ABYSS=Color("4d7dff")
const CONTRACT=Color("d42a4c")
const MIDNIGHT=Color("ff74c4")
const SWEET=Color("ff86ba")
const RIMECOURT=Color("58c4ff")

func _draw():
	if not field:return
	if not ground:embers_of_charge()
	else:
		breath_aim()
		if not reduced:own_blessing()
	for i in fx.skills.size():
		e=fx.skills[i]
		t=clock-e.birth
		if t<0. or t>e.life:continue
		var fresh=i==fx.skills.size()-1
		alpha_gain=(1. if e.manual else .88)*(1. if fresh else .72)
		if reduced:quiet()
		else:call(ACTS[e.kind])
	alpha_gain=1.

const ACTS={
	"inferno":&"act_inferno","execute":&"act_execute","goddess":&"act_goddess","dividend":&"act_dividend","echo":&"act_echo","dream":&"act_dream",
	"royal":&"act_royal","venomplague":&"act_venomplague","crush":&"act_crush","ultimate_breath":&"act_ultimate_breath","rewind":&"act_rewind",
	"singularity":&"act_singularity","fortune":&"act_fortune","glassfall":&"act_glassfall","harmony":&"act_harmony","ice_court":&"act_ice_court",
	"vortex":&"act_vortex","combust":&"act_combust","thunder":&"act_thunder","trauma":&"act_trauma","awaken":&"act_awaken","nightmare":&"act_nightmare",
	"lemonade":&"act_lemonade","armageddon":&"act_armageddon","miracle_eclose":&"act_miracle_eclose","expose":&"act_expose","quake":&"act_quake",
	"avalanche":&"act_avalanche","gift":&"act_gift","dragon":&"act_dragon","mirror":&"act_mirror","applebomb":&"act_applebomb","requiem":&"act_requiem",
	"deathhand":&"act_deathhand","starfall":&"act_starfall","freeze":&"act_freeze","march":&"act_march","flurry":&"act_flurry","haste":&"act_haste",
	"plague":&"act_plague","bigshow":&"act_bigshow","roulette":&"act_roulette","solarflare":&"act_solarflare"}

# 움직임 줄이기: 문장과 범위 표시만 제자리에서 켜졌다 꺼진다.
func quiet():
	var a=1.-ramp(t,.45,.95)
	var c=e.color
	if a<=0.:return
	if ground:
		form(HAZE,e.origin+FEET,Vector2(180,96),c,a)
		if e.scope=="zone":zone(e.main,e.cue.get("radius",180.),c,a,1.)
		return
	stamp(atlas.glyphs[e.id].emblem,e.origin-Vector2(0,66),78.,0.,a)
	for m in e.targets:
		var p=focus(m)
		if m.ally:spark(p-Vector2(0,52),14.,c,a)
		else:ring(p,26.,c,a,4.)

# ---- 지크, 라그나로크: 불타는 대검이 전장에 꽂히고 길 전체가 타오른다
func act_inferno():
	var c=INFERNO
	var at=e.peak
	var tip=HEART+Vector2(0,40)
	cast(c)
	sweep(tip,at,c,30.)
	if ground:
		form(HAZE,HEART,980.,Color("6a1006"),gate(t,.05,.30,e.life-.6,e.life-.1))
		var fall=smoothstep(.14,at,t)
		var shade=gate(t,.10,.32,at,at+.18)
		form(HAZE,tip,Vector2(260,67)*(.56+.44*fall),Color("270929"),shade)
		ring(tip,164.-109.*fall,Color("ffcc6d"),shade*.81,3.+fall*3.,.35)
		if t>at:form(CRACK,tip,470.,c,1.-ramp(t,e.life-.45,e.life),rise(t,at,at+.16),ramp(t,at+.25,e.life-.05))
		return
	rush(tip,Color("ffdca6"),.12,at+.02,.36)
	for j in (5 if low else 11):
		var f=ramp(t,.02+j*.016,.30+j*.016)
		var from=axis(j*TAU/11.+.4)*(210.+60.*rand01(e.seed,j))
		streak(e.origin+from,e.origin+from*(1.-f),c,6.,1.,0.,bell(f))
	if t>.12:
		var k=sink(t,.14,at,3.2)
		if t<at:
			for j in 3:
				var g=maxf(0.,k-.10*(j+1))
				prop("zeke_sword",tip-Vector2(0,560.*(1.-g)),216.,.20*ramp(t,.14,.22),0.,.35+.16*j,false,Vector2(.5,.985))
		var shake=Vector2(sin(t*90.)*3.*(1.-ramp(t,at,at+.2)),0) if t>at else Vector2.ZERO
		prop("zeke_sword",tip-Vector2(0,560.*(1.-k))+shake,216.,ramp(t,.12,.2),0.,gone(at+.50,at+.96),false,Vector2(.5,.985))
	if t>at:
		pop(tip,214.,Color("ffa63a"),ramp(t,at,at+.24),e.seed)
		burst_ring(tip,Color("ffd27a"),at,300.,20.)
		spray(tip,e.seed,ramp(t,at,at+.8),22,300.,c,5.,90.)
		drift("flame",c,16,at,e.life,22.,Rect2(0,60,720,720),false)
	along(tip,at,1.10,func(p,_ang,age,i):
		var tall=(86.+34.*rand01(e.seed,i))*rise(age,0.,.13)
		hit_art("fx-hits_a",FLAME,p+Vector2((rand01(e.seed+2,i)-.5)*18.,24.-tall*.5),Vector2(tall*.92,tall*(1.+.07*sin(clock*21.+i*2.))),1.,.06*sin(clock*13.+i),ramp(age,.48,1.10),i%2==1))
	each(func(q,age,j,_m):hit(FLAME,q,age,122.,j,.60,Color.WHITE,true))

# ---- 루나, 루나블레이드: 달 아래에서 적에서 적으로 건너뛰며 벤 뒤 한꺼번에 갈라진다
func act_execute():
	var c=MOON
	cast(c,false)
	var n=e.targets.size()
	var out=e.peak+maxi(0,n-1)*.085+.17
	if ground:
		form(HAZE,HEART,1000.,Color("1c0b46"),gate(t,.0,.2,e.life-.5,e.life-.1))
		prop("luna_moon",Vector2(360,420.+150.*(1.-rise(t,.02,.42))),392.,gate(t,.02,.18,out+.10,e.life-.12),0.,gone(out+.12,e.life-.10))
		return
	var last=e.origin
	for j in n:
		var m=e.targets[j]
		var q=focus(m)
		var age=t-m.at
		var dir=(q-last).normalized() if q.distance_to(last)>4. else Vector2.RIGHT
		var extended=j>=5
		var shade_=Color("ffdea4") if extended else c
		streak(last,q,shade_,15.,ramp(age,-.085,.0),ramp(age,-.02,.15))
		if extended and age>-.04 and age<.32:
			var f=ramp(age,-.04,.32)
			glyph("crescent",q,62.+57.*f,shade_,dir.angle()+f*.72,bell(f))
			spark(q+dir*27.,13.,PEARL,bell(f),dir.angle(),1.7)
		if age>-.05 and age<.20:
			var shade=atlas.pose_frame("luna",2 if dir.x<0 else 3)
			stamp(shade,q-dir*34.*(1.-ramp(age,-.05,.05))-Vector2(0,10),118.,0.,1.-ramp(age,.03,.20),Color(.62,.45,1.25))
		var turn=[-.55,2.45,.7,-2.2,.1][j%5]
		if age>=0. and t<out+.05:
			hit_art("fx-cuts",0,q,168.*(.66+.40*rise(age,0.,.09)),1.,turn,ramp(age,.12,.42),j%2==1)
			stroke(q-axis(turn+.8)*78.,q+axis(turn+.8)*78.,Color("e9dcff"),2.4,1.-ramp(t,out-.03,out+.05))
		if t>=out:
			var k=t-out
			var final_=m.meta.get("execute",false)
			hit_art("fx-cuts",1,q,(196. if final_ else 150.)*(.6+.5*rise(k,0.,.10)),1.,rand01(e.seed,j)*.6,ramp(k,.12,.46))
			pop(q,(104. if final_ else 72.),c,ramp(k,0.,.30),j+e.seed)
		last=q
	if t>out:
		streak(Vector2(-60,HEART.y+150.),Vector2(780,HEART.y-170.),Color("d9c2ff"),20.,rise(t,out-.02,out+.10),rise(t,out+.06,out+.30))

# ---- 자스민, 여신강림: 빛기둥 속에서 날개가 펼쳐지고 적에게는 심판, 아군에게는 축복
func act_goddess():
	var c=DIVINE
	var p=e.origin
	cast(c,false)
	sweep(p,e.peak-.02,c,32.)
	if ground:
		form(HAZE,HEART,1040.,Color("ffe9a8"),gate(t,.08,.4,e.life-.6,e.life-.1)*.55)
		var a=gate(t,.10,.20,e.life-.42,e.life-.04)
		var beat=1.+.055*sin(maxf(0.,t-.5)*8.)
		prop("jasmine_wings",p-Vector2(0,30.+12.*rise(t,.1,.6)),(500.*bloom(.10,.52)),a,0.,gone(e.life-.5,e.life-.05),false,Vector2(.5,.60),Vector2(beat,1.))
		grace(c,e.peak+.02,null)
		return
	column(p+FEET,168.*(1.-.45*ramp(t,.2,e.peak+.4)),700.,c,gate(t,.0,.10,e.peak,e.peak+.42),.86,e.seed)
	each(func(q,age,j,_m):
		if age>=0. and age<.46:column(q+Vector2(0,46),74.,300.,c,gate(age,0.,.03,.16,.46),.9*(1.-.62*ramp(age,.03,.46)),j)
		hit(STAR,q,age,100.,j,.46))
	grace(c,e.peak+.02,atlas.glyphs[e.id].emblem,.03,false)
	drift("feather",Color("fff3cf"),22,.12,e.life,34.)

# ---- 크림슨 퀸, 붉은 조공: 장미가 피고 가시덩굴이 길을 감아 조공을 걷는다
func act_dividend():
	var c=CRIMSON
	cast(c,false)
	sweep(HEART,e.peak-.04,c,28.)
	if ground:
		form(HAZE,HEART,980.,Color("4a0618"),gate(t,.03,.25,e.life-.55,e.life-.1))
		prop("queen_rose",HEART,452.*bloom(.04,.44),gate(t,.04,.14,e.life-.40,e.life-.02),0.,gone(e.life-.52,e.life-.05))
		along(HEART,e.peak-.06,e.life-e.peak,func(p,ang,age,i):hit_art("fx-thorns",5,p,Vector2(112,112)*swell(age,0.,.18),1.,ang,ramp(t,e.life-.42,e.life-.04),i%2==1))
		return
	each(func(q,age,j,_m):
		if age>=0. and age<.56:hit_art("fx-thorns",0,q,112.*(.42+.68*rise(age,0.,.18)),1.,(rand01(j,5)-.5)*.7,ramp(age,.26,.56)))
	drift("petal2",c,20,.05,e.life,22.)
	# 20골드 한 줄기. 걷은 만큼만 보여 준다.
	var from=e.origin-Vector2(0,44)
	var purse=Vector2(150,-40)
	for j in 6:
		var f=ramp(t,.40+j*.045,.92+j*.045)
		if f<=0. or f>=1.:continue
		var u=f*f*(3.-2.*f)
		var bow=from.lerp(purse,.35)+Vector2(80.-j*26.,-190.)
		var q=from.lerp(bow,u).lerp(bow.lerp(purse,u),u)
		glyph("coin",q,Vector2(34.*maxf(.22,absf(cos(f*11.+j))),34.),AMBER,0.,1.)
		if j%2==0:spark(q-Vector2(0,4),9.,Color("fff0b0"),bell(f))

# ---- 루미, 꿈의 메아리: 꿈별이 종처럼 두 번 울리고, 리본을 단 작은 별이 저마다에게 날아간다. 닿은 동료는 잔상이 겹쳐 번진다
const REPLY=.24
func act_echo():
	var c=DREAM
	var pink=Color("ff9ed2")
	var at=e.peak
	cast(c,false)
	var list=kin()
	var seat=e.origin-Vector2(0,112.)
	if ground:
		form(HAZE,HEART,1000.,Color("0a2f6b"),gate(t,.02,.25,e.life-.5,e.life-.05))
		for j in 2:
			var from=at-.16+j*REPLY
			var k=ramp(t,from,from+.58)
			if k<=0. or k>=1.:continue
			ring(e.origin,20.+470.*rise(k,0.,1.),[c,pink][j],1.-k*k,lerpf([30.,20.][j],2.,rise(k,0.,1.)))
		for j in list.size():
			var age=t-at-.12-j*.045
			# 메아리. 한 번은 또렷하게, 한 번은 늦고 옅게 좌우로 벌어진다.
			for n in 2:
				var k=ramp(age,n*REPLY,.44+n*REPLY)
				if k<=0. or k>=1.:continue
				var off=(12.+30.*rise(k,0.,1.))*(1.+.3*n)
				for side in [-1.,1.]:ghost(list[j].uid,Vector2(side*off,-6.*k),1.+.10*k,[c,pink][n],(1.-k)*[.92,.66][n])
		grace(c,at+.12,null,.045)
		return
	var a=gate(t,.03,.10,at+.30,at+.54)
	var swing=0.
	for n in 2:
		var age=t-at+.16-n*REPLY
		if age>0.:swing+=sin(age*21.)*exp(-age*5.)*(.30-.10*n)
	var beat=1.+.16*bell(t,at-.18,at-.02)+.10*bell(t,at+.06,at+.24)
	form(HAZE,seat,250.,c,a*.8)
	prop("dream_star",seat-Vector2(0,26.*sink(t,at+.16,at+.54)),200.*bloom(.03,.26)*beat,a,swing,ramp(t,at+.26,at+.56))
	for j in list.size():
		var from=at-.18+j*.045
		var f=ramp(t,from,from+.30)
		var q=focus(list[j])-Vector2(0,52)
		var bend=(q-seat).orthogonal().normalized()*(92. if j%2 else -92.)-Vector2(0,40.)
		if f>0.:
			var fade=1.-ramp(t,from+.36,from+.62)
			var tail=ramp(t,from+.13,from+.56)
			if tail<f:trail(curve(seat,q,bend,tail,f),[c,pink][j%2],27.,fade)
		if f>0. and f<1.:
			var now=seat.lerp(q,f)+bend*(4.*f*(1.-f))
			form(HAZE,now,86.,[c,pink][j%2],.9)
			glyph("star",now,46.,[c,pink][j%2],t*12.+j)
		var age=t-from-.30
		if age>=0. and age<.95:
			spark(q,40.*(1.-ramp(age,0.,.22)),c.lightened(.4),1.-ramp(age,.08,.22))
			prop("dream_star",q-Vector2(0,6.+5.*sin(age*6.)),66.*swell(age,0.,.20),1.-ramp(age,.60,.95),sin(age*8.)*.12*(1.-age))

# ---- 루미 5성, 꿈의 형태: 밤하늘이 열리고 네 번의 별물결이 적을 친다. 물결은 dreamPhase가 그린다
const WAVES=[Color("22aef2"),Color("ff86c8"),Color("9a7bff"),Color("ffc93d")]
func act_dream():
	var c=DREAM
	cast(c)
	var a=gate(t,.02,.25,e.life-.36,e.life)
	if ground:
		form(HAZE,HEART,1100.,Color("241058"),a)
		glyph("circle",HEART,560.*bloom(.05,.45),Color("8a6bff"),t*.35,a)
		glyph("circle",HEART,360.*bloom(.12,.52),c,-t*.6,a*.9)
		# 물결이 지나간 자리는 색이 남아 겹겹이 짙어지고, 마지막 물결 뒤에 한꺼번에 걷힌다.
		var beats=D.B.F.RUMI_DREAM.phases
		for j in beats.size():
			var age=t-beats[j].at/e.pace
			if age<=0.:continue
			var out=rise(age,0.,.62)
			tide(HEART,34.+640.*out,WAVES[j],a,lerpf(90.,64.,out),[.34,.42,.50,.66][j])
		return
	var seat=Vector2(360,250.-20.*rise(t,.1,1.4))
	# 마지막 물결 직전에 별이 판 가운데로 내려온다. 터지는 장면은 dreamPhase가 이어 그린다.
	var blow=e.life-.45
	var fall=sink(t,blow-.24,blow)
	var star=seat.lerp(HEART,fall)
	form(HAZE,star,340.,Color("ff9ad8"),a)
	if t<blow+.10:
		if fall>.02:
			for j in 4:glyph("star",seat.lerp(HEART,maxf(0.,fall-.09*(j+1))),64.-11.*j,[c,Color("ff8ed2")][j%2],t*9.+j,fall*(.8-.17*j))
		prop("dream_star",star,(196.+54.*ramp(t,.3,2.1)-46.*fall)*bloom(.05,.36)*(1.+.05*sin(t*7.)),1. if fall>0. else a,sin(t*1.7)*.10+fall*TAU*.5*(1.-fall))
	for j in (6 if low else 14):
		var th=j*TAU/14.+t*(.8+.2*(j%3))
		var r=170.+110.*rand01(e.seed,j)+22.*sin(t*2.+j)
		var q=HEART+Vector2(cos(th)*r*1.18,sin(th)*r*.95)
		glyph("butterfly",q,Vector2(34.*(.35+.65*absf(sin(t*13.+j*2.))),34.),[c,Color("ff8ed2"),Color("a88bff")][j%3],sin(t*3.+j)*.4,a)

# ---- 체리프린스, 체리블로섬: 꽃잎이 칼끝에 모이고 한 명을 크게 벤다
func act_royal():
	var c=CHERRY
	cast(c)
	var p=focus(e.targets[0]) if e.targets else e.main
	var at=e.peak
	if ground:
		form(HAZE,p,330.,c,gate(t,.02,.12,at+.4,e.life-.1))
		if t>at:burst_ring(p,c,at,176.,24.)
		return
	lock(p,c,0.,at,60.)
	for j in (8 if low else 18):
		var f=ramp(t,j*.006,at-.02)
		var from=e.origin+axis(j*2.399)*(150.+90.*rand01(e.seed,j))
		var q=from.lerp(e.origin-Vector2(0,34),f*f)
		glyph("petal",q,Vector2(15,24),c,j+f*6.,gate(f,0.,.1,.86,1.))
	var dir=(p-e.origin).normalized()
	streak(e.origin,p+dir*90.,c,26.,ramp(t,at-.09,at),ramp(t,at-.03,at+.16))
	if t>=at:
		var k=t-at
		stamp(atlas.pose_frame("cherry_prince",2 if dir.x<0 else 3),p+dir*78.-Vector2(0,8),122.,0.,1.-ramp(k,.10,.34),Color(1.2,.78,1.0))
		# 초승달의 배가 적을 지나가고 꼬리는 전장 안쪽으로 흐른다. 아래쪽 길에서는 꼬리가 위로 가게 돌린다.
		var left=p.x<HEART.x
		var low_road=p.y>600.
		var turn=(-PI*.5 if left else PI*.5) if low_road else 0.
		smite(p,236.,c,ramp(k,-.02,.30),e.seed,Vector2(1.,.50),-.62 if not left else .62)
		prop("cherry_slash",p,360.+70.*rise(k,0.,.12),1.,turn,ramp(k,.26,.74),left,Vector2(.74,.50))
		# 한 박자 뒤 반대로 긋는 두 번째 칼
		if k>.07:slash(p,150.+24.*rise(k,.07,.2),turn+(2.5 if left else .65),Color("ffd3e6"),ramp(k,.07,.16),ramp(k,.26,.60),1.,left)
		pop(p,124.,c,ramp(k,0.,.28),e.seed)
		for j in (10 if low else 26):
			var d=axis(j*2.399+e.seed)
			var u=rise(k,0.,.9)
			var q=p+d*(30.+230.*rand01(e.seed+3,j))*u+Vector2(sin(k*7.+j)*16.,110.*k*k)
			glyph("petal",q,Vector2(18.*(.4+.6*absf(sin(k*8.+j))),27.),c.lerp(PEARL,.4*rand01(j,2)),k*6.+j,1.-ramp(k,.55,1.0))

# ---- 베놈, 플래이그: 독백합이 피고 뿌리가 길을 따라 번진다
func act_venomplague():
	var c=TOXIN
	cast(c)
	sweep(HEART,e.peak-.04,c,22.)
	if ground:
		form(HAZE,HEART,1000.,Color("0f3316"),gate(t,.03,.25,e.life-.5,e.life-.05))
		prop("venom_lily",HEART,446.*bloom(.06,.50),gate(t,.05,.16,e.life-.42,e.life-.02),0.,gone(e.life-.5,e.life-.05))
		along(HEART,e.peak-.05,e.life-e.peak+.05,func(p,_ang,age,i):form(PUFF,p,Vector2(142,118),Color("4fae38"),.70,ramp(age,.30,1.0),fposmod(i*.31,1.)))
		return
	along(HEART,e.peak-.05,.95,func(p,ang,age,i):hit_art("fx-thorns",5,p,Vector2(104,104)*swell(age,0.,.18),1.,ang,ramp(age,.55,.95),i%2==0,Color(.55,.95,.45)),2)
	each(func(q,age,j,_m):
		if age>=0. and age<.60:hit_art("fx-thorns",1,q-Vector2(0,6),104.*(.4+.7*rise(age,0.,.2)),1.,0.,ramp(age,.32,.60),j%2==1)
		hit(VENOM,q,age-.05,92.,j,.42))

# ---- 베히모스, 대지분쇄: 포효 뒤 거대한 앞발이 세 번 내리찍는다. 한 번 한 번은 crushPhase가 그린다
func act_crush():
	var c=EARTH
	cast(c)
	if ground:
		var a=gate(t,.02,.2,e.life-.4,e.life)
		form(HAZE,HEART,940.,Color("2c2a08"),a)
		var k=ramp(t,.05,.42)
		if k>0. and k<1.:tide(e.origin+FEET,30.+150.*rise(k,0.,1.),Color("ffd36a"),1.-k*k,38.,.2)
		form(CRACK,e.origin+FEET,210.,c,1.-ramp(t,.9,1.3),rise(t,.06,.2),ramp(t,.2,1.1))
		return
	rush(e.origin,Color("fff1b4"),.02,.26,.20)

# ---- 황금용, 얼티밋브레스: 용이 솟구쳐 포효하고 5초 동안 빛을 모은다. 숨결은 bursts의 breathOut이 그린다
func act_ultimate_breath():
	var c=HOLY
	cast(c,false)
	var k=ramp(t,.0,1.20)
	var focus_=charge_position(e.origin)
	if ground:
		form(HAZE,e.origin,Vector2(460,460),Color("905116"),bell(k)*.64)
		form(VORTEX,e.origin+Vector2(0,20),Vector2(238.,88.),c,bell(k),rise(k,0.,.43),k)
		return
	for j in (5 if low else 11):
		var u=ramp(t,.012*j,.66+j*.038)
		if u>=1.:continue
		var heading=axis(j*2.399+u*3.6)
		var pos=focus_+heading*(142.-125.*u)+Vector2(0.,98.*(1.-u))
		spark(pos,4.+5.*u,c,bell(u),heading.angle(),1.6)
		spark(pos-heading.orthogonal()*9.,2.8,PEARL,bell(u))

# 한 동료에게만 걸린 강화는 그 동료의 발밑에서만 돈다.
func own_blessing():
	for key in fx.Score.OWN:
		var left=field.s.buffs.get(key,0.)
		if left<=0.:continue
		var row=fx.Score.OWN[key]
		var top=null
		for i in D.B.CELLS:
			var u=field.s.board[i]
			if not u or u.hero!=row[0]:continue
			if key=="midnight":
				if top==null or u.rank>field.s.board[top].rank:top=i
			else:orbit(D.cell(i),row[1],left)
		if top!=null:orbit(D.cell(top),row[1],left)

func orbit(p,c,left):
	var a=1. if left>1.2 else .35+.65*absf(sin(clock*9.))
	var foot=p+Vector2(0,27)
	form(HAZE,foot,Vector2(116,64),c,.75*a)
	form(ORBIT,foot,Vector2(92,46),c,a,fposmod(clock*.7,1.),.42)
	form(ORBIT,foot,Vector2(92,46),c,a,fposmod(clock*.7+.5,1.),.42)

# 힘을 모으는 5초 동안 숨결이 떨어질 자리를 미리 비춘다. 규칙과 같은 계산으로 가장 붐비는 곳을 따라간다.
var aim
var aim_goal
var aim_due=0.
var aim_clock=0.
func breath_aim():
	var charge=field.s.goldCharge
	if not charge:
		aim=null
		aim_due=0.
		return
	var R=D.B.F.GOLD_DRAGON.radius
	if clock>=aim_due:
		aim_due=clock+.10
		var centre=field.b.area_targets(R).centre
		aim_goal=D.road(centre.progress) if centre else null
	var dt=clampf(clock-aim_clock,0.,.1)
	aim_clock=clock
	if aim_goal==null:
		aim=null
		return
	aim=aim_goal if aim==null or reduced else aim.lerp(aim_goal,1.-exp(-7.*dt))
	var k=clampf(1.-(charge.ends-field.s.time)/D.B.F.GOLD_DRAGON.charge,0.,1.)
	zone(aim,R,HOLY,ramp(k,.02,.16)*lerpf(.51,.80,k)*(1.-.38*smoothstep(.85,1.,k)),k,0.)

# 모으는 동안 계속 보이는 빛. 얼마나 찼는지가 구슬 크기로 보인다.
func embers_of_charge():
	var charge=field.s.goldCharge
	if not charge or reduced:return
	for uid in field.actors.poses:
		var item=field.actors.poses[uid]
		if not item.charge:continue
		var k=clampf(1.-(charge.ends-field.s.time)/D.B.F.GOLD_DRAGON.charge,0.,1.)
		var seat=charge_position(item.cell)
		var phase=(field.s.time-charge.started)
		var pulse=1.+.064*sin(phase*7.+k*k*13.)
		var r=(25.+31.*k)*(1.-.23*smoothstep(.92,1.,k))*pulse
		var glow=smoothstep(.71,1.,k)
		mist(seat,Vector2(4.,4.)*r,HOLY,.64+.28*k)
		form(VORTEX,seat,Vector2(2.6,2.4)*r,HOLY,.72+.28*k,.64+.36*k,fposmod(phase*.21+k*k,1.))
		spark(seat,r*.50,PEARL,.90,phase*.82,1.14)
		spark(seat,r*.37,BRIGHT,glow,0.,1.53)
		for j in (5 if low else 12):
			var phase_=phase*.67+k*k*2.1+j*.38197
			var f=fposmod(phase_,1.)
			var dir=axis(j*2.399+f*1.9+floorf(phase_))
			var q=seat+dir*(r*.23+104.*(1.-f))
			spark(q,2.+4.*f,HOLY,bell(f),dir.angle(),.68)
			streak(q+dir*13.*(1.-f),q,PEARL,2.2,1.,0.,bell(f)*.88)
		if glow>.01:
			var intake=1.-smoothstep(.77,1.,k)
			form(VORTEX,seat,Vector2(184.,85.)*(.40+.60*intake),HOLY,glow*.80,1.-intake,fposmod(phase*.6,1.))

# ---- 타임룰러, 아직 오지 않은 순간: 거대한 시계가 거꾸로 돌고 적들이 지나온 길로 되돌아간다
func act_rewind():
	var c=HOUR
	cast(c)
	var a=gate(t,.03,.18,e.life-.40,e.life-.03)
	var turn=-(rise(t,.16,e.peak+.30))*TAU*3.
	if ground:
		form(HAZE,HEART,1020.,Color("16124a"),gate(t,.02,.2,e.life-.45,e.life-.05))
		prop("time_clock",HEART,500.*bloom(.03,.36),a,0.,gone(e.life-.48,e.life-.05))
		clock_hands(HEART,500.*.36,c,-PI*.5+turn,-PI*.5+turn/12.*3.,a*(1.-gone(e.life-.45,e.life-.2)))
		var k=ramp(t,.10,e.peak+.1)
		if k>0. and k<1.:
			# 시간이 감기듯 두 줄기 빛이 시계를 거꾸로 돌며 안으로 말려든다.
			for j in 2:form(ORBIT,HEART,2.22*(lerpf(410.,250.,k)-j*34.),c,bell(k),fposmod(-k*1.35+j*.5,1.),.34,0.,true)
		return
	each(func(q,_age,j,m):
		if not m.meta.has("p0"):return
		var now=field.actors.enemies.get(m.uid)
		var goal=D.B.PATH_LENGTH
		var target_=now.mob.progress if now else m.meta.p0
		var show_=gate(t,.10,.20,e.peak,e.peak+.42)
		for s in (3 if low else 6):
			var f=(s+fposmod(t*3.,1.))/6.
			var pr=lerpf(m.meta.p0,target_,f)
			var p=D.road(clampf(pr,0.,goal))-Vector2(0,18)
			glyph("clock",p,38.*(1.-.4*f),c.lightened(.2*f),-t*6.,show_*(1.-f*.5))
		,.55,.9)
	var hop=rise(t,.05,.3)
	var flip=PI*smoothstep(e.peak-.18,e.peak+.04,t)
	prop("rewind_gear",e.origin-Vector2(0,104.+10.*hop),92.*bloom(.04,.28),gate(t,.04,.12,e.peak+.30,e.peak+.60),flip)
	each(func(q,age,j,_m):
		if age>=0. and age<.40:
			pop(q,60.,c,ramp(age,0.,.34),j)
			glyph("gear",q,92.*(.5+.6*rise(age,0.,.2)),c,-age*7.,1.-ramp(age,.14,.40)))

# ---- 은하고래, 별바다의 중심: 은하가 열리고 고래가 헤엄쳐 들어가 별이 터진다
func act_singularity():
	var c=ABYSS
	var p=e.main
	var at=e.peak
	cast(c)
	if ground:
		form(HAZE,p,1150.,Color("060b34"),gate(t,.02,.25,e.life-.5,e.life-.05))
		var spin=t*1.1+sink(t,.2,at,2.)*2.2
		var size=372.*bloom(.05,.42)*(1.-.34*bell(t,at-.12,at+.06))
		prop("galaxy",p,size,gate(t,.05,.15,e.life-.36,e.life-.02),spin,gone(e.life-.46,e.life-.04))
		for j in 2:
			var f=ramp(t,.12+j*.16,at)
			form(ORBIT,p,2.22*lerpf(690.-j*110.,60.,f*f),c,.50*bell(f),fposmod(t*(.55+.5*f)+j*.5,1.),.38)
		current(e.cue.get("well",D.B.PATH_LENGTH),Color("5a78ff"),gate(t,.05,.22,at-.04,at+.16),"dust")
		# 분홍이 푸른 앞선 바로 뒤에 붙어 한 겹으로 퍼진다.
		if t>at:tide(p,(t-at)*SPEED*.93,Color("ff9fdc"),1.-ramp(t,at+.10,at+.52),120.)
		sweep(p,at,c,24.)
		return
	if t<at+.10:
		var k=smoothstep(.08,at,t)
		var side=1. if p.x<460. else -1.
		var a0=p+Vector2(420.*side,-250.)
		var a1=p+Vector2(40.*side,-430.)
		var u=k
		var q=a0.lerp(a1,u).lerp(a1.lerp(p,u),u)
		var next_=a0.lerp(a1,minf(1.,u+.02)).lerp(a1.lerp(p,minf(1.,u+.02)),minf(1.,u+.02))
		var ang=(next_-q).angle()
		var tilt=ang-PI if side>0. else ang
		if k>=1.:tilt=PI*-.5 if side>0. else PI*.5
		var dive=1.-.72*ramp(t,at-.22,at+.02)
		form(HAZE,q,330.*dive,c,.8*ramp(t,.08,.2))
		prop("whale",q,372.*dive*bloom(.06,.34),gate(t,.06,.16,at-.02,at+.10),tilt,0.,side<0.,Vector2(.42,.5),Vector2(1.,1.+.03*sin(t*8.)))
		for j in 8:
			var f=maxf(0.,u-.05*(j+1))
			var tail=a0.lerp(a1,f).lerp(a1.lerp(p,f),f)
			spark(tail+Vector2(sin(j*7.)*22.,cos(j*5.)*18.),(11.-j)*dive,Color("cfe2ff"),ramp(t,.1,.2))
	if t>=at:
		var k=t-at
		pop(p,270.*(.75+.25*rise(k,0.,.1)),Color("7fa4ff"),ramp(k,0.,.34),e.seed)
		smite(p,300.,Color("ffb8ea"),ramp(k,-.03,.5),e.seed)
		spray(p,e.seed,ramp(k,0.,.9),26,360.,Color("9dbbff"),5.,0.)
	each(func(q,age,j,_m):hit(STAR,q,age,104.,j,.50))

# ---- 둠, 왕궁의 암거래: 금화가 튀어 오르고 단검이 꿰뚫은 뒤 모든 적에게 단검이 내린다
func act_fortune():
	var c=CONTRACT
	var at=e.peak
	cast(c)
	sweep(HEART,at-.04,c,26.)
	if ground:
		form(HAZE,HEART,1000.,Color("240a2c"),gate(t,.03,.25,e.life-.5,e.life-.05))
		return
	var coin=e.origin.lerp(HEART,rise(t,.05,.34))-Vector2(0,150.*bell(t,.05,.40))
	var stab=at-.18
	if t<e.life-.2:
		var turn=absf(cos(ramp(t,.05,stab)*PI*5.))
		var size=lerpf(60.,232.,rise(t,.05,.36))
		var a=ramp(t,.05,.09)
		prop("doom_coin",coin,size,a,.12*bell(t,stab,stab+.16),gone(at+.12,at+.56),false,Vector2(.5,.5),Vector2(maxf(.10,turn) if t<stab else 1.,1.))
		if t>stab-.12:
			var k=sink(t,stab-.12,stab,2.)
			var tip=HEART+Vector2(330,-420)*(1.-k)
			prop("doom_dagger",tip,64.,ramp(t,stab-.12,stab-.08),PI+atan2(330.,420.),gone(at+.16,at+.56),false,Vector2(.5,.30))
		if t>stab:pop(HEART,150.,AMBER,ramp(t,stab,stab+.26),e.seed)
	each(func(q,age,j,_m):
		var lean=(rand01(e.seed,j)-.5)*.7
		var dir=Vector2.UP.rotated(lean)
		if age>-.14 and age<.30:
			var k=sink(age,-.14,0.,1.8)
			prop("doom_dagger",q+dir*260.*(1.-k)+Vector2(0,8),32.,ramp(age,-.14,-.10),lean+PI,ramp(age,.12,.30),false,Vector2(.5,.04))
		if age>=0. and age<.44:
			hit_art("fx-cuts",1,q,132.*(.6+.45*rise(age,0.,.10)),1.,rand01(j,6)*.7,ramp(age,.14,.44),false,Color(1.3,.42,.62))
			pop(q,58.,c,ramp(age,0.,.28),j)
		,.46,.16)
	# 더 센 계약일수록 금화가 더 튄다
	var extra=2+int(e.cue.get("bonus",0))*2
	for j in extra:
		var k=ramp(t,stab+j*.02,stab+.62+j*.02)
		if k<=0. or k>=1.:continue
		var d=Vector2((rand01(e.seed+7,j)-.5)*420.,-220.-120.*rand01(e.seed+8,j))
		glyph("coin",HEART+d*k+Vector2(0,430.*k*k),Vector2(26.*maxf(.2,absf(cos(k*14.+j))),26.),AMBER,0.,1.-ramp(k,.7,1.))

# ---- 신데렐라, 자정의 기적: 시계가 열두 시를 치면 유리 구두가 깨져 모든 적에게 쏟아진다
func act_glassfall():
	var c=MIDNIGHT
	var at=e.peak
	cast(c,false)
	sweep(HEART,at,c,34.)
	if ground:
		form(HAZE,HEART,1020.,Color("1d1150"),gate(t,.02,.2,e.life-.5,e.life-.05))
		var a=gate(t,.02,.14,at+.34,e.life-.2)
		prop("time_clock",HEART,470.*bloom(.02,.30),a,0.,gone(at+.24,at+.74),false,Vector2(.5,.5),Vector2.ONE,Color(1.08,.82,1.04))
		var k=smoothstep(.06,at-.10,t)
		clock_hands(HEART,470.*.36,c,-PI*.5-TAU*(1.-k)*1.0,-PI*.5-TAU/12.*(1.-k)*2.,a*(1.-gone(at+.2,at+.5)))
		return
	if t<at:
		var lift=rise(t,.12,.42)
		var ringing=1.+.05*bell(t,at-.12,at)
		form(HAZE,HEART-Vector2(0,40),320.,c,ramp(t,.14,.3))
		prop("glass_slipper",HEART-Vector2(0,34.*lift),246.*bloom(.12,.40)*ringing,ramp(t,.12,.2),-.10+.06*sin(t*5.))
		for j in 5:spark(HEART+Vector2(cos(j*2.4+t)*120.,-40.+sin(j*3.1+t)*70.),14.*bell(fposmod(t*2.+j*.21,1.)),PEARL,ramp(t,.2,.3))
	else:
		var k=t-at
		smite(HEART,262.,Color("ffc4ea"),ramp(k,-.03,.38),e.seed)
		prop("glass_shards",HEART,240.+470.*rise(k,0.,.5),1.-ramp(k,.20,.42),k*.35,ramp(k,.12,.55))
		for j in (10 if low else 24):
			var d=axis(j*2.399+e.seed)
			var f=rise(k,0.,.62)
			var q=HEART+d*(70.+300.*rand01(e.seed+3,j))*f+Vector2(0,70.*k*k)
			var n=20.+22.*rand01(e.seed+7,j)
			glyph("glass",q,Vector2(n*(.35+.65*absf(sin(k*6.+j))),n),[Color("ffb0e2"),Color("a9e4ff"),PEARL][j%3],k*5.+j,1.-ramp(k,.34,.70))
	each(func(q,age,j,_m):
		if age>=0. and age<.48:
			hit(STAR,q,age,94.,j,.46,Color(1.05,.86,1.12))
			for m in 3:glyph("glass",q+axis(m*2.1+j)*(12.+52.*rise(age,0.,.4))+Vector2(0,40.*age),26.,Color("9fdcff"),age*9.+m,1.-ramp(age,.22,.46)))
	# 강화는 신데렐라 자신에게만 걸린다
	if t>at+.10:
		glyph("crown",e.origin-Vector2(0,96.),44.*bloom(at+.10,at+.34),Color("ffd76a"),0.,gate(t,at+.10,at+.16,e.life-.35,e.life-.05))
	drift("star",Color("ffd7ef"),16,at,e.life,20.)

# ---- 하모니어스, 디저트 앙상블: 디저트 탑이 통통 튀다가 갈라져 저마다의 자리로 배달되고, 남은 디저트는 둥글게 행진한다
func act_harmony():
	var c=SWEET
	var mint=Color("5fd8b0")
	var at=e.peak
	cast(c,false)
	var foot=HEART+Vector2(0,148.)
	var list=kin()
	if ground:
		form(HAZE,HEART,960.,Color("ffc6df"),gate(t,.03,.2,e.life-.5,e.life-.05)*.7)
		var k=ramp(t,at-.06,at+.92)
		if k>0. and k<1.:
			var r=52.+300.*rise(k,0.,1.)
			var n=10 if low else 20
			ring(HEART,r,mint,(1.-k)*.9,lerpf(12.,2.,rise(k,0.,1.)))
			for j in n:
				var th=j*TAU/n+1.3*rise(k,0.,1.)
				var q=HEART+axis(th)*r
				var hop=absf(sin(k*13.+j*1.7))
				stamp(atlas.symbols[Library.SWEETS[[7,10,8,4][j%4]]],q-Vector2(0,12.*hop*(1.-k)),52.*swell(k,0.,.18),sin(k*11.+j)*.22,gate(k,0.,.08,.62,1.))
		# 탑은 우리 편 뒤에 서고, 두 번 통통 튄 뒤 갈라진다.
		var grow=ramp(t,.05,.26)
		if grow>0. and t<at+.44:
			var squash=1.+.24*sin(grow*PI*2.2)*(1.-grow)-.16*bell(t,at-.22,at-.08)+.14*bell(t,at-.10,at+.06)
			prop("dessert_tower",foot,226.*rise(t,.05,.20),1.,.022*sin(t*8.),gone(at+.06,at+.42),false,Vector2(.5,.985),Vector2(1./squash,squash))
		grace(c,at+.22,null,.045,false)
		return
	for j in list.size():
		var from=at-.04+j*.045
		var f=ramp(t,from,from+.34)
		if f<=0.:continue
		var q=focus(list[j])-Vector2(0,46)
		var start=foot-Vector2([-34.,30.,-12.,38.,-40.][j%5],[92.,104.,196.,206.,290.][j%5])
		var bend=Vector2([-84.,84.][j%2],-120.)
		# 지나간 자리에는 색색의 스프링클이 흩뿌려진다.
		for m in (4 if low else 9):
			var g=ramp(t,from,from+.34)-.055*(m+1)
			if g<=0.:continue
			var age=t-from-g*.34
			var way=axis(j*2.1+m*2.4)
			var speck=start.lerp(q,g)+bend*(4.*g*(1.-g))+way*(6.+30.*age)+Vector2(0,120.*age*age)
			form(0,speck,Vector2(13.,5.4),SPRINKLE[(j+m)%5],1.-ramp(age,.10+.03*m,.34+.03*m),0.,0.,m*1.3+age*5.)
		var age=t-from-.34
		var sweet=atlas.symbols[Library.SWEETS[[0,2,5,3,4,1,7][j%7]]]
		if age<0.:stamp(sweet,start.lerp(q,f)+bend*(4.*f*(1.-f)),62.,(1.-f)*5.*(1. if j%2 else -1.),1.)
		elif age<.80:
			var land=bell(age,0.,.16)
			ring(q,14.+38.*rise(age,0.,.30),[c,mint,Color("ffc65e")][j%3],1.-ramp(age,.08,.32),9.*(1.-ramp(age,0.,.32))+1.)
			confetti(q,age,8,e.seed+j,58.,SPRINKLE)
			stamp(sweet,q+Vector2(0,5.*land-4.*sin(age*7.)),Vector2(66.*(1.+.24*land),66.*(1.-.22*land)),0.,1.-ramp(age,.54,.80))

const SPRINKLE=[Color("ffffff"),Color("ff6fa8"),Color("46d3a4"),Color("ffc93f"),Color("7fb8ff")]

# ---- 빙결의마녀, 빙궁의 칙령: 바닥이 얼어붙고 빙궁이 솟으며 길을 따라 얼음 가시가 돋는다
func act_ice_court():
	var c=RIMECOURT
	var at=e.peak
	var gate_=HEART+Vector2(0,96)
	cast(c)
	sweep(HEART,at-.02,c,30.)
	if ground:
		form(HAZE,HEART,1050.,Color("0d2f7a"),gate(t,.02,.2,e.life-.5,e.life-.05))
		form(RIME,HEART,Vector2(1000,1000),c,.62*gate(t,.08,.16,e.life-.3,e.life-.01),rise(t,.08,at+.20)*.92,ramp(t,e.life-.6,e.life))
		var up=rise(t,.16,at-.04)
		if up>0.:prop("ice_palace",gate_,452.,gate(t,.16,.22,e.life-.4,e.life-.02),0.,gone(e.life-.5,e.life-.05),false,Vector2(.5,.97),Vector2(1.,maxf(.02,up*(1.+.10*bell(t,at-.16,at+.06)))))
		return
	along(HEART,at-.04,.92,func(p,_ang,age,i):hit_art("fx-hits_a",ICE,p+Vector2(0,20.-26.*rise(age,0.,.10)),Vector2(92,104)*Vector2(1.,rise(age,0.,.12)),1.,0.,ramp(age,.50,.92),i%2==1),2)
	each(func(q,age,j,_m):hit(ICE,q,age,116.,j,.56,Color.WHITE,true))
	drift("rime",Color("e2f5ff"),24,.05,e.life,20.)
	if t>at:
		pop(gate_-Vector2(0,150.),150.,Color("a6e2ff"),ramp(t,at,at+.30),e.seed,.9)

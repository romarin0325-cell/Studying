extends "res://field/brush.gd"
## 필살기의 공통 문법. 보는 사람이 "누가, 어디까지, 무엇을" 했는지 한눈에 읽게 한다.
##   모든 적 = 시전자에게서 퍼지는 파도가 길을 훑고, 지나간 적마다 같은 표식이 터진다
##   아군 전체 = 칸이 물들고, 아군마다 같은 문장이 내려앉고, 강화가 끝날 때까지 칸 묶음에 띠가 남는다
##   범위 = 실제 반경의 원이 먼저 차오르고 그 안에서 터진다
##   한 명 = 조준이 조여든 뒤 한 번 크게 맞는다
## 같은 문법을 등급에 따라 크기와 길이만 다르게 쓴다. 두 층(바닥, 앞)이 같은 코드를 나눠 그린다.
const SPEED=1500.
const FEET=Vector2(0,40)
# 타격 그림 번호
const FLAME=0
const ICE=1
const BOLT=2
const ROCK=3
const VENOM=4
const STAR=5
const VOID=6
const WATER=7
const PETAL=8
const GIFT_OPEN=.12
static var lane=[]
var ground=false
var e:Dictionary
var t=0.

static func lanes():
	if lane.is_empty():
		for i in 30:
			var raw=D.B.path_point(37.+i*74.)
			lane.append([D.lane_point(raw),raw.angle])
	return lane

func focus(entry):
	if entry.ally:
		var actor=field.actors.poses.get(entry.uid)
		return actor.cell-Vector2(0,13) if actor else entry.to
	var mob=field.actors.enemies.get(entry.uid)
	return mob.mid if mob else entry.to

func foes():
	return e.targets.filter(func(m):return not m.ally)

func kin():
	return e.targets.filter(func(m):return m.ally)

## 등급: 0 C, 1 R, 2 SR, 3 UR
func tier():
	return e.tier

# 시전 순간. 발밑의 문양과 모여드는 빛, 머리 위의 문장이 "이 동료가 썼다"를 말한다.
func cast(hue,crest=true):
	var n=e.tier
	var on=gate(t,0.,.06,.30+.10*n,.58+.14*n)
	if on<=0.:return
	var foot=e.origin+FEET
	var open=swell(t,0.,.24)
	if ground:
		form(HAZE,foot,Vector2(210.,112.)*(.75+.13*n),hue,on*.9)
		glyph("circle",foot,Vector2(1.,.46)*(108.+30.*n)*open,hue,0.,on)
		ring(foot,(46.+15.*n)*open,hue,on,3.6,.46)
		var out=rise(t,.04,.44)
		ring(foot,30.+(74.+34.*n)*out,hue,(1.-ramp(t,.10,.46)),12.*(1.-out)+1.,.46)
		return
	var charge=gate(t,0.,.05,e.peak*.55,e.peak*.92)
	for i in (3 if low else 5+2*n):
		var theta=i*TAU/(5.+2.*n)+rand01(e.seed,i)
		var f=fposmod(t*2.4+rand01(e.seed+9,i),1.)
		var at=e.origin+axis(theta)*(92.+12.*n)*(1.-f)
		streak(at+axis(theta)*26.*(1.-f),at,hue,4.2,1.,0.,charge*bell(f))
	if crest:
		var lift=rise(t,0.,.34)
		var seat=e.origin-Vector2(0,60.+12.*lift)
		var size=(58.+9.*n)*swell(t,0.,.26)
		var a=gate(t,0.,.05,.34+.09*n,.52+.11*n)
		form(HAZE,seat,size*1.7,hue,a*.8)
		stamp(atlas.glyphs[e.id].emblem,seat,size,0.,a)

# 바닥을 훑고 지나가는 충격파. 앞선의 위치가 곧 맞는 시각이다.
func sweep(from,at,c,w=24.,reach=.60):
	if not ground:return
	var age=t-at
	if age<=0. or age>=reach:return
	var k=age/reach
	# 앞선은 한 겹만 둔다. 겹치면 같은 자리가 1초에 여러 번 번쩍인다(WCAG 2.3.1은 세 번까지 허용한다).
	tide(from,age*SPEED,c,1.-k*k,w*2.1)

# 길바닥이 통째로 흐르는 물살. 맨 뒤의 적부터 빨려드는 자리까지 이어져, 모두 끌려간다는 것이 보인다.
# mote가 있으면 물살 위로 알갱이가 함께 흐른다.
const CORNERS=[568.,1110.,1678.]
func current(to,c,a,mote="",w=100.):
	var from=to
	for m in e.targets:
		if m.meta.has("p0"):from=minf(from,m.meta.p0)
	from=maxf(0.,from-40.)
	if a<=.02 or to-from<90.:return
	var cuts=[from]
	for at in CORNERS:
		if at>from+4. and at<to-4.:cuts.append(at)
	cuts.append(to)
	for i in cuts.size()-1:
		var p0=D.road(cuts[i])
		var p1=D.road(cuts[i+1])
		var dir=(p1-p0).normalized()
		var span=p0.distance_to(p1)+w
		var joint=(1 if i>0 else 0)+(2 if i<cuts.size()-2 else 0)
		form(STREAM+joint,(p0+p1)*.5,Vector2(span,w),c,a,span/w/16.,fposmod(cuts[i]/w,32.)/32.,dir.angle())
	if not mote:return
	var long=to-from
	for i in (7 if low else 18):
		var s=from+fposmod(rand01(i,3)+t*(560.+260.*rand01(i,5))/long,1.)*long
		var q=roadside(s,(rand01(i,7)-.5)*66.*clampf((to-s)/200.,.15,1.))
		var near=ramp(s,from,from+90.)*(1.-ramp(s,to-70.,to))
		if mote=="dust":spark(q,(4.+7.*rand01(i,9))*(.8+.2*sin(t*13.+i)),Color("e6eeff"),a*near)
		else:glyph(mote,q,Vector2(12,24)*(.8+.5*rand01(i,9)),c.lightened(.3),t*7.+i,a*near)

func roadside(progress,off):
	return D.road(progress)+axis(D.B.path_point(progress).angle+PI*.5)*off

# 실제 반경. from부터 차오르고 at에 터진다.
func area(p,r,c,from,at,out=.55):
	if not ground or t<from or t>at+out:return
	var a=ramp(t,from,from+.07)*(1.-ramp(t,at+out*.4,at+out))
	zone(p,r,c,a,rise(t,from,at),bell(t,at-.02,at+.24)*.85)
	if t>at:
		var k=rise(t,at,at+out)
		ring(p,r*(.96+.20*k),c,1.-ramp(t,at,at+out),16.*(1.-k)+1.)

# 한 명을 겨눈다. 두 호가 돌며 조여들고 네 화살촉이 닫힌다.
func lock(p,c,from,at,size=58.):
	if ground or t<from or t>at+.10:return
	var a=ramp(t,from,from+.05)*(1.-ramp(t,at,at+.10))
	var k=rise(t,from,lerpf(from,at,.8))
	var r=size*(2.1-1.1*k)
	var turn=k*1.35
	for j in 2:form(ORBIT,p,Vector2(r,r)*2.3,c,a,fposmod(turn+j*.5,1.),.40)
	for j in 4:
		var dir=axis(PI*.25+j*PI*.5+(1.-k)*.9)
		var tip=p+dir*(r*.62)
		var side=dir.orthogonal()*size*.17
		var back=dir*size*.30
		draw_colored_polygon(PackedVector2Array([tip,tip+back+side,tip+back*.72,tip+back-side]),Color(c.r*.5,c.g*.5,c.b*.5,a*alpha_gain*.8))
		draw_colored_polygon(PackedVector2Array([tip+dir*2.,tip+back*.92+side*.72,tip+back*.70,tip+back*.92-side*.72]),Color(c.lightened(.25),a*alpha_gain))

# 적 한 명에게 터지는 그림 조각
func hit(index,p,age,size,seed_value,dur=.46,c=Color.WHITE,upright=false):
	if ground or age<0. or age>=dur:return
	var k=age/dur
	var s=size*(.40+.70*rise(k,0.,.36))
	var turn=0. if upright else (rand01(seed_value,7)-.5)*.8
	hit_art("fx-hits_a",index,p-Vector2(0,s*.12 if upright else 0.),s,1.,turn,ramp(k,.40,1.),rand01(seed_value,3)>.5,c)

func each(fn:Callable,span=.62,lead=0.):
	var list=e.targets
	for j in list.size():
		var m=list[j]
		if m.ally:continue
		var age=t-m.at
		if age<-lead or age>span:continue
		fn.call(focus(m),age,j,m)

# 아군 한 명씩 받는 축복. 문장이 내려앉고 발밑 고리가 두 번 퍼진다.
func grace(c,at,crest=null,gap=.035,shaft=true):
	var list=kin()
	var big=.86+.07*e.tier
	for j in list.size():
		var p=focus(list[j])
		var age=t-at-j*gap
		if age<0. or age>.95:continue
		var a=gate(age,0.,.06,.50,.95)
		if ground:
			var foot=p+FEET
			form(HAZE,foot,Vector2(128,66)*big,c,a)
			ring(foot,(16.+32.*rise(age,0.,.34))*big,c,1.-ramp(age,.12,.46),7.*(1.-ramp(age,0.,.46))+1.,.5)
			ring(foot,(16.+32.*rise(age,.14,.50))*big,c,ramp(age,.14,.18)*(1.-ramp(age,.28,.62)),4.,.5)
		else:
			if shaft:column(p+FEET+Vector2(0,4),58.*big,168.*big,c,gate(age,0.,.05,.18,.44),.72*(1.-.55*ramp(age,.05,.44)),j)
			var drop=1.-rise(age,0.,.20)
			var seat=p-Vector2(0,56.+44.*drop-4.*sin(age*7.))
			var size=44.*big*swell(age,.0,.22)
			if crest:stamp(crest,seat,size,0.,a)
			for m in (1 if low else 3):
				var f=fposmod(age*1.25+m*.33,1.)
				spark(p+Vector2((m-1)*23.,28.-78.*f),7.*bell(f),c.lightened(.25),a)

# 동료의 지금 모습을 한 가지 색으로 겹쳐 그린다. 메아리처럼 번지는 잔상에 쓴다.
func ghost(uid,offset,grow,c,alpha):
	var body=field.actors.poses.get(uid)
	if not body or alpha<=.01:return
	var form_=field.b.unit_form(body.hero)
	var id=form_ if form_ else body.id
	var height=float(A.region.figures[id][3])/A.region.side.get(id,512)
	var width=minf(131.,86./maxf(.55,height))*grow
	stamp(atlas.pose_frame(id,0),body.cell+Vector2(0,30)+offset-Vector2(0,width*.4375),width,0.,alpha,c,false,3)

# 화면 전체에 모이는 집중선. UR의 힘을 모으는 순간에만 쓴다.
func rush(p,c,from,to,hole=.30):
	if ground:return
	var a=gate(t,from,from+.05,to-.08,to)
	if a<=0.:return
	# 선이 안쪽으로 모여드는 동안 모양은 두세 번만 바꾼다.
	var step_=floorf((t-from)*8.)+e.seed
	form(RUSH,p,Vector2(1180,1180),c,a*.72,lerpf(minf(.62,hole+.20),hole,ramp(t,from,to)),fposmod(step_*.137,1.))

# 큰 소품이 제자리에서 피어나는 정도. 살짝 넘쳤다가 돌아온다.
func bloom(from,at):
	return clampf(swell(t,from,at),0.,1.2)

func gone(from,to):
	return ramp(t,from,to)

# 길을 따라 늘어선 조각들. fn(자리, 각도, 앞선이 지난 뒤의 시간, 번호)
func along(from,at,span,fn:Callable,step=1):
	var list=lanes()
	for i in range(0,list.size(),step*(2 if low else 1)):
		var p=list[i][0]
		var age=t-at-p.distance_to(from)/SPEED
		if age<0. or age>span:continue
		fn.call(p,list[i][1],age,i)

# 흩날리는 조각. 바람을 타고 좌우로 흔들리며 내려온다.
func drift(kind,c,n,from,to,size=24.,area_=Rect2(-20,-60,760,860),fall=true,lean=.35):
	var a=gate(t,from,from+.12,to-.35,to)
	if a<=0.:return
	for j in (ceili(n*.5) if low else n):
		var r=rand01(e.seed,j)
		var q=rand01(e.seed*3+5,j)
		var f=fposmod((t-from)*(.34+.30*q)+r,1.)
		var y=f if fall else 1.-f
		var p=area_.position+Vector2(area_.size.x*(fposmod(r*7.31+lean*f,1.)),area_.size.y*y)+Vector2(sin(f*9.+r*TAU)*26.,0)
		var flip=.35+.65*absf(sin(f*TAU*1.3+q*4.))
		var s=size*(.62+.76*q)
		glyph(kind,p,Vector2(s*flip,s),c.lerp(PEARL,q*.45),f*7.+r*6.,a*bell(f,-.12,1.12))

func burst_ring(p,c,at,r,w=20.,out=.42):
	if t<at or t>at+out:return
	var k=rise(t,at,at+out)
	ring(p,r*(.25+.75*k),c,1.-ramp(t,at+out*.3,at+out),w*(1.-k)+1.2)

# 시전자의 몸짓. 강화처럼 모두가 받는 필살기는 받는 쪽도 살짝 떠오른다.
func pose(item,u,i,age):
	# The red dragon's recoil and the stream must follow the same sprite.
	var caster:bool
	if item.kind=="dragon":caster=item.get("caster",-1)==u.uid
	else:caster=(D.cell(i)-Vector2(0,13)).distance_to(item.origin)<1.
	var peak=item.peak
	var charge=bell(age,0.,peak)
	var after=bell(age,peak,peak+.26)
	var weight=gate(age,0.,peak*.8,peak+.10,peak+.52)
	if item.kind=="gift" and i==int(item.cue.get("gift",-1)):
		# 새 동료는 상자가 열릴 때 뛰어나온다.
		if age<peak+GIFT_OPEN:return {"alpha":0.}
		var hop=bell(age,peak+GIFT_OPEN,peak+GIFT_OPEN+.40)
		return {"offset":Vector2(0,-46.*hop),"stretch":1.+.12*hop,"size":.6+.4*rise(age,peak+GIFT_OPEN,peak+GIFT_OPEN+.20),"facing":"down"}
	if not caster and item.kind not in ["trauma","miracle_eclose"]:
		if item.scope!="team" and not item.act.get("team",false):return null
		var lift=bell(age,peak-.02,peak+.38)
		if lift<=0.:return null
		return {"offset":Vector2(0,-9.*lift),"stretch":1.+.03*lift}
	var out={"size":1.+charge*.06,"stretch":1.-charge*.048+after*.064,"offset":Vector2(0.,-weight*11.)}
	match item.kind:
		"trauma":
			if age>=peak:out.form="trauma"
			out.alpha=.47 if age>peak-.13 and age<peak+.08 else 1.
			out.offset=Vector2(0,-charge*32.-after*14.)
		"miracle_eclose":
			if age<peak and field.b.unit_form(u) in ["miracle_wing","abyss_wing"]:out.form="miracle_cocoon"
			out.offset=Vector2(sin(age*46.)*3.*ramp(age,peak*.4,peak)*float(age<peak),-weight*30.)
			out.size=1.-charge*.12+after*.16
		"execute","flurry","royal":
			if not item.targets:return out
			var dx=item.targets[0].to-item.origin
			var last=item.targets.back().at
			out.facing="left" if dx.x<0 else "right"
			var away=gate(age,item.targets[0].at-.06,item.targets[0].at,last+.10,last+.24)
			out.alpha=1.-away
			out.offset=dx.normalized()*(charge*-6.+away*30.)
			out.angle=-signf(dx.x)*.16*charge
		"goddess","echo","dream","glassfall","harmony":
			out.facing="down"
			out.offset=Vector2(0.,-weight*30.+3.*sin(age*6.)*weight)
			out.size=1.+weight*.16
		"dragon","mirror","armageddon","starfall":
			var dir=(item.main-item.origin).normalized()
			out.facing="left" if dir.x<0 else "right"
			out.offset=-dir*(charge*8.-after*15.)-Vector2(0,weight*14.)
			out.angle=(after-.32*charge)*.12*dir.x
		"inferno","crush","quake","bigshow":
			var jump=bell(age,0.,peak)
			out.facing="down"
			out.offset=Vector2(0,-jump*54.+after*8.)
			out.stretch=1.+.067*jump-.16*after
			out.angle=-.14*jump+.10*after
		"ultimate_breath":
			out.offset=Vector2(0,-weight*28.)
		_:
			out.facing="down"
	return out

# 입에서 나오는 숨결은 작게, 도착 뒤의 폭발은 따로 그린다. 같은 붓과 물감은 유지한다.
# 머리/꼬리와 불꽃 조각이 따로 움직여 한 그림을 길게 늘린 인상을 줄인다.
func dragon_stream(mouth,to,c,age,arrival,hold,gold,power=1.,head_progress=-1.):
	if age<0. or age>arrival+hold:return
	var line=to-mouth
	var length=line.length()
	if length<1.:return
	var normal=line.normalized().orthogonal()
	var f=ramp(age,0.,arrival)
	var after=ramp(age,arrival,arrival+hold)
	var breath=smoothstep(0.,.18,f)*(1.-smoothstep(.30,1.,after))
	var heat=Color("fff39c" if gold else "ffac45")
	var head=clampf(head_progress,0.,1.) if head_progress>=0. else rise(f,.08,1.)
	var tail=smoothstep(.38,1.,after)
	var source=mouth+line*tail
	var tip=mouth+line*head
	var span=length*(head-tail)
	var charge=bell(f,0.,.32)
	mist(mouth,28.+20.*charge,c,(.30*breath+.26*charge)*(1.-tail))
	spark(mouth,(7.+4.*charge)*power,heat,maxf(breath*.60,charge)*(1.-tail),line.angle(),1.13)
	if span<1.:return
	var width=minf(68. if gold else 46.,span*.47)*power*(1.+.09*sin(age*24.))*(1.-.65*tail)
	var key="gold_breath" if gold else "fire_breath"
	var ratio=.6444 if gold else .5814
	# 그림의 입구는 입에 고정한다. 안쪽 곡선과 입자만 앞으로 흐른다.
	prop(key,source,span,breath*.86,line.angle(),.32*tail,false,Vector2(.004,.50 if gold else .52),Vector2(1.,width/(span*ratio)))
	for j in (3 if low else 6):
		var q=fposmod(age*(3.4 if gold else 4.1)+j*.38197,1.)
		var side=-1. if j%2==0 else 1.
		var drift=normal*side*sin(q*PI)*width*.22
		var pos=source.lerp(tip,q)+drift
		var alpha=breath*bell(q)*.70
		# 짧고 굽은 불꽃이 앞선과 함께 흘러간다. 딱딱한 직선의 두께를 늘리지 않는다.
		form(TONGUE,pos,Vector2(width*(.32+.24*q),minf(span*.46,54.+48.*q)),heat,alpha,q*.60,fposmod(j*.317,1.),line.angle()+PI*.5)
		if gold:spark(pos,3.6*power,PEARL,alpha*.65,line.angle(),1.5)
		else:mist(pos,13.*power,heat,alpha*.30)

# 웹판의 발사→머리 위 섬광→낙하 박자를 사용하되, 클로드판의 불꽃 붓을 쓴다.
static func gold_sky(target):
	return Vector2(target.x,maxf(120.,target.y-330.))

func gold_sky_breath(mouth,to,c,age,flight,power,side):
	var q=age/maxf(flight,.001)
	var sky=gold_sky(to)
	if q<.55:
		dragon_stream(mouth,mouth+Vector2(side*84.,-220.),c,age,flight*.48,flight*.07,true,power*.52)
	var opening=gate(q,.29,.50,.62,.85)
	if opening>.004:
		var swell_=rise(q,.29,.50)
		ring(sky,22.+31.*swell_,Color("ffe8ac"),opening*.78,2.8,.28)
		mist(sky,Vector2(98.,38.),c,opening*.35)
		spark(sky,19.*bell(q,.34,.64),PEARL,opening,.0,.65)
	# 0.46에서 내려오기 시작해 실제 전투 타격 시각(1.0)에 닿는다.
	if q>=.46:
		var fall=clampf((q-.46)/.54,0.,1.)
		# 앞선은 처음에 가늘게, 마지막에 빠르게 내려꽂힌다.
		dragon_stream(sky,to,c,age-flight*.46,flight*.54,.18,true,power*1.10,pow(fall,1.65))

func dragon_bloom(p,c,age,radius,seed_value,gold=false):
	var life=.76 if gold else .68
	if age<0. or age>=life:return
	var k=age/life
	var heat=Color("fff1bd" if gold else "ffd384")
	# 짧은 핵 → 부푼 불꽃 → 위로 흩어짐. 모든 부분을 함께 확대하는 큰 원은 쓰지 않는다.
	smite(p,radius*.84,c,ramp(age,-.025,.23),seed_value,Vector2(1.,.73))
	var core=gate(age,-.01,.025,.07,.19)
	mist(p,radius*.98,heat,core*.70)
	var count=4 if low else 6
	for j in count:
		var f=ramp(age,j*.013,.42+j*.037)
		if f<=0. or f>=1.:continue
		var a=j*TAU/count+.28+rand01(seed_value,j)*.35
		var reach=radius*(.18+.43*rand01(seed_value+3,j))*rise(f,0.,.75)
		var pos=p+axis(a)*reach-Vector2(0,32.*f)
		puff(pos,radius*(.32+.12*rand01(seed_value+6,j)),c if j%2 else heat,f,seed_value+j,.76,.83)
		if j%2==0:
			tongue(pos+Vector2(0,22),radius*.31,radius*(.40+.37*rise(f,0.,.5)),heat,f,seed_value+j,.65*bell(f))
	var remain=1.-ramp(k,.42,1.)
	if gold:part("gold-breath",3,p-Vector2(0,22),radius*1.20,remain*.66,0.,Color.WHITE,ramp(k,.22,.86))
	else:hit_art("fx-hits_a",FLAME,p-Vector2(0,22),radius*.88,remain*.66,0.,ramp(k,.22,.86))
	spray(p,seed_value,k,5 if low else 9,radius*.86,c,3.5,46.)

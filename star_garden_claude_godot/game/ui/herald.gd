extends Control
## 전투 시작, 보스 등장, 승패를 알리는 글자. 컷인과 같은 각도로 기운 띠를 쓴다.
## 입력을 막지 않고, 보스 등장은 길 위쪽 빈 곳만 쓴다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const NAVY=Color("1b2a56")
const K=.115
const PETALS=[Color("ffffff"),Color("ffb3c9"),Color("ffe07a"),Color("ff8fb0"),Color("8fdcf2")]
var scene
var current=""
var time=0.
var level=""
var victory=false
var perfect=false
var regular=true
var shown={}
var boss=""
var face
var u=1.
var word=""
var rule=""
var line=""
var lead_word=""
var day=true
# 전장이 놓인 자리. 시작과 보스 등장은 이 안에서, 승패는 화면 전체에서 보여 준다.
var zone=Rect2()

func bind(host):
	scene=host
	day=host.bright
	regular=scene.s.mode=="main"
	rule=scene.s.get("rule","")
	level=B.chapter_for(scene.s).name if regular else scene.mode_name(scene.s.mode,scene.s.side)
	zone=Rect2(host.lane.position-position,host.lane.size)
	u=clampf(zone.size.x/430.,.82,1.7)
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(false)
	visible=false
	if scene.reduced:return self
	if scene.app.complete_wait>=0.:
		conclude(scene.s.phase=="victory",scene.app.OUTCOME-scene.app.complete_wait)
	elif scene.app.entry_delay>.18:entrance()
	return self

func start(kind):
	current=kind
	# 시작 띠는 조작판 뒤로 지나가고, 승패 글자는 모든 것 앞에 선다.
	if is_instance_valid(scene.desk) and scene.desk.get_parent()==get_parent():
		var home=scene.desk.get_index()
		if kind=="arrival":scene.move_child(self,home if get_index()>home else home-1)
		else:scene.move_child(self,scene.pause_overlay.get_index()-(1 if get_index()<scene.pause_overlay.get_index() else 0))
	visible=true
	time=0.
	set_process(true)
	queue_redraw()

func stop():
	if is_instance_valid(face):face.queue_free()
	face=null
	if current=="arrival" and is_instance_valid(scene.board):scene.board.modulate.a=1.
	visible=false
	set_process(false)
	current=""

# 흐린 배경에서 전장이 또렷해지며 시작한다.
func entrance():
	var resumed=scene.s.time>.01
	lead_word="STAGE %02d"%(scene.s.chapter+1) if regular else B.C.TIERS[scene.s.tier].name
	word=level
	line="%d웨이브부터 이어하기"%scene.s.wave if resumed else "START!"
	start("arrival")
	scene.board.modulate.a=0.

func incoming(n):
	var s=scene.s
	if scene.reduced or current=="conclude" or shown.has(n) or s.telegraph:return
	shown[n]=true
	if s.mode=="monthly" and n==1 or current=="arrival":return
	stop()
	boss=B.coming_boss(s,n)
	# 보스 원화의 눈매를 띠 왼쪽에 넣는다.
	var box=Vector2(EYES*u,ALERT*u)
	start("alert")
	face=scene.cutout(self,A.bust("boss-"+boss,box,.86,Vector2(.52,.54)),Rect2(zone.position,box),0.,0.,Vector2(.5,.5),{"slash":box.y*.2})

## 띠가 미끄러져 들어오거나 나가는 동안. 글자 대비를 재는 도구가 이때는 건너뛴다.
func sliding():return current=="alert" and (time<.16 or time>1.36)

const ALERT=60.
const EYES=166.
func alert_height():
	return ALERT*u if current=="alert" else 0.

func conclude(win,age=0.):
	if scene.reduced:return
	stop()
	victory=win
	perfect=regular and win and scene.s.stats.leaks==0
	word=("PERFECT" if perfect else "VICTORY" if regular else "FINISH") if win else "DEFEAT" if regular else "FINISH"
	lead_word=("퍼펙트 클리어" if perfect else "스테이지 클리어" if regular else "완주") if win else "코어 파괴" if regular else "도전 종료"
	line=("STAGE %02d  %s"%[scene.s.chapter+1,level]) if regular else "%s  %d웨이브"%[level,scene.b.cleared_rounds()]
	start("conclude")
	time=age

func _process(dt):
	if not scene or scene.dormant or scene.app.suspended or scene.app.paused or scene.app.stack:return
	time+=minf(dt,.1)
	match current:
		"arrival":
			scene.board.modulate.a=0. if scene.field.curtained else smoothstep(.04,.34,time)
			if time>1.12:
				stop()
				return
		"alert":
			if scene.s.telegraph or scene.end_state or time>1.55:
				stop()
				return
		"conclude":
			if time>=0. and not scene.app.end_sounded:
				scene.app.end_sounded=true
				scene.app.cue("victory" if victory else "defeat")
	queue_redraw()

func _draw():
	match current:
		"arrival":draw_arrival()
		"alert":draw_alert()
		"conclude":
			if time>=0.:draw_outcome()

func out(k):return 1.-pow(1.-clampf(k,0.,1.),3.)

func tilt(at,scale_=Vector2.ONE):
	draw_set_transform(at,-atan(K),scale_)

func upright():draw_set_transform(Vector2.ZERO)

func draw_arrival():
	var w=zone.size.x
	# 띠의 반 길이. 전장 옆에 조작부가 따로 있어도 화면 끝까지 닿는다.
	var span=maxf(w*.7,size.x-w*.4)
	var c=zone.position+zone.size*Vector2(.5,.44)
	var come=out(time/.20)
	var go=pow(clampf((time-.84)/.26,0.,1.),2.)
	var h=92.*u
	var far=w*.6+span
	var shift=-far*(1.-come)+far*go
	tilt(c)
	# 앞서 가는 하늘색 띠와 뒤따르는 남색 띠
	var ahead=-far*(1.-out(time/.15))+far*pow(clampf((time-.88)/.24,0.,1.),2.)
	draw_rect(Rect2(-span-ahead,-h*.5-10.*u,span*2.,5.*u),A.LEMON,true,-1.,true)
	draw_rect(Rect2(-span+ahead,h*.5+5.*u,span*2.,5.*u),A.AQUA,true,-1.,true)
	draw_rect(Rect2(-span+shift,-h*.5,span*2.,h),NAVY if day else Color("26357a"),true,-1.,true)
	stripes(Rect2(-span+shift,-h*.5,span*2.,h),Color(1,1,1,.05),time*30.)
	var drift=(-16.*time*u)*(1.-go)
	var x=shift+drift
	var nw=A.measure(lead_word,roundi(24.*u),900,"num")
	A.draw_label(self,lead_word,Vector2(x,-25.*u),roundi(24.*u),A.LEMON,900,"num")
	A.draw_label(self,word,Vector2(x,10.*u),roundi(34.*u),Color.WHITE,870,"title")
	upright()
	# START 꼬리표가 도장처럼 찍힌다
	var k=clampf((time-.22)/.13,0.,1.)
	if k>0. and go<=0.:
		var px=roundi(19.*u) if line=="START!" else roundi(14.*u)
		var tw=A.measure(line,px,900,"num" if line=="START!" else "body")+26.*u
		var pop=lerpf(1.7,1.,out(k))
		# 꼬리표가 길어도 띠의 아랫변에 걸치게, 꼬리표 한가운데가 놓일 자리에서 띠 높이를 잰다.
		var right=w*.5-tw*.5-22.*u
		tilt(c+Vector2(right,h*.5-right*K+(4. if line=="START!" else 9.)*u),Vector2.ONE*pop)
		A.slab(self,Rect2(-tw*.5,-15.*u,tw,30.*u),A.LEMON,3.,.2)
		A.draw_label(self,line,Vector2.ZERO,px,NAVY,900,"num" if line=="START!" else "body")
		upright()
	# 왼쪽 아래에는 이 장의 규칙 이름을 붙인다
	k=clampf((time-.30)/.13,0.,1.)
	if rule and k>0. and go<=0.:
		var r=B.trail_rules[rule]
		var px=roundi(16.*u)
		var tw=A.measure(r.name,px,860)+52.*u
		tilt(c+Vector2(-w*.5+tw*.5+20.*u,h*.5+w*.5*K-2.*u),Vector2.ONE*lerpf(1.5,1.,out(k)))
		A.slab(self,Rect2(-tw*.5,-15.*u,tw,30.*u),Color.WHITE,3.,.2)
		A.slab(self,Rect2(-tw*.5,-15.*u,36.*u,30.*u),Color(r.color),3.,.2)
		draw_texture_rect(A.icon("rule-"+rule),A.center(Vector2(-tw*.5+18.*u,0),20.*u),false,NAVY if rule in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
		A.draw_label(self,r.name,Vector2(18.*u,0),px,NAVY,860)
		upright()

func stripes(box,c,at=0.):
	var gap=34.*u
	var x=box.position.x-box.size.y+fposmod(at,gap)
	while x<box.end.x:
		draw_colored_polygon(PackedVector2Array([Vector2(x+box.size.y*.6,box.position.y),Vector2(x+box.size.y*.6+gap*.4,box.position.y),Vector2(x+gap*.4,box.end.y),Vector2(x,box.end.y)]),c)
		x+=gap

func draw_alert():
	var w=zone.size.x
	draw_set_transform(zone.position)
	var h=ALERT*u
	var come=out(time/.16)
	var go=pow(clampf((time-1.36)/.19,0.,1.),2.)
	var shift=-(1.-come)*w-go*w
	var beat=.5+.5*sin(time*16.)
	var base=Color("d32a57").lerp(Color("a5163c"),beat*.55)
	# 전장 옆에 정보판이 있으면 띠를 전장 안에서 비스듬히 끝낸다.
	var open_side=zone.end.x<size.x-30.
	A.slab(self,Rect2(-50.+shift,0,w+(50.-h*.1-8. if open_side else 90.),h),base,0.,.2)
	stripes(Rect2(shift,0,w-(h*.2+12. if open_side else 0.),h),Color(NAVY,.20),time*46.)
	A.slab(self,Rect2(EYES*u-h*.1+shift,0,5.*u,h),Color.WHITE,0.,.2)
	if is_instance_valid(face):face.position=zone.position+Vector2(shift,0)
	var x=(EYES+16.)*u+shift
	var ww=A.measure("WARNING",roundi(14.*u),900,"slant")
	A.slab(self,Rect2(x-7.*u,h*.25-10.*u,ww+16.*u,20.*u),NAVY,2.,.2)
	A.draw_label(self,"WARNING",Vector2(x,h*.25),roundi(14.*u),A.LEMON,900,"slant",0)
	A.draw_label(self,B.C.BOSSES[boss].name,Vector2(x-5.*u,h*.64),roundi(25.*u),Color.WHITE,880,"title",0)
	var tag_="보스 등장" if scene.s.mode!="monthly" else "다음 보스"
	var tw=A.measure(tag_,roundi(14.*u),860)+26.*u
	var gap=26.*u if open_side else 0.
	A.slab(self,Rect2(w-tw-8.*u-gap+shift,h*.5-13.*u,tw+(0. if open_side else 40.),26.*u),NAVY,3.,.2)
	A.draw_label(self,tag_,Vector2(w-tw*.5-(8.*u+gap if open_side else 4.*u)+shift,h*.5),roundi(14.*u),Color.WHITE,860)
	draw_rect(Rect2(shift,h,w-(h*.2+8. if open_side else 0.),4.*u),NAVY)
	upright()

func draw_outcome():
	var t=time
	var w=size.x
	var c=Vector2(size.x*.5,zone.position.y+zone.size.y*.47)
	var fade=clampf(t/.16,0.,1.)
	draw_rect(Rect2(Vector2.ZERO,size),Color(Color.WHITE,.40*fade) if victory and day else Color(Color("0c1438"),(.42 if victory else .66)*fade))
	var body=A.LEMON if perfect else A.AQUA if victory else Color("3a4a86")
	var ink=NAVY if victory else Color.WHITE
	var h=128.*u
	if victory:petals(t)
	var open_=out(t/.18)
	var reach=w*.5+h
	tilt(c)
	draw_rect(Rect2(-reach,-h*.5*open_-13.*u,reach*2.,6.*u),Color.WHITE if victory else Color("7f92cf"),true,-1.,true)
	draw_rect(Rect2(-reach,h*.5*open_+7.*u,reach*2.,6.*u),NAVY if victory else Color("7f92cf"),true,-1.,true)
	draw_rect(Rect2(-reach,-h*.5*open_,reach*2.,h*open_),body,true,-1.,true)
	if open_>.6:stripes(Rect2(-reach,-h*.5*open_,reach*2.,h*open_),Color(1,1,1,.13 if victory else .04),t*(26. if victory else 0.))
	upright()
	# 글자가 하나씩 튀어나온다
	var px=roundi(70.*u)
	var room=minf(w*.90,560.*u)
	var total=0.
	var adv=[]
	for ch in word:
		var one=A.measure(ch,px,900,"num")
		adv.append(one)
		total+=one
	var shrink=minf(1.,room/maxf(1.,total))
	var x=-total*shrink*.5
	for i in word.length():
		var k=clampf((t-.10-i*.035)/.20,0.,1.)
		var half=adv[i]*shrink*.5
		if k>0.:
			var pop=(1.+1.1*pow(1.-k,2.))*(1.+.10*sin(k*PI))
			var lift=0.
			if victory and t>.62:lift=-9.*u*pow(maxf(0.,sin((t-.62)*7.-i*.42)),3.)*clampf(1.6-t,0.,1.)
			elif not victory:lift=6.*u*sin(i*2.1)*smoothstep(.2,.6,t)
			var at=c+Vector2(x+half,9.*u).rotated(-atan(K))+Vector2(0,lift)
			tilt(at,Vector2.ONE*pop*shrink)
			A.draw_label(self,word[i],Vector2(0,3.*u),px,Color(ink,k),900,"num",1,roundi(12.*u),-1,Color(Color.WHITE if victory else Color("1a2454"),k))
			A.draw_label(self,word[i],Vector2.ZERO,px,Color(ink,k),900,"num",1)
		x+=half*2.
	upright()
	var s=out((t-.28)/.22)
	if s>0.:
		# 꼬리표는 띠의 위아래 모서리에 걸쳐 놓여 가운데 글자를 가리지 않는다.
		var edge=minf(w*.5-18.*u,250.*u)
		var cap=roundi(20.*u)
		var tw=A.measure(lead_word,cap,870,"title")+36.*u
		tilt(c+Vector2(-edge+tw*.5-w*.4*(1.-s),-h*.5-3.*u).rotated(-atan(K)))
		A.slab(self,Rect2(-tw*.5,-18.*u,tw,36.*u),NAVY if victory else Color("d32a57"),3.,.2)
		A.draw_label(self,lead_word,Vector2.ZERO,cap,Color.WHITE,870,"title")
		var sub=roundi(16.*u)
		var sw=A.measure(line,sub,820)+32.*u
		tilt(c+Vector2(edge-sw*.5+w*.4*(1.-s),h*.5+4.*u).rotated(-atan(K)))
		A.slab(self,Rect2(-sw*.5,-15.*u,sw,30.*u),Color.WHITE,3.,.2,NAVY,1)
		A.draw_label(self,line,Vector2.ZERO,sub,NAVY,820)
		upright()

# 양옆에서 꽃잎이 솟아 화면을 덮으며 내린다.
func petals(t):
	if scene.app.low:return
	var n=96 if perfect else 60
	for i in n:
		var a=fposmod(i*.61803,1.)
		var b_=fposmod(i*.7548,1.)
		var from=Vector2(size.x*(-.05 if i%2 else 1.05),zone.position.y+zone.size.y*(.72+.2*b_))
		var v=Vector2((1. if i%2 else -1.)*(150.+560.*a),-(460.+520.*b_))*u
		var s=maxf(0.,t-.06-b_*.12)
		if s<=0.:continue
		var p=from+v*(1.-exp(-2.2*s))/2.2+Vector2(sin(s*5.+i)*9.*u,210.*u*s*s)
		if p.y>size.y+20.:continue
		var turn=s*(5.+a*6.)+i
		A.petal(self,p,(8.+7.*a)*u,i+s*2.4,cos(turn),PETALS[i%5])
	upright()

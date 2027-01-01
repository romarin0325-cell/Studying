extends Control
## 웨이브 줄과 보스 띠. 지금 몇 번째인지, 다음 보스가 누구인지, 무엇을 하면 되는지를 한곳에서 읽는다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Tactics=preload("res://ui/counterplay.gd")
const Day=preload("res://ui/porcelain.gd")
const NAVY=Color("1b2a56")
const SLOPE=.14
var focus_uid=-1
var vitality=0.
var guard=0.
var echo=0.
var hang=0.
var glance={"line":"","safe":false}
var fight
var b
var s:
	get:return b.s
var total=6
var main=""
var foe
var caption=""
var state=""
var left=0
var next_boss=0
var done=false
var sunrise=false
var wide=false
var draw_hint=false
var last=[]
var live=false
var row=26.
var card=Rect2()
var photo_w=0.
var face
var shown=""

func bind(page):
	fight=page
	sunrise=page.bright
	wide=page.wide
	b=page.b
	total=B.last_wave(s.mode)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	draw_hint=page.p.cleared<3
	row=24. if size.y<110. else 28.
	card=Rect2(0,row+5.,size.x,size.y-row-5.)
	photo_w=clampf(card.size.y*1.14,72.,112.)
	refresh()
	return self

func refresh():
	foe=null
	left=s.queue.size()
	for e in s.enemies:
		if e.hp<=0:continue
		left+=1
		if not foe and e.boss:foe=e
	if s.telegraph:
		var caster=b.find_enemy(s.telegraph.uid)
		if caster and caster.boss and caster.hp>0:foe=caster
	live=foe!=null
	done=s.phase in ["reward","intermission","victory"]
	var queued=s.queue.any(func(q):return q.kind=="boss")
	# 토벌전은 웨이브마다, 나머지는 세 웨이브마다 보스가 나온다.
	next_boss=s.wave if live or queued else s.wave+1 if s.mode=="monthly" else (s.wave/3+1)*3
	if next_boss>total:next_boss=0
	if s.phase in ["defeat","victory"]:
		foe=null
		live=false
		next_boss=0
	main=foe.boss if foe else B.coming_boss(s,next_boss) if next_boss else ""
	state="남은 적 %d"%left
	match s.phase:
		"reward":state="축복 선택"
		"intermission":state="다음 웨이브 %.1f초"%maxf(0.,s.breakTime)
		"defeat":state="코어 파괴"
		"victory":state="방어 성공"
	if fight.end_state and not fight.reduced and not fight.app.end_sounded:
		state="남은 생명력 %d"%maxi(0,s.health)
	if main:
		caption="%d%%"%ceili(float(foe.hp)/foe.maxHp*100.) if live else "곧 등장" if next_boss==s.wave else "다음 보스" if s.mode=="monthly" else "%d웨이브 등장"%next_boss
	else:caption=""
	track_vitals()
	glance=Tactics.forecast(b,s.telegraph if live else null)
	if main!=shown or not is_instance_valid(face):show_face()
	var current=[s.wave,s.phase,state,caption,main,focus_uid,floori(600.*vitality),roundi(600.*guard),glance.line,glance.safe,s.blessings.size(),s.stats.damage if not main else 0]
	if current!=last:
		last=current
		queue_redraw()

func show_face():
	shown=main
	if is_instance_valid(face):
		face.queue_free()
		face=null
	if not main:return
	var box=Rect2(card.position+Vector2(3,2.5),Vector2(photo_w,card.size.y-5.))
	var crop=wave_portrait(main,box.size)
	face=fight.cutout(self,crop,box,SLOPE*50.,3.,Vector2(.5,.5))

## 도감 원형 메달의 공통 눈높이는 54%다. 위쪽 왕관보다 눈을 기준으로 띠를 자른다.
static func wave_portrait(id,area):
	var tex=A.boss(id)
	var ts=Vector2(tex.get_size())
	var span=ts.x*.74
	var tall=span*area.y/area.x
	var eye=.56 if id=="poseidon" else .54
	return A.cut(tex,Rect2((ts.x-span)*.5,ts.y*eye-tall*.48,span,tall))

func ink(c):
	return Day.text(c) if sunrise else Day.light(c)

func label(value,x,y,px,c,weight=700,align=0,room=-1.,family="body"):
	if room>0.:
		while px>A.least(value) and A.measure(value,px,weight,family)>room:px-=1
	A.draw_label(self,value,Vector2(x,y),px,c,weight,family,align,0,room if room>0. else -1)

func _draw():
	if not fight or not b:return
	var w=size.x
	var y=row*.5
	var soft=Color("3c4d77") if sunrise else Color("b9c7e8")
	var deep=NAVY if sunrise else Color.WHITE
	var paper=Color.WHITE if sunrise else Color("26346e")
	var hair=Color("c3d3e6") if sunrise else Color("4d61ab")
	# 오른쪽 상태
	var sw=A.measure(state,15,820)+22.
	A.slab(self,Rect2(w-sw,y-row*.5+1.,sw,row-2.),paper,3.,.2,hair,1)
	label(state,w-sw*.5,y,15,deep,820,1)
	# 웨이브 칸
	var tag_w=54.
	A.slab(self,Rect2(1.,y-row*.5+1.,tag_w,row-2.),Color("24356f") if sunrise else Color("101a42"),3.,.2)
	label("WAVE" if s.mode!="monthly" else "BOSS",1.+tag_w*.5,y,14,Color.WHITE,880,1,-1.,"slant")
	var x0=tag_w+7.
	var span=w-sw-8.-x0
	if total<=9:
		var step=span/total
		for j in total:
			var n=j+1
			var over=n<s.wave or (n==s.wave and done)
			var now=n==s.wave and not over
			var chief=s.mode=="monthly" or n%3==0
			var hh=row-2. if now else row-8.
			var r=Rect2(x0+j*step,y-hh*.5,step-4.,hh)
			var fill=A.AQUA if over else A.LEMON if now else paper
			var edge=Color("ff7d9b") if chief and not over and not now else hair
			A.slab(self,r,fill,2.5,.2,edge if not over and not now else Color.TRANSPARENT,1 if not over and not now else 0)
			var mid=r.get_center()
			var tone=NAVY if over or now else Color("c8234c") if chief and sunrise else Color("ff9db5") if chief else soft
			if over:A.ico(self,"check",mid,minf(hh,15.),NAVY)
			elif chief and step>34.:
				A.tiara(self,mid-Vector2(8,0),14. if not now else 16.,tone)
				label(n,mid.x+8.,y,14 if not now else 17,tone,880,1,-1.,"num")
			else:label(n,mid.x,y,14 if not now else 17,tone,880,1,-1.,"num")
	else:
		var amount="%d / %d"%[mini(int(s.wave),total),total]
		label(amount,x0+4.,y,17,deep,880,0,-1.,"num")
		var start=x0+A.measure(amount,17,880,"num")+16.
		var room=w-sw-14.-start
		if room>24.:
			A.slab(self,Rect2(start,y-5.,room,10.),Color("dfe8f3") if sunrise else Color("17204a"),2.,.3)
			var k=clampf((s.wave-1.+int(done))/total,0.,1.)
			if k>0.:A.slab(self,Rect2(start,y-5.,maxf(6.,room*k),10.),A.AQUA,2.,.3)
	# 보스 띠
	var angry=live and s.telegraph!=null
	A.slab(self,Rect2(card.position+Vector2(0,2.),card.size),Color(.08,.14,.32,.14 if sunrise else .4),6.,SLOPE)
	A.slab(self,card,paper,6.,SLOPE,A.CORAL if live else hair,2 if angry else 1)
	if main:royal(soft,deep)
	else:plain(soft,deep)

func plain(soft,deep):
	var mid=card.get_center().y
	var title={"weekly":"유성 드래프트","monthly":"만월 토벌전","oath":"별빛 서약","twin":"쌍성 원정","main":"메인 원정"}[s.mode]
	var x=26.
	label(title,x,mid-13.,19,deep,860,0,card.size.x*.6,"title")
	label("누적 피해 %s"%fight.fmt(s.stats.damage),x-3.,mid+12.,15,soft,700)
	label("축복 %d개"%s.blessings.size(),card.end.x-24.,mid,16,ink(A.GOLD),800,2)

func royal(soft,deep):
	var info=B.C.BOSSES[main]
	var hue=Color(info.color)
	var back=Rect2(card.position+Vector2(3,2.5),Vector2(photo_w,card.size.y-5.))
	A.slab(self,back,hue.lerp(Color.WHITE,.28) if sunrise else hue.darkened(.42),4.,SLOPE)
	var h=card.size.y
	var top=card.position.y
	var x=photo_w+h*SLOPE*.5+12.
	var right=card.end.x-h*SLOPE*.5-10.
	var sigil=glance.line!=""
	var text=glance.line if sigil else info.get("trait",info.get("warning",""))
	if draw_hint and not live and s.phase not in ["defeat","victory"]:
		text="이름과 성급이 같은 동료를 겹치면 합성됩니다" if s.wave<2 else "초상화를 길게 누르면 필살기 정보를 볼 수 있습니다"
	var tx=x-h*SLOPE*.22+(23. if sigil else 0.)
	# 좁은 화면에서는 글자를 줄이고, 그래도 넘치면 두 줄로 나눈다.
	var px=15 if h>=70. else 14
	var heavy=800 if sigil else 640
	while px>12 and A.measure(text,px,heavy)>right-tx:px-=1
	var twofold=A.measure(text,px,heavy)>right-tx and " " in text
	# 체력 막대 아래에 두 줄이 들어가야 하는데 띠가 낮으면, 이름과 막대를 올려 자리를 만든다.
	var tight=live and twofold and h<100.
	var y1=top+h*(.21 if tight else .24 if live else .32)
	var y3=top+h*(.76 if tight else .80 if live else .69)
	# 정보 단추가 있다는 표시
	A.ico(self,"info",Vector2(right-6.,y1),17.,Color("7f93b8") if sunrise else Color("9db0de"))
	var cx=right-22.
	var cap_px=21 if live else 14
	var cw=A.measure(caption,cap_px,880,"num" if live else "body")
	if live:label(caption,cx,y1,cap_px,Color("c8234c") if sunrise else Color("ff9db5"),900,2,-1.,"num")
	else:
		A.slab(self,Rect2(cx-cw-14.,y1-11.,cw+14.,22.),Color("ffe3ea") if sunrise else Color("5c2b57"),3.,.2)
		label(caption,cx-7.-cw*.5,y1,cap_px,Color("ad1d43") if sunrise else Color("ffc0cf"),840,1)
	label(info.name,x+h*SLOPE*.22,y1,20 if h>66. else 18,deep,860,0,cx-cw-24.-x,"title")
	if live:life_bar(x,top+h*(.44 if tight else .52),right-x,9. if tight else 12.)
	var tint=soft
	if sigil:
		tint=Color("056c56") if glance.safe and sunrise else A.MINT if glance.safe else Color("b81f46") if sunrise else Color("ffb7c6")
		if glance.safe:A.ico(self,"check",Vector2(tx-15.,y3),17.,tint)
		else:
			A.slab(self,Rect2(tx-23.,y3-8.5,17.,17.),Color("d8325d"),3.,.2)
			label("!",tx-14.5,y3,14,Color.WHITE,900,1)
	if not twofold:
		label(text,tx,y3,px,tint,heavy,0,right-tx)
		return
	# 항목이 나뉘는 가운뎃점에서 먼저 나누고, 그래도 넘치면 띄어쓰기에서 나눈다.
	# 가운뎃점은 줄 첫머리에 두지 않는다.
	var words=text.split(" ")
	var cut=1
	for by_point in [true,false]:
		var gap=INF
		for i in range(1,words.size()):
			if words[i]=="·" or by_point and words[i-1]!="·":continue
			var front=A.measure(" ".join(words.slice(0,i)).trim_suffix(" ·"),px,heavy)
			var rest=A.measure(" ".join(words.slice(i)),px,heavy)
			var worst=maxf(front,rest)
			if worst<gap:
				gap=worst
				cut=i
		if gap<=right-tx:break
	var half=6.5 if tight else 7.25
	label(" ".join(words.slice(0,cut)).trim_suffix(" ·"),tx,y3-half,px,tint,heavy,0,right-tx)
	label(" ".join(words.slice(cut)),tx-1.5,y3+half,px,tint,heavy,0,right-tx)

## 줄어든 체력은 잠깐 노란 자국으로 남는다. 같은 보스가 연달아 나와도 섞이지 않는다.
func track_vitals():
	var uid=foe.uid if live else -1
	var hp=clampf(float(foe.hp)/foe.maxHp,0.,1.) if live else 0.
	guard=clampf(float(foe.shield)/foe.maxHp,0.,1.) if live else 0.
	if fight.reduced or uid!=focus_uid or hp>=echo:
		echo=hp
		hang=0.
	elif hp<vitality and is_equal_approx(echo,vitality):
		hang=.105
	focus_uid=uid
	vitality=hp
	set_process(echo>vitality)

func _process(dt):
	if not fight or not live:
		set_process(false)
		return
	if fight.dormant or fight.app.paused or fight.app.suspended or fight.app.stack:return
	if hang>0.:
		hang-=dt
		return
	echo=move_toward(echo,vitality,maxf(.21,(echo-vitality)*8.)*dt)
	if echo<=vitality:set_process(false)
	queue_redraw()

func life_bar(x,y,w,n=12.):
	var box=Rect2(x,y-n*.5,w,n)
	A.slab(self,box.grow(1.5),Color("24356f") if sunrise else Color("0d1536"),3.,.3)
	if echo>vitality:A.slab(self,Rect2(box.position,Vector2(maxf(4.,w*echo),n)),Color("ffe27a"),2.,.3)
	if vitality>0.:
		var len_=maxf(4.,w*vitality)
		A.slab(self,Rect2(box.position,Vector2(len_,n)),Color("ff4672") if vitality>.25 else Color("ff7a2e"),2.,.3)
		A.slab(self,Rect2(box.position+Vector2(3.,2.),Vector2(maxf(1.,len_-5.),3.)),Color(1,1,1,.36),1.,.3)
	for k in [.25,.5,.75]:
		var at=x+w*k
		draw_line(Vector2(at+n*.15,y-n*.5),Vector2(at-n*.15,y+n*.5),Color(NAVY,.62),1.5,true)
	if guard>0.:A.slab(self,Rect2(x,y-n*.5-1.,maxf(3.,w*guard),4.),Color("7fe9ff"),1.,.3)

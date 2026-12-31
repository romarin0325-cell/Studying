extends Control
## 별빛 게이지. 열 칸으로 끊어 그려 얼마나 모였는지 한눈에 센다.
## 쓴 만큼은 잠깐 노란 자국으로 남아 무엇에 얼마나 썼는지 보인다.
const A=preload("res://ui/art.gd")
const CELLS=10
const SLOPE=.2
var here=0.
var spent=0.
var hold=0.
var flash=0.
var t=0.
var still=false
var fight
var cap=false
var value=0
var limit=100

func bind(host):
	fight=host
	still=host.reduced
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_process(not still)
	return self

func set_level(s):
	var now=clampf(s.gauge/float(s.gaugeMax),0.,1.)
	if not still:
		if now<here-.048:
			spent=maxf(spent,here)
			hold=.16
		if now-here>.045:flash=.24
	spent=maxf(now,spent) if not still else now
	if now!=here or limit!=int(s.gaugeMax):queue_redraw()
	here=now
	limit=int(s.gaugeMax)
	value=floori(s.gauge)
	cap=now>.99999

func _process(dt):
	if not is_visible_in_tree() or fight.app.paused or fight.app.stack:return
	t+=dt
	if hold>0.:hold-=dt
	elif spent>here:
		spent=move_toward(spent,here,dt*2.2)
		queue_redraw()
	if flash>0.:
		flash=maxf(0.,flash-dt)
		queue_redraw()
	if cap:queue_redraw()

func _draw():
	var w=size.x
	var h=size.y
	var day=fight.bright
	var navy=Color("24356f") if day else Color("101a42")
	# 숫자판
	var rest="/%d"%limit
	var rw=A.measure(rest,maxi(14,roundi(h*.52)),760,"num")
	# 가장 긴 숫자가 들어갈 만큼 잡아 둔다. 세 자리가 되어도 별과 겹치지 않는다.
	var plate_w=roundf(maxf(h*4.2,h*1.62+A.measure(str(limit),roundi(h*.88),900,"num")+rw))
	A.slab(self,Rect2(0,0,plate_w,h),navy,3.,SLOPE)
	A.ico(self,"ray",Vector2(h*.74,h*.5),h*.90,A.LEMON if cap else Color("4fdcf2"))
	var num=str(value)
	A.draw_label(self,rest,Vector2(plate_w-h*.30,h*.58),maxi(14,roundi(h*.52)),Color("b9c9ee"),760,"num",2)
	A.draw_label(self,num,Vector2(plate_w-h*.36-rw,h*.5),roundi(h*.88),A.LEMON if cap else Color.WHITE,900,"num",2)
	# 열 칸
	var x0=plate_w+5.
	var gap=3.
	var span=(w-x0+gap)/CELLS
	var rail=Color("ffffff") if day else Color("1a2654")
	var ridge=Color("b9cbe2") if day else Color("4a5fa8")
	var fill=Color("ffc91f") if cap else Color("1fbfe0")
	for i in CELLS:
		var r=Rect2(x0+span*i,1.,span-gap,h-2.)
		A.slab(self,r,rail,2.,SLOPE,ridge,1)
		var k=clampf(here*CELLS-i,0.,1.)
		var past=clampf(spent*CELLS-i,0.,1.)
		if past>k:A.slab(self,Rect2(r.position,Vector2(maxf(3.,r.size.x*past),r.size.y)),Color("ffdf6b"),2.,SLOPE)
		if k>.02:
			var c=fill
			# 색을 여덟 단계로 끊는다. 프레임마다 새 색이면 판 캐시가 금세 차서 한꺼번에 비워진다.
			if flash>0. and k<1.:c=c.lerp(Color.WHITE,snappedf(minf(1.,flash*2.6),.125))
			elif cap and not still:c=c.lerp(Color("fff6c8"),snappedf(pow(maxf(0.,sin(t*5.-i*.62)),6.)*.85,.106))
			A.slab(self,Rect2(r.position,Vector2(maxf(3.,r.size.x*k),r.size.y)),c,2.,SLOPE)
			A.slab(self,Rect2(r.position+Vector2(h*.12,2.),Vector2(maxf(2.,r.size.x*k-5.),maxf(2.,h*.18))),Color(1,1,1,.42),1.,SLOPE)

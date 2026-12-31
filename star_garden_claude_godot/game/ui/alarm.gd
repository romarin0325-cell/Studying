extends Control
## 보스가 기술을 준비하는 동안 전장 위쪽에 걸리는 경고 띠.
## 길보다 위에 있어 적과 동료를 가리지 않는다. 모두 피했으면 초록으로 바뀐다.
const A=preload("res://ui/art.gd")
const NAVY=Color("1b2a56")
var title=""
var line=""
var left=0.
var total=1.
var clear=false
var still=false
var urgent=false
var age=0.
var enter=0.

func bind(host):
	still=host.reduced
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible=false
	set_process(false)
	return self

func call_out(name_,text,remaining,span,safe):
	title=name_
	line=text
	left=remaining
	total=maxf(.01,span)
	clear=safe
	urgent=remaining<=1. and not safe
	if not visible:
		visible=true
		enter=0.
		age=0.
		set_process(not still)
	queue_redraw()

## 미끄러져 들어오는 동안. 글자 대비를 재는 도구가 이때는 건너뛴다.
func sliding():return enter<1. and not still

func dismiss():
	if not visible:return
	visible=false
	set_process(false)

func _process(dt):
	age+=dt
	enter=minf(1.,enter+dt*7.)
	queue_redraw()

func _draw():
	var w=size.x
	var h=size.y-4.
	var ease=1. if still else 1.-pow(1.-enter,3.)
	draw_set_transform(Vector2(-(1.-ease)*w*.35,0))
	# 막는 방법을 적는 띠다. 흰 글자가 늘 읽히도록 바탕은 짙게 두고, 급할 때도 더 짙은 쪽으로만 깜빡인다.
	var base=Color("0b7a5f") if clear else Color("d32a57")
	if urgent and not still:base=base.lerp(Color("94102f"),snappedf(.5+.5*sin(age*16.),.2))
	A.slab(self,Rect2(-40,0,w+80.,h),base,0.,.2)
	# 흐르는 빗금
	var gap=26.
	var drift=0. if still else fposmod(age*22.,gap)
	var x=-60.+drift
	while x<w+40.:
		draw_colored_polygon(PackedVector2Array([Vector2(x+h*.6,0),Vector2(x+h*.6+gap*.42,0),Vector2(x+gap*.42,h),Vector2(x,h)]),Color(NAVY,.20))
		x+=gap
	var mid=h*.5
	var name_px=18
	var tw=A.measure(title,name_px,850,"title")+46.
	A.slab(self,Rect2(-40,0,tw+40.,h),NAVY,0.,.2)
	A.slab(self,Rect2(tw+3.,0,4.,h),Color.WHITE,0.,.2)
	if clear:A.ico(self,"check",Vector2(19,mid),20,A.MINT)
	else:
		A.slab(self,Rect2(9,mid-10,20,20),Color("d8325d"),3.,.2)
		A.draw_label(self,"!",Vector2(19,mid),17,Color.WHITE,900)
	A.draw_label(self,title,Vector2(37,mid),name_px,Color.WHITE,850,"title",0)
	var cw=64.
	A.slab(self,Rect2(w-cw,0,cw+40.,h),NAVY,0.,.2)
	A.slab(self,Rect2(w-cw-7.,0,4.,h),Color.WHITE,0.,.2)
	A.draw_label(self,"%.1f"%maxf(0.,ceilf(left*10.-.000001)*.1),Vector2(w-cw*.5+4.,mid),24,A.LEMON if not clear else Color.WHITE,900,"num")
	var room=w-tw-cw-30.
	var px=15
	while px>12 and A.measure(line,px,780)>room:px-=1
	A.draw_label(self,line,Vector2((tw+w-cw)*.5+1.,mid),px,Color.WHITE,820,"body",1,0,room)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,h,w,4.),NAVY)
	draw_rect(Rect2(0,h,w*clampf(left/total,0.,1.),4.),Color.WHITE if clear else A.LEMON)

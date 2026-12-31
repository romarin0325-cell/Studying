extends Control
## 적이 코어에 닿으면 전장 위쪽에 줄어든 생명력을 보여 준다. 승패 글자보다 먼저 나온다.
const D=preload("res://field/palette.gd")
const A=D.A
const LENGTH=1.05
const REST=.59
const NAVY=Color("1b2a56")
var page
var event:
	get:return page.vm.get("breach")
var health=0

func bind(host):
	page=host
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	health=page.s.health
	set_process(event!=null)
	return self

func update():
	health=page.s.health

func hit(info):
	var value=maxi(0,info.health)
	var first=event.before if event and event.age<.25 else health
	page.vm.breach={"before":maxi(0,first),"after":value,"age":0.,"boss":info.get("boss","")}
	health=value
	set_process(true)
	queue_redraw()

func hold():
	if not event or page.reduced:return .0
	return maxf(.0,REST-event.age)

func _process(dt):
	if page.dormant or page.app.paused or page.app.suspended or page.app.stack:return
	var data=event
	if not data:
		set_process(false)
		return
	data.age+=minf(.1,dt)
	if data.age>LENGTH:
		page.vm.erase("breach")
		set_process(false)
	queue_redraw()

func _draw():
	if not event:return
	var info=event
	var t=info.age
	var still=page.reduced
	var come=1. if still else 1.-pow(1.-clampf(t/.13,0.,1.),3.)
	var a=1.-smoothstep(LENGTH-.22,LENGTH-.02,t)
	if a<.01:return
	var u=clampf(size.x/430.,.82,1.5)
	var h=42.*u
	var label="보스 돌파" if info.boss else "코어 피격"
	var w=252.*u
	var y=56.*u
	var shake=0. if still else sin(t*70.)*7.*u*maxf(0.,1.-t/.24)
	var x=(size.x-w)*.5+shake-(1.-come)*70.*u
	A.slab(self,Rect2(x+2.,y+4.*u,w,h),Color(.05,.09,.24,snappedf(.28*a,.02)),4.,.2)
	A.slab(self,Rect2(x,y,w,h),Color(Color("d32a57"),snappedf(a,.02)),4.,.2,Color(1,1,1,snappedf(a,.02)),2)
	A.ico(self,"heart",Vector2(x+27.*u,y+h*.5),25.*u,Color(1,1,1,a))
	A.draw_label(self,label,Vector2(x+46.*u,y+h*.5),roundi(17.*u),Color(1,1,1,a),860,"body",0)
	var cx=x+w-104.*u
	A.slab(self,Rect2(cx,y+5.*u,92.*u,h-10.*u),Color(NAVY,snappedf(a,.02)),3.,.2)
	A.draw_label(self,info.before,Vector2(cx+22.*u,y+h*.5),roundi(18.*u),Color(1,1,1,.62*a),860,"num")
	A.ico(self,"next",Vector2(cx+45.*u,y+h*.5),14.*u,Color(1,1,1,.8*a))
	var pop=1. if still else 1.+.5*maxf(0.,1.-t/.22)
	A.draw_label(self,info.after,Vector2(cx+68.*u,y+h*.5),roundi(23.*u*pop),Color(A.LEMON,a),900,"num")

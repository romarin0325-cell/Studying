extends Control
## 5성과 6성 합성 알림. 전장 아래쪽 띠에서 별이 하나씩 켜진다. 입력을 막지 않는다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const NAVY=Color("1b2a56")
var host
var clock=0.
var rank=0
var life=0.
var title=""
var face
var picture
var uid=-1
var cell=-1
var u=1.

func bind(scene):
	host=scene
	u=clampf(size.x/430.,.82,1.5)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	stop()
	return self

func stop():
	visible=false
	set_process(false)
	rank=0
	if is_instance_valid(picture):picture.queue_free()
	picture=null

func hail(e):
	if host.reduced or e.rank<5 or host.s.telegraph or host.end_state:return
	var unit=host.s.board[e.to]
	if not unit or unit.rank!=e.rank or (rank>e.rank and clock<.9):return
	stop()
	cell=e.to
	uid=unit.uid
	rank=e.rank
	life=1.75 if rank==6 else 1.40
	title=B.H[e.hero].name
	clock=0.
	visible=true
	picture=host.cutout(self,A.thumb(e.hero),Rect2(0,0,62.*u,46.*u),10.,3.,Vector2(.5,.36))
	set_process(true)

func _process(dt):
	if not host or not host.b or host.dormant or not host.app.run:
		stop()
		return
	if host.app.suspended or host.app.paused or host.app.stack:return
	clock+=minf(.085,dt)
	var unit=host.s.board[cell]
	if host.s.telegraph or host.end_state or clock>life or not unit or unit.uid!=uid:
		stop()
		return
	queue_redraw()

func _draw():
	if rank<5:return
	var top=rank==6
	var h=46.*u
	var come=1.-pow(1.-clampf(clock/.17,0.,1.),3.)
	var go=pow(clampf((clock-life+.20)/.20,0.,1.),2.)
	var cap="최고 성급" if top else "5성 달성"
	var px=roundi(19.*u)
	var tw=maxf(A.measure(title,px,870,"title"),A.measure(cap,roundi(12.*u),820))
	var star=22.*u
	var w=66.*u+tw+30.*u+star*rank+16.*u
	var x=(size.x-w)*.5+(size.x*.8)*((1.-come)-go)
	var y=size.y-h-8.*u
	var body=A.LEMON if top else NAVY
	var ink=NAVY if top else Color.WHITE
	A.slab(self,Rect2(x+2.,y+4.*u,w,h),Color(.05,.09,.24,.28),4.,.2)
	A.slab(self,Rect2(x,y,w,h),body,4.,.2,Color.WHITE,2)
	A.slab(self,Rect2(x-14.*u,y,8.*u,h),A.AQUA if not top else A.CORAL,2.,.2)
	A.slab(self,Rect2(x+w+6.*u,y,8.*u,h),A.AQUA if not top else A.CORAL,2.,.2)
	if is_instance_valid(picture):picture.position=Vector2(x+4.*u,y)
	var tx=x+76.*u
	A.draw_label(self,cap,Vector2(tx+3.*u,y+h*.24),roundi(12.*u),A.LEMON if not top else Color("b0304f"),860,"body",0)
	A.draw_label(self,title,Vector2(tx,y+h*.64),px,ink,870,"title",0)
	var sx=tx+tw+22.*u
	for i in rank:
		var at=Vector2(sx+star*(i+.3),y+h*.5)
		A.ico(self,"star",at,star*.9,Color(ink,.24))
		var k=clampf((clock-.16-i*.065)/.16,0.,1.)
		if k>0.:
			var pop=1.+1.3*pow(1.-k,2.)
			A.ico(self,"star",at,star*pop,A.LEMON if not top else Color("ff5f83"))

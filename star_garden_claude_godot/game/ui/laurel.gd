extends Control
## A small illuminated wreath is assembled around the highest contributor.
## Every element is sized in canvas units and driven by a local time.
const D=preload("res://field/palette.gd")
const A=D.A
var life=.0
var n=0.
var won=true
var tone=A.GOLD
var ray
var leaf
var still=false
var art
var owner_id
var next=.0
var crest

func setup(id,win,static_=false):
	mouse_filter=MOUSE_FILTER_IGNORE
	won=win
	n=minf(size.x,size.y)*.44
	tone=A.GOLD if won else A.SKY
	still=static_
	owner_id=id
	art=A.figure(id) if id else A.icon("adventure")
	crest=A.icon("crown")
	leaf=A.frame("ur-kit",6)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if still:
		life=2.86
		set_process(false)
	return self

func _process(dt):
	life+=dt
	if life>=next:
		next=life+.019
		queue_redraw()

func _draw():
	if not art:return
	var t=life
	var mid=size*.5
	var intro=1.-pow(1.-minf(1.,life/.49),3.)
	var k=clampf((life-.16)/.84,.0,1.)
	var spark=sin(k*PI)
	var center=mid+Vector2(0,n*.032)
	D.glow(self,center,Vector2(n*4.7,n*3.4),Color(tone,.23+.25*spark))
	for j in 13:
		var dir=Vector2.from_angle(TAU*j/13.+t*.137)
		var ortho=dir.orthogonal()
		var point=mid+dir*(1.21+.26*sin(t+j))*n
		var poly=PackedVector2Array([mid,point+ortho*n*.135,point-ortho*n*.12])
		var a=Color(tone,0.)
		draw_polygon(poly,PackedColorArray([Color(tone,.23+.37*spark),a,a]))
	for i in [0,1]:
		var r=n*(.84+.079*i)
		draw_arc(center,r,PI*.5,PI*.5+TAU*intro,68,Color(tone,.29+.3*i),1.,true)
	for j in 12:
		var a=TAU*j/12.+t*.19
		D.star(self,mid+Vector2.from_angle(a)*n*.88,4.,Color(tone,.77))
	var span=Vector2(1.57,1.79)*n*(.69+.31*intro)
	var rect=A.fit(A.center(mid+Vector2(0,(.35*(1.-intro)+.029*sin(t*2.77))*n),span),art)
	draw_texture_rect(art,rect,false,Color(1,1,1,intro))
	for side in [-1,1]:
		for j in 7:
			var alpha=clampf((t-.055*j)*5.,0.,1.)
			var theta=(.27+j*.206)*side
			var mark=center+Vector2(sin(theta),cos(theta))*n*.94
			draw_set_transform(mark,-theta+side*1.12,Vector2(1.,1.))
			draw_texture_rect(leaf,A.center(Vector2.ZERO,Vector2(n*.17,n*.27)),false,Color(tone,alpha*.92))
	draw_set_transform(Vector2.ZERO)
	if won:
		var crown_pos=mid+Vector2(0,-n*(.91+.23*(1.-intro)))
		draw_texture_rect(crest,A.center(crown_pos,n*.42*intro),false)
		D.glow(self,crown_pos,n*.77,Color(tone,.34*spark))
		for j in 29:
			var angle=TAU*j/29.+.2*sin(j)
			var d=n*(.65+(1.-pow(1.-k,3.))*(.6+.65*cos(j*.87)))
			var q=mid+Vector2.from_angle(angle)*d+Vector2(0,19.*k*k)
			var size_=spark*(4.+3.*sin(j*1.38))
			if size_>1.:
				D.star(self,q,size_,Color(tone,spark),.35,4,angle+t*.66)
		if not still:
			var focus=mid+Vector2.from_angle(-t*.87)*n*.93
			A.ico(self,"spark",focus,19,A.MILK)

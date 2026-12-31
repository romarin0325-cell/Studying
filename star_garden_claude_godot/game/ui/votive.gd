extends Control
## 동료가 서는 자리. 발밑에 고인 빛과 그 둘레에 내려앉은 꽃잎뿐이다.
## forward는 발 앞에 놓이는 절반이다.
const A=preload("res://ui/art.gd")
const COUNT=13
var tint=A.GOLD
var edge=A.MINT
var life=.0
var forward=false
var bright=false

func adorn(tone,rim,fore=false,day=false,still=false):
	tint=tone
	edge=rim
	forward=fore
	bright=day
	mouse_filter=MOUSE_FILTER_IGNORE
	set_process(not still)
	return self

func _process(dt):
	life+=dt
	queue_redraw()

func _draw():
	var n=minf(size.x*.442,size.y*.44)
	var at=Vector2(.5,.81)*size
	if not forward:
		for k in [[1.34,.62],[.92,.55]]:
			var r=Vector2(n*k[0],n*k[0]*.30)
			draw_texture_rect(A._light,Rect2(at-r,r*2.),false,Color(1.,1.,1.,k[1]) if bright else Color(.60,.72,1.,k[1]*.62))
	for i in COUNT:
		var a=TAU*i/COUNT+.42*sin(i*2.4)
		if (sin(a)>0.)!=forward:continue
		var far=.74+.34*fposmod(i*.618,1.)
		var sway=sin(life*.9+i*1.9)
		var c=[tint.lerp(Color.WHITE,.34),edge.lerp(Color.WHITE,.30),Color("ffffff")][[0,0,2,0,1][i%5]]
		if not bright:c=c.lerp(Color("8fa6ee"),.18)
		A.petal(self,at+Vector2(cos(a)*far,sin(a)*far*.27)*n,n*(.090+.040*fposmod(i*.37,1.)),a*1.7+.07*sway,.62+.08*sway,c,.62)
	draw_set_transform(Vector2.ZERO)

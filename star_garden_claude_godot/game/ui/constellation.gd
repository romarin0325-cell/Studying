extends Control
## Authored point order is the order in which stars are awarded.
const D=preload("res://field/palette.gd")
const A=D.A
var spec
var points=[]
var lit=0
var life=0.
var next=0.
var visible_sky=true
var draw_all=false
var frozen=false
var home_size=Vector2.ZERO
var snug=.0

## fill이 0보다 크면 별자리를 그 비율만큼 칸에 꽉 차게 키운다.
func arrange(k,count,still=false,sky=true,all=false,fill=.0):
	snug=fill
	mouse_filter=MOUSE_FILTER_IGNORE
	spec=k
	lit=count
	visible_sky=sky
	draw_all=all
	frozen=still
	if still:
		life=20.
		set_process(false)
	place_stars()
	return self

func place_stars():
	points.clear()
	home_size=size
	for v in spec.stars:points.append(Vector2(v[0]*.01,v[1]*.01)*size)
	if snug<=0.:return
	var box=Rect2(points[0],Vector2.ZERO)
	for v in points:box=box.expand(v)
	var grow=minf(size.x*snug/maxf(1.,box.size.x),size.y*snug/maxf(1.,box.size.y))
	for i in points.size():points[i]=size*.5+(points[i]-box.get_center())*grow

func _process(dt):
	life+=dt
	if life>next:
		next=life+.03
		queue_redraw()

func _draw():
	if not spec:return
	if home_size!=size:place_stars()
	var n=clampf(size.x*.037,8.5,22.)
	var time=life
	if visible_sky:
		for j in 82:
			var s=Vector2(fposmod(j*13.117,.99),fposmod(j*j*31.67,.99))*size
			var span=.48+.49*sin(j*1.66)
			var alpha=clampf(.35+.3*sin(time+j*3.61),.14,.79)
			draw_circle(s,n*.094*span,Color(A.ICE,alpha),true,-1.,true)
	for pair in spec.lines:
		var a=points[pair[0]]
		var b=points[pair[1]]
		var active=maxi(pair[0],pair[1])<lit
		var tone=A.GOLD if active else A.SKY
		var init=clampf((time-.045*maxi(pair[0],pair[1]))*4.,0.,1.) if draw_all else 1.
		var end=a.lerp(b,init)
		if active:draw_line(a,end,tone,maxf(1.8,n*.17),true)
		else:draw_dashed_line(a,end,Color(tone,.6),1.3,maxf(4.,n*.36),true,true)
	for i in points.size():
		var q=points[i]
		if i<lit:
			var pop=clampf((time-i*.045)*5.,0.,1.) if draw_all else 1.
			var size_=n*(1.+.13*sin(i*1.3+time*2.6)+.62*sin(pop*PI))
			draw_circle(q,n*.95,Color("263a86",pop),true,-1.,true)
			draw_arc(q,n*.95,0.,TAU,32,Color(A.GOLD,pop),maxf(1.4,n*.13),true)
			D.star(self,q,size_*.98,Color(A.GOLD,pop),.40,4)
			D.star(self,q,size_*.50,Color(1,1,1,pop),.42,4)
		else:
			draw_circle(q,n*.52,Color("263a86"),true,-1.,true)
			draw_arc(q,n*.52,.0,TAU,24,Color(A.SKY,.9),1.4,true)
		if i==lit:
			var r=fposmod(time*.64,1.)
			draw_arc(q,n*(.76+r*1.2),.0,TAU,38,Color(1,1,1,1.-r),2.,true)
			draw_circle(q,n*.24,Color.WHITE,true,-1.,true)

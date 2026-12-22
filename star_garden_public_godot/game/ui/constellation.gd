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

func arrange(k,count,still=false,sky=true,all=false):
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
			draw_circle(s,n*.094*span,Color(A.ICE,alpha))
	for pair in spec.lines:
		var a=points[pair[0]]
		var b=points[pair[1]]
		var active=maxi(pair[0],pair[1])<lit
		var tone=A.GOLD if active else A.SKY
		var init=clampf((time-.045*maxi(pair[0],pair[1]))*4.,0.,1.) if draw_all else 1.
		var end=a.lerp(b,init)
		if active:draw_line(a,end,Color(tone,.145),n*.42,true)
		draw_line(a,end,Color(tone,.98 if active else .52),1.8 if active else 1.15,true)
	for i in points.size():
		var q=points[i]
		if i<lit:
			var pop=clampf((time-i*.045)*5.,0.,1.) if draw_all else 1.
			var size_=n*(1.+.13*sin(i*1.3+time*2.6)+.62*sin(pop*PI))
			D.glow(self,q,size_*5.,Color(A.GOLD,.57*pop))
			D.star(self,q,size_*1.13,Color(A.GOLD,pop),.46,4)
			D.star(self,q,size_*.92,Color(A.MILK,pop),.29,4,.14)
			draw_circle(q,n*.14,Color.WHITE)
		else:
			draw_circle(q,n*.59,Color("0d2544"))
			draw_arc(q,n*.56,.0,TAU,18,Color(A.SKY,.89),1.2,true)
			D.star(self,q,n*.49,Color(A.SKY,.64),.41,4)
		if i==lit:
			var r=fposmod(time*.64,1.)
			draw_arc(q,n*(.76+r*1.2),.0,TAU,38,Color(A.SKY,1.-r),1.7,true)
			draw_circle(q,n*.16,A.MILK)

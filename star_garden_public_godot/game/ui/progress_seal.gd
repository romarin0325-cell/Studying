extends Control
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
var rate=.0
var tone=A.GOLD
var title=""
func assign(progress,color=A.GOLD,text=""):
	mouse_filter=MOUSE_FILTER_IGNORE
	title=text
	rate=clampf(progress,0.,1.)
	tone=color
	return self

func _draw():
	var c=size*.5
	var r=minf(c.x,c.y)-3
	var arc=TAU*rate
	draw_circle(c,r,Color("041329"))
	draw_arc(c,r,0.,TAU,64,Color(tone,.28),3.,true)
	draw_arc(c,r-5.,.0,TAU,48,Color(tone,.46),1.,true)
	if arc>.001:
		draw_arc(c,r,-PI/2.,-PI/2.+arc,72,tone,3.,true)
		D.star(self,c+Vector2.from_angle(-PI/2.+arc)*r,5.6,A.MILK)
	if title:A.draw_label(self,title,c,roundi(r*.96),tone,760)
	else:A.ico(self,"star",c,r*1.09,tone)

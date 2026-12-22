extends Control
## Short-lived curved trails. Drawn in local coordinates of the selected pot.
const D=preload("res://field/palette.gd")
var t=.0
var tint
var big=false
var dimension=100.
func pour(parent,pos,n,color,special):
	mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(self)
	position=pos
	tint=color
	big=special
	dimension=n
	return self

func _process(dt):
	t+=dt
	if t>=1.06:queue_free()
	else:queue_redraw()

func _draw():
	var center=Vector2(.0,.12)*dimension
	var x=dimension
	for i in range(7 if big else 4):
		var life=clampf((t-i*.037)/.426,.0,1.)
		if life<=.001 or life>=.999:continue
		var p=Vector2((.38*sin(i*4.17)+.76*(1.-life))*.52,-.93*(1.-life*life))+Vector2(.0,-.04)
		var pos=center+p*x
		var a=sin(life*PI)
		var length=Vector2(.03,-.147)*x*(.61+a*.62)
		D.glow(self,pos+length*.37,Vector2(.11,.16)*x,Color("86fcff",a*.81))
		draw_line(pos,pos+length,Color("b2fcff",a*.61),dimension*.018,true)
		draw_circle(pos,.022*x,Color("c5fbff",.87*a))
		D.star(self,pos,.042*x,Color("ffffff",a),.31,4)
	if t>.23:
		var progress=(t-.23)/.84
		var r=(.15+.407*(1.-pow(1.-progress,3.)))*dimension
		var a=sin(pow(progress,.72)*PI)
		for i in range(2):
			draw_set_transform(center,.0,Vector2(1.,.314))
			draw_arc(Vector2.ZERO,r*(1.-.12*i),0.,TAU,44,Color(tint,a*(.9-.4*i)),x*.015*(1.-progress),true)
		draw_set_transform(Vector2.ZERO)
		for i in range(18 if big else 9):
			var angle=TAU*i*.619
			var p=center+Vector2.from_angle(angle)*r*Vector2(1.,.402)-Vector2(0,(.57+.33*sin(i*3.78))*x*progress)
			D.star(self,p,dimension*.037*a*(1.5 if big else 1.),Color(tint,a),.35,4,progress*2.)

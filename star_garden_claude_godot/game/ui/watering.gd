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

func drop(at,n,c):
	# 위가 뾰족한 물방울
	var pts=PackedVector2Array([at+Vector2(0,-n*1.9)])
	for v in 11:pts.append(at+Vector2.from_angle(-.52+v*(PI+1.04)/10.)*n)
	draw_colored_polygon(pts,c)
	draw_circle(at+Vector2(-n*.32,n*.05),n*.26,Color(1,1,1,c.a*.95),true,-1.,true)

func leaf(at,n,angle,c):
	var pts=PackedVector2Array()
	var way=Vector2.from_angle(angle)
	var side=way.orthogonal()
	for v in 7:pts.append(at+way*(v/6.-.5)*n*2.+side*sin(v/6.*PI)*n*.62)
	for v in range(5,0,-1):pts.append(at+way*(v/6.-.5)*n*2.-side*sin(v/6.*PI)*n*.62)
	draw_colored_polygon(pts,c)

func _draw():
	var x=dimension
	var soil=Vector2(0.,.12)*x
	for i in range(9 if big else 6):
		var life=clampf((t-i*.045)/.40,0.,1.)
		if life<=0. or life>=1.:continue
		var at=soil+Vector2((.34*sin(i*4.17))*x*(.6+.4*life),-.98*x*(1.-life*life))
		drop(at,x*(.034+.012*(i%3)),Color(Color("35c9ea") if i%2 else Color("8fe8fb"),smoothstep(0.,.12,life)*(1.-smoothstep(.9,1.,life))))
	if t<=.26:return
	var u=clampf((t-.26)/.8,0.,1.)
	var out=1.-pow(1.-u,3.)
	var fade=1.-smoothstep(.45,1.,u)
	draw_set_transform(soil,0.,Vector2(1.,.32))
	for i in 2:
		var r=x*(.14+(.46-.15*i)*out)
		draw_arc(Vector2.ZERO,r,0.,TAU,52,Color(Color("35c9ea") if i==0 else Color.WHITE,fade),x*(.034-.012*i)*(1.-u*.8),true)
	draw_set_transform(Vector2.ZERO)
	for i in range(12 if big else 6):
		var side=-1. if i%2 else 1.
		var rise=1.-pow(1.-clampf(u*1.15-i*.02,0.,1.),2.)
		var at=soil+Vector2(side*x*(.10+.030*i)*(.5+.5*rise)+sin(u*7.+i)*x*.025,-x*(.12+.74*rise*(.55+.45*((i*5)%7)/6.)))
		leaf(at,x*(.034+.008*(i%3))*(1.5 if big else 1.),-PI*.5+side*(.5+.5*sin(u*6.+i*2.)),Color(tint if i%3==0 else Color("4fcf8a"),fade))

extends Control
## Short-lived curved trails. Drawn in local coordinates of the selected pot.
const D=preload("res://field/palette.gd")
var t=.0
var tint
var big=false
var dimension=100.
# 한 화단 위에는 물줄기 하나와 파문 하나만 유지한다. 새 입력이 오면 흐르던 물줄기를 연장한다.
var until=0.
var bloom_until=0.
func pour(pos,n,color,special):
	mouse_filter=MOUSE_FILTER_IGNORE
	if not visible or position!=pos or t>=until:
		t=.0
		bloom_until=.0
	position=pos
	tint=color
	dimension=n
	if special:bloom_until=t+.57
	until=t+.62
	visible=true
	set_process(true)
	queue_redraw()

func _process(dt):
	t+=dt
	if t>=until:
		hide()
		set_process(false)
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
	big=t<bloom_until
	var tail=until-t
	for i in range(8 if big else 5):
		var age=t-i*.038
		if age<0.:continue
		var life=fposmod(age,.32)/.32
		if tail<.23+(1.-life)*.32:continue
		var at=soil+Vector2(.29*sin(i*4.17)*x*(.6+.4*life),-.84*x*(1.-life*life))
		drop(at,x*(.033+.011*(i%3)),Color(Color("35c9ea") if i%2 else Color("8fe8fb"),smoothstep(0.,.12,life)*(1.-smoothstep(.85,1.,life))))
	if t<=.11:return
	var u=fposmod(t-.11,.51)/.51
	var out=1.-pow(1.-u,3.)
	var fade=smoothstep(0.,.08,u)*(1.-smoothstep(.46,1.,u))*smoothstep(0.,.21,tail)
	draw_set_transform(soil,0.,Vector2(1.,.32))
	for i in 2:
		var r=x*(.14+(.46-.15*i)*out)
		draw_arc(Vector2.ZERO,r,0.,TAU,36,Color(Color("35c9ea") if i==0 else Color.WHITE,fade),x*(.034-.012*i)*(1.-u*.8),true)
	draw_set_transform(Vector2.ZERO)
	for i in range(12 if big else 6):
		var side=-1. if i%2 else 1.
		var rise=1.-pow(1.-clampf(u*1.15-i*.02,0.,1.),2.)
		var at=soil+Vector2(side*x*(.10+.030*i)*(.5+.5*rise)+sin(u*7.+i)*x*.025,-x*(.12+.74*rise*(.55+.45*((i*5)%7)/6.)))
		leaf(at,x*(.034+.008*(i%3))*(1.5 if big else 1.),-PI*.5+side*(.5+.5*sin(u*6.+i*2.)),Color(tint if i%3==0 else Color("4fcf8a"),fade))

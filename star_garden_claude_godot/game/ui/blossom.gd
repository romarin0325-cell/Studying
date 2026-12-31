extends Control
## Motion accent for a single action such as an upgrade or a reward.
const D=preload("res://field/palette.gd")
const A=D.A
var timer=0.
var hue=A.GOLD
var strength=1.
var duration=.73
var spread=1.

# A broad release behind a portrait keeps its eyes and silhouette clear.
func behind(radius_scale=1.):
	z_index=0
	spread=radius_scale
	return self

func ignite(parent,center,color=A.GOLD,amount=1.):
	mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(self)
	position=center
	hue=color
	strength=amount
	z_index=3
	return self

func _process(dt):
	timer+=dt
	if timer>=duration:queue_free()
	else:queue_redraw()

func _draw():
	var t=minf(1.,timer/duration)
	var out=1.-pow(1.-t,3.)
	var fade=1.-smoothstep(.55,1.,t)
	var r=(14.+58.*out)*strength*spread
	# 끊어진 고리 두 겹
	for i in 3:draw_arc(Vector2.ZERO,r,-.6+i*TAU/3.+out*.9,-.6+i*TAU/3.+out*.9+1.55*(1.-out*.45),20,Color(hue,fade),(6.4*(1.-out)+1.2)*strength,true)
	draw_arc(Vector2.ZERO,r*.74,0.,TAU,48,Color(1,1,1,fade*.75),(2.6*(1.-out)+.6)*strength,true)
	# 짧은 방사선은 안쪽 끝이 바깥 끝을 따라잡으며 사라진다
	for j in 12:
		var way=Vector2.from_angle(j*TAU/12.+.13)
		var head=r+(8.+(j%3)*7.)*strength*out
		var foot=lerpf(r*.86,head,smoothstep(.12,.8,t))
		if head-foot>1.:draw_line(way*foot,way*head,Color(hue if j%2 else Color.WHITE,fade),2.6*strength*(1.-t*.6),true)
	# 색종이처럼 돌며 떨어지는 삼각형과 마름모
	for j in 14:
		var way=Vector2.from_angle(j*2.399+.4)
		var d=(24.+(j*17)%46)*strength*spread*out
		var at=way*d+Vector2(0.,38.*t*t-14.*t)*strength
		var n=(3.4+(j*7)%4)*strength*(1.-t*.55)
		var spin=j*1.7+t*(5. if j%2 else -4.)
		var c=Color([hue,Color.WHITE,A.AQUA][j%3],fade)
		var pts=PackedVector2Array()
		var k=3 if j%2 else 4
		for v in k:pts.append(at+(Vector2.from_angle(spin+v*TAU/k)*Vector2(1.,.62+.38*cos(t*9.+j))*n))
		if n>.8 and absf(.62+.38*cos(t*9.+j))>.1:draw_colored_polygon(pts,c)

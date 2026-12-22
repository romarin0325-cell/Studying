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
	var fade=1.-t
	var k=1.-pow(fade,3.)
	var a=sin(pow(t,.68)*PI)*.9
	var mid=Vector2.ZERO
	D.glow(self,mid,Vector2(168,127)*strength,Color(hue,.4*fade*fade))
	if t<.57:
		draw_arc(mid,(k*66.+1.)*strength*spread,0.,TAU,48,Color(hue,.5*(1.-t/.57)),maxf(.6,3.*(1.-t/.57)),true)
		D.star(self,mid,fade*28.*strength,Color(A.MILK,fade*fade),.081,4,.3)
	for j in 25:
		var angle=j*TAU*.04+.12*sin(j+.9)
		var d=(30.+38.*(.52+.5*cos(1.34*j)))*strength*spread*(.13+.88*k)
		var end=Vector2.from_angle(angle)*Vector2(1.,1.17)*d+Vector2(0.,32*t*t-9*t)
		var n=a*(2.5+3.1*(.5+sin(j*.916)*.5))*strength
		var c=Color([hue,A.MILK,A.WHEAT][j%3],a)
		if j%4==0:draw_line(end,end.normalized()*(end.length()+fade*18.*strength),c,1.,true)
		elif n>1.:D.star(self,end,n,c,.4,4,t*1.81+angle)

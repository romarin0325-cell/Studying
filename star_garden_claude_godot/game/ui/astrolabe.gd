extends Control
## 인물 뒤에 까는 별빛 정원의 문양. 얇은 고리와 네 갈래 별뿐이고, 고리의 짧은
## 조각만 천천히 돈다. 색은 받은 등급색을 옅게 쓴다.
const D=preload("res://field/palette.gd")
const A=D.A
var ink=A.GOLD
var elapsed=0.
var phase=0.
var due=.0
var ratio=1.
var alpha_=1.

func set_ring(color,offset=0.,still=false,aspect=1.,intensity=1.):
	ink=color
	phase=offset
	mouse_filter=MOUSE_FILTER_IGNORE
	ratio=aspect
	alpha_=intensity
	set_process(not still)
	return self

func _process(dt):
	elapsed+=dt
	if elapsed>=due:
		due=elapsed+.032
		queue_redraw()

func _draw():
	var t=elapsed+phase
	var center=size*.5
	var n=minf(size.x,size.y/ratio)*.46
	if n<4.:return
	draw_set_transform(center,0.,Vector2(1.,ratio))
	var soft=ink.lerp(Color.WHITE,.45) if A.day else ink
	draw_circle(Vector2.ZERO,n*.80,Color(Color.WHITE if A.day else ink,(.42 if A.day else .10)*alpha_),true,-1.,true)
	draw_arc(Vector2.ZERO,n*.93,0.,TAU,96,Color(soft,.55*alpha_),maxf(1.,n*.010),true)
	for i in 3:
		var a=t*.16+i*TAU/3.
		draw_arc(Vector2.ZERO,n*.93,a,a+.46,20,Color(ink,.95*alpha_),maxf(2.,n*.030),true)
	draw_set_transform(Vector2.ZERO)

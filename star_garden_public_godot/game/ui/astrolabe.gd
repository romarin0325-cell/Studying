extends Control
## A brass armillary ring. The teeth mark the hours and the revolving hand
## carries a small star. Drawn behind the character so no lines cross the face.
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
	var origin=Vector2.ZERO
	for j in 3:
		draw_arc(origin,n*[1.,.965,.84][j],0.,TAU,96,Color(ink,[.64,.32,.7][j]*alpha_),1.,true)
	for i in 4:
		var angle=i*PI*.5
		var dir=Vector2.from_angle(angle)
		draw_arc(origin,n*.89,angle-.59,angle+.59,26,Color(ink,.68*alpha_),1.4,true)
		draw_arc(origin,n*1.03,angle+.29,angle+.65,10,Color(ink,.61*alpha_),1.05,true)
		draw_arc(origin,n*1.03,angle-.65,angle-.29,10,Color(ink,.61*alpha_),1.05,true)
		var pt=dir*n*.96
		draw_circle(pt,n*.096,Color(ink.darkened(.77),alpha_))
		draw_arc(pt,n*.095,.0,TAU,20,Color(ink,alpha_),1.,true)
		D.star(self,pt,n*.084,Color(ink,alpha_),.35,4)
		D.star(self,-dir.rotated(PI*.25)*n,n*.074,Color(ink,alpha_),.28,4)
	for j in 60:
		var a=TAU*(j/60.)-t*.077
		var dir=Vector2.from_angle(a)
		var thick=j%5==0
		draw_line(dir*n*.83,dir*n*(.73 if thick else .797),Color(ink,(.7 if thick else .36)*alpha_),1.4 if thick else 1.,true)
	for i in 3:
		var a=TAU*i/3.+t*.29
		var pt=Vector2.from_angle(a)*n*.914
		draw_arc(origin,n*.914,a-.69,a,15,Color(ink,.56*alpha_),1.9,true)
		D.star(self,pt,n*.037,Color(A.MILK,alpha_),.38,4,a)
	draw_set_transform(Vector2.ZERO)

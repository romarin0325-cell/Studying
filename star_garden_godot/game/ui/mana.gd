extends Control
## The bright front always shows the available value. On large spends the
## drained section remains briefly visible in a second, warm color.
const D=preload("res://field/palette.gd")
var here=0.
var prior=0.
var spent=0.
var hold=0.
var flash=0.
var t=0.
var still=false
var fight
var hand=[]
var next=0.
var cap=false

func bind(host):
	fight=host
	still=host.reduced
	set_process(not still)
	return self

func set_level(s):
	var value=clampf(s.gauge/float(s.gaugeMax),0.,1.)
	if not still:
		if value<here-.048:
			spent=maxf(spent,here)
			hold=.14
		if value-here>.045:flash=.22
	spent=maxf(value,spent) if not still else value
	var marks=[]
	for id in s.deck:
		var level=fight.b.skill_cost(id)/float(s.gaugeMax)
		if level>0. and level<1. and not level in marks:marks.append(level)
	if marks!=hand or value!=here:queue_redraw()
	hand=marks
	here=value
	cap=value>.99999

func _process(dt):
	if not is_visible_in_tree() or fight.app.paused or fight.app.stack:return
	t+=dt
	if hold>0.:
		hold-=dt
	elif spent>here:
		spent=move_toward(spent,here,dt*2.35)
		queue_redraw()
	if flash>0.:
		flash=maxf(0.,flash-dt)
		queue_redraw()
	if cap:queue_redraw()

func _draw():
	var w=size.x
	var h=size.y
	var glow=.5+.5*sin(t*4.)
	var shade=Color("81fff2") if cap else Color("70daff")
	var dark=Color("34bfce") if cap else Color("3896e7")
	var core=Color("eefffa") if cap else Color("b9faff")
	var tip=Vector2(w*here,h*.5)
	var ring=D.octagon(size*.5,size*.5+Vector2(2.5,2.),3.)
	draw_colored_polygon(ring,Color("07172d"))
	draw_polyline(D.outline(ring),Color(shade,.46 if cap else .35),1.,true)
	draw_rect(Rect2(Vector2.ZERO,size),Color("172e4a"))
	if spent>here:
		draw_rect(Rect2(w*here,0,maxf(0.,(spent-here)*w),h),Color("ffd78c95"))
	if here>.001:
		var cell=PackedVector2Array([Vector2.ZERO,Vector2(tip.x,0.),Vector2(tip.x,h),Vector2(0,h)])
		draw_polygon(cell,PackedColorArray([shade,core,shade,dark]))
		draw_line(Vector2(0.,h*.5),tip,Color("f3faff42"),1.)
	for x in hand:
		var at=roundf(x*w)
		draw_line(Vector2(at,h-2),Vector2(at,h+2.),Color("081730b8"),1.)
	if here>.02:
		D.glow(self,tip,Vector2(40.+flash*85.,20.),Color(shade,.38+flash*2.))
		D.star(self,tip,6.+flash*12.,Color(1.,1.35,1.39),.29)
	if cap:
		D.glow(self,size*.5,Vector2(w*1.25,24.),Color(shade,.18+glow*.15))
		if not still:
			var x=w*fposmod(t*.66,1.)
			var pos=Vector2(x,h*.53)
			D.glow(self,pos,Vector2(24.,29.),Color(core,.69*sin(x/w*PI)))
			D.star(self,pos,5.5,core,.28)

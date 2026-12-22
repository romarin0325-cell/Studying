extends Control
## Two layers sandwich the five actors. A low ring fixes their contact plane.
## A light wind carries the bloom across the foreground and out of frame.
const D=preload("res://field/palette.gd")
const A=D.A
var petals=[]
var wind=0.
var lt=0.
var day=false
var front=true
var still=false
var leaf
var crest_at
var span
var gold
var next=0.

func prepare(highlight,dawn,static_,center,breadth,count):
	front=highlight
	day=dawn
	still=static_
	crest_at=center
	span=breadth
	leaf=A.frame("ur-kit",6)
	gold=Color("e6ad4d") if day else Color("ffdfa4")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pick=RandomNumberGenerator.new()
	pick.seed=50386 if day else 64351
	for i in (count if front else 0):
		var z=pick.randf()
		petals.append(Vector4(pick.randf(),pick.randf(),pick.randf()*TAU,z*z))
	if still:lt=4.
	set_process(not still)
	return self

func _process(dt):
	lt+=dt
	wind=maxf(0.,wind-dt)
	if lt>=next:
		next=lt+.023
		queue_redraw()

func _draw():
	if front:
		bloom()
		gild()
	else:
		floor_ring()
		fireworks()

func floor_ring():
	var t=lt
	var k=clampf((t-.14)/.88,0.,1.)
	var p=crest_at
	var rad=span*.47
	var ratio=.162 if size.x>size.y*.84 else .41
	var flame=Color("ffefac") if day else Color("f9c588")
	var tint=Color("bb7e45") if day else Color("98ceff")
	D.glow(self,p,Vector2(rad*2.44,rad*ratio*2.63),Color(flame,.23*k),true)
	for i in [1.,.95,.92,.73]:
		D.ellipse(self,p,rad*i,ratio,Color(tint if i==.95 else flame,.77 if i==.92 else .5),2. if i==1. else 1.2,-PI*.5,-PI*.5+TAU*maxf(.0001,k),0.,112)
	for i in 36:
		if i>k*36:break
		var v=Vector2.from_angle(TAU*i/36.-PI*.5)*rad*Vector2(1.,ratio)
		var point=p+v*.96
		if i%3:
			draw_line(p+v*.934,p+v*.977,Color(flame,.76),1.5,true)
			continue
		var flash=sin(t*1.64+i*1.62)
		D.star(self,point,6.+2.*flash,Color(flame,.79),.36,4,0.)
		D.glow(self,point,32.+8.*flash,Color(flame,.5))

func gild():
	var space=minf(size.x,size.y)
	var m=maxf(9.,space*.017)
	var s=clampf(space*.112,31.,83.)
	var alpha=.8 if not day else .98
	for off in [0.,4.]:
		var line_color=Color(gold,alpha*(.69 if off==0. else .36))
		draw_rect(Rect2(Vector2.ZERO,size).grow(-(m+off)),line_color,false,1.6 if off==0. else 1.,true)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner=size*.5+(size*.5-Vector2.ONE*m)*Vector2(-x,-y)
			draw_set_transform(corner,0.,Vector2(x,y))
			var center=Vector2.ONE*s*.64
			draw_arc(center,center.x-4.,PI,PI*1.5,24,Color(gold,.84),1.5,true)
			draw_arc(center,center.x*.82,PI,PI*1.5,24,Color(gold,.47),1.,true)
			draw_arc(Vector2.ONE*s*.16,s*.16,0.,TAU,28,Color(gold,.86),1.35,true)
			D.star(self,Vector2.ONE*s*.16,s*.13,Color(gold,alpha))
			D.star(self,Vector2(.73,0.)*s,s*.103,gold)
			D.star(self,Vector2(0.,.73)*s,s*.103,gold)
			for j in 4:
				var pt=Vector2((.94+.13*j)*s,4.6)
				var w=s*(.067-.01*j)
				D.star(self,pt,w,Color(gold,.92),.46)
				D.star(self,Vector2(pt.y,pt.x),w,Color(gold,.92),.46)
			draw_set_transform(Vector2.ZERO)

func bloom():
	var front_light=Color("ffaba3") if day else Color("c5c7ff")
	var base=clampf(minf(size.x,size.y)*.034,11.,37.)
	var wave=lt*.76
	for i in petals.size():
		var d=petals[i]
		var turn=wave*(.62+d.w)+d.z
		var fall=fposmod(d.x+lt*(.049+.076*d.w),1.)
		var x=fposmod(d.y-.024*lt+.04*sin(turn*1.8)+sin(d.z)*fall*.06,1.)
		var p=Vector2(x*(size.x+base*2.)-base,fall*(size.y+base*2.)-base)
		# Thin out the centre to keep the faces unobscured.
		var center=absf(x-.5)
		var alpha=smoothstep(.08,.46,center)*.60+.2
		if fall<.27 or fall>.79:alpha=.84
		if center<.39 and fall>.26 and fall<.82:alpha*=.3
		var w=base*(.33+.82*d.w)
		var rot=turn+sin(turn*2.+d.z)
		p.x+=base*.63*sin(rot*1.8)
		if i%4==1:
			D.star(self,p,w*.36,Color(gold,alpha),.32,4,rot)
		else:
			var leaf_size=Vector2(w*(.18+.62*absf(cos(turn*2.3))),w*1.2)
			D.draw_frame(self,leaf,p,leaf_size,alpha,rot,front_light if i%3 else gold)

func fireworks():
	var base=clampf(minf(size.x,size.y)*.026,10.,27.)
	if wind>0. and not still:
		var q=1.-wind
		for i in 19:
			var k=fmod(.31*i,1.)
			var theta=i*1.69
			var p=crest_at+Vector2(span*(k-.5),-minf(size.y*.22,.18*span))
			p+=Vector2(34.*sin(theta)*q,-minf(size.y*0.39,span*.55)*(.34+.66*absf(cos(theta)))*sin(q*1.62))
			var a=sin(q*PI)
			D.star(self,p,base*.52*a,Color("ffd578",a),.38,4,q+theta)
			D.glow(self,p,base*2.,Color(gold,.43*a))


extends Control
## The opening comet follows a quadratic arc. Each trailing section is sampled
## at its own earlier time, keeping the path stable at 30, 60 and 120 Hz.
const D=preload("res://field/palette.gd")
const A=D.A
var origin
var target
var direction
var col=A.GOLD
var time=0.
var fast=0.
var level=0
var burst=false

func arrange(dest,hue,grade):
	mouse_filter=MOUSE_FILTER_IGNORE
	target=dest
	origin=Vector2(size.x*1.15,-size.y*.14)
	direction=Vector2(size.x*.84,size.y*.38)
	level=grade
	col=hue
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return self

func arc(t):
	return origin.lerp(direction,t).lerp(direction.lerp(target,t),t)

func trace(dt):
	time=dt
	queue_redraw()

func _draw():
	if target==null:return
	var phase=time/.73
	var finished=clampf((time-.73)/.37,.0,1.)
	var scale_=clampf(size.y/880.,.8,1.65)
	var p=clampf(pow(phase,1.6),0.,1.)
	var main=arc(p)
	var brightness=1.-finished
	if p<1.:
		var count=5+level*3
		for j in count:
			var s=p-fposmod(j*.7,.2)
			var offset=Vector2(sin(j*4.12)*117.,cos(j*1.27)*72.)*(1.-p)
			var pos=arc(s)+offset
			var last=arc(s-.091)+offset
			draw_line(last,pos,Color(A.SKY,.68),1.76,true)
			D.glow(self,pos,12.*scale_,Color(A.SKY,.83))
		for k in 44:
			var f=k/43.
			var factor=pow(1.-f,2.)
			var at=p-f*.68
			var u=arc(at)
			var v=arc(at-.017)
			var dir=(v-u).normalized().orthogonal()
			var bias=dir*sin(at*14.-p*9.)*f*76.
			draw_line(u,v,Color(col,.23*factor),maxf(1.,34.*factor*scale_),true)
			draw_line(u,v,Color(A.MILK,.85*factor),maxf(1.,9.*factor*scale_),true)
			draw_line(u+bias,v+bias-dir*1.3,Color(A.SKY,.93*factor),maxf(1.,2.*factor*scale_),true)
			if k%3==0:D.star(self,u+bias,5.*factor*scale_,Color(A.MILK,factor),.36,4,k*7.)
	if brightness>.0:
		D.glow(self,main,Vector2(380,330)*scale_,Color(col,.79*brightness))
		D.glow(self,main,Vector2(135,115)*scale_,Color(2.,1.82,1.67,brightness))
		for j in 2:
			D.star(self,main,scale_*(46.+j*43.)*brightness,Color(A.MILK,.92*brightness),.14,4 if j==0 else 6,time*(3.-4.*j))
		if time>.49:
			var t=clampf((time-.49)/.26,0.,1.)
			var radius=scale_*(108.-106.*t)
			draw_arc(target,radius,0.,TAU,110,Color(A.MILK,.76*t*brightness),2.,true)

extends Node2D
## Shared primitives for scripted effects. Every calculation is based on
## absolute event age and stable visual seeds. Frame rate never changes a cast.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Library=preload("res://field/library.gd")
const MID=Vector2(360,403)
const BOARD=Vector2(720,780)
const PEARL=Color("fffbe3")
const EMBER=Color("ff6d37")
const AMBER=Color("ffd082")
const VIOLET=Color("c289ff")
const BLUSH=Color("ffa3cf")
const SEA=Color("64ecff")
const FROST=Color("cefbff")
const BRIGHT=Color(1.65,1.53,1.35,1.)
var fx
var atlas
var field
var low=false
var reduced=false
var additive=false
var clock=0.
var alpha_gain=1.

func bind(controller,depth,add=true):
	fx=controller
	field=fx.field
	atlas=fx.atlas
	additive=add
	z_index=depth
	if add:material=A._add
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	low=field.app.low
	reduced=field.app.reduced

func advance(t):
	clock=t
	queue_redraw()

static func ramp(k,start,end):
	return clampf((k-start)/(end-start),0.,1.)

static func bell(k,start=0.,end=1.):
	return maxf(0.,sin(PI*ramp(k,start,end)))

static func rise(k,start,end):
	return 1.-pow(1.-ramp(k,start,end),3.)

static func swell(k,start,end):
	var x=ramp(k,start,end)-1.
	return 1.+2.6*x*x*x+1.6*x*x

static func gate(k,start,high,fade,end):
	return ramp(k,start,high)*(1.-ramp(k,fade,end))

static func rand01(seed_value,i):
	return fposmod(sin(seed_value*33.785+float(i)*98.41)*5924.245,1.)

static func axis(theta):
	return Vector2.from_angle(theta)

static func paint(c,alpha=1.,gain=1.):
	return Color(c.r*gain,c.g*gain,c.b*gain,alpha*c.a)

func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false):
	if alpha<=.002 or not tex:return
	var span=Vector2(n,n) if n is int or n is float else n
	if absf(span.x)<.025 or absf(span.y)<.025:return
	draw_set_transform(p,theta,Vector2(-1.,1.) if flip else Vector2.ONE)
	draw_texture_rect(tex,A.center(Vector2.ZERO,span),false,Color(c,c.a*clampf(alpha*alpha_gain,0.,1.)))
	draw_set_transform(Vector2.ZERO)

func glyph(k,p,n,c=Color.WHITE,angle=0.,a=1.,flip=false):
	if a<=.002:return
	stamp(atlas.symbols[k],p,n,angle,a,c,flip)

func part(book,index,p,n,a=1.,angle=0.,c=Color.WHITE):
	if a<=.002:return
	stamp(atlas.part(book,index),p,n,angle,a,c)

func spark(p,r,c=PEARL,a=1.,angle=0.,h=1.65):
	if a<=.005 or r<.1:return
	glyph("flare",p,Vector2(r*3.25,r*3.25*h),paint(c,1.,1.3),angle,a)
	if r>10:
		mist(p,r*3.25,c,.37*a)

func mist(p,n,c,alpha=.52,angle=0.):
	stamp(A._dot,p,n,angle,alpha,c)

func flash(p,n,c,alpha=.6):
	stamp(A._light,p,n,0.,alpha,c)

func stroke(a,b,c,w=3.,opacity=1.):
	if w<.03 or opacity<.002:return
	draw_line(a,b,paint(c,opacity*alpha_gain),w,true)

func ray(a,b,c,w,opacity=1.,core=.28):
	if opacity<=.003 or w<=.05:return
	var delta=b-a
	var len=delta.length()
	if len<.1:return
	stamp(A._dot,(a+b)*.5,Vector2(len*1.65,w*9.),delta.angle(),opacity*.73,c)
	stroke(a,b,c,w,opacity*.45)
	if core>0.:stroke(a,b,c.lightened(.85),maxf(.8,w*core),opacity*.9)

func ring(p,r,c,opacity=1.,w=3.,squash=1.,angle=0.,start=0.,end=TAU):
	if r<1 or opacity<=.002 or w<=.08 or end-start<.005:return
	D.ellipse(self,p,r,squash,paint(c,opacity*alpha_gain),w,start,end,angle,48 if low else 74)

func ribbon(points,c,width,alpha=1.,head=1.,tail=0.):
	if width<.02 or points.size()<2 or alpha<=.003:return
	var n=points.size()
	for i in range(1,n):
		var f=lerpf(tail,head,i/float(n-1))
		if f<.01:continue
		var a=points[i-1]
		var b=points[i]
		var color=paint(c,f*alpha*alpha_gain)
		draw_line(a,b,color,maxf(.48,width*f),true)

func arc_cut(p,rad,c,theta,span,k,a=1.,thickness=6.,squash=.58,tilt=0.):
	if k<.001 or a<.01:return
	var pts=PackedVector2Array()
	var segments=10 if low else 20
	for j in segments+1:
		var f=float(j)/segments
		var t=lerpf(maxf(0.,k-.79),k,f)
		var v=axis(theta+span*t)
		pts.append(p+Vector2(v.x,v.y*squash).rotated(tilt)*rad*(.78+.22*t))
	ribbon(pts,c,thickness*2.2,a*.33)
	ribbon(pts,c.lightened(.5),thickness*.76,a)

func bolt(start,end,seed_value,t,c,w,alpha):
	var v=end-start
	var n=clampi(ceili(v.length()/24.),6,23)
	var pts=PackedVector2Array([start])
	var tangent=v.orthogonal().normalized()
	var phase=floori(t*21.)
	var noise=12.+w
	for j in range(1,n):
		var f=float(j)/n
		var p=start+v*f+tangent*((rand01(seed_value+phase,j)-.5)*noise*2.*sin(f*PI))
		pts.append(p)
		if j%5==2 and not low:
			var tip=p+v*.11+tangent*(rand01(seed_value,j+15)-.5)*97.
			stroke(p,tip,c,w*.4,.63*alpha)
	pts.append(end)
	draw_polyline(pts,Color(c,alpha*.25*alpha_gain),w*2.5,true)
	draw_polyline(pts,Color(c.lightened(.25),alpha*.81*alpha_gain),w,true)
	draw_polyline(pts,Color(Color.WHITE,alpha*alpha_gain),maxf(.9,w*.36),true)

func spray(p,seed_value,k,n,length_,c,w=3.,gravity=70.,spin=0.,arc=TAU):
	if k<=0. or k>=1.:return
	var count=ceili(n*.47) if low else n
	for j in count:
		var f=rand01(seed_value,j)
		var t=clampf(k*(.95+rand01(seed_value+91,j)*.66),0.,1.)
		if t>=1.:continue
		var heading=axis(spin+(f-.5)*arc)
		var speed=length_*(.31+.69*rand01(seed_value+31,j))
		var pos=p+heading*speed*(1.-pow(1.-t,2.2))+Vector2.DOWN*(gravity*t*t)
		var fade=1.-t
		var hue=c.lerp(PEARL,f*.76)
		if j%4==0:spark(pos,w*(2.+f),hue,fade,spin+t,1.)
		else:stroke(pos,pos-heading*(4.+f*25.)*fade,hue,w*(.45+f),fade)

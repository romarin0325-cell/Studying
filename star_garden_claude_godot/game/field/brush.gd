extends Node2D
## 이펙트를 그리는 공용 붓. 모든 값은 사건이 일어난 뒤의 시간과 고정된 씨앗으로만 정한다.
## 한 장의 셰이더(ink.gdshader)를 같이 쓰므로 밝은 바닥과 어두운 바닥에서 같은 그림이 읽힌다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Library=preload("res://field/library.gd")
const INK=preload("res://field/ink.gdshader")
const GRAIN=preload("res://art/vfx/grain.png")
const MID=Vector2(360,403)
const HEART=Vector2(360,424)
const BOARD=Vector2(720,780)
const PEARL=Color("fff8e2")
const EMBER=Color("ff5a22")
const AMBER=Color("ffc038")
const VIOLET=Color("a56bff")
const BLUSH=Color("ff7fb8")
const SEA=Color("38cdf2")
const FROST=Color("8fdcff")
const LEAF=Color("7fd94f")
const BRIGHT=Color(1.5,1.44,1.3,1.)
# 모양 번호. ink.gdshader의 shape()와 같다.
const RING=1
const ZONE=2
const BEAM=3
const SLASH=4
const POP=5
const PUFF=6
const RUSH=7
const PILLAR=8
const SPARK=9
const HAZE=10
const FIRE=11
const RIME=12
const ORBIT=13
const CRACK=14
const FLASH=15
const TIDE=16
const STREAM=17 # 17~20. 모퉁이에 닿는 쪽에 따라 번호가 갈린다.
const TONGUE=21
const RIPPLE=22
static var _dot:ImageTexture
var fx
var atlas
var field
var low=false
var reduced=false
var clock=0.
var alpha_gain=1.
var ink:ShaderMaterial
var additive=true

static func dot():
	if not _dot:
		var im=Image.create(1,1,false,Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_dot=ImageTexture.create_from_image(im)
	return _dot

static func make_ink(sdr,day,guard=false):
	var m=ShaderMaterial.new()
	m.shader=INK
	m.set_shader_parameter("grain",GRAIN)
	m.set_shader_parameter("sdr",sdr)
	m.set_shader_parameter("cover",1. if day else .34)
	m.set_shader_parameter("guard",guard)
	return m

func bind(controller,depth,_add=true):
	fx=controller
	field=fx.field
	atlas=fx.atlas
	z_index=depth
	dot()
	ink=fx.ink
	material=ink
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

# 처음은 느리고 끝에서 빨라진다. 내려치기 전 힘을 모으는 구간에 쓴다.
static func sink(k,start,end,p=3.):
	return pow(ramp(k,start,end),p)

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

## 그림 조각. mode 0 그대로, 1 검은 바탕 그림, 2 빛 조각, 3 물건 조각. gone은 타들어 사라진 정도다.
func stamp(tex,p,n,theta=0.,alpha=1.,c=Color.WHITE,flip=false,mode=-1,gone=0.):
	var op=clampf(alpha*c.a*alpha_gain,0.,1.)
	if op<=.004 or not tex or gone>=.995:return
	var span=Vector2(n,n) if n is int or n is float else n
	if absf(span.x)<.1 or absf(span.y)<.1:return
	if mode<0:mode=atlas.modes.get(tex,0)
	var sheet=tex
	var src:Rect2
	if tex is AtlasTexture:
		sheet=tex.atlas
		src=tex.region
	else:src=Rect2(Vector2.ZERO,tex.get_size())
	if gone>.002:src.position.x+=2.*roundf(gone*255.)*sheet.get_width()
	draw_set_transform(p,theta,Vector2(-1.,1.) if flip else Vector2.ONE)
	draw_texture_rect_region(sheet,Rect2(span*-.5,span),src,Color(c.r,c.g,c.b,op+2.*mode),false,false)
	draw_set_transform(Vector2.ZERO)

## 수식으로 그리는 모양. a와 b의 뜻은 모양마다 다르다.
func form(id,p,n,c,op=1.,a=1.,b=0.,theta=0.,flip=false):
	op=clampf(op*c.a*alpha_gain,0.,1.)
	if op<=.004:return
	var span=Vector2(n,n) if n is int or n is float else n
	if span.x<.6 or span.y<.6:return
	draw_set_transform(p,theta,Vector2(1.,-1.) if flip else Vector2.ONE)
	draw_texture_rect_region(_dot,Rect2(span*-.5,span),Rect2(2.*roundf(clampf(a,0.,1.)*255.),2.*(roundf(clampf(b,0.,1.)*255.)+256.*id),1.,1.),Color(c.r,c.g,c.b,op),false,false)
	draw_set_transform(Vector2.ZERO)

func glyph(k,p,n,c=Color.WHITE,angle=0.,a=1.,flip=false,gone=0.):
	stamp(atlas.symbols[k],p,n,angle,a,c,flip,-1,gone)

func part(book,index,p,n,a=1.,angle=0.,c=Color.WHITE,gone=0.,flip=false):
	stamp(atlas.part(book,index),p,n,angle,a,c,flip,-1,gone)

## 새로 그린 소품. 가로 폭을 주면 그림 비율대로 높이를 정한다. pin은 그림에서 p에 놓일 자리(0~1).
func prop(key,p,width,a=1.,angle=0.,gone=0.,flip=false,pin=Vector2(.5,.5),squash=Vector2.ONE,c=Color.WHITE):
	var tex=atlas.prop(key)
	if not tex:return
	var dim=tex.get_size()
	var span=Vector2(width,width*dim.y/dim.x)*squash
	var off=(Vector2(.5,.5)-pin)*span
	if flip:off.x=-off.x
	stamp(tex,p+off.rotated(angle),span,angle,a,c,flip,0,gone)

func hit_art(key,index,p,n,a=1.,angle=0.,gone=0.,flip=false,c=Color.WHITE):
	stamp(atlas.part(key,index),p,n,angle,a,c,flip,0,gone)

func spark(p,r,c=PEARL,a=1.,angle=0.,h=1.45):
	if a<=.005 or r<.35:return
	form(SPARK,p,Vector2(r*2.5,r*2.5*h),c,a,0.,0.,angle)

func mist(p,n,c,alpha=.52,angle=0.):
	form(HAZE,p,n,c,alpha,0.,0.,angle)

func flash(p,n,c,alpha=.6):
	form(HAZE,p,(Vector2(n,n) if n is float or n is int else n)*1.12,c,alpha)

func stroke(a,b,c,w=3.,opacity=1.):
	var d=b-a
	var len=d.length()
	if w<.05 or len<.6:return
	form(BEAM,(a+b)*.5,Vector2(len,w*3.4),c,opacity,1.,0.,d.angle())

func ray(a,b,c,w,opacity=1.,_core=.28):
	stroke(a,b,c,w*1.25,opacity)

## 꼬리가 따라 사라지는 빛줄기. head와 tail은 a에서 b까지의 비율이다.
func streak(a,b,c,w,head=1.,tail=0.,op=1.):
	var d=b-a
	var len=d.length()
	if len<.6 or head<=tail:return
	form(BEAM,(a+b)*.5,Vector2(len,w*3.4),c,op,head,tail,d.angle())

func ring(p,r,c,opacity=1.,w=3.,squash=1.,angle=0.,start=0.,end=TAU):
	if r<1. or w<=.08 or end-start<.005:return
	if end-start>TAU-.01:
		form(RING,p,Vector2(r,r*squash)*2.326,c,opacity,clampf(w/(r*1.163)*1.6,.006,1.),.5,angle)
	else:
		D.ellipse(self,p,r,squash,paint(c,opacity*alpha_gain),w,start,end,angle,48 if low else 74)

## 퍼지는 물결 한 겹. w는 앞선 뒤에 붙는 띠의 폭, hold는 지나간 자리에 남는 색의 세기다.
func tide(p,r,c,op=1.,w=36.,hold=0.):
	if r>2.:form(TIDE,p,r*2.062,c,op,clampf(w/r,.012,1.),hold)

func zone(p,r,c,op=1.,fill=1.,flare=0.,squash=1.):
	form(ZONE,p,Vector2(r,r*squash)*2.05,c,op,fill,flare)

func arc_cut(p,rad,c,theta,span,k,a=1.,thickness=6.,squash=.58,tilt=0.):
	if k<.01 or a<.01:return
	# 머리가 theta+span*k에 오는 궤적. 타원은 네모를 눌러 만든다.
	draw_set_transform(Vector2.ZERO)
	form(ORBIT,p,Vector2(rad,rad*squash)*2.22,c,a*clampf(thickness/4.,.4,1.),fposmod((theta+span*k)/TAU,1.),clampf(absf(span)*minf(k,.79)/TAU,.02,.96),tilt)

func slash(p,r,angle,c,k,gone=0.,a=1.,flip=false):
	form(SLASH,p,Vector2(r,r)*2.1,c,a,k,gone,angle,flip)

func pop(p,r,c,k,seed_value,a=1.):
	form(POP,p,Vector2(r,r)*2.,c,a,k,fposmod(seed_value*.137,1.))

## 큰 타격 섬광. 길이가 제각각인 가시가 터졌다가 가운데부터 비어 사라진다. 네 갈래 별 모양은 작은 빛점에만 쓴다.
func smite(p,r,c,k,seed_value,squash=Vector2.ONE,theta=0.):
	if k<=0. or k>=1.:return
	form(FLASH,p,Vector2(r,r)*2.*squash*(.78+.22*rise(k,0.,.22)),c,1.-ramp(k,.70,1.),k,fposmod(seed_value*.137,1.),theta)

func puff(p,r,c,k,seed_value,a=1.,squash=1.):
	form(PUFF,p,Vector2(r,r*squash)*2.,c,a,k,fposmod(seed_value*.173,1.))

func column(p,w,h,c,a=1.,width=1.,seed_value=0.):
	form(PILLAR,p-Vector2(0,h*.46),Vector2(w,h),c,a,width,fposmod(seed_value*.21,1.))

func blaze(p,w,h,c,gone,seed_value,a=1.):
	form(FIRE,p-Vector2(0,h*.44),Vector2(w,h),c,a,gone,fposmod(seed_value*.317,1.))

func tongue(p,w,h,c,gone,seed_value,a=1.):
	form(TONGUE,p-Vector2(0,h*.5),Vector2(w,h),c,a,gone,fposmod(seed_value*.317,1.))

func ribbon(points,c,width,alpha=1.,head=1.,tail=0.):
	if width<.02 or points.size()<2 or alpha<=.003:return
	var n=points.size()
	for i in range(1,n):
		var f=lerpf(tail,head,i/float(n-1))
		if f<.01:continue
		draw_line(points[i-1],points[i],paint(c,f*alpha*alpha_gain),maxf(.48,width*f),true)

## 굽은 길을 따라 그리는 빛 꼬리. 머리 쪽이 굵고 밝으며 꼬리로 갈수록 가늘게 사라진다.
static var _wake:ImageTexture
static func wake():
	if not _wake:
		var im=Image.create(64,8,false,Image.FORMAT_RGBA8)
		for x in 64:
			var d=absf((x+.5)/64.-.5)*2.
			var tone=lerpf(1.,.44,smoothstep(.12,.50,d))
			for y in 8:im.set_pixel(x,y,Color(tone,tone,tone,1.-smoothstep(.48,1.,d)))
		im.generate_mipmaps()
		_wake=ImageTexture.create_from_image(im)
	return _wake

func trail(points,c,width,alpha=1.):
	alpha=clampf(alpha*alpha_gain,0.,1.)
	var n=points.size()
	if alpha<=.01 or n<3:return
	var tex=wake()
	var a:Vector2
	var b:Vector2
	var tone:Color
	for i in n:
		var u=float(i)/(n-1)
		var way=(points[mini(i+1,n-1)]-points[maxi(i-1,0)]).normalized().orthogonal()
		var w=way*width*.5*pow(u,.8)
		var left=points[i]-w
		var right=points[i]+w
		var ink_=Color(c.r,c.g,c.b,6.+alpha*smoothstep(0.,.55,u)*.998)
		if i>0:draw_primitive(PackedVector2Array([a,b,right,left]),PackedColorArray([tone,tone,ink_,ink_]),PackedVector2Array([Vector2(0,.5),Vector2(1,.5),Vector2(1,.5),Vector2(0,.5)]),tex)
		a=left
		b=right
		tone=ink_

# 두 점을 잇는 굽은 길에서 from~to 구간을 잘라 낸 점들
static func curve(a,b,bend,from,to,n=18):
	var out=PackedVector2Array()
	for i in n+1:
		var f=lerpf(from,to,float(i)/n)
		out.append(a.lerp(b,f)+bend*(4.*f*(1.-f)))
	return out

## 전류. 손으로 그린 가지 세 장을 번갈아 늘여 쓴다. 선을 꺾어 그으면 굵기가 일정해 값싸 보인다.
func bolt(start,end,seed_value,t,c,w,alpha):
	if alpha*alpha_gain<.01:return
	var v=end-start
	var len=v.length()
	if len<3.:return
	var beat=int(seed_value)+floori(t*20.)
	var tall=clampf(len*.24,22.,64.)*clampf(.55+w*.11,.6,1.5)*(.82+.36*rand01(beat,3))
	mist((start+end)*.5,Vector2(len*.92,tall*1.5),c,alpha*.34,v.angle())
	hit_art("fx-arcs",posmod(beat,3),(start+end)*.5,Vector2(len*1.08,tall),minf(1.,alpha*1.1),v.angle(),0.,posmod(beat,2)==1)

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
		var fade=1.-t*t
		if j%3==0:spark(pos,w*(1.9+f)*(1.-t*.6),c,fade,spin+t,1.2)
		else:stroke(pos-heading*(9.+f*30.)*(1.-t),pos,c,w*(.7+f*.6)*(1.-t*.5),fade)

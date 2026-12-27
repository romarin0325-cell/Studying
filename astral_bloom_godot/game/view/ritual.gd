extends Node2D
## Character-specific scenic cues under the actors. The simulation owns every target,
## cooldown, hit radius and projectile. The score below uses only its current phase.
const MILK=Color("fffbf3")
const ICE=Color("83dbff")
const GOLD=Color("ffcf75")
const IRIS=Color("c58dff")
const DUSK=Color("0b1026")
const LACE=Color("ffbcda")
const WISH=[Vector2(57,390),Vector2(112,276),Vector2(195,337),Vector2(241,220),Vector2(313,279),Vector2(371,192),Vector2(398,311),Vector2(295,399)]
var v
func _ready():v=get_parent()

func tint(c,a):return Color(c,clampf(a,0.,1.))
func streak(a,b,c,w=1.):
	if a.distance_squared_to(b)>.3:draw_line(a,b,c,w,true)
func spark(o,r,c,rot=0.):
	if r<.15 or c.a<.012:return
	var pts=PackedVector2Array()
	for i in 8:
		var d=Vector2.from_angle(rot+i*TAU/8.)
		pts.append(o+d*r*(.26 if i%2 else 1.))
	draw_colored_polygon(pts,c)
func haze(o,size,c):
	if c.a<.009:return
	var wh=size if size is Vector2 else Vector2.ONE*size
	draw_texture_rect(v.app.flare,Rect2(o-wh*.5,wh),false,c)
func curtain(y,h,opacity,c):
	draw_polygon(PackedVector2Array([Vector2(-16,y-h),Vector2(466,y-h),Vector2(466,y+h),Vector2(-16,y+h)]),PackedColorArray([tint(c,opacity),tint(c,opacity),tint(c,0.),tint(c,0.)]))
func _draw():
	var g=v.g
	if not g:return
	if g.bombTime<=0:return
	var t=g.bombElapsed
	var f=clampf(t/g.bombDuration,0.,1.)
	var a=minf(1.,t*5.)*minf(1.,(g.bombDuration-t)*3.2)
	var height=g.height
	if g.bombKind=="hero" and g.kit==3 and g.bombState:
		cathedral(g.bombState.pillarX,t,a,height)
	if g.bombKind=="hero" and g.kit==0 and t>2.86:
		convergence(g,t,a)
	if not v.quality:return
	if g.bombKind=="corona":
		solar(Vector2(225,height*.4),t,f)
		return
	if g.bombKind=="holyflame":
		var center=v.xy(g.bombOrigin)
		for i in 37:
			var u=fposmod(3.81*i+t*(.91+.14*sin(i)),1.)
			var pos=center+Vector2(sin(i*7.1)*164*(1.-u*.48)+17*sin(u*9+i),69-u*513.)
			streak(pos,pos+Vector2(1.4,-(2+i%12)),tint(GOLD,a*sin(PI*u)*.86),1.97)
		return
	match g.kit:
		0:wish_stars(g,t,a)
		1:eclipse(g,t,a)
		2:firebird(g,t,a)
		4:ice(g,t,a)
		5:hour(g,t,a)
		6:slumber(g,t,a)
		7:ribbon(g,t,a)
		8:reverse(g,t,a)

func solar(center,t,f):
	var opacity=sin(PI*f)
	for i in 26:
		var u=Vector2.from_angle(TAU*i/26.+t*.35)
		var span=45.+f*119.
		var l=span+214.+sin(i*7.2)*146.
		var q=u.orthogonal()*(3.+i%4)
		var c=tint(GOLD,opacity*.36)
		draw_polygon(PackedVector2Array([center+u*span-q,center+u*span+q,center+u*l+q*.5,center+u*l-q*.5]),PackedColorArray([c,c,tint(MILK,0),tint(MILK,0)]))
		if i%2==0:spark(center+u*span*1.29,8.,tint(MILK,opacity),t)
	haze(center,Vector2(720,49),tint(MILK,opacity*.71))

func wish_stars(g,t,a):
	var leave=clampf((3.5-t)*2.,0.,1.)
	var light=a*leave
	var last=null
	for i in WISH.size():
		var w=WISH[i]
		var point=Vector2(w.x,w.y*g.height/876.)+Vector2(5*cos(t*.84+i),8*sin(t*.5+i*.67))
		var born=clampf((t-.068*i)*6.,0.,1.)
		var drop=t-(1.+.24*i)
		var beat=1.-clampf(absf(drop)*5.4,0.,1.)
		var strength=light*born*(1.-clampf(drop*3.,0.,.76))
		if last!=null and born>.0:
			streak(last,last.lerp(point,born),tint(ICE,.48*light),1.4)
		if drop>-.33 and drop<.35:
			var end=point+Vector2(23,152)
			var p=clampf((drop+.33)/.68,0,1.)
			streak(point,end.lerp(point,1.-p),tint(MILK,.52*strength),1.6)
		haze(point,62.+114.*beat,tint(ICE,.73*strength))
		spark(point,10.+12.*beat,tint(ICE,strength),t*.17)
		spark(point,6.+7.*beat,tint(MILK,strength),t*.17+.076)
		last=point

# The eighth meteor lands at 2.86 s. Fold its constellation into one star
# and release the wave on the existing 3.30 s damage beat.
func convergence(g,t,a):
	var center=Vector2(225,g.height*.34)
	var charge=clampf((t-2.86)/.44,0.,1.)
	var after=maxf(0.,t-3.3)
	var wave=1.-pow(1.-minf(1.,after/.57),3.)
	var power=charge*a*(1.-wave)
	var flash=exp(-absf(t-3.3)*10.)
	var radius=lerpf(134.,20.,charge*charge)+wave*252.
	haze(center,226.+127.*flash,tint(ICE,.62*power))
	if v.quality:
		for i in WISH.size():
			var origin=WISH[i]*Vector2(1,g.height/876.)
			var u=Vector2.from_angle(i*PI*.25)
			var point=center+u*radius
			if t<3.3:
				var end=origin.lerp(center,charge*charge)
				var tail=origin.lerp(center,pow(charge,4.))
				streak(tail,end,tint(ICE,.52*charge),6.)
				streak(tail,end,tint(MILK,.96*charge),2.)
				spark(end,6.+charge*6.,tint(GOLD,charge))
			else:
				streak(center+u*radius*.57,point,tint(ICE,power),4.)
				spark(point,14.,tint(MILK,power),PI*.25)
			var angle=u.angle()+.28*charge
			draw_arc(center,radius,angle,angle+.63,18,tint(ICE,power*.93),2.7,true)
			draw_arc(center,radius*.88,angle+.16,angle+.49,10,tint(GOLD,power),1.4,true)
		haze(center,Vector2(650,20.+flash*56.),tint(MILK,power*.91))
		haze(center,Vector2(37.+flash*51.,420.),tint(ICE,power*.8))

func eclipse(g,t,a):
	var point=v.xy(g.player)
	var shade=1. if g.timeStop>0 else clampf(1.-(t-1.28)*2.,0.,1.)
	draw_rect(Rect2(-22,-22,494,g.height+44),tint(Color("130820"),a*shade*.37))
	draw_circle(point,57,tint(Color("110829"),.72*shade),true,-1,true)
	for i in 16:
		var u=Vector2.from_angle(i*TAU/16.+t*.35)
		var q=56.+(i%5)*6.
		streak(point+u*q,point+u*(q+3.+i%3*11.),tint(IRIS,a*.64*shade),1.35)
	var release=clampf((t-1.31)/.39,0.,1.)
	if release>0. and release<1.:
		for i in 9:
			var y=i*g.height*.127
			var from=Vector2(-260.+release*966.,y-sin(i)*65)
			streak(from,from+Vector2(-332,78),tint(MILK,.52*sin(PI*release)),1.+i%3)

func firebird(g,t,a):
	var y=g.bombState.get("bandY",g.height)
	if t>1.62:return
	for i in 11:
		var x=i*49.+sin(i*8)*27.
		var p=Vector2(x,y+cos(i*2)*58)
		var u=Vector2(21*sin(t*4.+i),190+124*sin(i*3.2))
		var width=Vector2(30+i%7*3,0)
		draw_polygon(PackedVector2Array([p,p+width,p+u+width,p+u]),PackedColorArray([tint(Color("ff7131"),.51*a),tint(GOLD,.38*a),tint(GOLD,0.),tint(GOLD,0.)]))
	haze(Vector2(225,y),Vector2(870,244),tint(GOLD,.5*a))

func cathedral(x,t,a,height):
	var opacity=.76*a+.18
	var size=60.
	for s in [-1.,1.]:
		var outer=Vector2(x+s*size,-25)
		var inner=Vector2(x,-25)
		var stride=Vector2(0,height+50)
		draw_polygon(PackedVector2Array([outer,inner,inner+stride,outer+stride]),PackedColorArray([tint(GOLD,.24*opacity),tint(MILK,.54*opacity),tint(MILK,.17*opacity),tint(GOLD,.37*opacity)]))
		if not v.quality:continue
		for i in 6:
			var y=height*fposmod(i/6.-t*.198,1.)
			var edge=Vector2(x+s*52.,y)
			streak(edge,edge+Vector2(-32.*s,41.),tint(MILK,.63*opacity),1.04)
			streak(edge,edge+Vector2(-32.*s,-41.),tint(GOLD,.57*opacity),1.18)
			var point=edge+Vector2(-32.*s,41.)
			spark(point,7.,tint(MILK,.75*opacity))
			haze(point,52,tint(GOLD,.49*opacity))
	if v.quality:haze(Vector2(x,height*.45),Vector2(225,height*1.4),tint(GOLD,.61*a))

func snow_branch(origin,dir,size,f,c):
	var end=origin+dir*size*minf(1.,f*1.3)
	streak(origin,end,c,1.42)
	for i in 3:
		var p=origin+dir*size*(.22+i*.22)
		var extent=maxf(0.,f-(.15+i*.19))
		if extent<=.01:continue
		for side in [-1.,1.]:
			var u=dir.rotated(side*1.04)
			var tip=p+u*size*extent*.48
			streak(p,tip,c,1.21)
			if i==0 and extent>.33:
				var mid=p.lerp(tip,.68)
				streak(mid,mid+dir*size*.18*extent,c,1.0)
		spark(p,3.6,c)

func ice(g,t,a):
	var grow=clampf(t*2.2,0.,1.)
	for i in 12:
		var side=-1 if i%2 else 1
		var p=Vector2(225.+side*235,g.height*(.14+.153*(i/2))+.06*g.height*(i%2))
		var dir=Vector2(-side,cos(i)*.82).normalized()
		var f=grow*clampf(1.+.18*sin(i+t*4.),0.,1.)
		var w=60.+45.*abs(sin(i*.76))
		haze(p,Vector2(340,178),tint(ICE,.39*a))
		snow_branch(p,dir,w,f,tint(MILK,.74*a))

func hour(g,t,a):
	var center=Vector2(225,minf(260,g.height*.3))
	var beat=clampf((t-.55)/.24,0.,11.99)
	var wind=1.-fposmod(beat,1.)
	var hit=floori(beat)
	for i in 12:
		var dir=Vector2.from_angle((i-3)*TAU/12.)
		var p=center+dir*175
		var side=dir.orthogonal()
		var breakage=clampf((beat-i)*.33,0.,1.)
		var spilt=dir*42.*breakage*breakage
		for j in 2:
			var delta=side*(j*2.-1.)
			var mid=p+spilt+delta*(breakage*16.)
			draw_colored_polygon([mid-dir*14,mid+delta*7.,mid+dir*14],tint(GOLD if i<beat else ICE,.73*(1.-breakage)*a))
		if i==hit:haze(p,141,tint(LACE,wind*a))
	if t>=3.2:haze(center,Vector2(658,69),tint(MILK,a*.8))

func slumber(g,t,a):
	var hem=g.height*.76*(1.-pow(1.-minf(t/.72,1.),3.))
	for i in 11:
		var x=45.*i
		var p=Vector2(x,hem-18+cos(i*.628+t)*7.)
		var len=11.+(i%3)*7.
		if p.y>0.:
			streak(p,p+Vector2(0,len),tint(LACE,.77*a),1.4)
			spark(p+Vector2(0,len),6.,tint(GOLD,a),t*.18)
			haze(p+Vector2(0,len),26.,tint(GOLD,a*.6))

func ribbon(g,t,a):
	if v.focus_samples.size()<2:return
	for k in 2:
		var c=GOLD if k else LACE
		var last=v.focus_samples[0][k]
		for i in range(1,v.focus_samples.size()):
			var point=v.focus_samples[i][k]
			var f=1.-float(i)/float(v.focus_samples.size())
			streak(point,last,tint(c,.67*f*a),12*f)
			streak(point,last,tint(MILK,.86*f*a),4*f)
			last=point
		if t>3.39:
			var end=Vector2(g.bombState.cx,g.bombState.cy)
			var power=clampf((t-3.39)/.36,0.,1.)
			var p=v.focus_samples[0][k]
			streak(p,p.lerp(end,power),tint(c,.75*a),3.)

func reverse(g,t,a):
	if t>2.:return
	var p=v.xy(g.player)
	for i in 12:
		var s=i*TAU/12.-floorf(t*6.)*PI/30.
		var u=Vector2.from_angle(s)
		var w=(1.-t*.5)
		streak(p+u*(90.+w*17.),p+u*(93.+w*30.),tint(LACE,.8*a*w),2.)

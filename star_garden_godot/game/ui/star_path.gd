extends Control
## The path is projected onto an astrolabe. Drawn in the same coordinates
## used by the buttons, so chapter changes and safe-area resize cannot detach it.
const D=preload("res://field/palette.gd")
const A=D.A
const P=D.B
const PHONE=[Vector2(.166,.795),Vector2(.496,.773),Vector2(.831,.789),Vector2(.822,.465),Vector2(.501,.401),Vector2(.166,.48),Vector2(.171,.134),Vector2(.497,.090),Vector2(.818,.132)]
const LAND=[Vector2(.113,.709),Vector2(.365,.777),Vector2(.626,.734),Vector2(.868,.590),Vector2(.611,.437),Vector2(.372,.466),Vector2(.116,.283),Vector2(.361,.102),Vector2(.778,.143)]
var points=[]
var splines=[]
var flags=[]
var t=.0
var next=.0
var host
var first
var current
var cold
var tone
var pen
var radius=42.
var accent
var day=false
var done=0
var stars=[]
var titles=[]
var art=[]
var buttons=[]
var locked=[]
var perfect=[]
var focus=-1
var solo_at=false

func mount(layer,chapter):
	host=layer
	first=chapter*P.C.CHAPTER_STAGES+1
	current=mini(layer.p.cleared+1,P.C.MAIN_STAGES)
	cold=first<=P.C.PART_STAGES
	day=host.bright
	done=layer.p.cleared
	var colors=preload("res://ui/atlas_plate.gd").PIGMENTS[chapter%10]
	pen=Color(colors[5])
	accent=pen if day else Color(colors[3])
	tone=Color("9a4e1b") if day else A.GOLD
	var wide=host.wide or size.x/size.y>1.33
	var atlas=LAND if wide else PHONE
	var space_y=clampf(size.y*.082,29.,57.)
	radius=clampf(minf(size.x*(.078 if wide else .112),(size.y-3*space_y)/(7.52 if wide else 8.29)),26.,57. if wide else 50.)
	# Leave the label and the current-stage flourish inside the hit box.
	# At intermediate tablet widths the landscape constellation is drawn
	# on a shallow strip. Preserve a clear gutter between adjacent rows.
	var cap=56. if host.wide else 49.
	var space=3.
	radius=minf(radius,floorf((size.y-3.*cap-17.)/6.))
	var height=radius*2.+cap
	var pitch=height+space
	var top=radius+7.
	var foot=size.y-radius-cap-2.
	var slots=[]
	for item in atlas:slots.append(clampf(item.y*size.y,top,foot))
	var cols=[[7,5,1],[8,4,2]] if wide else [[6,5,0],[7,4,1],[8,3,2]]
	for col in cols:
		var upper=col[0]
		var center=col[1]
		var lower=col[2]
		slots[upper]=clampf(slots[upper],top,foot-2.*pitch)
		slots[center]=clampf(slots[center],slots[upper]+pitch,foot-pitch)
		slots[lower]=clampf(slots[lower],slots[center]+pitch,foot)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in atlas.size():
		var point=atlas[i]*size
		point.y=slots[i]
		points.append(point.round())
		var level=first+i
		var loc=P.chapters[level-1]
		var key=loc.bosses[0]
		titles.append([P.C.BOSSES[key].name,loc.name])
		art.append(A.boss(key))
		locked.append(level>current)
		perfect.append(level in host.p.perfect)
		var span=clampf(size.x*(.217 if wide else .302),91.,175.)
		var ht=height
		var box=Rect2(point-Vector2(span*.5,radius+4.),Vector2(span,ht))
		var action=host.click(self,box,"stage_"+str(level),host.select_stage.bind(level))
		# The hand-painted coin responds to light. Keep the touch region fixed.
		action.no_zoom=true
		action.sound="map" if not locked[i] else "deny"
		action.mouse_entered.connect(hover.bind(i))
		action.mouse_exited.connect(leave_point.bind(i))
		action.focus_entered.connect(hover.bind(i))
		action.focus_exited.connect(leave_point.bind(i))
		buttons.append(action)
	for i in range(1,points.size()):
		var p=points[i-1]
		var q=points[i]
		var delta=q-p
		var normal=delta.orthogonal().normalized()
		var rise=[0,1,-1,1,-1,1,1,-1,1][i]*clampf(delta.length()*.15,13.,56.)
		var ca=p+delta*.3+normal*rise
		var cb=p+delta*.73+normal*rise*.55
		var curve=PackedVector2Array()
		for j in 37:curve.append(p.bezier_interpolate(ca,cb,q,j/36.))
		splines.append(curve)
	set_process(not layer.reduced)
	queue_redraw()
	return self

func hover(i):
	focus=i
	queue_redraw()
	if host.wide:host.preview_stage(first+i)

func leave_point(i):
	if focus==i:
		focus=-1
		queue_redraw()
		if host.wide:host.preview_stage(clampi(current,first,first+8))

func _process(dt):
	if host.app.stack:return
	t+=dt
	if t>next:
		next=t+1./36.
		queue_redraw()

func _draw():
	if not host:return
	var wide=host.wide
	var m=size*.5
	var rad=minf(size.x,size.y)*.409
	for i in 12:
		# Small stars off the engraved rim shine in opposing pairs.
		var a=TAU*i/12.+.2618
		var pos=m+Vector2.from_angle(a)*rad
		var glimmer=.33+.33*sin(2.1*t+a*2.)
		D.star(self,pos,3.+3.*glimmer,Color(tone,.46+.52*glimmer))
	# One gilded traveller sweeps the conquered path, then rests at the
	# selected seal. Keep quiet points clear of competing flashes.
	var distance=clampf(current-first,0.,8.)
	var hand=fposmod(t*2.46,distance+3.65)
	for i in splines.size():
		var pts=splines[i]
		var active=first+i<current
		var ink=tone if active else accent
		draw_polyline(pts,Color("fffeead0") if day else Color("081429d1"),5.5,true)
		draw_polyline(pts,Color(ink,.83 if active else .64 if day else .54),2.1 if active else 1.65,true)
		for n in [10,16,23,27]:
			D.star(self,pts[n],3.8,Color(ink,.86 if active else .42))
		if active and not host.reduced:
			for j in 6:
				var phase=hand-.044*j-i
				if phase<0. or phase>=1.:continue
				var head=floori(phase*36.)
				var point=pts[head].lerp(pts[head+1],fposmod(phase*36.,1.))
				if j==0:
					D.glow(self,point,35.,Color(A.GOLD,.86))
					A.ico(self,"spark",point,16.,Color("fff6cc"))
				else:
					draw_circle(point,(6.-j)*.55,Color(tone,1.-j*.145),true,-1.,true)
	for i in points.size():stamp(i,wide)

func stamp(i,wide):
	var p=points[i]
	var done_=first+i<=done
	var here=first+i==current
	var next_=not locked[i]
	var r=radius*(1.+(.075 if here else .0))
	var state=buttons[i].light
	var phase=t*.77+i*1.78
	var c=A.GOLD if here or perfect[i] else A.MINT if done_ else Color("a3bbda") if cold else Color("dcb5ce")
	if day and not here:c=Color("d59946") if perfect[i] else Color("2b897c") if done_ else pen
	var pearl=c.lightened(.26)
	if focus==i:c=c.lightened(.16)
	if t<.65 and not host.reduced:
		var u=clampf((t-.023*i)/.36,0.,1.)
		r*=1.-.18*pow(1.-u,2.)+.071*sin(PI*u)
	r*=1.+state*.056
	var size_=r if next_ else r*.88
	var n=size_
	D.glow(self,p+Vector2(0,n*.16),n*3.5,Color("432e2774") if day else Color("061227cc"),true)
	if here or focus==i:
		D.glow(self,p,n*4.1,Color(c,.39+.08*sin(phase*4.)))
		for side in [0.,PI]:
			var a=t*.61+side
			draw_arc(p,n+7.,a,a+2.26,27,Color(tone if day else c,.9),1.8,true)
			A.ico(self,"spark",p+Vector2.from_angle(a)*(n+7),16.,pearl)
	if day:
		draw_circle(p,n+2.,Color("73441d") if here else Color("fff5d6"),true,-1.,true)
	draw_circle(p,n,Color("061932"),true,-1.,true)
	draw_circle(p,n-3.,Color("173450") if cold else Color("402843"),true,-1.,true)
	var dim=1. if next_ else .79+state*.20
	D.glow(self,p,n*2.14,Color(c,.29*dim))
	draw_arc(p,n,.0,TAU,64,Color(c,dim),2.,true)
	draw_arc(p,n-3.6,.0,TAU,64,Color(c,.44*dim),.86,true)
	draw_arc(p,n,.2,1.35,14,Color(pearl,.9*dim),2.8,true)
	var foot=p+Vector2(0,1.-n*.08)
	if next_:foot.y-=sin(phase*2.4)*(2.7 if here else 1.3)
	draw_texture_rect(art[i],A.center(foot,n*1.82),false,Color(dim,dim,dim+.05 if not next_ else dim,1.))
	var badge_=p+Vector2(-n*.78,-n*.67)
	var rr=clampf(n*.39,12.,18.)
	var oct=D.octagon(badge_,Vector2(rr,rr*.81),rr*.35)
	draw_colored_polygon(oct,Color("1c2a42") if not here else Color("943e16"))
	draw_polyline(D.outline(oct),Color(c,.81),1.4,true)
	A.draw_label(self,"%02d"%(first+i),badge_,roundi(rr*1.03),A.MILK if next_ else Color("c3cee5"),805)
	var seal=p+Vector2(n*.78,n*.58)
	if (not next_) or done_:
		draw_circle(seal,rr*.89,Color("081632"),true,-1.,true)
		draw_arc(seal,rr*.89,0,TAU,24,Color(c,.85),1.,true)
		A.ico(self,"crown" if perfect[i] else "check" if done_ else "lock",seal,rr*1.27 if done_ else rr*1.1,A.GOLD if perfect[i] else A.MINT if done_ else A.QUIET if day else c)
	var y=radius+(16. if here else 11.)
	var ww=minf(buttons[i].size.x-2.,size.x*(.235 if wide else .315))
	var font_size=19 if wide else 16
	while font_size>12 and A.measure(titles[i][0],font_size,790)>ww:font_size-=1
	var color=tone if here else A.MILK if next_ else Color("d9e4f3")
	if day:color=Color("883508") if here else Color("142744")
	var info=pen.darkened(.21) if day else Color("e2f0ff") if next_ else Color("bfcfe7")
	draw_texture_rect(A._light,A.center(p+Vector2(0,y+6),Vector2(ww*1.33,65)),false,Color("fff8e8ef") if day else Color("020c22c8"))
	var outline=0 if day else 2
	A.draw_label(self,titles[i][0],p+Vector2(0,y),font_size,color,790,"body",1,outline)
	A.draw_label(self,titles[i][1],p+Vector2(0,y+font_size+1),15 if wide else 13,info,625,"body",1,outline)

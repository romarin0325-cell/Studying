extends Control
## A five or six star merge is rarer than an ultimate. The accolade
## lives in the apron below the enemy path. It never owns a touch.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
var host
var clock=0.
var rank=0
var life=0.
var face
var title=""
var tint
var ribbon
var edges
var points
var left=0.
var title_w=0.
var title_size=32
var uid=-1
var cell=-1

func bind(scene):
	host=scene
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	stop()
	return self

func stop():
	visible=false
	set_process(false)
	rank=0

func hail(e):
	if host.reduced or e.rank<5 or host.s.telegraph or host.end_state:return
	var u=host.s.board[e.to]
	if not u or u.rank!=e.rank or (rank>e.rank and clock<.9):return
	cell=e.to
	uid=u.uid
	rank=e.rank
	title=B.H[e.hero].name
	face=A.thumb(e.hero)
	clock=0.
	modulate.a=.0
	visible=true
	set_process(true)

func arrange(manual):
	var top=rank==6
	# A manual drop already opens the companion's face and name below
	# the board. Reserve the portrait for an unattended auto merge.
	if manual:
		title="최고 성급" if top else "5성 달성"
		face=A.icon("crown" if top else "award")
	title_size=33
	title_w=A.measure(title,title_size,790,"title")
	while title_size>23 and title_w>259.:
		title_size-=1
		title_w=A.measure(title,title_size,790,"title")
	var total=76.+title_w+29.+rank*30.+17.
	left=360.-total*.5
	life=1.58 if top else 1.28
	tint=Color("ffe091") if top else Color("b8eaff")
	var bg=Color("09132cfd")
	var shade=Color("644126") if top else Color("254362")
	var soft=clampf(1.-(total+52.)/664.,.04,.44)*.5
	ribbon=A.gradient([Color(bg,0.),bg,shade.lerp(bg,.49),bg,Color(bg,0.)],true,[0.,soft,.53,1.-soft,1.])
	edges=A.gradient([Color(tint,0.),tint,Color("ffffec"),tint,Color(tint,0.)],true,[.0,.29,.5,.71,1.])
	points=Color("ffce64") if top else Color("bcf4ff")

func _process(dt):
	if not host or not host.b or host.dormant or not host.app.run:
		stop()
		return
	if host.app.suspended or host.app.paused or host.app.stack:return
	if clock<=0.:
		arrange(host.selected==cell)
	clock+=minf(.085,dt)
	if host.s.telegraph or host.end_state or clock>life or not host.omen.idle:
		stop()
		return
	var u=host.s.board[cell]
	if not u or u.uid!=uid:
		stop()
		return
	modulate.a=smoothstep(.0,.124,clock)*(1.-smoothstep(life-.31,life,clock))
	queue_redraw()

func _draw():
	if rank<5 or clock<=0.:return
	var enter=1.-pow(maxf(0.,1.-clock/.275),3.4)
	var fall=smoothstep(life-.26,life,clock)
	draw_set_transform(Vector2.ZERO,0.,size/D.GROUND)
	var y=746.+18.*(1.-enter)+16.*fall
	var n=664.*(.62+.38*enter)
	draw_texture_rect(ribbon,Rect2(360.-n*.5,y-26.,n,53.),false)
	for sign_ in [-1,1]:
		draw_texture_rect(edges,Rect2(360.-n*.5,y+sign_*27.,n,1.7),false)
		var arrow=Vector2(360.+sign_*(370.-left+17.*enter),y)
		D.glow(self,arrow,62.,Color(tint,.52))
		D.star(self,arrow,11.,tint,.29,4,clock*.48*sign_)
		var ray=arrow+Vector2(49.*sign_,0.)
		draw_polyline_colors(PackedVector2Array([arrow,ray]),PackedColorArray([tint,Color(tint,.0)]),2.,true)
	var badge=Vector2(left+30.-24.*(1.-enter),y-3.)
	D.glow(self,badge,84.,Color(tint,.51))
	draw_circle(badge,30.,Color("142339"),true,-1.,true)
	draw_arc(badge,30.,-.4*PI,1.43*PI,40,tint,2.3,true)
	draw_texture_rect(face,A.center(badge,60. if face is AtlasTexture else 49.),false)
	A.draw_label(self,title,Vector2(left+76.+title_w*.5,y-2.),title_size,A.MILK,790,"title",1,3)
	var x=left+76.+title_w+22.
	D.star(self,Vector2(x,y),7.5,tint,.34)
	var peak=(clock-.08)/.071
	for i in rank:
		var at=Vector2(x+26.+i*30.,y-1.)
		var j=clampf(peak-i,.0,2.35)
		var k=smoothstep(0.,.85,j)
		var flare=sin(j*.4255*PI)
		var offset=Vector2(.0,-5.2*flare)
		A.ico(self,"star",at,31.,Color("ffffff46"))
		if k>.01:
			var glow=tint.lerp(Color.WHITE,flare)
			D.glow(self,at+offset,60.+24.*flare,Color(glow,.32+.36*flare))
			A.ico(self,"star",at+offset,(31.+10.*flare)*k,points.lerp(Color("ffffec"),flare*.87))
			if j<2.32:
				D.star(self,at+Vector2(9.,-12.)+offset,10.*flare,Color.WHITE,.25,4,clock*2.)
	if rank==6:
		var flash=smoothstep(.34,.49,clock)*(1.-smoothstep(.52,.91,clock))
		if flash>.01:
			var glint=Vector2(112.+496.*smoothstep(.34,.91,clock),y-22.)
			D.glow(self,glint,Vector2(119.,21.),Color(A.GOLD,flash*.69))
			D.star(self,glint,17.*flash,A.MILK,.21,4,clock*2.8)

extends Control
## A rose window made of individually drawn engraved arcs, open buds
## and tapered needles. The foreground half can pass in front of the altar.
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
var tint=A.GOLD
var edge=A.MINT
var life=.0
var next=.0
var forward=false
var awake=true
var relief=1.
var dots=PackedVector2Array()
var bloom=0.
var star
var leaf
var aim
var bright=false
var bezel
var inlay
const ARTIFACT=preload("res://ui/inlay.gdshader")

func adorn(tone,rim,fore=false,day=false,still=false):
	tint=tone
	edge=rim
	forward=fore
	bright=day
	mouse_filter=MOUSE_FILTER_IGNORE
	star=A.icon("spark")
	leaf=A.frame("ur-kit",6)
	var seeds=RandomNumberGenerator.new()
	seeds.seed=0x971276
	for i in 44:dots.append(Vector2(seeds.randf_range(.177,.98),seeds.randf()*TAU))
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if still:
		life=1.26
		set_process(false)
	bezel=ColorRect.new()
	bezel.mouse_filter=MOUSE_FILTER_IGNORE
	inlay=ShaderMaterial.new()
	inlay.shader=ARTIFACT
	bezel.material=inlay
	add_child(bezel)
	inlay.set_shader_parameter("gold",edge.lerp(A.MILK,.32))
	inlay.set_shader_parameter("enamel",tint)
	inlay.set_shader_parameter("night",Color("4f3427") if bright else Color("132049"))
	inlay.set_shader_parameter("phase",life)
	inlay.set_shader_parameter("front",forward)
	resized.connect(fit)
	fit()
	return self

func fit():
	var n=minf(size.x*.442,size.y*.44)
	bezel.size=Vector2(2.22,2.5*.253)*n
	bezel.position=Vector2(.5,.81)*size-bezel.size*.5

func _process(dt):
	life+=dt
	inlay.set_shader_parameter("phase",life)
	if life>next:
		next=life+.025
		queue_redraw()

func _draw():
	if not awake or not star:return
	var time=life
	var foot=Vector2(.5,.81)*size
	var n=minf(size.x*.442,size.y*.44)
	var gold=edge.lerp(A.MILK,.27)
	var ratio=.253
	var zero=Vector2.ZERO
	if not forward:
		D.glow(self,foot,Vector2(n*3.,n*.84),Color(tint,.53))
		D.glow(self,foot,Vector2(n*1.6,n*.47),Color(gold,.72))
		var focus=foot-Vector2(0,n*.51)
		for i in 8:
			var angle=TAU*(i/8.)+.077*time
			var dir=Vector2.from_angle(angle)
			var perpendicular=dir.orthogonal()
			var target=focus+dir*n*(1.+.25*sin(i+time))
			draw_polygon(PackedVector2Array([focus,target+perpendicular*30.,target-perpendicular*30.]),PackedColorArray([Color(tint,.14),Color(tint,0.),Color(tint,0.)]))
	for i in 14:
		var a=TAU*i/14.-time*.21
		var dir=Vector2.from_angle(a)
		if (dir.y>0.)!=forward:continue
		var q=foot+dir*Vector2(n,n*ratio)
		var b=n*(.026+.022*(i%2))
		D.star(self,q,b,Color(A.MILK,.95),.33,4,a)
		D.glow(self,q,Vector2(b*4.2,b*3.8),Color(edge,.72))
	for j in dots.size():
		var d=dots[j]
		var k=fposmod(d.y*.16+time*(.23+.1*d.x),1.)
		var angle=d.y+time*.33
		var pt=Vector2.from_angle(angle)*Vector2(.78+.16*d.x,ratio)
		if (pt.y>.078)!=forward:continue
		var q=foot+Vector2(pt.x,pt.y-k*(.31+.61*d.x if forward else 1.65*d.x))*n
		var size_=n*(.036+.037*d.x)*sin(PI*k)
		if size_>2.:
			var a=sin(PI*k)*.83
			if j%5==0:
				draw_set_transform(q,time*.91+d.y,Vector2(1.,1.))
				draw_texture_rect(leaf,A.center(zero,Vector2(1.,1.36)*size_),false,Color(tint,a))
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(star,A.center(q,size_),false,Color(gold,a))
				if j%3==0:D.glow(self,q,size_*2.3,Color(tint,a*.76))

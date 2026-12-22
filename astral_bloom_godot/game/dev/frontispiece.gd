extends Control
## Release art rendered in-engine at 2x, using the same original compass as the launcher.
var icon
var show=FontVariation.new()
var hangul=FontVariation.new()
var halo
const DEEP=Color("081023")
const INK=Color("142944")
const COLD=Color("79dbc9")
const GOLD=Color("edd093")
const MILK=Color("fff3d0")
func _ready():
	show.base_font=load("res://type/Cinzel.ttf")
	show.variation_opentype={0x77676874:560.}
	hangul.base_font=load("res://type/NotoSansKR.ttf")
	hangul.variation_opentype={0x77676874:520.}
	var svg=FileAccess.get_file_as_string("res://mark.svg")
	var n=svg.find("<rect")
	svg=svg.left(n)+svg.substr(svg.find("/>",n)+2)
	var raster=Image.new()
	raster.load_svg_from_string(svg,3.)
	icon=ImageTexture.create_from_image(raster)
	var gradient=Gradient.new()
	gradient.offsets=PackedFloat32Array([0,.19,.37,.59,.81,1.])
	gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.8),Color(1,1,1,.49),Color(1,1,1,.21),Color(1,1,1,.04),Color(1,1,1,0.)])
	halo=GradientTexture2D.new()
	halo.width=640
	halo.height=640
	halo.gradient=gradient
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(.5,.5);halo.fill_to=Vector2(1.,.5)

func light(at,span,color):
	var size=span if span is Vector2 else Vector2.ONE*span
	draw_texture_rect(halo,Rect2(at-size*.5,size),false,color)
func star(at,r,c,angle=0.):
	var pts=PackedVector2Array()
	for i in 8:pts.append(at+Vector2.from_angle(angle+TAU*i/8.)*r*(.271 if i%2 else 1.))
	draw_colored_polygon(pts,c)
func print_line(f,word,y,h,spacing,c):
	var width=-spacing
	for letter in word:width+=f.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x+spacing
	var x=(1024.-width)*.5
	for letter in word:
		draw_string(f,Vector2(x,y),letter,HORIZONTAL_ALIGNMENT_LEFT,-1,h,c)
		x+=f.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x+spacing

func _draw():
	draw_set_transform(Vector2.ZERO,0.,Vector2(2,2))
	var center=Vector2(512,416)
	draw_rect(Rect2(0,0,1024,1024),DEEP)
	light(center,Vector2(974,818),Color("153e5c",.82))
	light(center,Vector2(533,583),Color("3b978f",.33))
	var rng=RandomNumberGenerator.new()
	rng.seed=29421
	for i in 327:
		var r=sqrt(rng.randf())*434.
		var angle=rng.randf()*TAU
		var pos=center+Vector2.from_angle(angle)*Vector2(r,r*.84)
		if r<87 or pos.y>598:continue
		var fade=(1.-pow(r/441.,3))*rng.randf_range(.22,.87)
		if i%17==0:star(pos,4.7,Color(GOLD,fade))
		else:draw_circle(pos,rng.randf_range(.45,1.6),Color(MILK,fade),true,-1.,true)
	for sign2 in [-1,1]:
		var pivot=center+Vector2(0,sign2*164)
		for i in 2:
			var angle=PI*.5*sign2
			var radius=277.+8.*i
			draw_arc(pivot,radius,angle+2.02,angle+TAU-2.02,154,Color(COLD,.23-i*.12),1.,true)
		var pts=PackedVector2Array()
		for step in range(-3,4):
			var x=step*87.
			var p=center+Vector2(x,sign2*(205.-pow(abs(x)/274.,2)*119.))
			pts.append(p)
			star(p,5.5 if step%2 else 8.,Color(GOLD,.91),0.)
		draw_polyline(pts,Color(GOLD,.33),1.,true)
	for i in 3:
		draw_arc(center,156.+i*6.,0.,TAU,230,Color(GOLD,.53 if i==0 else .18),1.55 if i==0 else .87,true)
	for i in 72:
		var u=Vector2.from_angle(i*TAU/72.)
		draw_line(center+u*171.,center+u*(183 if i%6==0 else 175.),Color(GOLD,.82 if i%6==0 else .46),1.4,true)
	for sign2 in [-1.,1.]:
		var v=Vector2(sign2,0)
		draw_line(center+v*183.,center+v*384.,Color(GOLD,.53),1.3,true)
		for i in 3:star(center+v*(253.+21.*i),11.-i*3.,GOLD if i==0 else COLD)
		light(center+v*253.,47.,Color(GOLD,.45))
	light(center,Vector2(680,70),Color(COLD,.24))
	draw_texture_rect(icon,Rect2(center-Vector2(162,162),Vector2(324,324)),false)
	light(center,60,Color(MILK,.21))
	light(center-Vector2(0,144),87,Color(MILK,.47))
	print_line(show,"ASTRAL BLOOM",702,75,4.75,MILK)
	print_line(hangul,"별의 잔향",779,32,14.,GOLD)
	for sign2 in [-1.,1.]:
		var v=Vector2(sign2,0)
		var at=Vector2(512,766)+v*147.
		star(at,7.,COLD,.17)
		draw_line(at+v*17.,at+v*103.,Color(GOLD,.58),1.3,true)

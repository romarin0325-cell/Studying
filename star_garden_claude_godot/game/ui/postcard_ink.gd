extends Control
## 기념사진의 앞뒤 두 겹. 뒤에는 발밑 그림자 하나, 앞에는 흰 사진 테두리와 색종이.
const D=preload("res://field/palette.gd")
const A=D.A
const TONES=[Color("ffffff"),Color("ffdb3c"),Color("53dcee"),Color("ff9db5"),Color("6f9bff")]
var bits=[]
var wind=0.
var lt=0.
var day=false
var front=true
var still=false
var crest_at
var span
var next=0.

func prepare(highlight,dawn,static_,center,breadth,count):
	front=highlight
	day=dawn
	still=static_
	crest_at=center
	span=breadth
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pick=RandomNumberGenerator.new()
	pick.seed=50386 if day else 64351
	for i in (count if front else 0):
		var z=pick.randf()
		bits.append(Vector4(pick.randf(),pick.randf(),pick.randf()*TAU,z*z))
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
		paper()
		border()
	else:burst()

func border():
	var m=clampf(minf(size.x,size.y)*.022,9.,18.)
	var c=Color.WHITE
	draw_rect(Rect2(0,0,size.x,m),c)
	draw_rect(Rect2(0,size.y-m,size.x,m),c)
	draw_rect(Rect2(0,0,m,size.y),c)
	draw_rect(Rect2(size.x-m,0,m,size.y),c)
	# 둥근 안쪽 모서리
	var r=m*1.5
	for x in [0,1]:
		for y in [0,1]:
			var corner=Vector2(m if x==0 else size.x-m,m if y==0 else size.y-m)
			var s=Vector2(1. if x==0 else -1.,1. if y==0 else -1.)
			var pts=PackedVector2Array([corner])
			for i in 9:
				var a=PI+PI*.5*i/8.
				pts.append(corner+(Vector2.ONE*r+Vector2.from_angle(a)*r)*s)
			draw_colored_polygon(pts,c)

func paper():
	var base=clampf(minf(size.x,size.y)*.017,5.,13.)
	for i in bits.size():
		var d=bits[i]
		var fall=fposmod(d.x+lt*(.045+.06*d.w),1.)
		var x=fposmod(d.y+.03*sin(lt*.8+d.z),1.)
		var center=absf(x-.5)
		var alpha=1.
		if center<.36 and fall>.24 and fall<.80:alpha=.0
		if alpha<=0.:continue
		var n=base*(.6+.9*d.w)
		draw_set_transform(Vector2(x*size.x,fall*(size.y+n*4.)-n*2.),lt*(1.+d.w)*(1. if i%2 else -1.)+d.z,Vector2(1.,.25+.75*absf(cos(lt*(1.5+d.w)+d.z))))
		var c=TONES[i%TONES.size()]
		match i%3:
			0:draw_colored_polygon(PackedVector2Array([Vector2(0,-n),Vector2(n*.9,n*.7),Vector2(-n*.9,n*.7)]),c)
			1:draw_colored_polygon(PackedVector2Array([Vector2(0,-n),Vector2(n*.62,0),Vector2(0,n),Vector2(-n*.62,0)]),c)
			_:draw_rect(Rect2(-n,-n*.24,n*2.,n*.48),c)
	draw_set_transform(Vector2.ZERO)

func burst():
	if wind<=0. or still:return
	var q=1.-wind
	var ease_=1.-pow(1.-q,3.)
	for i in 26:
		var a=i*2.39996
		var p=crest_at+Vector2(0,-minf(size.y*.20,span*.26))+Vector2(cos(a)*span*(.30+.30*fmod(i*.37,1.)),sin(a)*span*.30-span*.06)*ease_+Vector2(0,span*.25*q*q)
		var n=clampf(span*.014,6.,14.)*(1.-smoothstep(.6,1.,q))
		draw_set_transform(p,q*5.+i,Vector2(1.,.3+.7*absf(cos(q*9.+i))))
		draw_colored_polygon(PackedVector2Array([Vector2(0,-n),Vector2(n*.9,n*.7),Vector2(-n*.9,n*.7)]),TONES[i%TONES.size()])
	draw_set_transform(Vector2.ZERO)

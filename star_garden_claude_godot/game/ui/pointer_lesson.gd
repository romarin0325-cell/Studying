extends Control
## Taps, sweeps and destination rings follow the input's real hit rectangle.
const D=preload("res://field/palette.gd")
const A=D.A
var time=.0
var freeze=false
var mode=""
var from=Vector2.ZERO
var to=Vector2.ZERO
var emphasis=1.
var box
var height=43.

func _draw():
	if not box or mode=="none":return
	var t= .63 if freeze else fposmod(time,1.59)/1.59
	var start=to
	var color=A.LEMON
	var shade=Color("1b2a56")
	var bright=Color.WHITE
	var pulse=.5+.5*sin(t*TAU)
	var point=to
	var ring_radius=21.
	if mode=="drag":
		var dir=from.direction_to(to)
		var side=dir.orthogonal()
		var span=from.distance_to(to)
		var progress=.41 if freeze else smoothstep(.097,.679,t)
		if span<2.:return
		var thick=clampf(height*.086,3.,6.)
		var gap=clampf(height*.26,8.,17.)
		ring_radius=height*.385
		for b in [from,to]:
			var tone=bright if b==from else color
			draw_arc(b,ring_radius,0.,TAU,43,shade,thick+1,true)
			draw_arc(b,ring_radius,0.,TAU,43,tone,thick*.46,true)
		# 지나갈 길은 앞으로 흐르는 꺾쇠로 보여 준다.
		gap*=1.35
		for k in int(span/gap)+1:
			var dist=fposmod((k+t*3.)*gap,span)
			if dist<ring_radius*.9 or dist>span-ring_radius*1.1:continue
			var tip_=from+dir*dist
			for pass_ in [[shade,thick*1.7],[color,thick*.9]]:
				draw_polyline(PackedVector2Array([tip_+side*thick*1.7-dir*thick*1.5,tip_,tip_-side*thick*1.7-dir*thick*1.5]),pass_[0],pass_[1],true)
		point=from.lerp(to,progress)
		var tip=to-dir*ring_radius*.41
		for j in [-1,1]:
			var corner=tip+side*thick*2.2*j-dir*thick*2.3
			draw_line(corner,tip,shade,thick*1.63,true)
			draw_line(corner,tip,color,thick*.87,true)
		if not freeze:
			draw_circle(point,7.7,shade)
			draw_circle(point,5.4,bright)
		else:return
	else:
		ring_radius=clampf(minf(box.size.x,box.size.y)*.34,12.,26.)
		var r=ring_radius*(.41+1.03*t)
		draw_arc(to,r,0.,TAU,48,Color(color,(1.-t)*.86),2.8,true)
		if t>.17:
			draw_arc(to,r*.65,0.,TAU,44,Color(bright,(1.-t)*.9),1.4,true)
		point.y+=pulse*5.
	# A small white hand inked in navy with an aqua cuff. The finger tip lands
	# off the text baseline, leaving prices and skill costs visible.
	if mode!="drag":point+=Vector2(box.size.x*.21,box.size.y*.265)
	if point.x>size.x-43:point.x=size.x-43
	var rotate_=-.37
	if point.y>size.y-56:
		point.y=size.y-48
		point.x=clampf(box.end.x-14,27,size.x-35)
		rotate_=-.84
	var scale_=1. if freeze else .89+.14*pulse
	draw_set_transform(point,rotate_,Vector2.ONE*scale_)
	var outline=PackedVector2Array([Vector2(-7,29),Vector2(-12,20),Vector2(-12,16),Vector2(-9,15),Vector2(-5,17),Vector2(-4,3),Vector2(-2,0),Vector2(2,0),Vector2(4,3),Vector2(4,11),Vector2(8,11),Vector2(10,13),Vector2(13,13),Vector2(15,15),Vector2(18,15),Vector2(20,18),Vector2(20,25),Vector2(15,34),Vector2(-3,34)])
	draw_polyline(D.outline(outline),shade,5.,true)
	draw_colored_polygon(outline,bright)
	draw_line(Vector2(-6,17),Vector2(-3,23),Color("9fb4d8"),1.3,true)
	for k in [4.,10.,15.]:
		draw_line(Vector2(k,12.+k*.18),Vector2(k,18.+k*.19),Color("9fb4d8"),1.24,true)
	var cuff=PackedVector2Array([Vector2(-5,33),Vector2(17,33),Vector2(17,40),Vector2(-5,40)])
	draw_polyline(D.outline(cuff),shade,4.,true)
	draw_colored_polygon(cuff,A.AQUA)
	draw_set_transform(Vector2.ZERO)

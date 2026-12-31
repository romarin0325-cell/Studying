extends Control
## 소환 도입. 별 하나가 사선으로 떨어지고, 등급 색의 빗면이 화면을 닫는다.
const A=preload("res://ui/art.gd")
const HIT=.60
const END=1.16
var t=0.
var aim=Vector2.ZERO
var from=Vector2.ZERO
var tones=[]
var cover=Color.WHITE
func arrange(at,colors,last):
	mouse_filter=MOUSE_FILTER_IGNORE
	aim=at
	tones=colors
	cover=last
	from=Vector2(size.x+size.y*.10,-size.y*.16)
	return self

func trace(time):
	t=time
	queue_redraw()

func tail(a,b,width,near,far):
	var n=(b-a).normalized().orthogonal()*width
	draw_polygon(PackedVector2Array([a+n,a-n,b]),PackedColorArray([near,near,far]))

func _draw():
	var k=clampf((t-.06)/(HIT-.06),0.,1.)
	k=k*k*(1.6-.6*k)
	var head=from.lerp(aim,k)
	var dir=(from-aim).normalized()
	var u=size.y/900.
	if t<HIT+.05 and k>0.:
		var reach=size.y*(.30+.42*k)
		var side=dir.orthogonal()
		for i in tones.size():
			var off=side*(i-(tones.size()-1)*.5)*15.*u
			tail(head+off,head+off+dir*reach*(1.-.16*i),9.*u,Color(tones[i],.95),Color(tones[i],0.))
		tail(head,head+dir*reach*.8,6.*u,Color.WHITE,Color(1,1,1,0))
		var n=(26.+5.*sin(t*60.))*u
		for j in 2:
			var spin=t*5.+j*PI*.25
			var r=n*(1. if j==0 else .56)
			var pts=PackedVector2Array()
			for q in 8:pts.append(head+Vector2.from_angle(spin+q*PI*.25)*(r if q%2==0 else r*.27))
			draw_colored_polygon(pts,Color.WHITE)
	var hit=clampf((t-HIT)/.34,0.,1.)
	if hit>0. and hit<1.:
		var e=1.-pow(1.-hit,3.)
		draw_circle(aim,size.y*.34*e,Color(1.,1.,1.,.50*(1.-hit)))
		draw_arc(aim,size.y*.42*e,0.,TAU,72,Color(tones[0],1.-hit),10.*(1.-hit)*u+1.,true)
		for q in 12:
			var d=Vector2.from_angle(TAU*q/12.+.2)
			var a=aim+d*size.y*(.10+.34*e)
			draw_line(a,a+d*size.y*.11*(1.-hit),tones[q%tones.size()],5.*u*(1.-hit)+1.,true)
	# 빗면이 차례로 지나가며 다음 장면을 연다. 다음 장면이 밝으면 어두운 색부터, 어두우면 밝은 색부터 지나가 밝기가 한 방향으로만 바뀐다.
	var bands=tones+[Color.WHITE]
	bands.sort_custom(func(a,b):return a.get_luminance()<b.get_luminance())
	if cover.get_luminance()<.45:bands.reverse()
	bands.append(cover)
	var lean=size.y*.24
	for i in bands.size():
		var q=clampf((t-HIT-.10-i*.055)/.27,0.,1.)
		if q<=0.:continue
		q=1.-pow(1.-q,2.6)
		var x=lerpf(size.x+lean,-lean,q)
		draw_colored_polygon(PackedVector2Array([Vector2(x+lean,0),Vector2(size.x+lean*2.,0),Vector2(size.x+lean*2.,size.y),Vector2(x-0.,size.y)]),bands[i])

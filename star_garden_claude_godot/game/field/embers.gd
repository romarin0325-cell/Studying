extends "res://field/brush.gd"
## 불바닥에서 타오르는 불. 적 아래에 그려서 지나는 적과 체력 막대를 가리지 않는다.
## 손으로 그린 여덟 장짜리 불꽃을 장판마다 자리, 크기, 박자를 달리해 세운다. 먼 불부터 그려야 앞뒤가 생긴다.
const FRAME=Vector2(200,136)
var zones=[]
var flames

func watch(list,t):
	zones=list
	var on=zones.any(burns)
	if on or visible:advance(t)
	visible=on

static func burns(z):
	return z.hero=="flame_sage" and not z.orbit

## 길 위의 한 점이 들머리에서 얼마나 떨어져 있는지. 길은 (76,142)에서 시계 방향으로 돈다.
static func milestone(z):
	if absf(z.y-142.)<2.:return z.x-76.
	if absf(z.x-644.)<2.:return 568.+z.y-142.
	if absf(z.y-684.)<2.:return 1110.+644.-z.x
	return 1678.+684.-z.y

func _draw():
	var lit=zones.filter(burns)
	if lit.is_empty():return
	if not flames:flames=A.texture("fx-flames")
	# 장판이 많이 겹쳐도 불꽃 수는 일정한 선을 넘지 않는다.
	var n=clampi((20 if low else 48)/lit.size(),3,4 if low else 7)
	var row=[]
	for z in lit:
		var at=milestone(z)
		var alive=smoothstep(0.,.3,z.life)*smoothstep(0.,.24,z.total-z.life)
		if alive<=.01:continue
		for i in n:
			var key=float(z.uid)*1.73+i*3.17
			var u=((i+.5+(rand01(key,1)-.5)*.5)/n)*2.-1.
			var mile=clampf(at+u*z.radius*.86,8.,B.PATH_LENGTH-8.)
			var foot=D.road(mile)
			var flow=(D.road(mile+3.)-D.road(mile-3.)).normalized()
			# 길 안쪽과 바깥쪽에 번갈아 세운다. 세로 길에서는 불꽃이 길 폭을 거의 채우므로 조금만 흔든다.
			foot+=flow.orthogonal()*(1. if i%2 else -1.)*lerpf(5.,15. if absf(flow.x)>.5 else 9.,rand01(key,2))
			var size=lerpf(46.,68.,rand01(key,3))*(1.-.26*absf(u))*alive
			row.append([foot.y,foot+Vector2(0,12),size,int(clock*lerpf(8.5,11.,rand01(key,4))+rand01(key,5)*8.)%8,rand01(key,6)>.5])
	row.sort_custom(func(a,b):return a[0]<b[0])
	for f in row:
		var w=f[2]
		var h=w*FRAME.y/FRAME.x*1.06
		draw_set_transform(f[1],0.,Vector2(-1. if f[4] else 1.,1.))
		draw_texture_rect_region(flames,Rect2(-w*.5,-h,w,h),Rect2(Vector2(f[3]%4,f[3]/4)*FRAME,FRAME),Color(1,1,1,.94))
	draw_set_transform(Vector2.ZERO)

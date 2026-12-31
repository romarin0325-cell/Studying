extends Control
## 결과 창 뒤의 배경. 방금 지킨 장소 위로 꽃잎이 천천히 내린다.
const A=preload("res://ui/art.gd")
const TONES=[Color("ffffff"),Color("ffb9cf"),Color("ffe07a"),Color("ff9ebb"),Color("9adff0"),Color("ffffff"),Color("ffc7d8")]
var clock=0.
var count=0
var landmark=false

static func mount(page,layer,region):
	var won=page.r.won
	var day=page.bright
	var area=Rect2(Vector2.ZERO,layer.size)
	page.cutout(layer,A.scenery(region,true),area,0.,0.,Vector2(.5,.10),{"dusk":0. if day else 1.,"gray":0. if won else .65,"wash":Color("e9f5ff" if day else "141d48",.52 if won else .72),"wash_axis":Vector2(0.,1.),"wash_from":-.2,"wash_to":.9})
	var paper=page.place(layer,load("res://ui/afterglow.gd").new(),area)
	paper.mouse_filter=MOUSE_FILTER_IGNORE
	paper.landmark=page.landmark
	paper.count=0 if not won or page.r.abandoned else 26 if page.app.low else 64 if page.landmark else 44
	paper.clock=6. if not page.motion else 0.
	paper.set_process(paper.count>0 and not page.reduced)

func _process(dt):
	clock+=minf(dt,.08)
	queue_redraw()

func _draw():
	for j in count:
		var a=fmod(j*.61803,1.)
		var b=fmod(j*.32471+.17,1.)
		# 멀리 있는 것부터 작고 느리게, 가까운 것은 크고 빠르게 내린다.
		var deep=float(j)/count
		var speed=.060+.055*deep+.030*b
		var travel=clock*speed+b*.55-.62
		if travel<-.08:continue
		var y=fposmod(travel,1.16)
		var drift=sin(clock*(.5+a*.6)+j*2.1)*(16.+34.*deep)
		var at=Vector2(a*size.x+drift,(y-.07)*size.y)
		var n=(5.+11.*deep*deep+3.*b)*(1. if size.x>700. else .80)
		var turn=sin(clock*(.7+b*.8)+j)*1.1+j*2.4
		A.petal(self,at,n,turn,cos(clock*(.9+a*.8)+j*1.3),Color(TONES[j%TONES.size()],.62+.38*deep))
	draw_set_transform(Vector2.ZERO)

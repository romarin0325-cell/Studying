extends Control
## 둥근 진행 표시. 굵은 고리 하나와 가운데 숫자(또는 아이콘)만 쓴다.
const A=preload("res://ui/art.gd")
const Day=preload("res://ui/porcelain.gd")
var rate=.0
var tone=A.GOLD
var title=""
var day=false
func assign(progress,color=A.GOLD,text="",light=false):
	mouse_filter=MOUSE_FILTER_IGNORE
	title=text
	rate=clampf(progress,0.,1.)
	tone=color
	day=light
	return self

func _draw():
	var c=size*.5
	var thick=maxf(3.4,size.x*.105)
	var r=minf(c.x,c.y)-thick*.5-1.
	var ink=Day.METER.get(tone.to_html(false),tone) if day else tone
	draw_circle(c,r,Color("eef5fc") if day else Color("1a2452"))
	draw_arc(c,r,0.,TAU,64,Color("d3dfed") if day else Color("3f4f92"),thick,true)
	if rate>.004:draw_arc(c,r,-PI/2.,-PI/2.+TAU*rate,72,ink,thick,true)
	if title:A.draw_label(self,title,c,roundi(r*1.05),Color("24407f") if day else Color.WHITE,900)
	else:draw_texture_rect(A.icon("star"),Rect2(c-Vector2.ONE*r*.58,Vector2.ONE*r*1.16),false,ink)

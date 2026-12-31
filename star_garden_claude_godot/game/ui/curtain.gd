extends Control
## 큰 화면이 바뀔 때 지나가는 빗면. 새 화면은 이미 아래에 준비되어 있고,
## 이 노드는 덮은 상태에서 왼쪽으로 빠져나가기만 한다. 가려진 동안의 입력은 game.gd의 veiled()가 막는다.
const SPAN=.52
## 마지막 빗면이 화면 끝에 닿는 때. 이때부터 누를 수 있다.
const CLEAR=.48
var t=0.
var tones=[]
# 게임을 켤 때만 쓴다. 엔진의 시작 그림과 같은 자리에 로고를 얹고 잠깐 머문 뒤 함께 빠진다.
var crest
var crest_size=Vector2.ZERO

# 뒤에서부터 걷힌다. 남색이 걷힌 뒤에는 밝기가 한 방향으로만 바뀌도록 색을 놓는다. 밝고 어두운 띠가 번갈아 지나가면 화면이 깜박인다.
static func palette(day,kind="page"):
	if kind=="battle":
		if day:return [Color("eef7fe"),Color("ffdb3c"),Color("53dcee"),Color("24407f")]
		return [Color("1b2558"),Color("53dcee"),Color("ffdb3c"),Color("24407f")]
	return [Color("ffffff") if day else Color("2a3570"),Color("9be9f5"),Color("53dcee"),Color("24407f")]

static func sweep(host,area,colors):
	var n=load("res://ui/curtain.gd").new()
	n.tones=colors
	n.position=area.position
	n.size=area.size
	n.mouse_filter=MOUSE_FILTER_IGNORE
	n.z_index=170
	host.add_child(n)
	return n

static func opening(host,view,window_size,logo):
	var n=sweep(host,Rect2(Vector2.ZERO,view),palette(true))
	n.crest=logo
	n.crest_size=logo.get_size()*(view.x/maxf(1.,window_size.x))
	n.t=-.34
	return n

func _process(dt):
	t+=minf(dt,.05)
	if t>=SPAN:
		queue_free()
		return
	queue_redraw()

func _draw():
	var lean=size.y*.22
	for i in tones.size():
		var q=clampf((t-.02-(tones.size()-1-i)*.055)/.33,0.,1.)
		q=q*q*(3.-2.*q)
		var x=lerpf(size.x+lean,-lean,q)
		if x<=-lean+.5:continue
		draw_colored_polygon(PackedVector2Array([Vector2(-lean*2.,0),Vector2(x+lean*.5,0),Vector2(x-lean*.5,size.y),Vector2(-lean*2.,size.y)]),tones[i])
		if crest and i==tones.size()-1:
			var from=(size-crest_size)*.5+Vector2(x-size.x-lean,0.)
			draw_texture_rect(crest,Rect2(from,crest_size),false)

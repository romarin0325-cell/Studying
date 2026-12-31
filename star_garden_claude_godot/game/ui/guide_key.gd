extends Control
## Key suggestions for Rumi's wide desktop panels. The arrows represent
## the remaining distance along each board axis. No simulated gestures.
const A=preload("res://ui/art.gd")
var cards=[]
var verb=""
var advance=-1
var expected_width=0.
var coach
var seen_state=-99

func bind(owner_node):
	coach=owner_node
	mouse_filter=MOUSE_FILTER_IGNORE
	set_process(coach.current_mode=="drag")
	rethink()
	return self

func _process(_dt):
	if not is_instance_valid(coach) or not coach.visible or coach.current_mode!="drag" or not coach.source is Dictionary:return
	var arena=coach.teacher.base
	if not arena or arena.page_id!="battle":return
	var state=arena.keyboard if arena.carry_uid!=-1 else -1
	if state==seen_state:return
	seen_state=state
	rethink()

func key(label,x,orient=Vector2.ZERO,n=1):
	cards.append([label,expected_width,float(x),orient,n])
	expected_width+=x+5.

func describe(label,caption):
	key(label,maxf(29.,ceilf(A.measure(label,16,675))+15.))
	verb=caption

func rethink():
	expected_width=0.
	cards.clear()
	verb=""
	advance=-1
	var mentor=coach.teacher
	var id=coach.id
	if coach.current_mode=="drag" and coach.source is Dictionary:
		var start=int(coach.source.start) if seen_state<0 else seen_state
		var target=int(coach.source.finish)
		var dx=target%5-start%5
		var dy=target/5-start/5
		if seen_state<0:key("Enter",52)
		if (absi(dx)+absi(dy))<=2:
			for j in absi(dx):key("",27,Vector2(sign(dx),0))
			for j in absi(dy):key("",27,Vector2(0,sign(dy)))
		else:
			if dx:key("",40 if abs(dx)>1 else 26,Vector2(sign(dx),0),absi(dx))
			if dy:key("",40 if abs(dy)>1 else 26,Vector2(0,sign(dy)),absi(dy))
		key("Enter",52)
		advance=0
		if dx==0 and dy==0:verb="확정"
		elif seen_state>=0:verb="이동 후 확정"
	elif id.begins_with("cast/") and mentor.b:
		describe(str(1+mentor.b.s.deck.find(id.get_slice("/",1))),"필살기")
	elif id in ["summon","again"]:describe("S","소환")
	elif id=="auto":describe("A","자동")
	elif id in ["reward","draft"]:describe("1 – 3" if id=="reward" else "1 · 2","선택")
	elif id in mentor.DIRECT:
		var action={"lobby":"이어하기" if mentor.p.active else "출격","prepare":"출격","rejoin":"이어하기",
			"ten_go":"소환으로","ten_nav":"소환으로","ten":"무료 소환","team_auto":"자동 편성",
			"team_save":"편성 저장","stars":"받기","next":"초보자"}
		describe("Enter",action.get(id,""))
	elif id in ["hold","full"]:describe("Enter",coach.next_label)
	if cards:expected_width-=5.
	if verb and expected_width+9+A.measure(verb,16,650)>size.x:verb=""
	queue_redraw()

func _draw():
	if expected_width>size.x or cards.is_empty():return
	# 말풍선 색(낮/밤)에 맞춰 글자와 자판 색을 고른다.
	var paper=true
	var ink=Color("24407f") if paper else Color("dbe7ff")
	var rim=Color("a9bbd8") if paper else Color("5d70bb")
	var font=A.font(760)
	var px=15
	var baseline=roundf(size.y*.5+(font.get_ascent(px)-font.get_descent(px))*.5)
	for i in cards.size():
		var it=cards[i]
		var rect=Rect2(it[1],1,it[2],size.y-4.)
		var hot=advance==i
		var edge=Color("1b2a56") if hot else Color(ink,.45) if advance>i else ink
		var center=rect.get_center()
		var surface=StyleBoxFlat.new()
		surface.set_corner_radius_all(5)
		surface.set_border_width_all(1)
		surface.border_width_bottom=3
		surface.bg_color=A.LEMON if hot else Color("f3f8fe") if paper else Color("26336f")
		surface.border_color=Color("d9b400") if hot else rim
		draw_style_box(surface,rect)
		var p=Vector2(rect.position.x,baseline-1.)
		var iv=it[3]
		if iv==Vector2.ZERO:
			draw_string(font,p,it[0],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,px,edge)
		else:
			center.y-=1.
			if it[4]>1:
				center.x-=7.
				draw_string(font,Vector2(center.x+10,baseline-1.),str(it[4]),HORIZONTAL_ALIGNMENT_LEFT,14,15,edge)
			var head=center+iv*6.
			draw_line(center-iv*6.,head,edge,2.,true)
			for sign_ in [-1.,1.]:
				draw_line(head+iv*.2,head+iv.orthogonal()*sign_*5.-iv*5.,edge,2.,true)
	if verb:draw_string(A.font(700),Vector2(expected_width+9,baseline),verb,HORIZONTAL_ALIGNMENT_LEFT,size.x-expected_width-8,15,Color("56688f") if paper else Color("b8c7ee"))

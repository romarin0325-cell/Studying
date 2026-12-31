extends "res://tools/studio_look.gd"
## Compose with exactly the renderer used in battle, without running a save.
const View=preload("res://ui/cutin_view.gd")
const Page=preload("res://ui/page.gd")
var desk
var stage
var original=[]
var point=Vector2(.5,.5)
var source_area:Rect2
var panel_left:Rect2
var panel_right:Rect2
var drag=false
var preview_mode=0
var alternate=false
var cursor=.261
var running=false
var data={}
var base_y=0.
var view_box:Rect2

func open(studio,prior):
	desk=studio
	data=desk.fx
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	original=data.get("portrait",View.DEFAULT_FRAME)
	if not View.Frame.valid(original):original=View.DEFAULT_FRAME
	base_y=size.y-48.
	var split=floorf(size.x*.485)
	panel_left=Rect2(0,0,split-5,base_y-10)
	panel_right=Rect2(split+5,0,size.x-split-5,base_y-10)
	var x=panel_right.position.x
	var w=panel_right.size.x
	var y=panel_left.end.y
	if desk.id in ["joker","rumi"]:
		button("switch","특수 명칭",Rect2(panel_left.end.x-111,8,102,34),special,false,"",14)
	source_area=A.fit(Rect2(14,48,split-33,y-153),desk.atlas)
	var width=minf(w-14,(y-144)/.407)
	view_box=Rect2(x+(w-width)*.5,54+(y-144-width*.407)*.5,width,width*.407)
	var canvas=attach(Page.new(),"stage",view_box)
	canvas.clip_contents=true
	canvas.mouse_filter=MOUSE_FILTER_IGNORE
	stage=canvas.place(canvas,View.new(),Rect2(Vector2.ZERO,canvas.size))
	stage.assemble(canvas,false)
	for j in 3:
		var gap=(w-28.)/3.
		button("mode"+str(j),["직접 시전","자동","연출 줄이기"][j],Rect2(x+9+j*(gap+5),8,gap,37),select.bind(j),false,"",15)
	slider("scale",Rect2(108,y-89,split-189,25),.61,1.2,.001,func(_v):change())
	slider("height",Rect2(108,y-46,split-189,25),.69,1.,.001,func(_v):change())
	slider("time",Rect2(x+17,y-89,w-34,28),0.,1.,.001,seek)
	button("replay","재생",Rect2(x+14,y-53,92,38),play,false,"sound")
	button("undo","초기값",Rect2(panel_right.end.x-107,y-53,93,38),restore,false,"reload",15)
	button("done","연출 요소",Rect2(0,base_y+6,99,40),leave)
	field("snippet",Rect2(107,base_y+6,size.x-363,40),true,14)
	button("copy","복사",Rect2(size.x-247,base_y+6,94,40),copy,false,"copy")
	button("save","수정안에 담기",Rect2(size.x-144,base_y+6,144,40),emit,true,"plus")
	apply(prior if prior else original)
	select(0)
	set_process(false)

func slider(key,area,lo,hi,step,task):
	var n=attach(HSlider.new(),key,area)
	n.min_value=lo
	n.max_value=hi
	n.step=step
	n.value_changed.connect(task)

func value():
	return [snappedf(point.x,.001),snappedf(point.y,.001),snappedf(controls.scale.value,.001),snappedf(controls.height.value,.001)]

func apply(v):
	point=Vector2(v[0],v[1])
	controls.scale.set_value_no_signal(v[2])
	controls.height.set_value_no_signal(v[3])
	change()

func restore():
	apply(original)

func copy():
	DisplayServer.clipboard_set(controls.snippet.text)
	controls.copy.text="복사됨"

func emit():
	stop()
	desk.proposed.emit(desk.proposal())

func leave():
	stop()
	desk.close_frame()

func special():
	alternate=not alternate
	select(preview_mode)

func select(i):
	stop()
	preview_mode=i
	for j in 3:style(controls["mode"+str(j)],j==i)
	var subtitle=desk.hero.skill.name
	if "switch" in controls:
		style(controls.switch,alternate)
		if alternate:subtitle=View.B.F.RUMI_DREAM.name if desk.id=="rumi" else View.B.F.JOKER_NAMES.chaos
	stage.project(desk.id,desk.atlas,subtitle,Color(data.accent),value(),i==1,i==2,11,data.strike)
	change()

func change():
	controls.copy.text="복사"
	controls.snippet.text='"portrait": [%.3f, %.3f, %.3f, %.3f]'%value()
	if stage.life>0.:
		stage.set_frame(value())
		stage.pose(cursor*stage.life)
		controls.time.set_value_no_signal(cursor)
	queue_redraw()

func seek(pos):
	stop()
	cursor=pos
	stage.pose(cursor*stage.life)
	queue_redraw()

func stop():
	running=false
	if desk.player.playing:desk.player.stop()
	set_process(false)
	controls.replay.text="재생"

func play():
	if running:
		stop()
		return
	desk.player.play()
	running=true
	cursor=0.
	controls.replay.text="멈춤"
	set_process(true)

func _process(dt):
	if not running:return
	cursor+=dt/stage.life
	if cursor>=1.:
		stop()
		cursor=.30
	controls.time.set_value_no_signal(cursor)
	stage.pose(cursor*stage.life)
	queue_redraw()

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drag=event.pressed and source_area.has_point(event.position)
	elif not (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):return
	if drag:
		point=((event.position-source_area.position)/source_area.size).clamp(Vector2.ZERO,Vector2.ONE)
		change()

func _draw():
	panel(Rect2(Vector2.ZERO,size),INK,INK,0)
	panel(panel_left)
	panel(panel_right)
	text_at("눈 사이를 눌러 초점 맞추기",Vector2(17,24),16,LIGHT,670)
	sheet(desk.bg,source_area)
	draw_texture_rect(desk.atlas,source_area,false)
	var c=source_area.position+point*source_area.size
	for color in [INK,AQUA]:
		var thickness=4. if color==INK else 1.6
		draw_arc(c,10.,0.,TAU,40,color,thickness,true)
		for v in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(c+v*7,c+v*16,color,thickness,true)
	var x=panel_left.end.x
	var y=panel_left.end.y
	for j in 2:
		var py=y-77+j*43
		text_at(["그림 너비","최소 높이"][j],Vector2(17,py),15,WASH,650)
		text_at("%.3f"%value()[j+2],Vector2(x-62,py),15,GOLD,700)
	sheet(desk.bg,view_box)
	var a=panel_right.position.x
	text_at("%.2f  /  %.2f초"%[cursor*stage.life,stage.life],Vector2(a+108,y-34),15,LIGHT,640,"body",HORIZONTAL_ALIGNMENT_CENTER,panel_right.size.x-216)


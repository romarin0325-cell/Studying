extends "res://tools/studio_look.gd"
## Calibrate an individual source sheet in the same coordinate space as the
## ordinary attack. Extendible without changing a profile or a simulator.
const Score=preload("res://field/stance.gd")
const Schema=Score.Frame
const Preview=preload("res://tools/strike_stage.gd")
const DIR=["정면","뒷면","왼쪽","오른쪽"]
const FORMS={"trauma":"트라우마","miracle_cocoon":"고치","miracle_wing":"기적의 날개","abyss_wing":"심연의 날개"}
var desk
var base
var current
var original
var stages=[]
var variant=0
var view=0
var running=false
var slow=true
var cursor=-.023
var stage
var left:Rect2
var right:Rect2
var board:Rect2
var source_area:Rect2
var drag=false
var image
var y=0.

func open(host,prior):
	desk=host
	view=host.frame
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	original=Score.Library.specs[host.id].get("stance",Schema.DEFAULT)
	if not Schema.valid(original):original=Schema.DEFAULT
	base=(prior if Schema.same_set(original,prior) else original).duplicate(true)
	stages=[""]+base.get("forms",{}).keys()
	var mid=floorf(size.x*.455)
	y=size.y-58.
	left=Rect2(0,0,mid-5,y)
	right=Rect2(mid+5,0,size.x-mid-5,y)
	var unit=(left.size.x-24.)*.25
	for n in 4:
		button("dir"+str(n),DIR[n],Rect2(14+n*unit,12,unit-5,35),select.bind(n),false,"",15)
	var area=Rect2(16,56,left.size.x-32,y-142)
	var side=floorf(minf(area.size.x,area.size.y))
	source_area=Rect2((area.get_center()-Vector2.ONE*side*.5).round(),Vector2.ONE*side)
	if stages.size()>1:
		button("swap","기본형",Rect2(13,y-46,132,35),change_skin,false,"swap",14)
	var start=right.position.x
	var length=right.size.x
	var w=(length-22.)*.20
	for i in Schema.NAMES.size():
		button("pose"+str(i),Schema.NAMES[i],Rect2(start+13+(i%5)*w,12+(i/5)*39,w-5,33),set_pose.bind(i),false,"",15)
	slider("power",Rect2(start+98,94,length-180,22),Schema.MIN_POWER,Schema.MAX_POWER,.01,adjust)
	board=Rect2(start+13,128,length-26,y-239)
	var clip=attach(Control.new(),"screen",board)
	clip.mouse_filter=MOUSE_FILTER_IGNORE
	clip.clip_contents=true
	stage=Preview.new()
	clip.add_child(stage)
	stage.open(desk.id)
	slider("time",Rect2(start+15,y-101,length-30,28),-.15,.3,.001,seek)
	button("replay","재생",Rect2(start+14,y-55,87,41),play,false,"play")
	button("rate","¼배속",Rect2(start+109,y-55,80,41),speed)
	button("undo","초기값",Rect2(size.x-114,y-55,100,41),revert,false,"reload")
	button("done","네 방향",Rect2(0,y+12,96,40),leave)
	field("snippet",Rect2(105,y+12,size.x-361,40),true,14)
	button("copy","복사",Rect2(size.x-246,y+12,94,40),copy,false,"copy")
	button("save","수정안에 담기",Rect2(size.x-144,y+12,144,40),emit,true,"plus")
	load_variant(0)

func slider(id,rect,lo,hi,step,handler):
	var c=attach(HSlider.new(),id,rect)
	c.min_value=lo
	c.max_value=hi
	c.step=step
	c.value_changed.connect(handler)

func change_skin():
	load_variant(posmod(variant+1,stages.size()))

func load_variant(n):
	variant=n
	var key=stages[n]
	current=base.forms[key] if key else base
	controls.power.set_value_no_signal(current.strength)
	if "swap" in controls:controls.swap.text=FORMS.get(key,"기본형")
	image=desk.atlas
	if key:
		var replacement=desk.get_parent().preview_texture("unit-"+key)
		image=replacement if replacement else A.texture("unit-"+key)
	select(view)

func select(n):
	view=posmod(n,4)
	for j in 4:style(controls["dir"+str(j)],j==view)
	var size_=image.get_size()*.5
	stage.tex=A.cut(image,Rect2(Vector2(view%2,view/2)*size_,size_))
	update_preview()

func set_pose(n):
	current.action=Schema.ACTIONS[n]
	update_preview()
	if not running:play()

func adjust(v):
	current.strength=snappedf(v,.01)
	update_preview()

func update_preview():
	for i in Schema.NAMES.size():style(controls["pose"+str(i)],Schema.ACTIONS[i]==current.action)
	stage.time=cursor
	stage.prepare(stage.tex,stages[variant],view,Schema.pack(current),board.size)
	controls.snippet.text='"stance": '+JSON.stringify(base,"",false)
	controls.snippet.caret_column=0
	controls.copy.text="복사"
	controls.time.set_value_no_signal(cursor)
	queue_redraw()

func value():
	return base.duplicate(true)

func copy():
	DisplayServer.clipboard_set(controls.snippet.text)
	controls.copy.text="복사됨"

func emit():
	stop()
	desk.proposed.emit(desk.proposal())

func leave():
	stop()
	desk.close_strike()

func revert():
	stop()
	var key=stages[variant]
	var prior=original.forms[key] if key else original
	for attr in ["action","pins","strength"]:current[attr]=prior[attr].duplicate(true) if attr=="pins" else prior[attr]
	load_variant(variant)

func speed():
	slow=not slow
	controls.rate.text="¼배속" if slow else "1배속"

func stop():
	running=false
	controls.replay.text="재생"
	controls.replay.icon=A.icon("play")
	set_process(false)

func play():
	if running:
		stop()
		return
	cursor=-.15
	running=true
	controls.replay.text="멈춤"
	controls.replay.icon=A.icon("pause")
	set_process(true)
	present()

func seek(sec):
	stop()
	cursor=sec
	present()

func present():
	controls.time.set_value_no_signal(cursor)
	stage.present(minf(cursor,.3))
	queue_redraw()

func _process(dt):
	if not running:return
	cursor+=dt*(.25 if slow else 1.)
	if cursor>.3:
		cursor=.3
		stop()
	present()

func _gui_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		drag=e.pressed and source_area.has_point(e.position)
	elif not (e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT):return
	if not drag:return
	var p=(e.position-source_area.position)/source_area.size-Vector2(.5,.9375)
	current.pins[view]=[clampi(roundi(p.x*100),-Schema.X,Schema.X),clampi(roundi(p.y*100),Schema.TOP,Schema.BOTTOM)]
	if cursor>=.03 or cursor<-.12:cursor=-.023
	update_preview()

func _draw():
	if not current:return
	panel(Rect2(Vector2.ZERO,size),INK,INK,0)
	panel(left)
	panel(right)
	sheet(desk.bg,source_area)
	draw_texture_rect(stage.tex,source_area,false)
	var p=current.pins[view]
	var at=source_area.position+source_area.size*(Vector2(.5,.9375)+Vector2(p[0],p[1])*.01)
	for hue in [INK,AQUA]:
		var thick=4. if hue==INK else 1.52
		draw_arc(at,10.,0.,TAU,42,hue,thick,true)
		for v in Preview.AXES:draw_line(at+v*5.,at+v*19.,hue,thick,true)
	text_at("손이나 무기 끝을 눌러 발사점 맞추기",Vector2(16,y-63),15,LIGHT,620)
	var l=left.end.x-202.
	text_at("X   %s      Y   %s"%[p[0],p[1]],Vector2(l,y-29),16,GOLD,720,"body",HORIZONTAL_ALIGNMENT_RIGHT,181)
	text_at("동작 강도",Vector2(right.position.x+17,105),15,WASH,660)
	text_at("%.2f"%current.strength,Vector2(size.x-57,105),15,GOLD,720)
	panel(board,INK,RIM)
	text_at("고정 표적",board.position+Vector2(12,17),13,WASH,600)
	var label="준비" if cursor<-.0005 else "발사" if cursor<.05 else "마무리"
	text_at("%s  %+.0f ms"%[label,cursor*1000.],Vector2(right.position.x+190,y-34),15,LIGHT,660,"body",HORIZONTAL_ALIGNMENT_CENTER,right.size.x-304)
	var a=controls.time.position+Vector2(8+(controls.time.size.x-16)/3.,-1)
	draw_colored_polygon(PackedVector2Array([a+Vector2(-4,-4),a+Vector2(4,-4),a+Vector2(0,2)]),GOLD)


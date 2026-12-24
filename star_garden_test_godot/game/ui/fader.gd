extends Control
## A single captured pointer previews a ten-step music/effects setting.
## A vertical drag, cancellation or focus loss discards the preview.
const A=preload("res://ui/art.gd")
var target
var key
var amount:int
var shown:int
var reading:Label
var finger=-3
var start=Vector2.ZERO
var tracking=false

func bind(host,setting,value,readout):
	target=host
	key=setting
	reading=readout
	amount=value
	shown=amount
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_HSIZE
	set_meta("action",key+"_scale")
	queue_redraw()

func fraction(at):
	return clampf((at.x-10.)/maxf(1.,size.x-20.),.0,1.)

func preview(at):
	var next=roundi(fraction(at)*10.)*10
	if next!=shown:
		shown=next
		reading.text=str(shown)
		if tracking:target.app.vibrate(3)
		queue_redraw()

func drop():
	tracking=false
	finger=-3
	shown=amount
	if is_instance_valid(reading):reading.text=str(shown)
	queue_redraw()

func _notification(what):
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and finger!=-3:drop()

func _gui_input(e):
	if not target or not target.app.allows(self) or e.device==InputEvent.DEVICE_ID_EMULATION:return
	var touch=e is InputEventScreenTouch or e is InputEventScreenDrag
	var mouse=e is InputEventMouseButton or e is InputEventMouseMotion
	if not mouse and not touch:return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	var id=e.index if touch else -1
	if finger!=-3 and finger!=id:return
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		if e.canceled:drop()
		elif e.pressed:
			finger=id
			start=e.position
			tracking=false
			preview(start)
			queue_redraw()
		elif finger==id:
			if absf(e.position.y-size.y*.5)>size.y:
				drop()
				return
			preview(e.position)
			finger=-3
			tracking=false
			if amount!=shown:target.tune(key,shown)
			else:queue_redraw()
	elif finger==id:
		var movement=(start-e.position).abs()
		if not tracking and movement.y>9. and movement.y>movement.x:
			drop()
			return
		if movement.x>6.:tracking=true
		preview(e.position)
	else:return
	accept_event()

func _draw():
	if not target:return
	var y=size.y*.5
	var a=Vector2(10.,y)
	var b=Vector2(size.x-10.,y)
	var grip=a.lerp(b,shown*.01)
	draw_line(a,b,Color("071328"),11.,true)
	draw_line(a,b,Color("345473"),6.,true)
	if shown>0:draw_line(a,grip,A.GOLD,6.,true)
	for i in 11:
		var p=a.lerp(b,i*.1)
		draw_circle(p,1.55,Color("fff8c3") if i*10<=shown else Color("9abcd7"),true,-1.,true)
	if finger!=-3:draw_circle(grip,19.,Color("ffe78a30"),true,-1.,true)
	draw_circle(grip,11. if finger!=-3 else 9.,Color("08172d"),true,-1.,true)
	draw_circle(grip,9. if finger!=-3 else 7.,A.GOLD,true,-1.,true)
	draw_circle(grip+Vector2(-1.2,-1.6),4.3,Color("fff6d7"),true,-1.,true)

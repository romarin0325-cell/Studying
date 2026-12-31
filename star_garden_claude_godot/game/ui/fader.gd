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
	var a=10.
	var b=size.x-10.
	var x=lerpf(a,b,shown*.01)
	var paper=target.bright
	var held=finger!=-3
	A.slab(self,Rect2(a-4.,y-4.,b-a+8.,8.),Color("dbe5f2") if paper else Color("121a41"),4.)
	if shown>0:A.slab(self,Rect2(a-4.,y-4.,x-a+8.,8.),A.AQUA,4.)
	for i in range(1,10):
		var tx=lerpf(a,b,i*.1)
		if absf(tx-x)>12.:draw_rect(Rect2(tx-.75,y-1.5,1.5,3.),Color(1,1,1,.85) if i*10<shown else Color("9fb2cf") if paper else Color("4d5da0"))
	if held:A.slab(self,Rect2(x-15.,y-19.,30.,38.),Color(A.AQUA,.22),8.,.2)
	var box=Rect2(x-9.,y-13.,18.,26.)
	A.slab(self,Rect2(box.position+Vector2(0,1.5),box.size),Color(.05,.09,.25,.20 if paper else .5),5.,.2)
	A.slab(self,box,Color.WHITE,5.,.2,Color("24407f") if paper else Color("8fe9f8"),2.)

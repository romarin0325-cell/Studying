extends Control
## A narrow marker outside the touchable surface of the list. On desktop,
## the unused margin is a draggable track. Small swipes always target content.
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
var host
var v
var held=false
var glow=false
var offset=0.
var front=0.
var span=0.
var travel=0.
var last=0.
var day=false

func attach(scroll,light):
	host=scroll
	day=light
	name="ReadingPosition"
	v=host.get_v_scroll_bar()
	visible=false
	mouse_filter=MOUSE_FILTER_IGNORE if OS.has_feature("mobile") else MOUSE_FILTER_STOP
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	mouse_entered.connect(hover.bind(true))
	mouse_exited.connect(hover.bind(false))
	host.item_rect_changed.connect(sync)
	host.visibility_changed.connect(sync)
	v.changed.connect(sync)
	v.value_changed.connect(slide)
	sync()

func sync():
	if not is_inside_tree() or not is_instance_valid(host):return
	position=host.position+Vector2(host.size.x,3.)
	size=Vector2(12.,maxf(0.,host.size.y-6.))
	last=maxf(0.,v.max_value-v.page)
	visible=host.visible and last>1. and size.y>50. and v.page>0.
	if not visible:
		held=false
		return
	span=clampf(size.y*v.page/v.max_value,35.,size.y-8.)
	travel=size.y-span
	slide(v.value)

func slide(at):
	if not visible or last<=0.:return
	front=clampf(at/last,0.,1.)*travel
	queue_redraw()

func hover(inside):
	glow=inside
	queue_redraw()

func _gui_input(e):
	if not visible or travel<=0. or last<=0. or e.device==InputEvent.DEVICE_ID_EMULATION:return
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			held=e.pressed
			if held:
				offset=e.position.y-front if e.position.y>=front and e.position.y<=front+span else span*.5
				v.value=(e.position.y-offset)*last/travel
			queue_redraw()
			accept_event()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			v.value+=v.page*.12*e.factor*(-1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.)
			accept_event()
	elif e is InputEventMouseMotion and held:
		if not (e.button_mask&MOUSE_BUTTON_MASK_LEFT):
			held=false
			queue_redraw()
			return
		v.value=(e.position.y-offset)*last/travel
		accept_event()

func _notification(what):
	if held and what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		held=false
		queue_redraw()

func _draw():
	if not visible:return
	var x=size.x*.5
	var a=Vector2(x,front+4.)
	var b=Vector2(x,front+span-4.)
	var col=Color("367994") if day else A.GOLD
	var lit=held or glow
	draw_line(Vector2(x,3),Vector2(x,size.y-3),Color(col,.23 if day or lit else .13),1.,true)
	draw_line(a,b,Color("09122b63"),6. if lit else 4.,true)
	draw_line(a,b,Color(col,.98 if lit else .72),4. if lit else 2.,true)
	for point in [a,b]:D.star(self,point,4.8 if lit else 3.5,col,.48)


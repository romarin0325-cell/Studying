extends Control
## Coordinates are in local points and remain anchored at the contact midpoint.
## The image always uses a uniform scale, including on very narrow displays.
signal tapped()
signal scale_changed(value)
var canvas:TextureRect
var base=Vector2.ZERO
var offset=Vector2.ZERO
var zoom=1.
var fingers={}
var origin=Vector2.ZERO
var dragging=false
var catch_scroll=false
var size_prev
var point
var history=0
var pinched=false
var tap_time=0

func bind(tex:Texture2D):
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	clip_contents=true
	canvas=TextureRect.new()
	canvas.texture=tex
	canvas.mouse_filter=MOUSE_FILTER_IGNORE
	canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	canvas.stretch_mode=TextureRect.STRETCH_SCALE
	canvas.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(canvas)
	var w=tex.get_size()
	base=w*minf(size.x/w.x,size.y/w.y)
	fix()
	return self

func fix():
	var span=base*zoom
	var limit=((span-size)*.5).max(Vector2.ZERO)
	offset=offset.clamp(-limit,limit)
	canvas.size=span
	canvas.position=(size-span)*.5+offset
	mouse_default_cursor_shape=Control.CURSOR_DRAG if zoom>1.001 else Control.CURSOR_POINTING_HAND

func set_zoom(value,at=null):
	var previous=zoom
	zoom=clampf(value,1.,4.)
	var center=size*.5 if at==null else at
	offset=offset*(zoom/previous)+(center-size*.5)*(1.-zoom/previous)
	fix()
	scale_changed.emit(zoom)

func finger_span():
	var v=fingers.values()
	return [v[0].distance_to(v[1]),(v[0]+v[1])*.5]

func put(idx,pt):
	if fingers.is_empty():
		dragging=false
		pinched=false
		origin=pt
		tap_time=Time.get_ticks_msec()
	fingers[idx]=pt
	if fingers.size()>=2:
		pinched=true
		dragging=true

func release(idx,pt):
	if not fingers.has(idx):return
	fingers.erase(idx)
	if not fingers.is_empty():return
	if not dragging and not pinched and origin.distance_to(pt)<10. and Time.get_ticks_msec()-tap_time<620:
		if zoom>1.001:set_zoom(1.)
		else:tapped.emit()

func drag(idx,pt):
	if not fingers.has(idx):return
	var last=fingers[idx]
	var pair=fingers.size()>=2
	var before=finger_span() if pair else []
	fingers[idx]=pt
	if pair:
		var after=finger_span()
		if minf(before[0],after[0])>=10.:
			offset+=after[1]-before[1]
			set_zoom(zoom*after[0]/before[0],after[1])
	elif origin.distance_to(pt)>6. or dragging:
		dragging=true
		offset+=pt-last
		fix()

func _gui_input(event):
	if event.device==InputEvent.DEVICE_ID_EMULATION:return
	if event is InputEventScreenTouch:
		if event.pressed:put(event.index,event.position)
		else:release(event.index,event.position)
	elif event is InputEventScreenDrag:drag(event.index,event.position)
	elif event is InputEventMagnifyGesture:set_zoom(zoom*event.factor,event.position)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:put(-1,event.position)
			else:release(-1,event.position)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:set_zoom(zoom*1.22,event.position)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:set_zoom(zoom/1.22,event.position)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:drag(-1,event.position)
	else:return
	accept_event()

func _notification(what):
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		fingers.clear()
		dragging=false
		pinched=false

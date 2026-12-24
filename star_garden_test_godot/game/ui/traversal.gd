extends Node2D
## Keyboard access for stacked panels. A page beneath a dialog cannot become
## part of the current tab order. Navigation state is local to the view.
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
const ACCEPT=[KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
const ARROWS=[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]
var app
var armed=false
var mark=null
var paths={}
var tick=0.
var key=""
var context=0

func bind(game):
	app=game
	name="Keyboard"
	z_index=180
	set_process(false)

func valid(n):
	return is_instance_valid(n) and n is BaseButton and n.is_inside_tree() and n.is_visible_in_tree() and not n.is_queued_for_deletion() and n.focus_mode!=Control.FOCUS_NONE and not n.disabled and n.mouse_filter!=Control.MOUSE_FILTER_IGNORE and n.has_meta("action") and n.get_meta("action") not in ["","dismiss"] and app.allows(n)

func active():
	return armed and valid(mark) and mark.has_focus()

func gather(host,into):
	var order=host.get_children()
	# Formation, settings and guides can insert a stationary toolbar after
	# constructing their scroll view. Tab follows the visible reading order.
	var surface=app.top()
	if surface.get("surface")==host and surface.get("scroll_host") and surface.get("foot"):
		order.erase(surface.scroll_host)
		order.erase(surface.foot)
		order.append(surface.scroll_host)
		order.append(surface.foot)
	for item in order:
		if not item is Control or not item.visible or item.is_queued_for_deletion():continue
		if valid(item):into.append(item)
		if item.get_child_count()>0:gather(item,into)

func items():
	var result=[]
	var teaching=app.guide and app.guide.active
	if teaching:gather(app.guide.overlay,result)
	gather(app.top(),result)
	if teaching:
		# A forward Tab should never default to skipping a lesson when
		# a primary action exists. Shift-Tab still reaches the skip link.
		var direct=app.guide.DIRECT.get(app.guide.id,"")
		var primary=null
		var skip=null
		for button in result:
			var target=button.get_meta("action")
			if target=="coach_skip":skip=button
			elif target==direct or not direct and target=="coach_next":primary=button
		if skip:result.erase(skip);result.append(skip)
		if primary:result.erase(primary);result.push_front(primary)
	return result

func _page():
	return app.top().page_id+str(app.stack.size())

func step(back):
	var list=items()
	if list.is_empty():
		clear()
		return
	var n=list.find(mark) if active() else -1
	if n<0:n=0 if back else -1
	choose(list[posmod(n+(-1 if back else 1),list.size())])

func choose(node):
	if not valid(node):return
	armed=true
	tick=0.
	mark=node
	key=node.get_meta("action")
	paths[_page()]=key
	node.grab_focus()
	reveal(node)
	set_process(true)
	queue_redraw()

func reveal(node):
	var n=node.get_parent()
	while n is Control:
		if n is ScrollContainer:n.ensure_control_visible(node)
		n=n.get_parent()

func clear():
	armed=false
	mark=null
	paths.clear()
	key=""
	set_process(false)
	queue_redraw()

func page_changed():
	context+=1
	var owner=get_viewport().gui_get_focus_owner()
	if owner and (not app.top().is_ancestor_of(owner) or not owner.is_visible_in_tree()):owner.release_focus()
	if not armed:return
	mark=null
	reconnect.call_deferred(context)

func reconnect(version):
	if not is_inside_tree() or version!=context or not armed or not app.top():return
	var want=paths.get(_page(),"")
	var buttons=items()
	if buttons.is_empty():
		clear()
		return
	for option in buttons:
		if option.get_meta("action")==want:
			choose(option)
			return
	choose(buttons[0])

func _input(e):
	if not app or app.shutting_down or not app.prepared:return
	if e is InputEventMouseButton or e is InputEventScreenTouch:
		if e.pressed and armed:
			if is_instance_valid(mark):mark.release_focus()
			clear()
		return
	if app.suspended or app.blocked or not e is InputEventKey or not e.pressed:return
	var k=e.keycode
	if k==KEY_TAB and not e.alt_pressed and not e.ctrl_pressed and not e.meta_pressed:
		step(e.shift_pressed)
		get_viewport().set_input_as_handled()
	elif k in ACCEPT:
		if armed and not active():
			step(false)
			get_viewport().set_input_as_handled()
		elif not armed:
			var old=get_viewport().gui_get_focus_owner()
			if old is BaseButton:old.release_focus()
	elif k in ARROWS:
		if app.guide.active or app.top().page_id in ["library","memory","artwork"]:return
		if active() and not (app.top()==app.base and app.run):
			step(k in [KEY_UP,KEY_LEFT])
			get_viewport().set_input_as_handled()
		else:
			var old=get_viewport().gui_get_focus_owner()
			if old is BaseButton:old.release_focus()
			clear()
	elif k in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_HOME,KEY_END] and app.stack:
		var pane=app.top().get("scroll_host")
		if pane is ScrollContainer and not app.guide.active:
			var distance=roundi(pane.size.y*.8)*(1 if k==KEY_PAGEDOWN else -1)
			pane.scroll_vertical=0 if k==KEY_HOME else 1000000 if k==KEY_END else pane.scroll_vertical+distance
			clear()
			get_viewport().set_input_as_handled()

func _process(dt):
	if not armed:return
	if not is_instance_valid(mark) or not mark.is_inside_tree() or not mark.is_visible_in_tree():
		queue_redraw()
		return
	if not active():
		if mark.has_focus():mark.release_focus()
		clear()
		return
	tick+=dt
	queue_redraw()

func _draw():
	if not armed or not active():return
	var r=mark.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,mark.size)
	var box=get_global_transform_with_canvas().affine_inverse()*r
	if minf(box.size.x,box.size.y)<4.:return
	var u=1. if app.reduced else .76+.24*cos(tick*4.)
	var d=3.+u
	var corners=D.outline(D.octagon(box.get_center(),box.size*.5+Vector2.ONE*d,8.))
	draw_polyline(corners,Color("051530e8"),5.5,true)
	draw_polyline(corners,Color(A.GOLD,.76+.23*u),2.7,true)
	for i in [0,4]:D.star(self,corners[i],6.*u+1.,A.MILK)

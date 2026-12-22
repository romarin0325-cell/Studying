extends Control
## Pointer feedback remains on the canvas while the page under it changes.
## The tap consumes neither input nor a game RNG value.
const A=preload("res://ui/art.gd")
const quiet=["talk","dismiss","view_exit","no_ui","exit_photo","reveal_skip","glance","start","spotlight","backdrop","layer"]
var app
var sparks=[]
var sequence=0
var pressed
var source=Vector2(-1.,-1.)

# A touch leaves an emulated pointer at its last position. Only real
# mouse movement can open a hint. Use the main canvas so that a tiny
# tooltip never needs a separate HDR viewport or its own bloom chain.
var tip:Label
var watching=false
var hovering
var still_for=0.
var cursor=Vector2.ZERO

func clear_hint():
	watching=false
	hovering=null
	still_for=0.
	if tip:tip.hide()

func _notification(what):
	if what in [NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED]:
		clear_hint()

func _show_hint():
	if not tip:
		tip=Label.new()
		tip.mouse_filter=MOUSE_FILTER_IGNORE
		tip.add_theme_font_override("font",A.font(650))
		tip.add_theme_font_size_override("font_size",16)
		tip.add_theme_color_override("font_color",A.MILK)
		var tile=StyleBoxFlat.new()
		tile.bg_color=Color("102340fa")
		tile.border_color=A.WHEAT
		tile.set_border_width_all(1)
		tile.set_corner_radius_all(7)
		tile.content_margin_left=12.
		tile.content_margin_right=12.
		tile.content_margin_top=7.
		tile.content_margin_bottom=7.
		tip.add_theme_stylebox_override("normal",tile)
		add_child(tip)
	tip.text=hovering.accessibility_name
	tip.reset_size()
	var bound=app.origin+app.view-Vector2(9.,9.)-tip.size
	var where=cursor+Vector2(15.,23.)
	if where.x>bound.x:where.x=cursor.x-tip.size.x-14.
	if where.y>bound.y:where.y=cursor.y-tip.size.y-17.
	tip.position=where.clamp(app.origin+Vector2(9.,9.),bound).round()
	tip.show()

func _hover(dt):
	var control=get_viewport().gui_get_hovered_control()
	if not control is BaseButton or not control.has_meta("mouse_hint") or control.disabled or not app.allows(control):
		clear_hint()
		return
	if control!=hovering:
		if tip:tip.hide()
		hovering=control
		still_for=0.
	still_for+=dt
	if still_for>=.46 and (not tip or not tip.visible):_show_hint()

func bind(owner_app):
	app=owner_app
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=32
	set_process(false)

func _input(event):
	if event is InputEventMouseMotion:
		if event.device>=0 and not event.relative.is_zero_approx() and not event.button_mask:
			cursor=event.position
			watching=true
			set_process(true)
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventKey:
		clear_hint()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		source=event.position
		pressed=Engine.get_process_frames()
	elif event is InputEventScreenTouch and event.pressed:
		source=event.position
		pressed=Engine.get_process_frames()

func emit(button):
	if app.reduced or app.low or button.action_key in quiet or button.action_key.begins_with("shard_"):return
	if button.size.y>197 and button.style=="none":return
	if not app.allows(button) or app.top().page_id=="postcard":return
	var rect=button.get_global_rect()
	var pos=source
	if pressed!=Engine.get_process_frames() or not rect.grow(3.).has_point(pos):
		pos=rect.get_center()
	var hot=button.style=="gold" or button.action_key in ["nav_adventure","confirm"]
	var col=A.GOLD if hot else A.MINT if button.style=="teal" else Color("b0e7ff")
	if sparks.size()>=10:sparks.pop_front()
	sparks.append({"center":pos,"rot":sequence*2.39,"t":0.,"tint":col,"hot":hot})
	sequence=(sequence+1)%41
	queue_redraw()
	set_process(true)

func _process(dt):
	if not is_inside_tree():return
	if watching:_hover(dt)
	if sparks.is_empty():
		if not watching:set_process(false)
		return
	for i in range(sparks.size()-1,-1,-1):
		var s=sparks[i]
		s.t+=minf(dt,.045)
		if s.t>=.42:sparks.remove_at(i)
	queue_redraw()
	if sparks.is_empty() and not watching:set_process(false)

func _draw():
	for s in sparks:
		var phase=clampf(s.t/.42,0.,1.)
		var lift=1.-pow(1.-phase,4.)
		var size_=1.17 if s.hot else .89
		var tint=s.tint
		var focus=s.center
		var radius=(6.+19.*lift)*size_
		var tail=1.-smoothstep(.04,.64,phase)
		var dir=s.rot-.4+lift*.81
		if tail>.01:
			var glow=A.tint(tint,tail*.59,1.73)
			draw_texture_rect(A._dot,A.center(focus,78.*size_),false,glow)
			draw_arc(focus,radius,dir,dir+TAU,36,Color(tint,tail*.68),.9+1.6*tail,true)
			for i in 3:
				var angle=dir+TAU*i/3.
				draw_arc(focus,radius+3.,angle,angle+.74,12,Color(1.,1.,1.,tail*.84),1.,true)
		for i in 5:
			var u=clampf(phase*1.23-i*.043,0.,1.)
			var a=sin(PI*pow(u,.61))
			if a<.01:continue
			var angle=s.rot+i*2.399+.23*lift
			var distance=(13.+(i*17)%23)*(1.-pow(1.-u,2.74))+3
			var pt=focus+Vector2.from_angle(angle)*distance*size_-Vector2(0,10.*u)
			A.ico(self,"spark",pt,a*(14 if i%2==0 else 9)*size_,A.tint(tint,a,1.63))

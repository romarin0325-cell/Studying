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
		tip.add_theme_font_size_override("font_size",15)
		tip.add_theme_color_override("font_color",Color.WHITE)
		var tile=StyleBoxFlat.new()
		tile.bg_color=Color("1b2a56f4")
		tile.set_corner_radius_all(4)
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
	# 하늘색 바탕 위에서도 보이도록 밝은 화면에서는 진한 물색을 쓴다.
	var col=Color("18b4d6") if app.bright else Color("9fe9ff")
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
	# 손끝에서 끊어진 고리 두 줄이 돌며 퍼지고, 납작한 삼각형 조각이 튄다.
	for s in sparks:
		var phase=clampf(s.t/.42,0.,1.)
		var lift=1.-pow(1.-phase,4.)
		var size_=1.15 if s.hot else .92
		var c=s.center
		var fade=1.-smoothstep(.45,1.,phase)
		if fade<=.01:continue
		var r=(7.+20.*lift)*size_
		var turn=s.rot+lift*1.5
		var body=Color(s.tint,fade)
		var line=(5.2*(1.-lift)+1.1)*size_
		for i in 2:draw_arc(c,r,turn+PI*i,turn+PI*i+2.35-1.1*lift,22,body,line,true)
		draw_arc(c,r*.62,-turn,-turn+TAU*.62,24,Color(1,1,1,fade*.9),1.4*size_,true)
		if phase<.32:draw_circle(c,(6.-16.*phase)*size_,Color(1,1,1,.85*(1.-phase/.32)),true,-1.,true)
		for i in 5:
			var way=s.rot+i*TAU/5.+.22*((i*7)%3)
			var far=(12.+(i*13)%11+20.*lift)*size_
			var p=c+Vector2.from_angle(way)*far
			var n=(5.6 if i%2==0 else 3.8)*size_*(1.-phase*.75)
			var spin=way+phase*(3.4 if i%2==0 else -2.6)
			draw_colored_polygon(PackedVector2Array([p+Vector2.from_angle(spin)*n,p+Vector2.from_angle(spin+TAU/3.)*n,p+Vector2.from_angle(spin-TAU/3.)*n]),Color(s.tint if i%2==0 else Color.WHITE,fade))

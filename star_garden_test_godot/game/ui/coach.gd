extends "res://ui/page.gd"
## Transparent cut-out in front of the actual action. The shade intercepts
## taps everywhere else. No duplicate button, staged image or scripted move.
const Keys=preload("res://ui/guide_key.gd")
const Pointer=preload("res://ui/pointer_lesson.gd")
const Compass=preload("res://ui/astrolabe.gd")
const Doll=preload("res://ui/figure.gd")
var teacher
var id=""
var shade
var cursor
var panel
var key=""
var action
var skip_action
var window=Rect2()
var visible_time=.0
var message
var bob
var push=.0
var variant=""
var next_label=""
var source
var pose=""
var delay=.0
var nudge=.0
var current_mode=""
var hold_view=false
var pulse_color=GOLD
var animation
var first=false
var cliproot
var reward_margin=false
var holding=.0

func build():
	teacher=app.guide
	shade=block(self,screen,Color.WHITE)
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("res://ui/coach_shade.gdshader")
	shade.material.set_shader_parameter("extent",size)
	cursor=place(self,Pointer.new(),screen)
	cursor.freeze=reduced
	hide()

func _has_point(pos):
	return not window.has_point(pos)

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed or e is InputEventScreenTouch and e.pressed:
		nudge=1.
		accept_event()

func drop():
	visible=false
	mouse_filter=MOUSE_FILTER_IGNORE
	id=""
	delay=.0
	action=null
	skip_action=null
	source=null
	window=Rect2()
	if panel and is_instance_valid(panel):
		panel.queue_free()
		panel=null

func tell(step,words,goal,kind,yes,command,leave,color,light=.8):
	if step==id and next_label==yes:
		source=goal
		refresh_target()
		return
	if app.keypad and app.keypad.armed:
		if is_instance_valid(app.keypad.mark):app.keypad.mark.release_focus()
		app.keypad.clear()
	if is_instance_valid(panel):
		panel.hide()
		panel.queue_free()
		panel=null
	id=step
	source=goal
	current_mode=kind
	action=command
	skip_action=leave
	next_label=yes
	visible_time=.0
	nudge=.0
	pulse_color=color
	holding=.0
	cursor.mode=kind
	shade.material.set_shader_parameter("tint",color)
	shade.material.set_shader_parameter("hush",light)
	visible=true
	mouse_filter=MOUSE_FILTER_STOP
	message=words
	say()
	refresh_target()
	# The real CTA is live from the first frame. Give the tally and the
	# five heart pips their own beat before Rumi delivers her line.
	delay=1.27 if step=="ten_go" and not reduced else .0
	panel.visible=delay<=0.
	cursor.visible=delay<=0.
	shade.material.set_shader_parameter("amount",1. if reduced else .0)
	if delay<=0.:speak()

func speak():
	panel.visible=true
	cursor.visible=true
	if not reduced:
		var tw=panel.create_tween().set_parallel()
		panel.modulate.a=.0
		panel.scale=Vector2(.949,.969)
		tw.tween_property(panel,"modulate:a",1.,.142)
		tw.tween_property(panel,"scale",Vector2.ONE,.269).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bob.hop()
	app.cue("hint")

func say():
	var w=minf(W-25.,610. if wide else 500.)
	# A victory sheet is at most 638 units wide. On desktop keep its
	# stats column readable by anchoring the conversation beside it.
	var side_space=(W-638.)*.5-32.
	reward_margin=id=="ten_go" and wide and side_space>=287.
	if reward_margin:w=minf(449.,side_space)
	var x=106. if reward_margin else 155. if wide else 116.
	var tw=w-x-18.
	var font=18 if reward_margin else 20 if wide else 17
	var size_=font
	var words=A.compose(message,tw-1,font,660)
	var button=not next_label.is_empty()
	var skip_=skip_action!=null
	panel=plate(self,Rect2(0,0,w,156),"panel",{"corner":-13.,"trim":pulse_color,"inlay":4.,"high":Color("183e5c"),"low":Color("0a182e"),"edge":1.4})
	panel.mouse_filter=MOUSE_FILTER_STOP
	panel.name="Rumi"
	var top=52. if wide else 46.
	var prose=para(panel,words,x,top,tw,size_,CREAM,660,LEFT,4)
	var h=maxf(138. if wide else 116.,prose.position.y+prose.size.y+18.+(51. if button else .0))
	panel.size.y=h
	txt(panel,"대현자 루미",Rect2(x+1,9,tw-(106 if skip_ else 13),34),23 if wide else 20,GOLD,745,LEFT,"title",1)
	if app.desktop and wide:
		var left=ceilf(x+17.+A.measure("대현자 루미",23,745,"title",1))
		var room=w-(122. if skip_ else 17.)-left
		if room>=52.:place(panel,Keys.new(),Rect2(left,11,room,31)).bind(self)
	if skip_:
		var b=btn(panel,Rect2(w-112,5,105,41),"coach_skip","건너뛰기",skip,"none",15,"skip",MUTE)
		b.sound=""
	if button:
		var bw=clampf(A.measure(next_label,17,730)+58,116.,tw)
		btn(panel,Rect2(w-16-bw,h-58,bw,45),"coach_next",next_label,accept,"gold",17,"next")
	var n=minf(x*1.012,h*.957)
	var cx=x*.472+1.
	var cy=minf(h*.468,n*.558)
	haze(panel,cx,cy,n*1.39,n*1.28,Color("52dada75"),1.27,true)
	var rim=place(panel,Compass.new(),A.center(Vector2(cx,cy),n*.914))
	rim.set_ring(pulse_color,1.,reduced,1.,.72)
	bob=Doll.new().configure(panel,"rumi",A.center(Vector2(cx,cy-4.),n*.984),reduced)
	glint(panel,cx-n*.303,cy-n*.368,16,GOLD,1.12)
	glint(panel,cx+n*.317,cy+n*.227,12,AQUA,1.5)
	panel.pivot_offset=panel.size*.5

func accept():
	if action!=null and action.is_valid():action.call()

func skip():
	if skip_action!=null and skip_action.is_valid():skip_action.call()

func refresh_target():
	var target=Rect2()
	if source is Array:
		if source.is_empty():return
		for node in source:
			if not is_instance_valid(node) or not node.is_visible_in_tree():continue
			var box=node.get_global_rect()
			target=target.merge(box) if target.has_area() else box
		target.position-=position
	elif source is Dictionary:
		target=source.rect
		target.position-=position
		if current_mode=="drag":
			cursor.from=source.from-position
			cursor.to=source.to-position
			cursor.height=source.height
	elif source is Rect2:
		target=source
		target.position-=position
	elif source and is_instance_valid(source) and source.is_visible_in_tree():
		target=source.get_global_rect()
		target.position-=position
	if not target.has_area():
		hide()
		return
	visible=true
	var region=target.grow(2 if current_mode=="drag" else 4.).intersection(screen)
	if not region.has_area():
		hide()
		return
	window=region
	cursor.box=region
	if current_mode!="drag":cursor.to=region.get_center()
	# Once the player picks up a unit, light only the goal. A full-length
	# cut-out would slice across the portrait on the placement readout.
	var focus=region
	if current_mode=="drag" and holding>0.:
		var end=A.center(cursor.to,Vector2.ONE*cursor.height).grow(1.5).intersection(screen)
		focus=Rect2(region.position.lerp(end.position,holding),region.size.lerp(end.size,holding))
	shade.material.set_shader_parameter("center",focus.get_center())
	shade.material.set_shader_parameter("radius",focus.size*.5)
	var gap=22.
	var hw=panel.size.x*.5
	var px=clampf(region.get_center().x-hw,12.,W-panel.size.x-12.)
	var py=region.position.y-panel.size.y-gap if region.get_center().y>=H*.504 else region.end.y+gap
	# Leave the five starters visible while the guide introduces them.
	if id=="prepare":py=maxf(10.,py-(186. if wide else 174.))
	var free_left=region.position.x-gap-11
	var free_right=W-11-region.end.x-gap
	var free_side=maxf(free_left,free_right)
	if reward_margin:
		px=W*.5+319.+15.
		py=region.end.y-panel.size.y+4.
	elif free_side>=panel.size.x and (py<6 or py+panel.size.y>H-6 or (wide and region.size.y>H*.197)):
		px=region.end.x+gap if free_right>free_left else region.position.x-panel.size.x-gap
		py=region.get_center().y-panel.size.y*.5
	elif py<6 and region.end.y+gap+panel.size.y<H:py=region.end.y+gap
	elif py+panel.size.y>H-6 and region.position.y-panel.size.y-gap>6:py=region.position.y-panel.size.y-gap
	panel.position=Vector2(px,clampf(py,10.,H-10.-panel.size.y)).round()
	cursor.queue_redraw()

func _process(delta):
	if not visible:return
	if delay>0.:
		delay-=delta
		if delay>0. and nudge<=.0:
			refresh_target()
			return
		delay=.0
		speak()
	if current_mode=="drag" and teacher.base and teacher.base.page_id=="battle":
		# Keep the destination visible, but don't cover the player’s own
		# cursor or darken the readout during an active drag.
		var live=teacher.base.field.drag_uid!=-1
		var goal=1. if live else .0
		holding=goal if reduced else move_toward(holding,goal,delta*9.)
		shade.material.set_shader_parameter("hush",lerpf(.664,.145,holding))
		cursor.modulate.a=1.-holding
	elif cursor.modulate.a!=1.:cursor.modulate.a=1.
	if not reduced:
		visible_time+=delta
		nudge=maxf(.0,nudge-delta*4.7)
		cursor.time=visible_time
		cursor.queue_redraw()
		shade.material.set_shader_parameter("clock",visible_time)
		shade.material.set_shader_parameter("amount",smoothstep(.0,.146,visible_time))
		shade.material.set_shader_parameter("nudge",nudge)
	refresh_target()

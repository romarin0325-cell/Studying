extends "res://ui/page.gd"
## Transparent cut-out in front of the actual action. The shade intercepts
## taps everywhere else. No duplicate button, staged image or scripted move.
const Keys=preload("res://ui/guide_key.gd")
const Pointer=preload("res://ui/pointer_lesson.gd")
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
# 지문은 글자로 찍지 않고 루미의 표정과 효과음 글씨로 보여 준다.
const EMOTES={"wink":["찡긋","wink","27c3de"],"giggle":["헤헤","beam","ff5f83"],"tada":["빠밤!","beam","f7b500"]}
var emote=""

class Sticker extends Control:
	var word=""
	var fill:Color
	func _draw():
		A.draw_label(self,word,Vector2.ZERO,27,fill,400,"comic",1,9,0.,Color("1b2a56"))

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
	shade.material.set_shader_parameter("tint",A.LEMON if color==GOLD or color==A.GOLD else color)
	shade.material.set_shader_parameter("hush",light)
	visible=true
	mouse_filter=MOUSE_FILTER_STOP
	emote=""
	for mark in EMOTES:
		if words.ends_with("{"+mark+"}"):
			emote=mark
			words=words.trim_suffix("{"+mark+"}").strip_edges()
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
		if emote:bob.expression.act(EMOTES[emote][1])
	if emote:
		var note=Sticker.new()
		note.word=EMOTES[emote][0]
		note.fill=Color(EMOTES[emote][2])
		place(panel,note,Rect2(bob.size.x*.5+(48. if wide else 40.),-(56. if wide else 48.),0,0))
		note.position.x=minf(note.position.x,92.)
		note.rotation=.16
		if not reduced:
			note.scale=Vector2.ONE*.2
			var pop=note.create_tween()
			pop.tween_interval(.2)
			pop.tween_property(note,"scale",Vector2.ONE*1.12,.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(note,"scale",Vector2.ONE,.1)
		app.cue("pop",360.,1.,{"wink":1.12,"giggle":1.,"tada":.94}[emote])
	else:app.cue("hint")

func say():
	var w=minf(W-25.,600. if wide else 500.)
	# A victory sheet is at most 638 units wide. On desktop keep its
	# stats column readable by anchoring the conversation beside it.
	var side_space=(W-638.)*.5-32.
	reward_margin=id=="ten_go" and wide and side_space>=287.
	if reward_margin:w=minf(449.,side_space)
	var x=112. if reward_margin else 150. if wide else 122.
	var tw=w-x-18.
	var font=18 if reward_margin else 20 if wide else 17
	var words=A.compose(message,tw-1,font,650)
	var button=not next_label.is_empty()
	var keys=app.desktop and wide
	# 말풍선은 낮과 밤 모두 흰 종이로 둔다. 어두운 막 위에서 가장 먼저 읽혀야 한다.
	panel=plate(self,Rect2(0,0,w,156),"light",{"fill":Color.WHITE,"tone":true,"corner":10.,"lean":0.,"edge":0.,"depth":4.,"soft":10.})
	Day.mark(panel,true)
	panel.mouse_filter=MOUSE_FILTER_STOP
	panel.name="Rumi"
	var prose=para(panel,words,x,28.,tw,font,CREAM,650,LEFT,5)
	var under=maxf(51. if button else .0,40. if keys else .0)
	var h=maxf(132. if wide else 112.,prose.position.y+prose.size.y+16.+under)
	panel.size.y=h
	# 이름표는 말풍선 윗변에 걸쳐 놓는다.
	var nw=ceilf(A.measure("대현자 루미",16,820))+34.
	var label=plate(panel,Rect2(x-8.,-15.,nw,31.),"royal",{"corner":4.,"lean":12.,"edge":0.,"depth":2.,"soft":3.})
	txt(label,"대현자 루미",Rect2(0,0,nw,31),16,Color.WHITE,820)
	if skip_action!=null:
		var b=click(panel,Rect2(w-116.,-21.,112.,44.),"coach_skip",skip)
		var face=plate(b,Rect2(6.,7.,100.,29.),"light",{"fill":Color.WHITE,"tone":true,"trim":Color("24407f"),"corner":4.,"lean":12.,"edge":1.4,"depth":2.,"soft":3.})
		Day.mark(face,true)
		txt(face,"건너뛰기",Rect2(9,0,66,29),14,CREAM,760)
		icon(face,"skip",82.,14.5,14.,CREAM)
		b.sound=""
	if keys:place(panel,Keys.new(),Rect2(x,h-39.,tw-(150. if button else 0.),30)).bind(self)
	if button:
		var bw=clampf(A.measure(next_label,17,800)+58,116.,tw)
		# 손이 다른 단추를 가리키고 있으면 말풍선의 단추는 다른 길일 뿐이다. 노란색은 하나만 둔다.
		btn(panel,Rect2(w-16-bw,h-58,bw,45),"coach_next",next_label,accept,"button" if current_mode=="tap" else "gold",17,"next")
	# 루미는 상반신만 크게, 머리가 말풍선 위로 나오게 세운다.
	var pop=46. if wide else 38.
	var frame=layer(panel,Rect2(0,-pop,x-6.,h+pop-1.),true)
	var n=minf((x-6.)*1.72,(h+pop)*1.36)
	bob=Doll.new().configure(frame,"rumi",Rect2((x-6.)*.5-n*.5+1.,5.,n,n),reduced)
	image(frame,A.gradient([Color(1,1,1,0),Color.WHITE],true,[0.,1.]),Rect2(x-30.,pop,24.,h))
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
	var py=region.position.y-panel.size.y-gap if region.get_center().y>=H*.504 else region.end.y+gap+30.
	# Leave the five starters visible while the guide introduces them.
	if id=="prepare":py=maxf(10.,py-(186. if wide else 174.))
	var free_left=region.position.x-gap-11
	var free_right=W-11-region.end.x-gap
	var free_side=maxf(free_left,free_right)
	if reward_margin and free_side>=panel.size.x:
		# 받은 보상을 가리지 않게 단추 옆, 그림 쪽에 세운다.
		px=region.end.x+gap if free_right>=panel.size.x else region.position.x-panel.size.x-gap
		py=region.end.y-panel.size.y+4.
	elif free_side>=panel.size.x and (py<6 or py+panel.size.y>H-6 or (wide and region.size.y>H*.197)):
		px=region.end.x+gap if free_right>free_left else region.position.x-panel.size.x-gap
		py=region.get_center().y-panel.size.y*.5
	elif py<6 and region.end.y+gap+panel.size.y<H:py=region.end.y+gap
	elif py+panel.size.y>H-6 and region.position.y-panel.size.y-gap>6:py=region.position.y-panel.size.y-gap
	# 위로는 루미의 모자가 화면 끝에 닿는 데까지만 올린다.
	panel.position=Vector2(px,clampf(py,54. if wide else 42.,H-10.-panel.size.y)).round()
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

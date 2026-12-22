extends BaseButton
## One focusable interaction surface per action. Decorative surfaces pass
## input to their owning control. This also keeps scroll gestures cancellable.
const Day=preload("res://ui/porcelain.gd")
var sunlit=false
const A=preload("res://ui/art.gd")
const ShaderEnamel=preload("res://ui/enamel.gdshader")
const PALETTE={
	# cap, foot, edge, radius (negative means chamfer), stroke, gloss, inset, moving light, lip
	"veil":["0a1d34cf","071326ee","938a6459",10,1,0,0,0,0],
	"plate":["18314df5","0c1d35fa","7f9cbe85",10,1,0,0,0,0],
	"dark":["071528eb","071329ee","89aabd54",8,1,0,0,0,0],
	"panel":["152d48fe","0a182ffe","caa96f",-15,1.4,.005,5,0,0],
	"jade":["1a4864","0a263e","9cd7d4a0",-7,1,.006,0,0,0],
	"gold":["ffdc86","dd8632","ffe9a2",-10,1.6,.6,4,.30,3.2],
	"royal":["334883","1a204b","eac688",-10,1.2,.018,4,0,2.5],
	"teal":["287d88","164562","83e7e4",-8,1.2,.06,4,.12,2.5],
	"sky":["2d6494","173659","83cefb",-8,1.2,.045,4,0,2.5],
	"button":["224369","122746","789cc4ab",9,1,.028,0,0,2],
	"danger":["7b3551","48223a","f78eabce",-8,1,.018,0,0,2],
	"off":["17273b","0d1a2a","445366",8,1,0,0,0,0],
	"float":["122c4add","061328dd","e6c4899e",100,1,.014,0,0,0],
	"ring":["194561","08182e","ffdc91",100,1.7,.015,4,0,0],
	"dot":["ff8684","ed3e62","ffe3be",100,1,.07,0,0,0],
	"tab":["1c3b5b","1a263d","93aabe7a",7,1,0,0,0,0],
	"active":["315772","173755","ffdc91",-6,1.4,.035,0,0,0],
	"caption":["12294afc","08152af2","debb80b0",-8,1,.004,0,0,0],
	"light":["fffefa","e6f4fe","9dd1ff",9,1,0,0,0,2],
	"velvet":["412e57e6","221d3cf2","f1cd98a2",-6,1,.007,0,0,0],
	"tag":["143454","092240","d7be93",-4,1,0,0,0,0],
	"black":["041024e0","040f24ef","00000000",0,0,0,0,0,0]
}
var app
var style="none"
var action_key=""
var anim:Tween
var light=0.0:
	set(value):
		light=value
		if material: material.set_shader_parameter("lit",value)
var inert=false
var cooling=0
var sound="touch"
var no_zoom=false
var depressed=false
var catchment=Vector2.ZERO

func configure(key,skin,action,owner_app,params={}):
	app=owner_app
	action_key=key
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	if key!="":
		set_meta("action",key)
		name=key.validate_node_name()
	if action is Callable and action.is_valid():
		# The parent assigns size before the first in-tree resize notification.
		pivot_offset=size*.5
		focus_mode=Control.FOCUS_ALL
		# Compact portrait controls may borrow a few points of the gutter.
		# Keep the visible rectangle unchanged for focus, hints and scrolling.
		if app and not app.wide and app.view.x<600. and key not in ["sell","reset","draw_one","draw_ten","first_ten","claim_pity","water","summon_battle","enhance"] and not key.begins_with("give_"):
			var aim=Vector2(54.,56.) if key in ["target","skill_info","unit_info","deselect"] else Vector2(50.,50.)
			catchment=((aim-size)*.5).clamp(Vector2.ZERO,Vector2(3.5,3.5))
		mouse_filter=Control.MOUSE_FILTER_PASS if _in_list() else Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button_down.connect(_down)
		button_up.connect(_up)
		mouse_entered.connect(_over)
		mouse_exited.connect(_out)
		focus_entered.connect(_focus)
		focus_exited.connect(_out)
		pressed.connect(_invoke.bind(action))
	restyle(skin,params)
	return self

# In Godot 4.8 a wheel and a finger follow different propagation rules.
# A touch must reach the ScrollContainer so it can cancel the button press
# when the drag crosses its deadzone. A parent action still owns its bounds.
func _in_list():
	var parent=get_parent()
	while parent is Control:
		if parent is ScrollContainer:return true
		if parent.mouse_filter==Control.MOUSE_FILTER_STOP:return false
		parent=parent.get_parent()
	return false

func restyle(skin:String,params={}):
	style=skin
	if skin=="none":
		material=null
		queue_redraw()
		return
	var light_skin=sunlit and Day.SKINS.has(skin) and not params.has("high") and not params.has("low")
	var daylight=light_skin and not skin in Day.DEEP
	if sunlit:Day.mark(self,daylight)
	var a=Day.SKINS[skin] if light_skin else PALETTE[skin]
	if daylight and params.has("trim"):
		params=params.duplicate()
		var trim=params.trim
		params.trim=Color(Day.text(trim),maxf(trim.a*.74,.43))
	if not material:
		material=ShaderMaterial.new()
		material.shader=ShaderEnamel
	var uniforms={"extent":size,"high":Color(a[0]),"low":Color(a[1]),"trim":Color(a[2]),"corner":float(a[3]),"edge":float(a[4]),
		"gloss":float(a[5]),"inlay":float(a[6]),"surge":0.0 if app and app.reduced else float(a[7]),"lip":float(a[8]),"lit":light}
	for k in uniforms.merged(params,true):
		material.set_shader_parameter(k,params.get(k,uniforms.get(k)))
	queue_redraw()

func _notification(what):
	if what==NOTIFICATION_SCROLL_BEGIN and depressed:
		# A scroll retires the touch index before a button receives the
		# release. End its focus press too, including back-to-back swipes.
		if has_focus():release_focus()
		if depressed and not disabled:
			disabled=true
			disabled=false
		depressed=false
		_move_to(1.,0.,.13)
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and (depressed or button_pressed) and not disabled:
		# Cancel a captured press. The release after a task switch can never
		# confirm a summon, exchange or profile change.
		disabled=true
		disabled=false
		_up()
	if what==NOTIFICATION_RESIZED:
		pivot_offset=size*.5
		if material:material.set_shader_parameter("extent",size)
		queue_redraw()

func _draw():
	if material:draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)

func _invoke(action):
	if not is_inside_tree() or disabled or inert:return
	if app and not app.allows(self):return
	if app and sound:app.cue(sound)
	action.call()

func _move_to(zoom,illum,t,spring=false):
	if not is_inside_tree() or disabled:return
	if anim and anim.is_valid():anim.kill()
	if app and app.reduced:
		scale=Vector2.ONE
		light=illum
		return
	anim=create_tween().set_parallel()
	if not no_zoom:
		anim.tween_property(self,"scale",Vector2.ONE*zoom,t).set_trans(Tween.TRANS_BACK if spring else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	anim.tween_property(self,"light",illum,minf(t,.12))

func _down():
	depressed=true
	if app and app.touch_light:app.touch_light.emit(self)
	_move_to(.959,.85,.068)
func _up():
	depressed=false
	_move_to(1.,.44 if is_hovered() else 0.,.215,true)
func _over():
	if not button_pressed:_move_to(1.,.48,.13)
func _out():_move_to(1.,0.,.14)
func _focus():
	if not is_hovered():_move_to(1.018,.8,.18)

func _has_point(at:Vector2) -> bool:
	# Press feedback belongs to the drawing. Moving the contact area along
	# with it can cancel a perfectly valid edge tap on a tiny finger drift.
	# Keep this control's original bounds while respecting its parent's zoom.
	var p=at
	var feedback=not no_zoom and scale!=Vector2.ONE and (depressed or (anim and anim.is_running()))
	if feedback:p=pivot_offset+(at-pivot_offset)*scale
	if p.x>=0. and p.y>=0. and p.x<size.x and p.y<size.y:return true
	if catchment==Vector2.ZERO or disabled or inert or not is_inside_tree():return false
	if p.x< -catchment.x or p.y< -catchment.y or p.x>=size.x+catchment.x or p.y>=size.y+catchment.y:return false
	if not app or not app.allows(self):return false
	var xf=get_global_transform()
	var near=xf*at
	var miss=p-p.clamp(Vector2.ZERO,size)
	if feedback:miss/=scale.max(Vector2(.001,.001))
	var d2=xf.basis_xform(miss).length_squared()
	var surface=app.top()
	if app.guide and app.guide.active and app.guide.overlay.is_ancestor_of(self):surface=app.guide.overlay
	return not _nearer(surface,near,d2)

func _nearer(node,pt:Vector2,d2:float) -> bool:
	if node==self or not node is Control or not node.visible:return false
	if node is Label or node is RichTextLabel:return false
	if node.clip_contents and not node.get_global_rect().has_point(pt):return false
	if node is BaseButton and node.mouse_filter!=MOUSE_FILTER_IGNORE and not node.is_ancestor_of(self):
		if node.get_meta("action","") not in ["","dismiss","talk","view_exit","backdrop","layer"]:
			var box=node.get_global_rect()
			var other=pt.distance_squared_to(pt.clamp(box.position,box.end))
			if other<d2-.0001 or box.has_point(pt):return true
	for child in node.get_children():
		if _nearer(child,pt,d2):return true
	return false


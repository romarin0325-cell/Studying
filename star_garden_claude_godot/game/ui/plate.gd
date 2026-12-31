extends BaseButton
## One focusable interaction surface per action. Decorative surfaces pass
## input to their owning control. This also keeps scroll gestures cancellable.
const Day=preload("res://ui/porcelain.gd")
var sunlit=false
var bleed=0.
var slope=0.
var steep=false
const A=preload("res://ui/art.gd")
const Slab=preload("res://ui/slab.gdshader")
const Skins=preload("res://ui/skins.gd")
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
var unseen=false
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
			# 손가락 기준 48dp는 이 화면의 54에 해당한다. 모자란 만큼 빈 여백까지만 받는다.
			catchment=((Vector2(54.,56.)-size)*.5).clamp(Vector2.ZERO,Vector2(10.,10.))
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
		bleed=0.
		queue_redraw()
		return
	var a=Skins.of(skin,sunlit)
	Day.mark(self,params.get("tone",a[0]))
	if not material:
		material=ShaderMaterial.new()
		material.shader=Slab
	var high=Color(a[1])
	var low=Color(a[2])
	if params.has("fill"):
		high=params.fill[0] if params.fill is Array else params.fill
		low=params.fill[1] if params.fill is Array else params.fill
	slope=params.get("lean",a[6])
	steep=params.get("steep",false)
	var depth=params.get("depth",a[9])
	var soft=params.get("soft",a[10])
	var drop=params.get("drop",Color(a[8]))
	bleed=ceilf(depth+soft)+2. if drop.a>0. else 1.
	var corner=params.get("corner",a[4])
	if corner<0.:corner=a[4]
	var uniforms={"extent":size,"bleed":bleed,"high":high,"low":low,"trim":params.get("trim",Color(a[3])),
		"corner":float(corner),"edge":float(params.get("edge",a[5])),"lean":_tilt(),"facet":float(params.get("facet",a[7])),
		"drop":drop,"depth":float(depth),"soft":float(soft),"round":params.get("round",Vector4.ONE),"lip":float(params.get("lip",0.)),
		"grid":float(params.get("grid",0.)),"fade":float(params.get("fade",0.)),"shine":0. if app and app.reduced else float(params.get("shine",0.)),"lit":light}
	for k in uniforms:material.set_shader_parameter(k,uniforms[k])
	queue_redraw()

## 높은 판에서 기울기가 과하게 벌어지지 않게 끝을 묶는다.
func _tilt():return slope*size.y/50. if steep or slope>=30. else minf(slope*size.y/50.,maxf(slope,17.))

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
		if material:
			material.set_shader_parameter("extent",size)
			material.set_shader_parameter("lean",_tilt())
		queue_redraw()

func _draw():
	if material:draw_rect(Rect2(Vector2.ZERO,size).grow(bleed),Color.WHITE)

func _invoke(action):
	if not is_inside_tree() or disabled or inert or unseen:return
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
	# 화면이 빗면에 가려진 동안 시작한 누름은 빗면이 걷힌 뒤 손을 떼도 실행하지 않는다.
	unseen=app and app.has_method("veiled") and app.veiled()
	if unseen:return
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
	# 전장 위를 누른 손가락은 전장의 것이다.
	var field=surface.get("board") if surface else null
	if field is Control and field.is_visible_in_tree() and field.get_global_rect().has_point(near):return false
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


extends Control
## The original full-resolution front cel stays on its authored pivot.
## Very small breath and weight shifts are anchored at the feet.
static var still_paper:ShaderMaterial

static func print_material():
	if not still_paper:
		still_paper=ShaderMaterial.new()
		still_paper.shader=preload("res://ui/still.gdshader")
	return still_paper

const Gesture=preload("res://ui/greeting.gd")
var manner=Gesture.DEFAULT
var clearance=INF
var room=.3
var carry=Vector4.ZERO
var current=Vector4.ZERO
const A=preload("res://ui/art.gd")
var sprite:TextureRect
var shadow:TextureRect
var contact:TextureRect
var idle=true
var t=0.
var sway=1.0
var bounce=0.
var duration=.60
var figure_key=""
var shadow_origin:Vector2
var sprite_origin:Vector2
var floaty=false
var head:Vector2
var feet:Vector2
var expression
var drape
var pitch=.0

func configure(parent,id,rect,still=false):
	size=rect.size
	position=rect.position
	mouse_filter=MOUSE_FILTER_IGNORE
	idle=not still
	parent.add_child(self)
	name="Companion_"+id
	shadow=TextureRect.new()
	shadow.texture=A._light
	shadow.modulate=Color(.015,.043,.12,.79)
	sprite=TextureRect.new()
	for c in [shadow,sprite]:
		c.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		c.mouse_filter=MOUSE_FILTER_IGNORE
		c.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(c)
	# 발이 닿은 자리만 한 겹 더 어둡게 눌러 밝은 바닥 위에서도 떠 보이지 않게 한다.
	contact=shadow.duplicate()
	contact.modulate=Color.WHITE
	shadow.add_child(contact)
	if idle:
		expression=preload("res://ui/expression.gd").new()
		add_child(expression)
		RenderingServer.frame_pre_draw.connect(_project)
		if rect.size.y>=160.:drape=preload("res://ui/drape.gd").new()
	else:sprite.material=print_material()
	set_art(id)
	set_process(idle)
	return self

func set_art(id):
	figure_key=id
	manner=Gesture.MANNERS.get(id,Gesture.DEFAULT)
	duration=manner[1]
	floaty=id in ["galaxy_whale","gold_dragon","time_ruler","demon_king","cinderella","siren","miracle_wing","abyss_wing"]
	# Fit from the saved source bounds. This avoids decoding an entire four-view
	# sheet just to measure a portrait that uses the articulated front atlas.
	if expression:
		expression.bind(sprite,id)
		if not expression.art:
			# An unrigged replacement still gets the fractional projection.
			var plain=ShaderMaterial.new()
			plain.shader=expression.INK
			sprite.material=plain
	var fit=A.fit(Rect2(Vector2.ZERO,size),A.box(A.region.figures[id]).size,Vector2(.5,1.))
	sprite.size=fit.size
	sprite_origin=fit.position
	sprite.position=sprite_origin
	sprite.pivot_offset=fit.size*Vector2(.5,1.)
	pitch=A.box(A.region.figures[id]).size.x/maxf(.001,fit.size.x)
	if not drape or not drape.prepare(sprite,id):sprite.texture=A.figure(id)
	feet=Vector2(size.x*.5,size.y)
	head=feet-Vector2(0,fit.size.y*.80)
	shadow.size=Vector2(fit.size.y*.76,fit.size.y*.13)
	shadow.pivot_offset=shadow.size*.5
	contact.size=shadow.size*Vector2(.50,.52)
	contact.position=(shadow.size-contact.size)*.5
	shadow_origin=feet-shadow.size*.5
	reset_pose()

# 밤 배경에 세울 때 쓴다. 낮에 그린 그림을 달빛 색으로 눌러 배경의 빛과 맞춘다.
func moonlit():sprite.modulate=Color(.83,.87,1.)

func hop():
	if idle:
		# An impatient second touch can change the line immediately. Avoid
		# restarting from the ground while the first step is still rising.
		if bounce>duration*.71:return
		carry=current
		carry.y*=-1.
		bounce=duration
		sway*=-1
		if expression:expression.greet(figure_key)
		if drape:drape.lift(sway)

func _process(dt):
	if not is_visible_in_tree():return
	if expression:expression.idle_tick(dt)
	t+=dt*manner[4]
	bounce=maxf(bounce-dt,0.)
	var q=1.-bounce/duration
	var pulse=Gesture.beat(manner,q)
	current=carry.lerp(pulse,smoothstep(.0,.145,q)) if carry!=Vector4.ZERO else pulse
	var breath=sin(t*2.56)*.007+sin(t*1.28)*.004
	var height=sprite.size.y
	var h=(.038+.019*sin(2.*t)) if floaty else 0.
	var scale_=Vector2(1.-breath*.36+current.z*.65,1.+breath-current.z)
	var tilt=.005*sin(1.28*t+.6)+current.y*sway
	var up=h+current.x
	# The top of the artwork is not the top of the motion. Reserve room
	# for rotation too, especially for ears under a two-line reply.
	room=move_toward(room,minf(.3,clearance/maxf(1.,height)),dt*(3.2 if clearance<height*room else .73))
	if room<.27:
		var margin=room-(cos(tilt)*scale_.y-1.)-absf(sin(tilt))*scale_.x*.5*sprite.size.x/height
		var allowed=maxf(.0,margin)
		var band=minf(.014,allowed*.65)
		if band>.00001 and up>allowed-band:
			up=allowed-band*exp(-(up-(allowed-band))/band)
		else:up=minf(up,allowed)
	sprite.position=sprite_origin-Vector2(0.,up*height)
	sprite.scale=scale_
	sprite.rotation=tilt
	if drape:drape.advance(dt,current.w,maxf(.0,current.z/.034))
	shadow.scale=Vector2.ONE*(1.-up*2.1+current.z*1.92)
	shadow.modulate.a=.84-up*3.8

# Parent scrolls and UI tweens can run after _process. Project from the
# transform that will actually be presented. Studio crops sharing the eye
# material do not inherit this instance parameter.
func _project():
	if not is_processing() or not is_visible_in_tree() or not sprite.material:return
	if not get_window().snap_2d_vertices_to_pixel:return
	var loc=(get_viewport().get_final_transform()*sprite.get_global_transform_with_canvas()).origin
	var projection=Vector3(loc.x,loc.y,pitch)
	sprite.set_instance_shader_parameter("projection",projection)
	if drape:
		for part in drape.parts:part.node.set_instance_shader_parameter("projection",projection)


func reset_pose():
	bounce=.0
	t=.0
	sway=1.
	clearance=INF
	room=.3
	current=Vector4.ZERO
	carry=Vector4.ZERO
	sprite.position=sprite_origin
	sprite.rotation=.0
	sprite.scale=Vector2.ONE
	shadow.position=shadow_origin
	shadow.scale=Vector2.ONE
	shadow.modulate.a=.79
	sprite.set_instance_shader_parameter("projection",Vector3.ZERO)
	if drape:drape.reset()


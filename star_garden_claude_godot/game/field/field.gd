extends SubViewport
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
var app
var b
var s:Dictionary:
	get:return b.s
var battle
var ready_to_draw=false
var curtained=false
var clock=0.
var alpha=0.
var selected=-1
var press=-1
var hover=-1
var keyboard=-1
var drag_uid=-1
var drag_to=Vector2.ZERO
var touching=false
var impulse=0.
var drop=Vector2.ZERO
var thrust=0.
var bias=D.MIDDLE
var wobble=0.
var energy=0.
var tint=0.
var next_render=0.
var frames_count=0
var effects
var drop_hint=preload("res://field/drop_hint.gd").new()
var climate=preload("res://field/climate.gd").new()
var texture_node
var density=1.
var spec=""
var initial_level=0
var overload=0
var stabilized=false
var display_pixels=Vector2i.ZERO
@onready var actors=$Company
@onready var floor_board=$Terrace
@onready var tells=$Portents
@onready var lens=$Lens
@onready var marks=$Watch

func bind(host,output,dimensions):
	battle=host
	app=host.app
	b=app.run
	texture_node=output
	density=clampf(dimensions.x/D.GROUND.x,.45,3.)
	spec=app.store.value.settings.quality
	initial_level=app.budget.level()
	# Use the rounded endpoints, not the rounded span. An extra pixel
	# forces a second bilinear resample and erases the smallest features.
	var physical=output.get_viewport().get_final_transform()*output.get_global_rect()
	display_pixels=Vector2i(physical.end.round()-physical.position.round())
	stabilized=not app.budget.mobile or initial_level==2 or spec=="high"
	size=target_size(initial_level)
	size_2d_override=Vector2i(720,780)
	size_2d_override_stretch=true
	canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Oversample sprites and alpha art together. MSAA only helped polygon edges.
	msaa_2d=Viewport.MSAA_DISABLED
	output.texture=get_texture()
	output.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	output.material=ShaderMaterial.new()
	output.material.shader=preload("res://field/resolve.gdshader")
	tune_filter(initial_level)
	floor_board.bind(self)
	actors.bind(self)
	tells.bind(self)
	marks.bind(self)
	climate.name="Climate"
	climate.z_index=1
	add_child(climate)
	climate.bind(self)
	effects=preload("res://field/director.gd").new()
	add_child(effects)
	effects.bind(self)
	tells.wards.kindle(effects)
	texture_node.add_child(drop_hint)
	drop_hint.bind(self)
	ready_to_draw=true
	draw_now(0.)
	# While the doors are shut, separate control layout, the initial floor
	# pass and the company draw. Input and simulation remain live. A pause
	# during either pass must leave a fully drawn board behind the overlay.
	if app.budget.mobile and not app.reduced and app.entry_delay>.4 and app.complete_wait<0.:
		curtained=true
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		for layer_ in [floor_board,tells,actors,marks,effects,climate]:layer_.hide()
		RenderingServer.frame_post_draw.connect(first_floor,CONNECT_ONE_SHOT)
	elif app.paused or app.stack or app.suspended:
		# 멈춘 채 다시 만들어진 전장(창 크기나 테마 변경)도 한 장은 그려 둔다.
		# 한 번도 그리지 않은 화면은 깨진 무늬로 보인다.
		render_target_update_mode=SubViewport.UPDATE_ONCE

func first_floor():
	if not curtained or not is_inside_tree():return
	floor_board.show()
	render_target_update_mode=SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(unveil,CONNECT_ONE_SHOT)

func unveil():
	if not curtained:return
	curtained=false
	for layer_ in [floor_board,tells,actors,marks,effects]:layer_.show()
	climate.visible=climate.rule!=""
	render_target_update_mode=SubViewport.UPDATE_ONCE

func target_size(level):
	if spec!="high" and level==2 and display_pixels.x>=280 and display_pixels.x<=750:
		return display_pixels
	return Vector2i((D.GROUND*app.budget.scale_for(density,spec,level)).round())

func tune_filter(level):
	texture_node.material.set_shader_parameter("definition",0. if app.low else .128 if size.x>677 else .08)
	var detail=.0
	if level>0 and spec!="high":
		if size==display_pixels:detail=.62 if size.x<548 else .36
		elif size.x<610:detail=.43
	actors.spirit.set_shader_parameter("detail",detail)

func before_tick():
	if not ready_to_draw:return
	actors.before_tick()

func pose(u,i):
	return effects.pose(u,i) if effects else null
func progress(e,progress_value):
	return effects.progress(e,progress_value) if effects else progress_value
func held_hp(e):
	return effects.held_hp(e) if effects else e.hp
func form_change(pos,id):
	if effects:effects.form_change(pos,id)
func command_batch(batch):
	if not ready_to_draw:return
	for e in batch:
		match e.type:
			"move":
				if e.get("manual_drop",false):
					actors.land(s.board[e.to])
					actors.land(s.board[e.from])
				else:
					actors.animate_move(s.board[e.to],e.from,e.to)
					actors.animate_move(s.board[e.from],e.to,e.from)
			"leak":tint=1.
			"warning":tint=.42
			"merge":
				if e.get("manual_drop",false):actors.land(s.board[e.to])
				else:shake(2.1,D.cell(e.to),.009)
	if effects:effects.events(batch)

func shake(power,pos=D.MIDDLE,zoom=.0):
	if app.reduced:return
	impulse=maxf(impulse,power)
	thrust=maxf(thrust,zoom)
	if zoom>0.01:bias=D.MIDDLE.lerp(pos,.67)

func _process(dt):
	if not ready_to_draw or not is_instance_valid(battle) or battle.is_queued_for_deletion():return
	if curtained and app.entry_delay<.32:unveil()
	if app.paused or app.stack or app.suspended:
		if render_target_update_mode!=SubViewport.UPDATE_ONCE:
			render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	if not curtained:render_target_update_mode=SubViewport.UPDATE_ALWAYS
	if not stabilized and frames_count>22:check_budget()
	draw_now(minf(dt,.085))

func check_budget():
	# At most one downward correction in a fight, well after first use.
	# Resample on next entry instead of pulsing resolution around a threshold.
	var level=app.budget.level()
	overload=overload+1 if level>initial_level else 0
	if overload<18 or app.dragging or touching or press>=0 or app.complete_wait>=0.:return
	stabilized=true
	var smaller=target_size(level)
	if smaller.x>=size.x-16:return
	size=smaller
	tune_filter(level)

func draw_now(dt):
	clock+=dt
	alpha=clampf(app.accumulator/.05,0.,1.)
	frames_count+=1
	var threat=maxf(tint,(.16+.07*sin(clock*4.)) if b.crisis() else .0)
	floor_board.advance(clock,threat)
	tint=maxf(0.,tint-dt*1.64)
	impulse=maxf(0.,impulse-dt*48.)
	thrust=lerpf(thrust,0.,1.-exp(-dt*6.8))
	if thrust<.0001:thrust=0.
	lens.zoom=Vector2.ONE*(1.+thrust+impulse*.0028)
	lens.offset=Vector2(sin(clock*108.7),cos(clock*82.1)*.70)*impulse+(bias-D.MIDDLE)*thrust
	if effects:effects.advance(dt)
	actors.advance(clock,alpha)
	climate.advance(clock)
	tells.advance(clock)
	marks.advance(clock)
	drop_hint.sync()

func update_input():
	if ready_to_draw:
		actors.advance(clock,alpha)
		tells.advance(clock)
		marks.advance(clock)
		drop_hint.sync()

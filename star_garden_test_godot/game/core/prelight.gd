extends SubViewport
## Exercise the canvas pipelines once in a tiny private render target. A
## Shader resource alone doesn't require the driver to draw a lit sprite.
## Nothing in here instantiates the battle or depends on an account.
const Stone=preload("res://field/floor.gdshader")
const Spirit=preload("res://field/spirit.gdshader")
const Gate=preload("res://field/gate.gdshader")
const Resolve=preload("res://field/resolve.gdshader")
const Curtain=preload("res://ui/curtain.gdshader")

# The materials above use rect batches. Tessellated stars, the instrument
# face, clip masks and unlit ribbons use different canvas pipelines.
class Edges extends Node2D:
	func _draw():
		draw_line(Vector2(4,1),Vector2(19,21),Color.WHITE,1.6,true)
		draw_arc(Vector2(9,8),6.,0.,TAU,8,Color.WHITE,1.,true)
		draw_circle(Vector2(9,8),4.,Color.WHITE)
		draw_colored_polygon(PackedVector2Array([Vector2(2,5),Vector2(5,8),Vector2(9,3)]),Color.WHITE)
		draw_line(Vector2(0,1),Vector2(8,1),Color.WHITE)

func prepare(host):
	disable_3d=true
	size=Vector2i(128,128)
	# Isolate this viewport from the main canvas bloom mip chain.
	own_world_3d=true
	use_hdr_2d=host.get_window().use_hdr_2d
	render_target_update_mode=SubViewport.UPDATE_ONCE
	handle_input_locally=false
	gui_disable_input=true
	canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	host.add_child(self)
	var paint=GradientTexture2D.new()
	paint.gradient=Gradient.new()
	paint.width=16
	paint.height=16
	paint.fill=GradientTexture2D.FILL_RADIAL
	paint.fill_from=Vector2(.5,.5)
	var floor_tile=stamp(Stone,paint,Vector2.ZERO)
	floor_tile.material.set_shader_parameter("carving",paint)
	floor_tile.light_mask=4
	if not host.low:
		var key=PointLight2D.new()
		key.range_item_cull_mask=4
		key.texture=paint
		key.position=Vector2(8,8)
		add_child(key)
	stamp(Spirit,paint,Vector2(16,0))
	stamp(preload("res://field/glare.gdshader"),paint,Vector2(32,0))
	stamp(Gate,paint,Vector2(0,16))
	stamp(preload("res://field/bough.gdshader"),paint,Vector2(48,0))
	var fins=MeshInstance2D.new()
	fins.mesh=preload("res://field/manta.gd").foil()
	fins.material=ShaderMaterial.new()
	fins.material.shader=preload("res://field/ray.gdshader")
	fins.position=Vector2(86,32)
	fins.scale=Vector2(.24,.24)
	add_child(fins)
	stamp(Resolve,paint,Vector2(16,16))
	stamp(preload("res://field/ward.gdshader"),paint,Vector2(32,16))
	if not host.reduced:
		var iris=ColorRect.new()
		iris.size=Vector2(8,8)
		iris.material=ShaderMaterial.new()
		iris.material.shader=Curtain
		iris.material.set_shader_parameter("extent",iris.size)
		add_child(iris)
	# Force the same quad and particle shaders that first appear during a
	# cast and merge. On GLES their first draw otherwise falls on the hit.
	if host.store.value.settings.cutin:
		var band=ColorRect.new()
		band.position=Vector2(20,75)
		band.size=Vector2(28,10)
		band.material=ShaderMaterial.new()
		band.material.shader=preload("res://ui/omen.gdshader")
		band.material.set_shader_parameter("painting",paint)
		band.material.set_shader_parameter("time",.31)
		band.material.set_shader_parameter("edge",.9)
		band.material.set_shader_parameter("intensity",.6)
		band.material.set_shader_parameter("sdr",not use_hdr_2d)
		add_child(band)
	if not host.low and not host.reduced:
		var petals=preload("res://field/blossoms.gd").make()
		petals.position=Vector2(55,53)
		add_child(petals)
		petals.restart()
		petals.emitting=true
	# The chart and its screen sampler are first seen together when a
	# brand new player wins a match. Match the rect layout of each sheet.
	var chart=ColorRect.new()
	chart.size=Vector2(16,16)
	chart.position=Vector2(70,82)
	chart.material=ShaderMaterial.new()
	chart.material.shader=preload("res://ui/atlas.gdshader")
	chart.material.set_shader_parameter("etching",paint)
	add_child(chart)
	if not host.low and not host.reduced:
		var backdrop=ColorRect.new()
		backdrop.size=Vector2(16,16)
		backdrop.position=Vector2(70,82)
		backdrop.material=ShaderMaterial.new()
		backdrop.material.shader=preload("res://ui/dusk.gdshader")
		add_child(backdrop)
	if not host.low and host.view.x>=940.:
		var lantern=ColorRect.new()
		lantern.position=Vector2(83,91)
		lantern.size=Vector2(15,20)
		lantern.material=ShaderMaterial.new()
		lantern.material.shader=preload("res://ui/lantern.gdshader")
		lantern.material.set_shader_parameter("sdr",not use_hdr_2d)
		add_child(lantern)
	stamp(preload("res://ui/still.gdshader"),paint,Vector2(0,48))
	var contour=Edges.new()
	contour.position=Vector2(36,44)
	add_child(contour)
	RenderingServer.frame_post_draw.connect(queue_free,CONNECT_ONE_SHOT)

func stamp(effect,paint,at):
	var item=Sprite2D.new()
	item.centered=false
	item.position=at
	item.texture=paint
	item.material=ShaderMaterial.new()
	item.material.shader=effect
	add_child(item)
	return item


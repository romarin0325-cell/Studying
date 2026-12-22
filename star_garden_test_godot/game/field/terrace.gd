extends Node2D
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const TerraceShader=preload("res://field/floor.gdshader")
var arena
var chapter
var morning
var daylight
var light:PointLight2D
var cl=Color("84d2ef")
var sun=Vector2(212,23)
var gate
var tile_texture
const Canopy=preload("res://field/balcony.gd")
var sky=Canopy.new()

func bind(field):
	arena=field
	var s=arena.s
	chapter=B.chapter_for(s)
	morning=chapter.part==2
	daylight=arena.app.bright
	cl=Color(chapter.color)
	if morning:
		cl=cl.lerp(Color("ff9484"),.62)
		sun=Vector2(513,38)
	var tex=A.scenery(chapter,daylight)
	var surface=Sprite2D.new()
	surface.centered=false
	surface.texture=tex
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.material=ShaderMaterial.new()
	surface.material.shader=TerraceShader
	var dim=tex.get_size()
	var dark=Color("65526d") if morning else Color("36576a")
	var stone=dark.lerp(Color(chapter.color),.133 if morning else .114)
	if daylight:stone=stone.lerp(Color("8d9581"),.135)
	var pigment=Canopy.INKS.get(chapter.world)
	if pigment and chapter.world!=0:stone=stone.lerp(pigment.darkened(.36),.31 if morning else .4)
	surface.material.set_shader_parameter("slate",stone)
	surface.material.set_shader_parameter("brass",Color("f3c680") if morning else Color("ebd39e"))
	surface.material.set_shader_parameter("carving",load(D.carving_path(arena.app)))
	surface.material.set_shader_parameter("sdr",not arena.use_hdr_2d)
	surface.material.set_shader_parameter("quiet",arena.app.low or arena.app.reduced)
	surface.material.set_shader_parameter("morning",1. if morning else 0.)
	surface.material.set_shader_parameter("daylight",1. if daylight else 0.)
	surface.scale=D.GROUND/dim
	surface.name="Stone"
	surface.z_index=-1
	add_child(surface)
	add_child(sky)
	sky.bind(arena,chapter)
	if not arena.app.low:
		var air=preload("res://ui/ambience.gd")
		light=air.light_pool(self,sun,290.,A.GOLD if morning else cl,.24)
		light.range_item_cull_mask=4
		surface.light_mask=4
		if not arena.app.reduced:
			air.dust(self,Rect2(0,0,720,780),34,daylight or morning,13)
	tile_texture=surface.material
	gate=preload("res://field/archway.gd").new()
	add_child(gate)
	gate.bind(arena)

func advance(clock,threat):
	gate.advance(clock)
	sky.advance(clock)
	if not arena.app.low and not arena.app.reduced:
		tile_texture.set_shader_parameter("phase",clock)
		tile_texture.set_shader_parameter("bearing",Vector2.from_angle(clock*.31-.8))
	tile_texture.set_shader_parameter("danger",threat)
	if light and not arena.app.reduced:light.energy=.25+sin(clock*1.17)*.052

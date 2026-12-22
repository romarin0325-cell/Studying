extends ColorRect
const Map=preload("res://ui/atlas.gdshader")
const PLATE="res://art/studio/atlas.png"
# Ink blue and metal for the archive at night. Blue-grey or rose mount,
# ivory and copper separate landings in the daylight palette.
const PIGMENTS=[
	["213f68","081629","91caff","94cdfa","a7d9ef","254363"],
	["273a62","0d162e","c9bbff","b9c5ff","c4c5e8","37486b"],
	["164858","08252b","8bdfcf","a9f7e3","b1dbcf","1d5254"],
	["302d60","120f2f","cdacff","9ca8ff","cccaef","434275"],
	["402958","160d2a","ffa9cd","c7a9fa","e3bfd6","613856"],
	["542e50","25132c","ffc59f","ffcebd","f6ccb4","713d39"],
	["1f4557","111d36","adf3e2","88c6f0","afd4cc","245569"],
	["653346","231125","ffc093","e7a6a9","eac0b5","783f48"],
	["462962","231538","e8b7ff","e5b0d9","dcbfdf","643b64"],
	["5c344c","191a3a","ffe7a2","f7b6b5","f4d5b0","774529"]
]
func mount(chapter,day,reduced,seal=false):
	mouse_filter=MOUSE_FILTER_IGNORE
	color=Color.WHITE
	var index=posmod(chapter,PIGMENTS.size())
	var c=PIGMENTS[index]
	var lit=day and not seal
	var m=ShaderMaterial.new()
	m.shader=Map
	m.set_shader_parameter("etching",load(PLATE))
	m.set_shader_parameter("cell",Vector2(index%5,index/5))
	m.set_shader_parameter("extent",size)
	m.set_shader_parameter("day",lit)
	m.set_shader_parameter("pin",seal)
	m.set_shader_parameter("still",reduced)
	m.set_shader_parameter("field",Color("fffbec") if lit else Color(c[0]))
	m.set_shader_parameter("shore",Color(c[4]).lerp(Color("f4f1e7"),.36) if lit else Color(c[1]))
	m.set_shader_parameter("metal",Color("fff0a8") if seal else Color("976035") if lit else Color("ffda9a"))
	m.set_shader_parameter("tracer",Color(c[5]) if lit else Color(c[3]))
	m.set_shader_parameter("patina",Color(c[5]) if lit else Color(c[2]))
	material=m
	if not reduced and not seal:
		etch(0.)
		create_tween().tween_method(etch,0.,1.,.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return self

func etch(at):
	material.set_shader_parameter("entrance",at)


extends Node2D
const D=preload("res://field/palette.gd")
const A=D.A
var arch:Sprite2D
var field
var phase=0.
var hurt=0.
var health=1.
var before=1.
const BASE=Vector2(76,149)

func bind(world):
	field=world
	name="Amethyst"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arch=Sprite2D.new()
	arch.texture=A.texture("creatures")
	arch.hframes=4
	arch.vframes=4
	arch.frame=15
	var pixels=arch.texture.get_width()/4.
	var span=float(D.B.textures.creatures.get("span",pixels))
	arch.scale=Vector2.ONE*122./span
	arch.material=ShaderMaterial.new()
	arch.material.shader=preload("res://field/gate.gdshader")
	arch.material.set_shader_parameter("padding",pixels/span)
	arch.position=BASE-Vector2(0,40)
	arch.z_index=1
	add_child(arch)
	health=world.s.health/float(field.b.max_health())
	before=health
	return self

func advance(t):
	var now=field.s.health/float(field.b.max_health())
	if now<health:
		before=maxf(health,before)
		hurt=1.
	var dt=maxf(t-phase,0.)
	phase=t
	health=now
	hurt=maxf(hurt-dt*1.45,0.)
	if hurt<.65:before=maxf(health,before-dt*.72)
	var reduced=field.app.reduced
	var at=0. if reduced else phase
	var danger=1.-smoothstep(.04,.45,health)
	arch.material.set_shader_parameter("phase",at)
	arch.material.set_shader_parameter("alert",clampf(hurt+danger*.7,0.,1.))
	arch.material.set_shader_parameter("broken",float(now<=0.))
	var j=0. if reduced else pow(hurt,3.)
	arch.position=BASE-Vector2(0,40)+Vector2(cos(t*41.)*4.,sin(t*28.)*2.8)*j
	queue_redraw()

func _draw():
	var t=0. if field.app.reduced else phase
	var low_=health<=.35
	var ring=Color("ff5f83") if low_ else Color("27c3de")
	var heart=BASE-Vector2(0,44)
	D.glow(self,heart,170.,Color("ff5f83",hurt*.86) if hurt>0 else Color("8fd8ff",.30+cos(t*3.)*.08))
	D.glow(self,BASE+Vector2(0,5),Vector2(155,51),Color("141f4c",.55),true)
	if health>0:
		for i in 6:
			var k=fposmod(t*.34+i*3.91,1.)
			var p=heart+Vector2(sin(i*7.9+t*.58)*(45.+k*27.),46.-143.*k)
			var a=sin(k*PI)
			D.glow(self,p,9.,Color("cfe6ff",a*.55))
			draw_circle(p,1.7*a+.2,Color(1,1,1,a*.95),true,-1.,true)
	# 남은 생명력은 발밑 고리로 보여 준다.
	var seat=BASE-Vector2(0,5)
	D.ellipse(self,seat,53.,.50,Color.WHITE,13.,-.06,PI+.06)
	D.ellipse(self,seat,53.,.50,Color("1b2a56"),9.4,-.03,PI+.03)
	if before>health:D.ellipse(self,seat,53.,.50,Color("ffe9a8"),6.4,PI*(1.-before),PI)
	if health>.0001:D.ellipse(self,seat,53.,.50,ring,6.4,PI*(1.-health),PI)

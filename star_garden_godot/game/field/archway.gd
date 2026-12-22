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
	var ring=Color("7bf8df") if health>.35 else Color("ff7c83")
	D.glow(self,BASE-Vector2(0,44),165.,Color("ff7d98",hurt*.86) if hurt>0 else Color("af82fd",.32+cos(t*3.)*.1))
	D.glow(self,BASE+Vector2(0,5),Vector2(155,51),Color("010a19dc"),true)
	var center=BASE-Vector2(0,44)
	if health>0:
		for i in 9:
			var k=fposmod(t*.39+i*3.91,1.)
			var p=center+Vector2(sin(i*7.9+t*.58)*(45.+k*27.),46.-143.*k)
			var sz=sin(k*PI)
			D.glow(self,p,19.*sz,Color("ffcafe",sz*.63))
			D.star(self,p,sz*5.,Color("fff2c7",sz*.82))
	# A sliver on the outside of the road shows the cost of a leak
	# without taking the silhouette away from the first enemy.
	var seat=BASE-Vector2(0,5)
	D.ellipse(self,seat,52.,.50,Color("081228f4"),12.,-.08,PI+.08)
	if before>health:D.ellipse(self,seat,52.,.50,Color("ff665e"),7.,0.,PI*before)
	if health>.0001:D.ellipse(self,seat,52.,.50,ring,7.,0.,PI*health)
	for i in 6:
		var a=PI*i/5.
		var loc=seat+Vector2(cos(a),.5*sin(a))*52.
		var r=5. if i==0 or i==5 else 3.
		draw_circle(loc,r,Color("3f2241"),true,-1,true)
		D.star(self,loc,r+1.,A.GOLD)

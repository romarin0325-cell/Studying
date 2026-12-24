extends Control
## A single renderer for the game and Studio. The caller supplies the
## clock and the framing. This node knows nothing about targets or saves.
const Frame=preload("res://core/cutin_frame.gd")
const DEFAULT_FRAME=Frame.STANDARD
const A=preload("res://ui/art.gd")
const D=preload("res://field/palette.gd")
const B=D.B
const Ink=preload("res://ui/omen.gdshader")
var look
var title_layer
var shade
var band
var px=0.
var host
var life=0.
var height_scale=1.
var upper
var lower
var sparks=[]
var color=Color.WHITE
var phase=-1.
var reduced=false
var auto=false
var two_lines=false
var from_foot=false
var captions={}

func assemble(surface,still):
	host=surface
	reduced=still
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	px=size.x/430.
	shade=host.block(self,Rect2(Vector2.ZERO,size),Color("020a20"))
	band=host.block(self,Rect2(0,0,size.x,size.x*.34),Color.WHITE)
	look=ShaderMaterial.new()
	look.shader=Ink
	band.material=look
	for i in 8:
		var node=host.glint(self,0,0,(10+i%3*6)*px,A.GOLD)
		sparks.append(node)
	visible=false

func project(id,art,skill,ink,portrait,automatic,quiet,salt,hit):
	color=ink
	auto=automatic
	reduced=quiet
	var hero=B.H[id]
	var ur=hero.rarity=="UR" or hero.hidden
	life=.65 if reduced else clampf(hit+.44,.66,1.12) if not auto else .70 if ur else .61
	look.set_shader_parameter("painting",art)
	look.set_shader_parameter("ink",ink)
	look.set_shader_parameter("seed",float(salt))
	look.set_shader_parameter("intensity",.38 if reduced else .76 if auto else 1.)
	look.set_shader_parameter("still",1. if reduced else 0.)
	look.set_shader_parameter("sdr",not get_window().use_hdr_2d)
	if title_layer:title_layer.hide()
	var caption=_caption(id,skill,ur and not auto,ink)
	title_layer=caption[0]
	upper=caption[1]
	lower=caption[2]
	two_lines=caption[3]
	title_layer.show()
	set_frame(portrait if Frame.valid(portrait) else DEFAULT_FRAME)
	visible=true
	phase=0.

func set_frame(portrait):
	height_scale=.69 if reduced else .75 if auto else 1.
	if two_lines:height_scale=maxf(.88,height_scale)
	height_scale=maxf(height_scale,portrait[3])
	look.set_shader_parameter("height_scale",height_scale)
	look.set_shader_parameter("portrait",Vector3(portrait[0],portrait[1],portrait[2]))

# One table per board. The spoken name can change inside a battle
# (Rumi and Joker) and manual UR lettering has its own optical size.
func _caption(id,skill,king,ink):
	var key=id+"/"+skill+("/large" if king else "")
	if key in captions:return captions[key]
	var hero=B.H[id]
	var layer=host.layer(self,Rect2(0,0,size.x*.465,91.*px))
	layer.hide()
	layer.pivot_offset=Vector2(layer.size.x*.5,43.*px)
	layer.rotation=-.071
	var span=layer.size.x
	var grade=hero.rarity if not hero.hidden else "UR"
	var accent=ink.lerp(A.MILK,.81)
	host.tag(layer,Rect2(12*px,7*px,35*px,21*px),grade,A.GOLD if grade=="UR" else accent,roundi(13*px))
	var heading=host.txt(layer,hero.name,Rect2(51*px,6*px,span-57*px,22*px),14.5*px,accent,715,HORIZONTAL_ALIGNMENT_LEFT,"body",1)
	var font_px=(28. if king else 26.)*px
	var wide_text=" · " in skill and A.measure(skill,font_px,820)>span*1.12
	if wide_text:
		skill=skill.replace(" · ","\n")
	var label=host.txt(layer,skill,Rect2(10*px,(23. if wide_text else 30.)*px,span-14*px,(46 if wide_text else 34)*px),font_px if not wide_text else 18.*px,A.MILK,830,HORIZONTAL_ALIGNMENT_LEFT,"body",3,-1)
	if wide_text:
		label.add_theme_constant_override("line_spacing",-1)
	else:
		host.gradient(layer,Rect2(11*px,69*px,span-13*px,1.3*px),[Color(ink,0),accent,Color(ink,.14)],true,[0.,.19,1.])
		host.glint(layer,32*px,69*px,14*px,accent)
	captions[key]=[layer,heading,label,wide_text]
	return captions[key]

func pose(t):
	var k=clampf(t/life,.0,1.)
	phase=k
	var reveal=1.-pow(1.-minf(1.,k*4.6),2.8)
	var closing=pow(clampf((k-.62)/.38,.0,1.),1.94)
	var arrive=1.-pow(1.-minf(1.,k*3.4),3.25)
	var out=smoothstep(.61,.97,k)
	look.set_shader_parameter("time",t)
	look.set_shader_parameter("edge",reveal if not reduced else 1.)
	var growth=height_scale
	var height=band.size.y*growth
	var start=16. if auto else 19.
	var y=px*(start+23.*(1.-arrive)-closing*116.) if not reduced else 9.*px
	if from_foot:
		y=size.y-height+px*(2.-14.*(1.-arrive)+closing*96.) if not reduced else size.y-height+2.*px
	band.position.y=y
	band.scale.y=growth
	var shift=px*(76.*(1.-arrive)-4.*k+22.*closing) if not reduced else 0.
	var baseline=45. if two_lines or growth>.89 else 39.
	title_layer.position=Vector2(size.x*.538+shift,y+height*.5-baseline*px)
	title_layer.scale=Vector2(1.,1.) if growth>.89 else Vector2(.96,.94)
	title_layer.modulate.a=clampf((reveal-.44)*2.3,.0,1.) if not reduced else 1.
	shade.modulate.a=.0 if reduced else (.10 if auto else .27)*sin(minf(1.,k*1.54)*PI)
	modulate.a=(1.-out)*(clampf(t*24.,0.,1.) if not reduced else 1.)
	for j in sparks.size():
		var node=sparks[j]
		if reduced:
			node.visible=false
			continue
		node.visible=true
		var u=j/8.+k*.19-.06
		var vertical=1 if j%2 else -1
		var pos=Vector2(u*size.x,y+height*(.5+(u-.5)*-.215+vertical*(.315+.045*sin(j*67.))))
		node.position=pos-node.size*.5
		node.modulate=Color(color.lerp(A.GOLD,.5),sin(k*PI)*(.62+.37*sin(t*16.+j))*smoothstep(u-.15,u,reveal))
		node.rotation=t*2.91+j

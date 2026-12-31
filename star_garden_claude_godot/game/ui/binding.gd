extends Control
## First reading only. A small 3D stage, a cloth board and two endpapers.
## The image underneath is still the normal zoomable page.
const Foil=preload("res://ui/folio.gdshader")
const A=preload("res://ui/art.gd")
const DIST=5.15
const CURVE=[.0,.63,1.03]
const START=[.307,.447,.584]
const SPAN=[.806,.75,.695]
var age=.0
var vellum=[]
var projection
var leaf_turn=false
var stamped=false
var page
var ink:Color
var print_box:Rect2
var spun=0.
var aspect
var waiting=1
var small=1.
var page_light:Texture2D
var paper_visible=false

func begin(host,frame:Rect2,hero):
	page=host
	print_box=frame
	ink=Color(hero.color).lightened(.23)
	size=host.size
	mouse_filter=MOUSE_FILTER_IGNORE
	host.add_child(self)
	var height=frame.size.y
	var center=frame.get_center()
	aspect=frame.size.x/height
	# Leave the story title and touch targets visible even at peak curl.
	var room=minf(frame.position.y-77.,size.y-frame.end.y-88.)
	small=minf(1.,(1.+maxf(.0,room)*2./height)*(1.-(aspect+.016)/DIST))
	pivot_offset=center
	scale=Vector2.ONE*small
	page.display_root.scale=scale
	page.pane.canvas.visible=false
	var extent=Vector2(minf(size.x/small,frame.size.x*3.41),height*1.294)
	var location=Rect2(center-extent*.5,extent)
	projection=SubViewport.new()
	projection.transparent_bg=true
	projection.handle_input_locally=false
	projection.own_world_3d=true
	projection.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var pixel_scale=get_viewport().get_final_transform().x.length()
	var limit=768. if page.app.low else 1440.
	var s=minf(limit/maxf(extent.x,extent.y),pixel_scale*(1.0 if page.app.low else 1.19))
	projection.size=Vector2i((extent*s).ceil())
	projection.msaa_3d=Viewport.MSAA_DISABLED if page.app.low else Viewport.MSAA_2X
	add_child(projection)
	var camera=Camera3D.new()
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.position=Vector3(0.,0.,DIST)
	camera.set_perspective(rad_to_deg(2.*atan(extent.y/(2.*height*DIST))),.5,7.)
	projection.add_child(camera)
	camera.current=true
	var card=A.thumb(hero.id)
	var pic=card.region
	var at=pic.position/card.atlas.get_size()
	var span=pic.size/card.atlas.get_size()
	var mask=load("res://art/studio/folio.png")
	var emblem=A.icon("crest")
	for i in CURVE.size():
		var mesh=QuadMesh.new()
		mesh.subdivide_width=3 if i==0 else 55
		mesh.subdivide_depth=3 if i==0 else 19
		mesh.size=Vector2(aspect,1.)
		var material=ShaderMaterial.new()
		material.shader=Foil
		material.set_shader_parameter("ratio",aspect)
		material.set_shader_parameter("layer",float(i))
		material.set_shader_parameter("silk",Color(hero.color))
		material.set_shader_parameter("metal",mask)
		material.set_shader_parameter("emblem",emblem)
		material.set_shader_parameter("portrait",card.atlas)
		material.set_shader_parameter("cell",Vector4(at.x,at.y,span.x,span.y))
		material.set_shader_parameter("flexibility",CURVE[i])
		vellum.append(material)
		var leaf=MeshInstance3D.new()
		leaf.mesh=mesh
		leaf.material_override=material
		leaf.extra_cull_margin=1.8
		projection.add_child(leaf)
	var stage=page.image(self,projection.get_texture(),location)
	stage.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	page_light=A.gradient([Color("0e1636c0"),Color("0e163670"),Color("0e163600")],true,[.0,.30,1.])
	page.pane.scale_changed.connect(skip,CONNECT_ONE_SHOT)
	page.app.cue("bond_up")

func skip(_zoom):
	# A pinch or wheel gesture goes directly to the original print.
	visible=false
	set_process(false)
	page.display_root.scale=Vector2.ONE
	page.pane.canvas.visible=true
	queue_free()

func _process(delta):
	if waiting>0:
		waiting-=1
		return
	age+=minf(delta,.09)
	if age>=1.48:
		page.display_root.scale=Vector2.ONE
		queue_free()
		return
	if age>.28 and not paper_visible:
		paper_visible=true
		page.pane.canvas.visible=true
	scale=Vector2.ONE*lerpf(small,1.,smoothstep(.987,1.43,age))
	page.display_root.scale=scale
	if age>.39 and not leaf_turn:
		leaf_turn=true
		page.app.cue("page")
	if age>.747 and not stamped:
		stamped=true
		page.app.cue("page")
	var previous=PI
	for j in vellum.size():
		var p=clampf((age-START[j])/SPAN[j],.0,1.)
		var swing=(1.-cos(PI*pow(p,.89)))*.5
		var phi=PI*swing
		if j==0:
			phi+=sin(age*9.)*.031*(1.-smoothstep(.11,.295,age))
			vellum[j].set_shader_parameter("shine",-.48+3.87*age)
		if j==2:spun=phi
		vellum[j].set_shader_parameter("angle",phi)
		vellum[j].set_shader_parameter("prior",previous)
		previous=phi
	modulate.a=1.-smoothstep(1.082,1.435,age)
	queue_redraw()


func _draw():
	if spun<=0.:return
	var h=print_box.size.y
	var w=print_box.size.x
	var edge=clampf(cos(spun),0.,1.)*.86
	var passby=smoothstep(.08,.9,spun)*(1.-smoothstep(1.4,PI,spun))
	var strip=minf(1.-edge,.15+.36*passby)
	var tint=Color(1.,1.,1.,.54*passby+.31)
	draw_texture_rect(page_light,Rect2(print_box.position+Vector2(w*edge,0),Vector2(strip*w,h)),false,tint)
	if passby<=.0:return
	for i in 16:
		var z=fposmod(i*.618,.99)
		var t=age*2.2+z*5.2
		var a=Vector2(.017+edge+passby*(.052+.12*(.5+.5*sin(t+1.7))),z+.056*cos(t*4.))
		if a.x>.96 or a.y<0. or a.y>1.:continue
		var p=print_box.position+print_box.size*a
		# 책장에서 날리는 종잇조각. 돌면서 얇아졌다 넓어진다.
		var n=(3.5+i%3*1.4)*passby
		var turn=cos(t*3.+i*2.45)
		if n<1. or absf(turn)<.12:continue
		var way=Vector2.from_angle(t+i)*n
		var side=way.orthogonal()*turn
		draw_colored_polygon(PackedVector2Array([p+way,p+side,p-way,p-side]),Color([Color.WHITE,A.LEMON,ink][i%3],passby))


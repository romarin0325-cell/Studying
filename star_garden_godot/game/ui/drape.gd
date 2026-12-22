extends RefCounted
## Independent ornaments fitted to the original front view. All motion is
## cosmetic. The combat clock, save and random draws never depend on it.
const A=preload("res://ui/art.gd")
const ExpressionTrack=preload("res://ui/expression.gd")
const SKIN=preload("res://ui/drape.gdshader")
const Pattern=preload("res://core/pattern.gd")
const PROPERTIES=Pattern.PROPERTIES
static var specs=null
var parts=[]
var clock=0.
var phase=0.
var pulse=-1.
var wind=1.
var rate=1.

static func surface(origin,rect,rigid):
	var nx=clampi(ceili(rect.size.x/8.),2,64) if not rigid else 1
	var ny=clampi(ceili(rect.size.y/8.),2,64) if not rigid else 1
	var v=PackedVector2Array()
	var uv=PackedVector2Array()
	var index=PackedInt32Array()
	for y in ny+1:
		for x in nx+1:
			var q=rect.size*Vector2(x/float(nx),y/float(ny))
			v.append(origin+q)
			uv.append((rect.position+q)/Vector2(1024.,1024.))
			if x and y:
				var i=y*(nx+1)+x
				var h=i-nx-1
				index.append_array(PackedInt32Array([h-1,h,i,h-1,i,i-1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=index
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func path_for(id):
	if specs==null:specs=A.D.read_table("drape")
	if not specs is Dictionary or id not in specs:return ""
	var spec=specs[id]
	if Pattern.inspect(spec) or not Pattern.aligned(spec,A.D.H[id].art.frame,A.region.side.get(id)):return ""
	var path="res://art/wardrobe/"+id+".png"
	if not ResourceLoader.exists(path):return ""
	if not ExpressionTrack.matches_source(id,spec.match):return ""
	if not ExpressionTrack.matches_file(path,spec.sha256):return ""
	return path

func prepare(owner,id) -> bool:
	for item in parts:
		item.node.visible=false
		item.node.queue_free()
	parts.clear()
	pulse=-1.
	clock=.0
	wind=1.
	var path=path_for(id)
	if path.is_empty():return false
	var look=specs[id]
	var sheet=load(path)
	if not sheet or sheet.get_size()!=Vector2(1024,1024):return false
	var face=A.box(A.region.figures[id])
	owner.texture=A.cut(sheet,face)
	phase=(absi(hash(id))%127)*.047
	rate=.94+float(absi(hash(id))%67)*.0025
	for shape in look.parts:
		var style=PROPERTIES[shape.motion]
		var part=MeshInstance2D.new()
		part.name=shape.name
		part.texture=sheet
		part.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		part.show_behind_parent=not shape.get("front",false)
		part.scale=owner.size/face.size
		part.mesh=surface(Vector2(shape.origin[0],shape.origin[1])-face.position,A.box(shape.region),style[6]>=1.)
		var mat=ShaderMaterial.new()
		mat.shader=SKIN
		var a=shape.axis
		var origin=face.position
		mat.set_shader_parameter("hinge",Vector4(a[0]-origin.x,a[1]-origin.y,a[2]-origin.x,a[3]-origin.y))
		if owner.get_window().snap_2d_vertices_to_pixel:mat.set_shader_parameter("body",face.size)
		mat.set_shader_parameter("surface",Vector2(style[6],style[7]))
		if shape.has("tuck"):
			var h=shape.tuck
			mat.set_shader_parameter("tuck",Vector4(h[0]-origin.x,h[1]-origin.y,h[2],h[3]))
		part.material=mat
		owner.add_child(part)
		parts.append({"node":part,"mat":mat,"style":style,"gain":shape.gain,"offset":shape.get("phase",.0),
			"x":.0,"v":.0,"tip":.0,"last":.0,"bend":shape.get("bend",style[4]),"kind":shape.motion})
	return true

func lift(sway):
	pulse=.0
	wind=sway

func advance(dt,leap,sink):
	if not parts:return
	var step=minf(dt,.095)
	if pulse>=0.:
		pulse+=step
		if pulse>1.2:pulse=-1.
	clock=fmod(clock+step*rate,TAU*16.)
	var n=maxi(1,ceili(step*90.))
	var slice_=step/n
	var fade=smoothstep(.0,.46,clock)
	for part in parts:
		var p=part.style
		var t=phase+part.offset+clock*2.
		if part.kind=="enamel":
			var day=fposmod(clock+phase*.75+part.offset,8.)
			var flash=(day-6.3)*1.83
			if pulse>=0.:flash=(pulse-.052-part.offset*.23)*2.35
			part.mat.set_shader_parameter("glimmer",flash)
			continue
		var breeze=sin(t*.625)*.29+sin(t*1.3125)*.22+sin(t)*.58
		var nod=leap-sink*.52
		var target=part.gain*(breeze*p[0]*fade+p[1]*nod)
		if part.kind=="curl" or part.kind=="sash":
			var gust=sin(phase*.34+clock*1.625+.54*part.offset)
			target+=p[0]*gust*.52*fade
			target-=wind*.9*leap
		if part.kind=="wing":
			target=part.gain*(p[0]*sin(t*1.375)*fade+p[1]*(nod-.45*smoothstep(.5,.8,pulse)*(1.-smoothstep(.83,1.,pulse))))
		if part.kind=="ear":
			var lift_at=absf(fposmod(clock+phase+part.offset*.31,5.6)-2.8)
			var listen=exp(-pow(lift_at*9.2,2.))*6.8-exp(-pow((lift_at-.155)*16.,2.))*1.7
			target+=part.gain*listen*fade
		if part.kind=="fire":
			target+=part.gain*(sin(t*8.7)*5.8+sin(t*6.)*8.)*fade
		if part.kind=="halo":
			part.mat.set_shader_parameter("rise",-4.6*fade*(1.+sin(t*1.26))*.5-9.2*leap)
		if part.kind=="drop":
			target-=wind*(leap*2.4-sink*1.1)
		# A spring with inertia and two delayed joints. Bounded substeps
		# avoid explosive motion after a missed frame or mobile suspend.
		for i in n:
			part.v+=slice_*((target-part.x)*p[2]*p[2]-2.*p[2]*p[3]*part.v)
			part.x+=slice_*part.v
			part.tip=lerpf(part.tip,part.x,slice_*15.)
			part.last=lerpf(part.last,part.tip,slice_*13.)
		var k=part.bend
		var depth=fade*(.28+.33*sin(t*.875))+.63*leap
		var turn=Vector4(part.x*(1.-.57*k),k*part.tip*.68,k*part.last*.51,p[5]*depth*part.gain)*(PI/180.)
		part.mat.set_shader_parameter("turn",turn)
		if p[7]>0.:
			var value=(pulse-.16-part.offset*.25)*3.73 if pulse>=0. else -4.
			part.mat.set_shader_parameter("glimmer",value)


func reset():
	clock=.0
	wind=1.
	pulse=-1.
	for part in parts:
		part.x=.0
		part.v=.0
		part.tip=.0
		part.last=.0
		part.node.set_instance_shader_parameter("projection",Vector3.ZERO)
		part.mat.set_shader_parameter("turn",Vector4.ZERO)
		part.mat.set_shader_parameter("glimmer",-4.)
		part.mat.set_shader_parameter("rise",.0)


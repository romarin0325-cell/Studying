extends Node2D
## A pull of the leading edge travels down the flexible chord. A shallow
## bank lets the far fin pass under the head at the bottom of a stroke.
const FIN=preload("res://field/ray.gdshader")
static var wing:ArrayMesh
var ink
var fin_material=ShaderMaterial.new()
var a=0.
var distance_=0.
var pen=Color.WHITE
var time=0.

static func foil():
	if wing:return wing
	var points=PackedVector2Array()
	var uv=PackedVector2Array()
	var index=PackedInt32Array()
	var slices=34
	var strips=10
	for j in strips+1:
		for i in slices+1:
			var k=j*(slices+1)+i
			var p=Vector2(float(i)/slices,float(j)/strips)
			points.append((p-Vector2(.5,.5))*Vector2(168.,150.))
			uv.append(p)
			if i==slices or j==strips:continue
			var m=k+slices+1
			index.append_array(PackedInt32Array([k,k+1,m,m,k+1,m+1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=index
	wing=ArrayMesh.new()
	wing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return wing

func bind(sheet,flag,fog):
	ink=sheet
	distance_=fog
	var fins=MeshInstance2D.new()
	fins.name="Pectoral"
	fins.mesh=foil()
	fins.material=fin_material
	fin_material.shader=FIN
	fin_material.set_shader_parameter("sdr",flag)
	fin_material.set_shader_parameter("distance_tint",distance_)
	fins.show_behind_parent=true
	add_child(fins)
	pen=Color(1.,1.,1.,1.-fog*.6)
	return self

func swim(t):
	time=t
	var small=distance_>0.
	var flow=t*.72+distance_*3.
	a=flow*(3.49 if small else 3.12)-.54
	var x=fposmod(417.+t*(31. if small else 35.)-(147. if small else 0.),980.)-115.
	var y=(65. if small else 53.5)+4.2*sin(flow)-4.*sin(a-1.13)
	position=Vector2(x,y)
	rotation=-.12*cos(flow)-.056*cos(a-1.35)
	scale=Vector2.ONE*(.476 if small else .856)
	fin_material.set_shader_parameter("phase",a)
	queue_redraw()

func _draw():
	# Flexion travels down the tail with a lag proportional to arc length.
	var last=Vector2(-31.,0.)
	for i in 15:
		var k=float(i+1)/15.
		var y=k*(6.+8.4*sin(time*1.6-k*4.3)+4.*sin(a-.8-3.*k))
		var p=Vector2(-31.-77.*k,y)
		draw_line(last,p,Color("2c4489",pen.a),4.3-3.4*k,true)
		draw_line(last,p,Color("b2ffff",pen.a*.89),1.85-1.24*k,true)
		last=p
	draw_texture_rect_region(ink,Rect2(14,-11.4,36.6,26.4),Rect2(240,307,122,88),pen)

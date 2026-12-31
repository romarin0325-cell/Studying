extends RefCounted
## The framing reference is in 512-pixel authoring space. Map it into
## each actual front sprite and then into the compact figure catalogue.
const A=preload("res://ui/art.gd")
const Foil=preload("res://ui/keepsake.gdshader")
const COLORS={"C":"327c73","R":"355da4","SR":"9558aa","UR":"a96032"}
const DEPTH={"C":"092030","R":"09132d","SR":"1a1233","UR":"271328"}

static var frames:Dictionary

static func portrait_window(h,ratio):
	var f=h.art.frame
	if frames.is_empty():frames=A.D.read_table("card_frames")
	var spec=frames.get(h.id,{})
	var k=A.region.side[h.id]/512.
	var origin=Vector2(f.x+spec.get("x",0.),f.y+spec.get("y",0.))*k
	var cover=Vector2(1.,ratio)*f.size*spec.get("span",1.01)*k
	var pos=origin-cover*Vector2(.5,.417)
	var bounds=A.box(A.region.figures[h.id])
	var scale=cover/bounds.size
	var offset=(pos-bounds.position)/bounds.size
	return Vector4(offset.x,offset.y,scale.x,scale.y)

static func icon_window(ratio):
	var grid=Vector2(1.2,ratio*1.2)
	var pos=Vector2.ONE*.5-grid*Vector2(.5,.482)
	return Vector4(pos.x,pos.y,grid.x,grid.y)

static func compose(page,parent,h,item,extent,col):
	var w=extent.x
	var height=extent.y
	var ratio=height/w
	var grade=h.rarity
	var panel=page.block(parent,Rect2(Vector2.ZERO,extent),Color.WHITE)
	var film=ShaderMaterial.new()
	film.shader=Foil
	panel.material=film
	var image=A.frame(h.atlas,h.icon) if page.relic else A.thumb(h.id,"figures")
	var limits=Vector4(0,0,1,1)
	var sample=image
	if image is AtlasTexture:
		sample=image.atlas
		var cell=image.region
		var start=cell.position/sample.get_size()
		var units=cell.size/sample.get_size()
		limits=Vector4(start.x,start.y,units.x,units.y)
	var params=icon_window(ratio) if page.relic else portrait_window(h,ratio)
	var cap=clampf(w*.228,18.,33.)
	var width=clampf(w*.441,35.,69.)
	var foot=clampf(w*.314,23.,54.)
	var stamp=Vector2(width,cap*.911)
	var badge=Color("ff8779")
	film.set_shader_parameter("portrait",sample)
	film.set_shader_parameter("cell",limits)
	film.set_shader_parameter("window",params)
	film.set_shader_parameter("extent",extent)
	film.set_shader_parameter("metal",col)
	film.set_shader_parameter("ink",Color(DEPTH[grade]))
	film.set_shader_parameter("enamel",Color(COLORS[grade]))
	film.set_shader_parameter("heat",float(page.P.rarity(item.id,page.table))/3.)
	film.set_shader_parameter("cap",cap)
	film.set_shader_parameter("stamp",stamp)
	film.set_shader_parameter("foot",foot)
	film.set_shader_parameter("fresh",item.fresh)
	film.set_shader_parameter("badge",badge)
	film.set_shader_parameter("relic",page.relic)
	film.set_shader_parameter("sdr",not page.get_viewport().use_hdr_2d)
	var n=clampf(w*.174,13.,22.5)
	var name_area=Rect2(3.,height-foot-3.,w-6.,foot)
	var track=-1 if w<128. and A.measure(h.name,roundi(n),770)>name_area.size.x-1. else 0
	page.txt(panel,h.name,name_area,n,A.MILK,770,1,"body",1,track)
	page.txt(panel,grade,Rect2(cap*.245,1.,cap*1.05,cap*.95),cap*.673,col,880,1,"body",1)
	var area=Rect2(w-stamp.x+stamp.y*.121,1.,stamp.x-stamp.y*.191,stamp.y-.5)
	page.txt(panel,"NEW" if item.fresh else "+1",area,cap*.542,Color("411429") if item.fresh else A.ICE,840)
	if item.get("pity",false):
		page.tag(panel,Rect2(w*.155,height-foot-1.64*n,w*.69,1.35*n),"천장 확정",A.GOLD,n*.84,true)
	return panel

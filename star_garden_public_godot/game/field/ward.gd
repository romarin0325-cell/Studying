extends Node2D
## Only the drawing is merged. Every source keeps its own simulation timer,
## proc, radius, critical roll and attribution in combat/simulation.gd.
const D=preload("res://field/palette.gd")
const Ink=preload("res://field/ward.gdshader")
const SLOPE=564./542.
const LIMIT=75
# crest, warm ink, lit edge, interior, pattern
const DYES={
	"flame_sage":["flame",Color("ff4d18"),Color("ffda78"),Color("741026"),0],
	"mushroom_king":["vine",Color("86df41"),Color("d9ffa5"),Color("14302b"),1],
	"phantom":["butterfly",Color("a769ff"),Color("ebccff"),Color("200d45"),2],
	"time_ruler":["clock",Color("e99733"),Color("fff6cc"),Color("4d1b52"),3],
	"cure_master":["rose",Color("fe4388"),Color("ffdef0"),Color("610e41"),4],
	"galaxy_whale":["galaxy",Color("6789ff"),Color("8affff"),Color("0a1d6d"),5],
	"orbit":["star",Color("7960fa"),Color("ffcaff"),Color("231343"),6]
}
var slots=[]
var regions=[]
var anchors=[]
var last_ids=PackedInt64Array()
var sparse=false

func subject(z):
	return "orbit" if z.orbit or not DYES.has(z.hero) else z.hero

func advance(list,t,lite,still):
	if last_ids.size()!=list.size() or lite!=sparse:
		compose(list,lite)
	else:
		for i in list.size():
			if last_ids[i]!=list[i].uid:
				compose(list,lite)
				break
	for group in regions:
		var phase=0.
		var updated=false
		var pts:PackedVector4Array=group.pts
		for i in group.sources.size():
			var z=group.sources[i]
			var a=clampf(z.life/.25,0.,1.)
			if a!=pts[i].w:
				pts[i].w=a
				updated=true
			if not still:phase=maxf(phase,clampf((z.tick-.31)/.19,0.,1.))
		if updated:
			group.pts=pts
			group.mat.set_shader_parameter("sites",pts)
		if not still:
			group.mat.set_shader_parameter("phase",t)
			group.mat.set_shader_parameter("strike",phase*phase)

func compose(list,lite):
	regions.clear()
	anchors.clear()
	last_ids.resize(list.size())
	sparse=lite
	var batches={}
	for i in list.size():
		var z=list[i]
		last_ids[i]=z.uid
		var kind=subject(z)
		if not batches.has(kind):batches[kind]=[]
		batches[kind].append(z)
	# Keep ink order independent of which hero scored the last hit.
	for kind in DYES:
		if not batches.has(kind):continue
		cluster(kind,batches[kind])
	for i in regions.size():
		if i==slots.size():
			var tile=ColorRect.new()
			tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
			tile.material=ShaderMaterial.new()
			tile.material.shader=Ink
			slots.append(tile)
			add_child(tile)
		var item=slots[i]
		var g=regions[i]
		var area=g.area
		item.position=D.lane_point(area.position)
		item.size=area.size*Vector2(1.,SLOPE)
		item.visible=true
		var dye=DYES[g.kind]
		var m=item.material
		g.mat=m
		m.set_shader_parameter("bounds",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))
		m.set_shader_parameter("count",g.sources.size())
		m.set_shader_parameter("sites",g.pts)
		m.set_shader_parameter("ember",dye[1])
		m.set_shader_parameter("rim",dye[2])
		m.set_shader_parameter("ash",dye[3])
		m.set_shader_parameter("kind",dye[4])
		m.set_shader_parameter("phase",.5)
		m.set_shader_parameter("strike",0.)
		m.set_shader_parameter("sparse",sparse)
	for i in range(regions.size(),slots.size()):slots[i].visible=false

func cluster(kind,zones):
	# Same type, same point and same reach can share their edge until
	# the longest-lived source expires. Avoid a shader array per projectile.
	var unique={}
	for z in zones:
		var site=Vector3(z.x,z.y,z.radius)
		if not unique.has(site) or unique[site].life<z.life:unique[site]=z
	var badges=[]
	var area=Rect2()
	var sites=unique.values()
	for z in sites:
		var p=Vector2(z.x,z.y)
		var block=Rect2(p,Vector2.ZERO).grow(z.radius+8.)
		area=area.merge(block) if area.has_area() else block
		var pin=-1
		for j in badges.size():
			if p.distance_squared_to(badges[j].pos)<pow(maxf(46.,z.radius*.82),2):
				pin=j
				break
		if pin<0:badges.append({"pos":p,"z":z,"kind":kind})
		elif badges[pin].z.life<z.life:badges[pin]={"pos":p,"z":z,"kind":kind}
	anchors.append_array(badges)
	partition(kind,sites,area)

# Split the plane, never the list of influences at a point. Two successive
# impacts can straddle a cut, with a seamless rim on both sides. Restrict
# fill to the occupied bounds of each piece, particularly on long lanes.
func partition(kind,sites,area):
	var axis=0 if area.size.x>area.size.y else 1
	if area.size[axis]>(284. if sites.size()>4 else 386.) and sites.size()>1:
		var cut=area.size[axis]*.5
		for side in 2:
			var clip=area
			clip.size[axis]=cut
			clip.position[axis]+=cut*side
			var part=[]
			var extent=Rect2()
			for z in sites:
				var block=Rect2(Vector2(z.x,z.y),Vector2.ZERO).grow(z.radius+8.).intersection(clip)
				if not block.has_area():continue
				extent=extent.merge(block) if extent.has_area() else block
				part.append(z)
			if part:partition(kind,part,extent)
		return
	var pts=PackedVector4Array()
	pts.resize(LIMIT)
	for i in sites.size():
		var z=sites[i]
		pts[i]=Vector4(z.x,z.y,z.radius,clampf(z.life/.25,0.,1.))
	regions.append({"kind":kind,"area":area,"sources":sites,"pts":pts})

func accents(c,atlas,t,still):
	for item in anchors:
		var z=item.z
		var dye=DYES[item.kind]
		var p=D.lane_point(item.pos)
		var a=clampf(z.life/.3,0.,1.)
		var theta=t*2.+p.x*.14+p.y*.076
		var size=clampf(z.radius*.51,34.,52.)
		var pulse=.5+.5*sin(theta)
		# Small crest below the enemy layer, never a target or a hit number.
		D.glow(c,p,size*1.84,Color(dye[1],.43*a))
		D.draw_frame(c,atlas.symbols[dye[0]],p,size*(1.04+pulse*.07),.9*a,.06*sin(theta),dye[1].lerp(dye[2],.46)*Color(1.35,1.35,1.35,1.))
		if sparse or still:continue
		for j in 4:
			var age=fposmod(t*.92+j*.25+item.pos.y*.015,1.)
			var angle=theta*.52+j*1.79
			var off=Vector2.from_angle(angle)*(z.radius*.68)
			off.y*=SLOPE
			var amount=sin(age*PI)*a
			match item.kind:
				"flame_sage":
					off.y+=12.-age*28.
					c.draw_line(p+off+Vector2(1.2,4.+age*3.),p+off,Color(dye[1],.79*amount),2.1,true)
					D.star(c,p+off,3.7*amount,Color(dye[2],amount))
				"mushroom_king":
					c.draw_circle(p+off,age*4.+1.,Color(dye[2],.81*amount),false,1.6,true)
				"time_ruler":
					var delta=Vector2.from_angle(PI*.5*j)
					c.draw_line(p+delta*z.radius*.72,p+delta*z.radius*.87,Color(dye[2],a*.83),2.6,true)
				_:
					D.star(c,p+off,5.*amount,Color(dye[2],amount),.43,4,angle)


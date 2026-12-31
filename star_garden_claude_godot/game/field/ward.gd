extends Node2D
## 그림만 합친다. 장판마다 시간, 반경, 치명타 판정은 전투 규칙이 따로 갖고 있다.
const D=preload("res://field/palette.gd")
const Ink=preload("res://field/ward.gdshader")
const SLOPE=564./542.
const LIMIT=75
# crest, warm ink, lit edge, interior, pattern
const DYES={
	"flame_sage":["flame",Color("ff7a1f"),Color("ffe08a"),Color("e2551a"),0],
	"mushroom_king":["vine",Color("6fca35"),Color("e2ff9c"),Color("2f8a35"),1],
	"phantom":["butterfly",Color("9a5cf5"),Color("f0d8ff"),Color("5a2bc0"),2],
	"time_ruler":["clock",Color("7466ff"),Color("fff1b8"),Color("3f33b8"),3],
	"cure_master":["rose",Color("ff5a98"),Color("ffe6f1"),Color("d02468"),4],
	"galaxy_whale":["galaxy",Color("4d7dff"),Color("a6fbff"),Color("2236b8"),5],
	"orbit":["star",Color("8a63ff"),Color("ffd8ff"),Color("4a28b8"),6]
}
var slots=[]
var regions=[]
var anchors=[]
var last_ids=PackedInt64Array()
var sparse=false
var dark=0.
var embers

# 장판이 번진 정도. 0.2초 동안 퍼지고 마지막 0.25초에 오므라든다.
static func reach(z):
	return minf(clampf(z.life/.25,0.,1.),clampf((z.total-z.life)/.2,0.,1.))

func subject(z):
	return "orbit" if z.orbit or not DYES.has(z.hero) else z.hero

func kindle(fx):
	embers=preload("res://field/embers.gd").new()
	embers.bind(fx,0)
	add_child(embers)

func advance(list,t,lite,still,bright=true):
	dark=0. if bright else 1.
	if embers:embers.watch(list,t)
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
			var a=reach(z)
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
			if embers:move_child(embers,-1)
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
		m.set_shader_parameter("dark",dark)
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
		var block=Rect2(p,Vector2.ZERO).grow(z.radius+(20. if kind=="flame_sage" else 8.))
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
				var block=Rect2(Vector2(z.x,z.y),Vector2.ZERO).grow(z.radius+(20. if kind=="flame_sage" else 8.)).intersection(clip)
				if not block.has_area():continue
				extent=extent.merge(block) if extent.has_area() else block
				part.append(z)
			if part:partition(kind,part,extent)
		return
	var pts=PackedVector4Array()
	pts.resize(LIMIT)
	for i in sites.size():
		var z=sites[i]
		pts[i]=Vector4(z.x,z.y,z.radius,reach(z))
	regions.append({"kind":kind,"area":area,"sources":sites,"pts":pts})

# 장판 한가운데의 문장. 적 아래에 깔리는 작은 표식이라 숫자를 가리지 않는다.
# 불과 시계는 무늬만으로 알아볼 수 있어 문장을 얹지 않는다.
func accents(c,atlas,t,still):
	for item in anchors:
		if item.kind in ["flame_sage","time_ruler"]:continue
		var z=item.z
		var dye=DYES[item.kind]
		var p=D.lane_point(item.pos)
		var a=clampf(z.life/.3,0.,1.)
		var size=clampf(z.radius*.50,32.,50.)
		var pulse=0. if still else .5+.5*sin(t*2.+p.x*.14+p.y*.076)
		D.draw_frame(c,atlas.symbols[dye[0]],p+Vector2(0,1.6),size*(1.+pulse*.08),.40*a,0.,dye[3])
		D.draw_frame(c,atlas.symbols[dye[0]],p,size*(1.+pulse*.08),.80*a,0.,dye[2])

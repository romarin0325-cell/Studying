extends Node2D
## 전장 바닥. 장소 그림 한 장과 바닥 셰이더, 그리고 문 하나뿐이다.
## 필살기의 범위 표시(길 전체, 칸 전체, 이어지는 강화 띠)는 director가 값을 넣고 여기서 한꺼번에 칠한다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Landmarks=preload("res://field/landmarks.gd")
const FloorShader=preload("res://field/floor.gdshader")
const STONE=preload("res://art/vfx/floor-stone.png")
const INLAY=preload("res://art/vfx/floor-inlay.png")
const FRAME=Rect2(-45,-22,810,810)
# 장소마다 길 색이 다르다. [낮 길, 밤 길]
const ROADS={
	0:[Color("a9b4ee"),Color("5563c4")],
	3:[Color("93cf9f"),Color("3f8f74")],
	4:[Color("6fcbe2"),Color("2b86b4")],
	5:[Color("e0a2cf"),Color("9a5aa8")],
	6:[Color("86b2f0"),Color("4468c8")],
	7:[Color("eeb27e"),Color("b0684e")],
	8:[Color("a8cdf4"),Color("6f86cf")]
}
var arena
var chapter
var morning
var daylight
var gate
var paving:ShaderMaterial
var leaves=[]
var hue=Color.WHITE
var clock=0.
var shade_=0.
var plain_=false

func bind(field):
	arena=field
	chapter=B.chapter_for(arena.s)
	morning=chapter.part==2
	daylight=arena.app.bright
	var id=arena.s.get("rule","")
	var tex=A.scenery(Landmarks.place(chapter,id),daylight)
	var surface=Sprite2D.new()
	surface.name="Stone"
	surface.centered=false
	surface.texture=tex
	surface.position=FRAME.position
	surface.scale=FRAME.size/tex.get_size()
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.z_index=-1
	paving=ShaderMaterial.new()
	paving.shader=FloorShader
	surface.material=paving
	var way=ROADS.get(int(chapter.world),ROADS[0])
	hue=way[0] if daylight else way[1]
	var palette=Landmarks.SITES.get(id,[])
	if palette:hue=Color(palette[1 if daylight else 2])
	set_ink("sdr",not arena.use_hdr_2d)
	set_ink("frame",Vector4(FRAME.position.x,FRAME.position.y,FRAME.size.x,FRAME.size.y))
	set_tone("road",hue)
	set_tone("wash",wash_of(daylight,morning))
	set_ink("stone",STONE)
	set_ink("inlay",INLAY)
	# 장마다 칸에 새긴 꽃이 다르다: 별꽃, 달맞이꽃, 나팔꽃, 해바라기
	var bloom=clampi(int(ceil(chapter.stage/float(D.B.C.CHAPTER_STAGES)))-1,0,3) if chapter.get("stage") else 0
	set_ink("motif",Vector2(bloom%2,bloom/2)*.5)
	if daylight:
		set_ink("fade_",.30)
		set_tone("road_line",Color("ffffff"))
		set_ink("road_a",.80)
		set_tone("tile",Color("ffffff"))
		set_tone("tile_low",Color("c9dff6").lerp(hue,.22))
		set_tone("tile_line",Color("ffffff"))
		set_ink("tile_a",.66)
		set_tone("shade",Color("24407f"))
		set_ink("shade_a",.27)
		set_tone("groove",Color("5f78b8").lerp(hue,.30))
		set_ink("carve",.95)
		set_tone("leaf",Color(.64,.70,.88).lerp(hue,.38))
		set_tone("sunlit",Color(1.045,1.03,.985))
		set_tone("moon_stone",Color("b4c5ff"))
		set_tone("moon_line",Color("5b7bff"))
		set_tone("moon_glow",Color("5f78d8"))
	else:
		set_ink("fade_",.25)
		set_tone("road_line",hue.lerp(Color("e6f2ff"),.62))
		set_ink("road_a",.62)
		set_tone("tile",Color("33437f"))
		set_tone("tile_low",Color("1d2959").lerp(hue,.14))
		set_tone("tile_line",hue.lerp(Color("c9dcff"),.55))
		set_ink("tile_a",.72)
		set_tone("shade",Color("060a1f"))
		set_ink("shade_a",.42)
		set_tone("groove",hue.lerp(Color("c9dcff"),.42))
		set_ink("carve",.70)
		set_tone("leaf",Color(.50,.54,.74).lerp(hue,.30))
		set_tone("sunlit",Color(1.10,1.12,1.16))
		set_tone("moon_stone",Color("5468cc"))
		set_tone("moon_line",Color("b9c9ff"))
		set_tone("moon_glow",Color("6f8cff"))
	add_child(surface)
	if palette:
		# The stone and metalwork change, while the simulation and the floor mask stay identical.
		var edge=Color(palette[3])
		set_tone("tile_low",Color("f5f8ff").lerp(hue,.42) if daylight else Color(palette[4]))
		set_tone("tile",Color.WHITE.lerp(hue,.09) if daylight else edge.darkened(.25))
		set_tone("groove",edge if daylight else hue.lightened(.42))
		set_tone("tile_line",Color.WHITE if daylight else hue.lightened(.55))
		set_tone("road_line",Color("fff2c1") if id in ["empire","temple"] else Color("d5f9ff"))
		var silhouette=Landmarks.new()
		add_child(silhouette)
		silhouette.bind(id,daylight)

	shade_=.92 if daylight else .80
	polish()
	gate=preload("res://field/archway.gd").new()
	add_child(gate)
	gate.bind(arena)

static func wash_of(day,dawn) -> Color:
	if day:return Color(1.03,.965,.93) if dawn else Color(.985,.99,1.)
	return Color(.44,.41,.62) if dawn else Color(.30,.37,.62)

# 화질 낮음에서는 돌결, 새김무늬, 나뭇잎 그늘을 계산하지 않는다.
func polish():
	plain_=arena.app.low
	set_ink("worn",0. if plain_ else 1.)
	set_ink("leaf_a",0. if plain_ else shade_)

func set_ink(key,value):
	paving.set_shader_parameter(key,value)

func set_tone(key,c:Color):
	paving.set_shader_parameter(key,Vector3(c.r,c.g,c.b))

func advance(t,threat):
	clock=t
	if plain_!=arena.app.low:polish()
	gate.advance(t)
	if not arena.app.reduced:set_ink("phase",t)
	set_ink("danger",threat)

# 퍼지는 빛. row는 [색, 중심, 앞선까지의 거리, 세기]
var lit={}
func wave(which,row):
	if row==null:
		if lit.get(which,false):
			lit[which]=false
			set_ink(which+"_fx",Vector4.ZERO)
		return
	lit[which]=true
	var c:Color=row[0]
	set_ink(which+"_fx",Vector4(c.r,c.g,c.b,row[3]))
	set_ink(which+"_at",Vector4(row[1].x,row[1].y,row[2],170. if which=="road" else 120.))

# 남은 시간이 있는 강화마다 띠 한 줄. 1.2초 남으면 깜빡이며 끝을 알린다.
var bands={"bless":0,"hex":0}
func circlet(slot,count,buffs,hues,most):
	var rows=PackedVector4Array()
	for key in hues:
		var left=buffs.get(key,0.)
		if left<=0.:continue
		var a=1. if left>1.2 else .35+.65*absf(sin(clock*9.))
		var c:Color=hues[key]
		rows.append(Vector4(c.r,c.g,c.b,a))
		if rows.size()==most:break
	if rows.is_empty() and bands[slot]==0:return
	bands[slot]=rows.size()
	set_ink(count,rows.size())
	rows.resize(most)
	set_ink(slot,rows)

func bless(buffs,score):
	circlet("bless","blessings",buffs,score.BLESS,5)
	circlet("hex","hexes",buffs,score.HEX,2)

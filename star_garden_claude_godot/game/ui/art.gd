extends RefCounted
## Asset keys always refer to content/textures.json. Atlas resources keep their
## gutters. Only the currently visible full size illustrations stay in memory.
const D=preload("res://core/almanac.gd")

# 역할색. 값은 어두운 면에서 쓰는 색이고, 밝은 면에서는 porcelain.gd가 바꾼다.
const MILK=Color("ffffff")
const ICE=Color("f4f8ff")
const PAPER=Color("fdfdff")
const GOLD=Color("ffe36a")
const WHEAT=Color("d9c06a")
const SKY=Color("8fe0ff")
const MINT=Color("6cf0cd")
const ROSE=Color("ff9db5")
const FIRE=Color("ffb37c")
const LILAC=Color("cdb6ff")
const QUIET=Color("b9c7e8")
const SHADE=Color("101a3c")
const INK=Color("1b2a56")
const AZURE=Color("24407f")
const AQUA=Color("27c3de")
const LEMON=Color("ffe04a")
const CORAL=Color("ff5f83")
const GRADE={"C":Color("8798bb"),"R":Color("4ea3ff"),"SR":Color("ad75ff"),"UR":Color("ffb629")}
const FONTS={"body":"PretendardVariable","title":"PretendardVariable","roman":"PretendardVariable","round":"PretendardVariable","slant":"PretendardVariable","num":"PretendardVariable","comic":"Jua-Regular"}
# 흰 단색 아이콘. 글자와 같은 색으로 물든다.
const MONO=["plus","minus","close","check","next","prev","arrow","back","up","upgrade","play","skip","fast","pause","more","lock","info","help","time","history","list","edit","eye","target","filter","sort","swap","reload","reset","save","open","down","copy","link","image","leave","full","shrink","sound","mute","star","spark","ray","love","auto","settings","people","gift","bookmark"]
const DUO=["home","collection","adventure","summon","garden","library","daily","sprout","idle","map","letter","ticket","relic","award","crown","sword","boss","badge","crest","flower","moon","sun","quill","aura","vault","bell","event","shield","stage","wave","dispatch","water"]
static var day=true
static var _fonts={}
static var _icons={}
static var _duo={}
static var _books={}
static var _crops={}
static var region:Dictionary
static var _gradients={}
static var _dot:GradientTexture2D
static var _add:CanvasItemMaterial
static var _light:GradientTexture2D

static func _static_init():
	region=D.read_table("regions")
	_add=CanvasItemMaterial.new()
	_add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	_add.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_dot=radial([0.,.1,.25,.55,1.],[1.,.96,.43,.09,0.],128)
	_light=radial([0.,.12,.32,.62,1.],[1.,.95,.69,.29,0.],256)

static func radial(offsets,levels,n):
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array(offsets)
	var colors=[]
	for a in levels: colors.append(Color(1,1,1,a))
	grad.colors=PackedColorArray(colors)
	var t=GradientTexture2D.new()
	t.gradient=grad
	t.fill=GradientTexture2D.FILL_RADIAL
	t.fill_from=Vector2(.5,.5)
	t.fill_to=Vector2(1,.5)
	t.width=n
	t.height=n
	return t

static func gradient(colors:Array,horizontal=false,stops=[]):
	var key=hash([colors,horizontal,stops])
	if _gradients.has(key):return _gradients[key]
	var t=GradientTexture2D.new()
	var grad=Gradient.new()
	var at=[]
	for i in colors.size():at.append(float(i)/(colors.size()-1))
	grad.offsets=PackedFloat32Array(stops if not stops.is_empty() else at)
	grad.colors=PackedColorArray(colors)
	t.gradient=grad
	t.width=256 if horizontal else 4
	t.height=4 if horizontal else 256
	t.fill_to=Vector2.RIGHT if horizontal else Vector2.DOWN
	if _gradients.size()>=160:_gradients.erase(_gradients.keys()[0])
	_gradients[key]=t
	return t

static func font(weight=600,family="body",tracking=0) -> Font:
	# 굵기를 25 단위로 모아 같은 글자를 여러 번 새기지 않는다.
	weight=roundi(weight/25.)*25
	var key=str(family,"/",weight,"/",tracking)
	if _fonts.has(key):return _fonts[key]
	var f=FontVariation.new()
	f.base_font=load("res://fonts/%s.ttf"%FONTS[family])
	var w=float(weight)
	match family:
		"title":w=maxf(w,780.)
		"round":w=maxf(w,760.)
		"roman":w=maxf(w,760.)
		"slant","num":w=maxf(w,820.)
	f.variation_opentype={0x77676874:clampf(w-24.,225.,900.)}
	# 숫자와 짧은 영문 꼬리표는 폭을 줄이고 기울여 버튼과 같은 방향으로 세운다.
	if family=="slant":f.variation_transform=Transform2D(Vector2(.965,0),Vector2(.17,1),Vector2.ZERO)
	elif family=="num":f.variation_transform=Transform2D(Vector2(.90,0),Vector2(.17,1),Vector2.ZERO)
	if tracking!=0:f.spacing_glyph=tracking
	# 본문 글꼴의 띄어쓰기는 12px에서 3px이 안 되어 낱말이 붙어 보인다.
	if family in ["body","title"]:f.spacing_space=1
	f.fallbacks=[preload("res://fonts/GardenStudy.ttf"),preload("res://fonts/GowunBatang-Bold.ttf")]
	_fonts[key]=f
	return f

static func measure(t,px=16,weight=600,family="body",tracking=0):
	return font(weight,family,tracking).get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 꽃잎 한 장. 끝이 살짝 갈라진 모양이고 반쪽이 한 톤 밝다.
## open은 뒤집힌 정도(0이면 옆면만 보인다), lay는 바닥에 누운 정도(1이면 정면)이다. 그린 뒤 변환을 되돌리지 않는다.
static var _petal=PackedVector2Array()
static var _petal_half=PackedVector2Array()
static func petal(c,at,n,turn,open_,tint,lay=1.):
	if _petal.is_empty():
		var right=PackedVector2Array()
		for i in 9:right.append(Vector2(0,1).bezier_interpolate(Vector2(.80,.48),Vector2(.94,-.66),Vector2(.25,-1.),i/8.))
		_petal=right.duplicate()
		_petal.append(Vector2(0,-.72))
		_petal_half=_petal.duplicate()
		for i in range(8,0,-1):_petal.append(right[i]*Vector2(-1,1))
	var x=Vector2.from_angle(turn)*n*maxf(.14,absf(open_))
	var y=Vector2.from_angle(turn+PI*.5)*n
	c.draw_set_transform_matrix(Transform2D(x*Vector2(1.,lay),y*Vector2(1.,lay),at))
	c.draw_colored_polygon(_petal,tint)
	c.draw_colored_polygon(_petal_half,Color(tint.lerp(Color.WHITE,.42),tint.a))

static func icon(key:String) -> Texture2D:
	if not _icons.has(key):
		_icons[key]=load("res://art/ui/%s.svg"%key)
	return _icons[key]

static func duo(ink:Color,accent:Color,gap:Color) -> ShaderMaterial:
	var key=hash([ink,accent,gap])
	if not _duo.has(key):
		var m=ShaderMaterial.new()
		m.shader=preload("res://ui/duo.gdshader")
		m.set_shader_parameter("ink",ink)
		m.set_shader_parameter("accent",accent)
		m.set_shader_parameter("gap",gap)
		_duo[key]=m
	return _duo[key]

static func texture(key:String) -> Texture2D:
	if not D.textures.has(key):
		push_error("Undefined texture key "+key)
		return icon("spark")
	return load(D.textures[key].file)

static func cut(tex:Texture2D,box:Rect2) -> AtlasTexture:
	var sub=AtlasTexture.new()
	sub.atlas=tex
	sub.region=box
	sub.filter_clip=true
	return sub

static func box(a) -> Rect2:
	return Rect2(a[0],a[1],a[2],a[3])

static func thumb(id:String,book="faces") -> AtlasTexture:
	var key=str(book,"/",id)
	if not _crops.has(key):
		var info=region.sheets[book] if region.sheets.has(book) else D.busts[book]
		if not _books.has(book):_books[book]=load(info.file)
		_crops[key]=cut(_books[book],box(info.frames[id]))
	return _crops[key]

static func trim_books(keep=[]):
	# Controls own their AtlasTexture instances. Release only our cross-page
	# cache so changing tabs never invalidates a view still fading away.
	if _books.is_empty():return
	for name in _books.keys():
		if name in keep:continue
		_books.erase(name)
		for k in _crops.keys():
			if k.begins_with(name+"/"):_crops.erase(k)

# 장소마다 낮 그림 한 장을 쓴다. 밤 테마는 쓰는 쪽에서 색만 가라앉힌다.
const PLACES={0:"place-garden",3:"place-grove",4:"place-tide",5:"place-court",6:"place-spire",7:"place-keep",8:"place-sanctum"}
static func scenery_key(site) -> String:
	return PLACES.get(int(site.get("world",0)),"place-garden")

static func scenery_path(site,_day=true) -> String:
	return D.textures[scenery_key(site)].file

static func scenery(site,day) -> Texture2D:
	return load(scenery_path(site,day))

static func frame(key:String,index:int=0,inset:float=1.) -> Texture2D:
	var splits=region.get("single",{}).get(key,{})
	if splits and splits.has(str(index)):
		var part=load(splits[str(index)])
		return cut(part,Rect2(Vector2.ZERO,part.get_size()).grow(-inset))
	var t=texture(key)
	var grid=D.textures[key].grid
	if grid[0]==1 and grid[1]==1:return t
	var cell=t.get_size()/Vector2(grid[0],grid[1])
	return cut(t,Rect2(cell*Vector2(index%int(grid[0]),index/int(grid[0])),cell).grow(-inset))

static func figure(id) -> Texture2D:
	var rect=box(region.figures[id])
	return cut(texture("unit-"+id),rect)

static func boss(id) -> Texture2D:
	return thumb(id,"royal")

static func cover(tex,area:Vector2,focus=Vector2(.5,.5)):
	var ts=tex.get_size()
	var wh=area/maxf(area.x/ts.x,area.y/ts.y)
	return cut(tex,Rect2((ts-wh)*focus,wh))

## 상반신 그림에서 상자에 맞는 부분을 고른다. heads는 상자 높이에 머리를 몇 개 담을지,
## at은 두 눈이 놓일 자리(0~1)다. 그림이 모자라면 있는 만큼만 쓰고 자리를 옮긴다.
static func bust_path(id:String) -> String:return "res://art/bust/%s.webp"%id
static func bust(id:String,area:Vector2,heads=2.4,at=Vector2(.5,.4)) -> AtlasTexture:
	var info=D.busts[id]
	var tex=load(bust_path(id))
	var ts=Vector2(tex.get_size())
	var span=Vector2(area.x/area.y,1.)*minf(ts.y,info.head*ts.y*heads)
	if span.x>ts.x:span*=ts.x/span.x
	var from=(Vector2(info.eye[0],info.eye[1])*ts-span*at).clamp(Vector2.ZERO,ts-span)
	return cut(tex,Rect2(from,span))

## 나란히 세우는 좁은 카드용. 얼굴 크기와 눈높이를 먼저 맞추고, 그림이 아래에서 모자라면 그 자리를 비워 둔다.
## [그림, 그림이 끝나는 높이(0~1)]을 돌려주므로 쓰는 쪽이 끝나기 전에 바탕색으로 덮어야 한다.
static func bust_row(id:String,area:Vector2,heads=2.5,level=.40) -> Array:
	var info=D.busts[id]
	var tex=load(bust_path(id))
	var ts=Vector2(tex.get_size())
	var above=info.eye[1]/info.head
	var below=(1.-info.eye[1])/info.head
	var pick=[INF,heads,level,1.]
	for i in 11:
		var t=i*.1
		var n=heads*lerpf(1.,.84,t)
		var eye=minf(level+.06*t,above/n)
		var end=eye+below/n
		var cost=t*.05+absf(eye-level-.02)+maxf(0.,.76-end)*3.
		if cost<pick[0]:pick=[cost,n,eye,end]
	var span=Vector2(area.x/area.y,1.)*info.head*ts.y*pick[1]
	var x=clampf(info.eye[0]*ts.x-span.x*.5,0.,ts.x-span.x)
	return [cut(tex,Rect2(x,info.eye[1]*ts.y-span.y*pick[2],span.x,span.y)),minf(1.,pick[3])]

## 온실 배경 이름. 가로 창에는 가로로 그린 그림을 쓴다.
static func greenhouse(wide:bool,bright:bool,dawn:bool) -> String:
	if wide:return "greenhouse-wide"+("-dawn" if dawn else "" if bright else "-night")
	return "greenhouse-dawn" if dawn else "bright-greenhouse" if bright else "greenhouse"

static func fit(area:Rect2,tex,anchor=Vector2(.5,.5)) -> Rect2:
	var sz=tex.get_size() if tex is Texture2D else Vector2(tex)
	var dst=sz*minf(area.size.x/sz.x,area.size.y/sz.y)
	return Rect2(area.position+(area.size-dst)*anchor,dst)

static func tint(c:Color,alpha=1.,gain=1.):
	return Color(c.r*gain,c.g*gain,c.b*gain,alpha)

static func center(pos,wh) -> Rect2:
	var dim=Vector2.ONE*wh if wh is float or wh is int else wh
	return Rect2(pos-dim*.5,dim)

## 등급 바탕색. 카드와 초상화가 같은 색을 쓴다.
const TINT_DAY={"C":["f3f6fb","d9e2ee"],"R":["eef7ff","bfe0ff"],"SR":["f8f1ff","dcc6ff"],"UR":["fff8df","ffd2a8"]}
const TINT_NIGHT={"C":["45557f","2f3c66"],"R":["2f6fb8","23477f"],"SR":["6d4fc0","432f86"],"UR":["f0a45c","9c4a80"]}
static func tints(grade,owned=true) -> Array:
	if not owned:return [Color("f1f5fa"),Color("e1e8f1")] if day else [Color("253060"),Color("1c2650")]
	var a=(TINT_DAY if day else TINT_NIGHT)[grade]
	return [Color(a[0]),Color(a[1])]

static var _slabs={}
## 모서리가 부드러운 판을 캔버스에 바로 그린다. slope는 버튼과 같은 기울기다.
static func slab(canvas,rect,fill,corner=3.,slope=0.,trim=Color.TRANSPARENT,edge=0,round=Vector4.ONE):
	var key=hash([fill,corner,slope,trim,edge,round])
	if not _slabs.has(key):
		var s=StyleBoxFlat.new()
		s.bg_color=fill
		s.corner_radius_top_left=roundi(corner*round.x)
		s.corner_radius_top_right=roundi(corner*round.y)
		s.corner_radius_bottom_right=roundi(corner*round.z)
		s.corner_radius_bottom_left=roundi(corner*round.w)
		s.corner_detail=5
		s.skew=Vector2(slope,0)
		s.anti_aliasing_size=.8
		if edge>0:
			s.set_border_width_all(edge)
			s.border_color=trim
		# 오래된 것부터 조금씩 버린다. 한 번에 비우면 화면 전체를 다시 만드느라 끊긴다.
		if _slabs.size()>420:
			for old in _slabs.keys().slice(0,60):_slabs.erase(old)
		_slabs[key]=s
	canvas.draw_style_box(_slabs[key],rect)

static func grade_mark(canvas,grade,pos,n):
	var fill={"C":Color("51648d"),"R":Color("1f66cd"),"SR":Color("7a41dc"),"UR":Color("ffb653")}[grade]
	slab(canvas,Rect2(pos,Vector2(n,n*.56)),fill,n*.08,.2)
	draw_label(canvas,grade,pos+Vector2(n*.5-.5,n*.28),maxi(14,roundi(n*.40)),INK if grade=="UR" else Color.WHITE,900,"slant")

# 보스 표시용 왕관. 한 색이라 어느 바탕에서도 보인다.
static func tiara(canvas,p,n,c):
	var pts=PackedVector2Array()
	for v in [Vector2(-.44,.36),Vector2(-.50,-.22),Vector2(-.22,.02),Vector2(0,-.40),Vector2(.22,.02),Vector2(.50,-.22),Vector2(.44,.36)]:pts.append(p+v*n)
	canvas.draw_colored_polygon(pts,c)

static func ico(canvas,k,pos,n,cl=Color.WHITE):
	canvas.draw_texture_rect(icon(k),center(pos,n),false,cl)

# 글자 대비 점검(tools/legibility.gd)이 켜면 그리는 대신 자리만 적는다.
static var census=null
static var flip=false # 글자 대비를 잴 때만: 획을 찾으려고 글자색을 반대로 칠한다
## 줄여 쓰더라도 이보다 작아지지 않는 글자 크기. 1280×800 창에서 획 높이가 9픽셀을 넘는 값이다.
## 한글은 글자 칸을 꽉 채우지만 숫자와 로마자는 글자 크기의 3/4 높이라 더 커야 한다.
static func least(text):
	for i in text.length():
		if text.unicode_at(i)>=0xac00:return 12
	return 13
## 글자 한 줄에서 획의 한가운데가 기준선보다 얼마나 위에 있는지(글자 크기의 배수).
## 함께 묶은 보조 글꼴의 높이까지 넣은 get_ascent로 재면 글자가 칸의 가운데보다 0.1배쯤 낮게 놓인다.
static var _middle={}
static func middle(ff):
	if not _middle.has(ff):
		var own=ff.base_font
		_middle[ff]=(own.get_ascent(1000)-own.get_height(1000)*.5)/1000.
	return _middle[ff]

static func draw_label(canvas,t,p,n=16,c=ICE,w=700,f="body",align=1,outline=0,width=-1,edge=Color("081328")):
	var ff=font(w,f)
	var sz=ff.get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,n)
	var grid=width if width>0 else ceilf(sz.x)+2.
	var start=(p+Vector2(-align*grid*.5,middle(ff)*n)).round()
	if census!=null:
		census.append([canvas,Rect2(start-Vector2(1,ff.get_ascent(n)+1),Vector2(grid+2.,ff.get_height(n)+2.)),str(t),n,c.a,start.y])
	if outline>0:
		canvas.draw_string_outline(ff,start,str(t),align,grid,n,outline,edge)
	if census!=null:return
	if flip:c=Color(Color.BLACK if c.get_luminance()>.4 else Color.WHITE,c.a)
	canvas.draw_string(ff,start,str(t),align,grid,n,c)

## Korean line breaks. Minimise ragged edges and one-word final lines while
## keeping punctuation and attached particles with their word. The text itself
## remains the authored dialogue. Very long unspaced words wrap in TextServer.
static var _markup:RegEx
static func _bare(text,rich):
	if not rich:return text
	if not _markup:_markup=RegEx.create_from_string("\\[/?[a-z]+[^\\]]*\\]")
	return _markup.sub(text,"",true)

static func compose(value,width,px=17,weight=600,family="body",rich=false):
	var face=font(weight,family)
	var rows=PackedStringArray()
	var blank=face.get_string_size(" ",0,-1,px).x
	var bound=width-maxf(1.,px*.65)
	for sentence in str(value).split("\n",true):
		var words=sentence.split(" ",true)
		var n=words.size()
		if n<2 or face.get_string_size(_bare(sentence,rich),0,-1,px).x<=width-1.:
			rows.append(sentence)
			continue
		var sizes=PackedFloat32Array()
		for token in words:sizes.append(face.get_string_size(_bare(token,rich),0,-1,px).x)
		var loss=[]
		var next=[]
		loss.resize(n+1)
		next.resize(n+1)
		loss[n]=0.
		for i in range(n-1,-1,-1):
			loss[i]=INF
			next[i]=i+1
			var extent=.0
			for j in range(i,n):
				extent+=sizes[j]+(blank if j>i else 0.)
				if extent>bound and j>i:break
				var ragged=maxf(0.,1.-extent/bound)
				var penalty=ragged*ragged*(.46 if j==n-1 else 1.)+.13
				if j==n-1 and i>0 and extent<bound*.25:penalty+=.31
				if j<n-1 and words[j].ends_with("."):penalty-=.046
				if penalty+loss[j+1]<loss[i]:
					loss[i]=penalty+loss[j+1]
					next[i]=j+1
		var k=0
		while k<n:
			rows.append(" ".join(words.slice(k,next[k])))
			k=next[k]
	return "\n".join(rows)


# The same focus anchors are used by the lobby and the authoring lens.
static func mounted(view:Vector2,print_size:Vector2,wide:bool,top:float,anchor):
	var w=view.x
	var h=view.y
	var tall=h
	var y=0.
	if wide or w/h>=.73:
		tall=h*(.97 if wide else .94)
		y=minf(h-tall+h*.047,maxf(0.,(top+49.)-anchor[1]*tall))
	else:
		tall=clampf(w*1.52,.84*h,h)
		y=clampf(maxf(top+139.,h*.251)-tall*anchor[1],0.,h-tall+h*.06)
	var span=tall*(print_size.x/print_size.y)
	var x=(w-span)*.5
	if span>w:x=clampf(w*.49-span*anchor[0],w-span,0.)
	return Vector4(x,y,span,tall)

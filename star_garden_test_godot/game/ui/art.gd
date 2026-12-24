extends RefCounted
## Asset keys always refer to content/textures.json. Atlas resources keep their
## gutters. Only the currently visible full size illustrations stay in memory.
const D=preload("res://core/almanac.gd")

const MILK=Color("fff7e3")
const ICE=Color("eaf6ff")
const PAPER=Color("fffffa")
const GOLD=Color("ffdc91")
const WHEAT=Color("d6b578")
const SKY=Color("91daff")
const MINT=Color("73f2d4")
const ROSE=Color("ff97b0")
const FIRE=Color("ffb07d")
const LILAC=Color("c7b4ff")
const QUIET=Color("acc0d5")
const SHADE=Color("071529")
const INK=Color("3a260f")
const AZURE=Color("14355c")
const GRADE={"C":Color("b8f1db"),"R":SKY,"SR":Color("efbdff"),"UR":GOLD}
const FONTS={"body":"PretendardVariable","title":"GowunBatang-Bold","roman":"Cinzel","round":"Jua-Regular"}
static var _fonts={}
static var _icons={}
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
	# Reuse adjacent body weights for the same font size. Creating dozens
	# of nearly identical variations delayed first-time Hangul shaping.
	if family=="body":weight=roundi(weight/25.)*25
	var key=str(family,"/",weight,"/",tracking)
	if _fonts.has(key):return _fonts[key]
	var f=FontVariation.new()
	f.base_font=load("res://fonts/%s.ttf"%FONTS[family])
	if family in ["body","roman"]:
		# OpenType wght axis. Use the numeric tag so both HarfBuzz and
		# the fallback text server resolve the same named-instance weight.
		# In a linear HDR viewport bright text composites more heavily on dark
		# enamel. Reserve the heaviest weights for hand lettering and callouts.
		var optical=weight-78 if family=="body" else weight-38
		f.variation_opentype={0x77676874:float(maxi(optical,225))}
	if tracking!=0:f.spacing_glyph=tracking
	if family=="body":
		f.fallbacks=[preload("res://fonts/GardenStudy.ttf"),preload("res://fonts/GowunBatang-Bold.ttf")]
	else:
		f.fallbacks=[font(weight)]
	_fonts[key]=f
	return f

static func measure(t,px=16,weight=600,family="body",tracking=0):
	return font(weight,family,tracking).get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

static func icon(key:String) -> Texture2D:
	if not _icons.has(key):
		_icons[key]=load("res://art/ui/%s.svg"%key)
	return _icons[key]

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
		var info=region.sheets[book]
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

static func scenery_path(site,day) -> String:
	if site.has("background"):
		return region.single["realms-expansion"][str(site.background)]
	return D.textures["bright-garden" if day else "garden"].file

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

static func fit(area:Rect2,tex,anchor=Vector2(.5,.5)) -> Rect2:
	var sz=tex.get_size() if tex is Texture2D else Vector2(tex)
	var dst=sz*minf(area.size.x/sz.x,area.size.y/sz.y)
	return Rect2(area.position+(area.size-dst)*anchor,dst)

static func tint(c:Color,alpha=1.,gain=1.):
	return Color(c.r*gain,c.g*gain,c.b*gain,alpha)

static func center(pos,wh) -> Rect2:
	var dim=Vector2.ONE*wh if wh is float or wh is int else wh
	return Rect2(pos-dim*.5,dim)

static func ico(canvas,k,pos,n,cl=Color.WHITE):
	canvas.draw_texture_rect(icon(k),center(pos,n),false,cl)

static func draw_label(canvas,t,p,n=16,c=ICE,w=700,f="body",align=1,outline=0,width=-1):
	var ff=font(w,f)
	var sz=ff.get_string_size(str(t),HORIZONTAL_ALIGNMENT_LEFT,-1,n)
	var grid=width if width>0 else ceilf(sz.x)+2.
	var start=(p+Vector2(-align*grid*.5,ff.get_ascent(n)-ff.get_height(n)*.5)).round()
	if outline>0:
		canvas.draw_string_outline(ff,start,str(t),align,grid,n,outline,Color("081328"))
	canvas.draw_string(ff,start,str(t),align,grid,n,c)

## Korean line breaks. Minimise ragged edges and one-word final lines while
## keeping punctuation and attached particles with their word. The text itself
## remains the authored dialogue. Very long unspaced words wrap in TextServer.
static func compose(value,width,px=17,weight=600,family="body"):
	var face=font(weight,family)
	var rows=PackedStringArray()
	var blank=face.get_string_size(" ",0,-1,px).x
	var bound=width-maxf(1.,px*.65)
	for sentence in str(value).split("\n",true):
		var words=sentence.split(" ",true)
		var n=words.size()
		if n<2 or face.get_string_size(sentence,0,-1,px).x<=width-1.:
			rows.append(sentence)
			continue
		var sizes=PackedFloat32Array()
		for token in words:sizes.append(face.get_string_size(token,0,-1,px).x)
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

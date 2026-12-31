extends RefCounted
## 바탕의 밝기와 글자색을 함께 정한다.
##
## 판마다 밝은 면인지 어두운 면인지 표시해 두고, 글자는 자기가 놓인 면을 찾아
## 그 면에서 읽히는 색으로 바뀐다. 화면 코드는 '본문', '보조', '강조' 같은 역할색만
## 넘긴다. 역할표에 없는 색은 대비를 재서 모자랄 때만 같은 색상 안에서 조정한다.
const PAPER=&"garden_paper"
const INK=Color("1b2a56")
const INK2=Color("3f4f78")
const INK3=Color("4c5e86")
const AQUA=Color("27c3de")
const LEMON=Color("ffe04a")
const CORAL=Color("ff5f83")
const WHITE=Color("ffffff")
const PIGMENT=INK
const SLATE=INK2
const BRONZE=Color("b35c00")
const BLUE=Color("0e55a6")
const GREEN=Color("056c56")
const ROSE=Color("c51f49")

# 역할색(어두운 면에서의 값) → 밝은 면에서의 값
const LIGHT={
	"ffffff":INK,"f4f8ff":INK,"fdfdff":INK,
	"b9c7e8":INK2,
	"ffe36a":Color("0e55a6"),
	"d9c06a":Color("8b6a1c"),
	"8fe0ff":Color("0a5b96"),
	"6cf0cd":Color("056c56"),
	"ff9db5":Color("c51f49"),
	"ffb37c":Color("c04a0a"),
	"cdb6ff":Color("7340cf"),
	"8798bb":Color("4c5e86"),"4ea3ff":Color("1560bd"),"ad75ff":Color("7236d2"),"ffb629":Color("9c4f00"),
}
# 어두운 면에서 따로 밝히는 역할색. 남보라 단추 위의 보조 글자까지 4.5를 넘긴다.
const DARK={"b9c7e8":Color("d3ddf6"),"ff9db5":Color("ffbdcc"),"8798bb":Color("b3c1e0"),"ad75ff":Color("cfaeff"),"4ea3ff":Color("8cc4ff"),"ffb629":Color("ffc657")}
static var _cache={}

# 흰 바탕의 게이지에 쓰는 진한 색.
const METER={"ffe36a":Color("ffc21f"),"6cf0cd":Color("22c9a0"),"8fe0ff":Color("2fa8ec"),"ff9db5":Color("ff5f83"),"cdb6ff":Color("9b6cf5"),"ffb37c":Color("ff8a3d")}

static func on(where) -> bool:
	var n=where
	while n is Control:
		if n.has_meta(PAPER):return n.get_meta(PAPER)
		n=n.get_parent()
	return false

static func mark(n,state=true):
	n.set_meta(PAPER,state)
	return n

static func lum(c:Color) -> float:
	var k=c.srgb_to_linear()
	return .2126*k.r+.7152*k.g+.0722*k.b

static func contrast(a:Color,b:Color) -> float:
	var x=lum(a)+.05
	var y=lum(b)+.05
	return maxf(x,y)/minf(x,y)

## 밝은 면 위의 글자색.
static func text(col:Color) -> Color:
	var key=col.to_html(false)
	if LIGHT.has(key):return Color(LIGHT[key],col.a)
	if _cache.has(key):return Color(_cache[key],col.a)
	var c=col
	if contrast(c,WHITE)<5.6:
		if col.s<.14:c=INK if col.v>.88 else INK2
		else:
			for i in 24:
				c=Color.from_hsv(c.h,minf(1.,c.s*1.05+.02),c.v*.93)
				if contrast(c,WHITE)>=6.3:break
	_cache[key]=c
	return Color(c,col.a)

## 어두운 면 위의 글자색. 남색 글자를 실수로 얹어도 읽히게 끌어올린다.
static func light(col:Color) -> Color:
	var role=col.to_html(false)
	if DARK.has(role):return Color(DARK[role],col.a)
	var key="d"+role
	if _cache.has(key):return Color(_cache[key],col.a)
	var c=col
	var base=Color("2c4590")
	if contrast(c,base)<4.6:
		for i in 24:
			c=c.lerp(Color.WHITE,.14)
			if contrast(c,base)>=5.:break
	_cache[key]=c
	return Color(c,col.a)

static func ink(where,col:Color) -> Color:
	return text(col) if on(where) else light(col)

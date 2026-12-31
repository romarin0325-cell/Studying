extends RefCounted
## One validator for the editor inspector and in-game fallback.
# Idle degrees, impulse degrees, response rad/s, drag, trail, depth, rigid, spec.
const PROPERTIES={
	"curl":[2.9,7.,11.6,.38,1.09,8.,0.,0.],
	"sash":[3.1,10.,14.3,.41,1.28,14.,0.,.035],
	"lock":[4.6,12.,18.,.43,.72,9.,0.,0.],
	"wing":[3.2,9.5,15.,.49,.53,19.,0.,.075],
	"tail":[4.6,9.5,12.,.38,1.2,6.,0.,0.],
	"ear":[2.1,9.3,18.,.39,.67,15.,0.,0.],
	"veil":[1.48,4.5,12.,.55,.72,7.,0.,0.],
	"enamel":[.0,.0,1.,.5,.0,.0,2.,.42],
	"antenna":[1.5,5.4,14.,.34,.86,9.,0.,0.],
	"fire":[7.8,11.,26.,.48,1.3,8.,0.,.34],
	"halo":[3.7,8.,14.,.44,.0,18.,1.,.22],
	"bell":[3.,9.7,14.,.45,.76,8.,0.,0.],
	"drop":[1.3,3.65,16.,.38,.0,1.,1.,.28],
}

static func finite(n):
	return (n is float or n is int) and is_finite(float(n))

static func vector(data,n,whole=false):
	if not data is Array or data.size()!=n:return false
	for x in data:
		if not finite(x) or (whole and floor(x)!=x):return false
	return true

static func digest(value):
	if not value is String or value.length()!=64:return false
	for c in value:
		if c not in "0123456789abcdef":return false
	return true

static func valid_name(key):
	if not key is String or key.is_empty() or key.length()>127:return false
	for c in key:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789_-":return false
	return true

# Returns the first reason a pose must not be used. An outdated link to
# a new drawing is handled separately, since a plain portrait is valid.
static func inspect(entry) -> String:
	if not entry is Dictionary:return "움직임 정보 형식"
	for key in ["match","sha256","pattern"]:
		if not digest(entry.get(key)):return "확인값 누락  "+key
	if not vector(entry.get("frame"),2,true):return "기준점 오류"
	if not entry.get("parts") is Array or entry.parts.is_empty():return "부위가 없습니다"
	var used=[]
	var names={}
	for shape in entry.parts:
		if not shape is Dictionary or not valid_name(shape.get("name")):return "부위 이름 확인"
		var label=shape.name
		if names.has(label):return "중복 부위  "+label
		names[label]=true
		if not shape.get("motion") in PROPERTIES:return "움직임 종류  "+label
		if not finite(shape.get("gain")) or not finite(shape.get("phase",0)) or not finite(shape.get("bend",1)) or not shape.get("front",false) is bool:return "움직임 수치  "+label
		if not vector(shape.get("axis"),4):return "축 좌표  "+label
		if shape.axis[0]==shape.axis[2] and shape.axis[1]==shape.axis[3]:return "축 길이  "+label
		if shape.has("tuck") and (not vector(shape.tuck,4) or shape.tuck[2]<=0 or shape.tuck[3]<=0):return "고정점 범위  "+label
		if not vector(shape.get("origin"),2,true) or not vector(shape.get("region"),4,true):return "배치 좌표  "+label
		var r=shape.region
		var rect=Rect2i(r[0],r[1],r[2],r[3])
		if r[2]<=0 or r[3]<=0 or not Rect2i(512,0,512,512).encloses(rect):return "시트 범위  "+label
		var o=shape.origin
		if not Rect2i(0,0,512,512).intersects(Rect2i(o[0],o[1],r[2],r[3])):return "원화 범위  "+label
		for old in used:
			if old.intersects(rect):return "시트 영역 중복  "+label
		used.append(rect)
	return ""

static func aligned(entry,frame,side):
	return side==512 and frame.x==entry.frame[0] and frame.y==entry.frame[1]


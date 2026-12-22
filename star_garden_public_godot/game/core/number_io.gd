extends RefCounted
## Decimal round trips between an existing JSON save and GDScript doubles.
## Godot parses the structure. We recover low bits on long decimal literals
## because an auto-merge tie or an effect expiring exactly at t can depend on
## them. Retain integer semantics for counts, timestamps and 32-bit RNG states.

const SPLIT = 134217729.0
const NUMBER = '"(?:[^"\\\\]++|\\\\.)*+"(*SKIP)(*F)|-?[0-9]++(?:\\.[0-9]++)?(?:[Ee][+-]?[0-9]++)?'
static var _pattern=RegEx.create_from_string(NUMBER)

static func read(text: String):
	var json=JSON.new()
	if json.parse(text)!=OK: return null
	var c={"n":0,"tokens":_pattern.search_all(text)}
	var value=_visit(json.data,c)
	return value if c.n==c.tokens.size() else null

static func _visit(v,c):
	match typeof(v):
		TYPE_FLOAT:
			var at=c.n
			c.n+=1
			if at>=c.tokens.size(): return null
			var match_text=c.tokens[at]
			if match_text.get_end()-match_text.get_start()>=16:
				v=_long_number(match_text.get_string(),v)
			if is_finite(v) and absf(v)<=9007199254740991 and floor(v)==v: return int(v)
		TYPE_ARRAY:
			for j in v.size(): v[j]=_visit(v[j],c)
		TYPE_DICTIONARY:
			for key in v: v[key]=_visit(v[key],c)
	return v

# Dekker's product error for the round-off of a*b. All operations use
# scalar doubles, including when the renderer uses single precision.
static func _error(a: float,b: float,ab: float) -> float:
	var t=a*SPLIT
	var u=b*SPLIT
	var ahi=t-(t-a)
	var bhi=u-(u-b)
	var alo=a-ahi
	var blo=b-bhi
	return ((ahi*bhi-ab+ahi*blo)+alo*bhi)+alo*blo

static func _long_number(token: String,approximate: float) -> float:
	if token.length()>48 or not is_finite(approximate): return approximate
	var neg=token.begins_with("-")
	if neg: token=token.substr(1)
	var at=token.findn("e")
	var places=0
	if at>=0:
		places=-token.substr(at+1).to_int()
		token=token.left(at)
	var dot=token.find(".")
	if dot>=0:
		places+=token.length()-dot-1
		token=token.erase(dot,1)
	token=token.lstrip("0")
	if token.length()>18 or places<0 or places>44: return approximate
	var digits=token.to_int()
	var a=float(digits)
	var p=pow(10.0,mini(places,22))
	var q=pow(10.0,maxi(places-22,0))
	var b=p*q
	var r=a/b
	var residual=(a-r*b)+float(digits-int(a))-_error(r,b,r*b)
	if places>22: residual-=r*_error(p,q,b)
	var result=r+residual/b
	return -result if neg else result

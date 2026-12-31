class_name Almanac
extends RefCounted
## Immutable game content shared by the simulation, UI and command processor.
## Save files only use stable string IDs. Never rely on dictionary order for a draw.

const Edition = preload("res://core/edition.gd")
const PUBLIC := Edition.PUBLIC
const TESTER := Edition.TESTER
const HAS_STUDY := not PUBLIC
const TEAM := 5
const HOUR := 3600000
const DAY := HOUR * 24
const UINT := 0xffffffff
const SAFE_INT := 9007199254740991

static var H: Dictionary = {} # companions by ID, in presentation order
static var R: Dictionary = {} # relics
static var Q: Dictionary = {} # requests
static var O: Dictionary = {} # oath definitions
static var C: Dictionary # journey, stages and tuning
static var T: Dictionary # tuning
static var F: Dictionary # combat
static var G: Dictionary # garden
static var E: Dictionary # events
static var lines: Dictionary
static var stories: Dictionary
static var glossary: Dictionary
static var portraits: Dictionary
static var busts: Dictionary # 상반신 그림의 얼굴 자리 (tools/art/make_bust.py)
static var textures: Dictionary
static var hidden: Array = []
static var roster: Dictionary = {}
static var chapters: Array = []
static var blessing: Dictionary = {}
static var request_heroes: Array = []
static var trail_rules: Dictionary = {} # 장마다 하나씩 있는 규칙
static var fit: Dictionary # 자동 편성의 근거표. tools/affinity.gd로 잰 전투 기록에서 뽑는다

static func _static_init():
	C = read_table("journey")
	G = read_table("garden")
	T = C.TUNING
	E = read_table("events")
	F = read_table("combat")
	glossary = read_table("glossary")
	stories = read_table("memories")
	lines = read_table("dialogue")
	textures = read_table("textures")
	portraits = read_table("portrait_crops")
	busts = read_table("busts")
	fit = read_table("fit")
	for grade in C.RARITIES:
		roster[grade] = []
	for h in read_table("companions"):
		H[h.id] = h
		if h.hidden:
			hidden.append(h.id)
		else:
			roster[h.rarity].append(h.id)
	for a in read_table("relics"):
		R[a.id] = a
	for q in read_table("requests"):
		Q[q.id] = q
		if not request_heroes.has(q.hero):
			request_heroes.append(q.hero)
	for o in E.OATHS:
		O[o.id] = o
	for b in C.BLESSINGS:
		blessing[b.id] = b
	chapters=C.STAGES
	trail_rules=C.get("RULES",{})
	assert(chapters.size()==C.MAIN_STAGES and chapters[-1].stage==C.MAIN_STAGES)

static func read_table(key: String):
	var path = "res://content/%s.json" % key
	var table = decode(FileAccess.get_file_as_string(path))
	assert(table != null, "Failed to load " + path)
	return table

const Numbers = preload("res://core/number_io.gd")

static func decode(text: String):
	return Numbers.read(text)

# JSON numbers are read as doubles. IDs, counters, timestamps and RNG states
# need exact integer semantics, especially after a web checkpoint is imported.
static func canonical(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if is_finite(v) and absf(v) <= SAFE_INT and floor(v) == v:
				return int(v)
		TYPE_ARRAY:
			for i in v.size():
				v[i] = canonical(v[i])
		TYPE_DICTIONARY:
			for k in v:
				v[k] = canonical(v[k])
	return v

static func encode(v: Variant) -> String:
	return JSON.stringify(v, "", false, true)

static func is_natural(n: Variant, high = SAFE_INT) -> bool:
	return (typeof(n) == TYPE_INT or (typeof(n) == TYPE_FLOAT and is_finite(n) and floor(n) == n)) and n >= 0 and n <= high

static func safe_dict(d: Variant) -> Dictionary:
	return d if d is Dictionary else {}

static func safe_list(a: Variant) -> Array:
	return a if a is Array else []

static func unique(a: Array) -> Array:
	var values = {}
	for k in a:
		values[k] = true
	return values.keys()

static func valid_ids(ids: Variant, records: Dictionary, limit: int, exact = false) -> bool:
	if not ids is Array or ids.size() > limit or (exact and ids.size() != limit):
		return false
	var seen := {}
	for key in ids:
		if not key is String or not records.has(key) or seen.has(key):
			return false
		seen[key] = true
	return true

static func plus(d: Dictionary, changes: Dictionary) -> Dictionary:
	return d.merged(changes, true)

static func is_number(n) -> bool:
	return n is int or (n is float and is_finite(n))

# Convert between real progress and the historical curve. The short campaign
# intentionally has long and short stretches, so no uniform ratio is used.
static func interpolate(points: Array,x: float,reverse=false) -> float:
	var a=1 if reverse else 0
	var b=1-a
	if x<=points[0][a]:return float(points[0][b])
	for i in range(1,points.size()):
		var r=points[i]
		if x>r[a]:continue
		var l=points[i-1]
		return l[b]+(r[b]-l[b])*(x-l[a])/(r[a]-l[a])
	return float(points[-1][b])

## 메인 별길은 장마다 규칙이 하나씩 있다. 드래프트, 토벌, 이벤트와 옛 회차에는 없다.
static func rule_of(chapter: int) -> String:
	var order: Array = C.get("CHAPTER_RULES",[])
	if not PUBLIC or order.is_empty(): return ""
	return order[clampi(chapter/int(C.CHAPTER_STAGES),0,order.size()-1)]

static func route_at(stage: int) -> float:
	return interpolate(C.ROUTE,stage) if PUBLIC else float(stage)

static func span_at(stage: int) -> float:
	return route_at(stage)-route_at(stage-1) if stage>0 else 0.0

static func stage_hp(position: float) -> float:
	var at=clampf(position,1.0,float(C.PREVIOUS_MAIN_STAGES))
	var lower=previous_hp(floori(at))
	return lower+(previous_hp(ceili(at))-lower)*(at-floor(at))

static func previous_hp(stage: int) -> float:
	if stage <= 9:
		return [.30,.36,.42,.49,.56,.63,.71,.80,.90][maxi(0,stage-1)]
	var level = stage - 9
	return 1.0 + (2.5*(level-1)/8.0 if level >= 18 else 5.3125*pow((level-1)/17.0,1.7))

static func compressed_stage(stage: float) -> float:
	return interpolate(C.ROUTE,stage,true) if PUBLIC else stage

static func unlock_stage(p: Dictionary) -> int:
	if not PUBLIC:return p.cleared
	return maxi(p.get("stageGate",0),maxi(p.cleared,roundi(compressed_stage(p.get("stageLegacyCleared",0)))))

static func level_of(stage: int) -> int:
	return maxi(0,floori(route_at(stage)+1e-9)-9)

static func chapter_for(state: Dictionary) -> Dictionary:
	if state.has("legacyMainStage"):
		var old = state.legacyMainStage
		return chapters[(old-1)%9 + (C.PART_STAGES if old>C.PREVIOUS_PART_STAGES else 0)]
	var ch = state.get("chapter",0)
	return chapters[ch if ch < chapters.size() else C.PART_STAGES + ch%9]

# Two independent streams use the original game's unsigned 32-bit xorshift.
# The UI never consumes either stream.
static func next_uint(x: int) -> int:
	x = (x ^ (x << 13)) & UINT
	x = x ^ (x >> 17)
	return (x ^ (x << 5)) & UINT

static func roll(state: Dictionary) -> float:
	state.rng = next_uint(int(state.rng))
	return state.rng / 4294967296.0

static func shuffle_copy(state: Dictionary, source: Array) -> Array:
	var a = source.duplicate()
	for i in range(a.size()-1,0,-1):
		var j = floori(roll(state)*(i+1))
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
	return a

static func rand_item(state: Dictionary, a: Array):
	return a[floori(roll(state)*a.size())] if not a.is_empty() else null

static func xp_millis() -> int:
	return floori(Time.get_unix_time_from_system()*1000.0)

static func _month_start(index:int) -> int:
	return Time.get_unix_time_from_datetime_dict({"year":index/12,"month":posmod(index,12)+1,"day":1,"hour":0,"minute":0,"second":0})*1000-9*HOUR

static func period(kind: String, now: int) -> Dictionary:
	if not PUBLIC:
		# A calendar month is not a fixed number of hours. Week zero is Monday 1970-01-05.
		if kind in ["guardian","rush"]:
			var d=Time.get_date_dict_from_unix_time((now+9*HOUR)/1000)
			var idx=d.year*12+d.month-1
			return {"kind":kind,"index":idx,"start":_month_start(idx),"end":_month_start(idx+1),"id":"%04d-%02d"%[d.year,d.month]}
		var week=floori((now+9*HOUR-4*DAY)/float(7*DAY))
		var monday=(4+week*7)*DAY-9*HOUR
		var code="W"+str(week) if kind=="event" else Time.get_date_string_from_unix_time((monday+9*HOUR)/1000)
		return {"kind":kind,"index":week,"start":monday,"end":monday+7*DAY,"id":code}
	var span: int = G.TEMPO[kind+"Hours"] * HOUR
	var index = floori((now+9*HOUR)/float(span))
	var start = index*span-9*HOUR
	var prefix = {"pickup":"P","guardian":"G","draft":"D","event":"W","rush":"R"}[kind]
	return {"kind":kind,"index":index,"id":prefix+str(index),"start":start,"end":start+span}

static func season(now: int) -> Dictionary:
	var w = period("event",now)
	var i = floori(w.index / 2.0)
	var ms = w.end-w.start
	var start = w.start-(posmod(w.index,2))*ms
	return {"index":i,"id":"S"+str(i),"start":start,"end":start+ms*2,"msLeft":start+ms*2-now}

static func active_event(now: int, flip=false) -> String:
	return "oath" if (period("event",now).index%2==0)!=flip else "twin"

static func event_open(mode,now,flip=false) -> bool:
	return (not PUBLIC and season(now).index<1483) or active_event(now,flip)==mode

## 받침이 있으면 closed("은·을·이·과"), 없으면 open("는·를·가·와")을 붙인다.
static func josa(word:String,closed:String,open:String) -> String:
	var last=word.unicode_at(word.length()-1)-0xac00 if word else -1
	return word+(closed if last>=0 and last<11172 and last%28 else open)

static func rotation(kind:String) -> String:
	if not PUBLIC:
		return {"guardian":"매월","rush":"매월","event":"매주","draft":"매주 월요일","pickup":"매주 월요일","season":"2주마다"}[kind]
	var hours=G.TEMPO.eventHours*2 if kind=="season" else G.TEMPO[kind+"Hours"]
	return str(hours)+"시간마다"

static func oath_conflict(ids) -> String:
	if not ids is Array:
		return "서약을 확인해 주세요."
	var seen := {}
	var excl := {}
	for key in ids:
		if not key is String or not O.has(key):
			return "알 수 없는 서약입니다."
		var o = O[key]
		if seen.has(key):
			return "같은 서약을 두 번 걸 수 없습니다."
		seen[key] = true
		if o.has("exclusive"):
			if excl.has(o.exclusive):
				return "%s과 %s은 함께 걸 수 없습니다." % [excl[o.exclusive],o.name]
			excl[o.exclusive] = o.name
	return ""

static func oath_deck_problem(ids: Array, deck: Array, rules: int = 5) -> String:
	if "lowstar" in ids and deck.any(func(id): return H[id].rarity not in ["C","R"]):
		return E.DECK_WARNINGS.lowstar
	if "crownless" in ids and deck.any(func(id): return H[id].rarity=="UR"):
		return E.DECK_WARNINGS.crownless
	if "nobeam" in ids and deck.any(func(id): return H[id].shape=="beam"):
		return E.DECK_WARNINGS.nobeam
	if "shapes" in ids and unique(deck.map(func(id): return "bounce" if rules<E.CHAIN_RULES and id in ["night_rabbit","gumiho","crystal_dancer"] else H[id].shape)).size()<4:
		return E.DECK_WARNINGS.shapes
	if "rabbits" in ids and ["silver_rabbit","snow_rabbit","night_rabbit"].any(func(id): return not deck.has(id)):
		return E.DECK_WARNINGS.rabbits
	return ""

static func oath_mods(ids: Array, rules: int = 5) -> Dictionary:
	var m = {}
	if "tough2" in ids: m.hp = 1.5
	elif "tough1" in ids: m.hp = 1.25
	if "haste" in ids: m.speed = 1.15
	if "tyrant" in ids:
		m.bossHp = 1.5
		m.bossHaste = 1.0/.7
	if "drought" in ids:
		m.noMergeStar = true
		m.regen = .5
	if "heavy" in ids: m.skillCost = 20
	if "purse" in ids: m.gold = .5
	if "untrained" in ids: m.trainCap = 0
	if "afterglow" in ids: m.carry = 30
	if "scatter" in ids: m.aura = .5
	if "once" in ids: m.oncePerWave = true
	if "ceiling" in ids: m.rankCap = 3
	if "hollow" in ids: m.closed = E.OATH_CLOSED if rules>=4 else [6,7,8,11,12,13,16,17,18]
	if "stiff" in ids: m.moveCooldown = 8
	if "glass" in ids: m.core = 10
	return m

static func oath_points(id: String, rules: int = 5) -> int:
	if rules == 1 and id == "tyrant": return 3
	if rules <= 2 and id == "nobeam": return 3
	if rules <= 2 and id == "rabbits": return 2
	return O[id].points

static func oath_score(tier: String, ids: Array, rules: int = 5) -> int:
	var n = 10 if rules == 1 and tier == "hard" else E.OATH_TIER_BASE[tier]
	for id in ids:
		n += oath_points(id, rules)
	return n

static func event_lineup(mode: String, season_index: int, met: int, side = null) -> Array:
	var n = clampi(met, 1, C.BOSS_ORDER.size())
	var base = season_index*3 if mode == "oath" else season_index*4+(2 if side=="right" else 0)
	var a = []
	for i in range(3 if mode=="oath" else 2):
		a.append(C.BOSS_ORDER[(base+i)%n])
	return a

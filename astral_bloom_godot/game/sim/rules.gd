extends RefCounted
## Flight rule primitives. All calculations in logical field units, double precision.
signal feedback(event)
const Content=preload("res://state/content.gd")
var catalog=Content.read()
var kit=0
var HEROES = catalog.HEROES
var DUNGEONS = catalog.DUNGEONS
var LIMITS = catalog.LIMITS
var DIFFICULTIES = catalog.DIFFICULTIES
var COLLECTIBLE_ARTIFACTS = catalog.COLLECTIBLE_ARTIFACTS

func loadoutStats(ids = [], mode_id = "normal", slots = 3):
	var result = {"ids":[], "radius":0, "speed":0, "attraction":0, "attack":1.0, "normalAttack":0, "bomb":1.0, "bombs":3, "maxBombs":5, "revives":1}
	for mode in DIFFICULTIES:
		if mode.id == mode_id:
			result.lives = mode.lives
			result.maxLife = mode.maxLife
	for id in ids:
		if result.ids.has(id) or result.ids.size() >= slots: continue
		for artifact in COLLECTIBLE_ARTIFACTS:
			if artifact.id != id: continue
			result.ids.append(id)
			for key in ["radius","speed","attraction","attack","normalAttack","bomb","bombs","revives"]:
				result[key] += artifact.get(key,0)
			result.maxBombs += artifact.get("bombs",0) + artifact.get("bombCapacity",0)
			result.lives += artifact.get("life",0)
			result.maxLife += artifact.get("life",0)
	result.maxBombs = max(0,result.maxBombs)
	result.lives = max(1,result.lives)
	result.maxLife = max(1,result.maxLife)
	return result

func _lookup(item,key):
	if item == null: return null
	if item is Array:
		return item[int(key)] if key != null and key >= 0 and key < item.size() else null
	return item.get(key)

func _num(value):
	return value if value != null else NAN

func _fallback(value,default_value):
	return default_value if value == null else value

func _either(value,default_value):
	if value is Array or value is Dictionary: return value
	return value if value else default_value

func _truthy(value):
	return value is Array or value is Dictionary or true if value else (value is Array or value is Dictionary)

func _invoke(fn,args):
	if not fn: return null
	if args.size() > fn.get_argument_count(): args.resize(fn.get_argument_count())
	return fn.callv(args)

func _each(list,fn):
	for i in list.size(): _invoke(fn,[list[i],i])

func _indexed(list,fn):
	var out=[]
	for i in list.size(): out.append(fn.call(list[i],i))
	return out

func _find(list,fn):
	for item in list:
		if fn.call(item): return item
	return null

func _sort(list,fn):
	# Stable insertion sort, preserving nearest-target tie order.
	for i in range(1,list.size()):
		var j=i
		var item = list[j]
		while j > 0 and fn.call(list[j-1],item)>0:
			list[j]=list[j-1]
			j-=1
		list[j]=item
	return list

func _reverse(list):
	list.reverse()
	return list

func _has(list,item):
	if list == null: return false
	if item is Dictionary:
		for e in list:
			if is_same(e,item): return true
		return false
	return list.has(item)

func _put(list,item):
	if not _has(list,item): list.append(item)

func _pair_get(pairs,key):
	for pair in pairs:
		if is_same(pair[0],key): return pair[1]
	return null

func _pair_set(pairs,key,value):
	for pair in pairs:
		if is_same(pair[0],key):
			pair[1]=value
			return
	pairs.append([key,value])

func _pairs(list):
	var entries = []
	for i in list.size(): entries.append([i,list[i]])
	return entries

# Scale before normalizing a movement vector. This also reproduces the
# browser's rounding near exact 30-unit steps in the balance lab.
static func motion_length(x:float,y:float)->float:
	var m=maxf(absf(x),absf(y))
	if m==0.:return 0.
	x/=m
	y/=m
	return sqrt(x*x+y*y)*m

func _len(x,y):
	return sqrt(x*x+y*y)

func _fmt(n):
	return str(int(n)) if n is float and n==floor(n) else str(n)

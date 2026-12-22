extends RefCounted
## Schema shared by catalog inspection, the draft writer and the field.
## The direction order is the same as the four source cells.
const ACTIONS=["flick","hop","float","throw","aim","cut","slam","beam","chime","wing"]
const NAMES=["튕기기","도약","부유","던지기","조준","베기","내려찍기","방출","두 박자","비상"]
const MIN_POWER=.35
const MAX_POWER=1.4
const X=46
const TOP=-86
const BOTTOM=1
const DEFAULT={"action":"flick","strength":1.0,"pins":[[13,-22],[-16,-45],[-19,-27],[19,-27]]}

static func number(n):
	return (n is int or n is float) and is_finite(n)

static func valid(row:Variant,main=true)->bool:
	if not row is Dictionary or not row.has_all(["action","strength","pins"]):return false
	if row.action not in ACTIONS or not number(row.strength) or not (MIN_POWER<=row.strength and row.strength<=MAX_POWER):return false
	if not row.pins is Array or row.pins.size()!=4:return false
	for p in row.pins:
		if not p is Array or p.size()!=2:return false
		if not number(p[0]) or not number(p[1]):return false
		if absf(p[0])>X or p[1]<TOP or p[1]>BOTTOM:return false
	if row.has("forms"):
		if not main or not row.forms is Dictionary:return false
		for k in row.forms:
			if not k is String or not valid(row.forms[k],false):return false
		return row.size()==4
	return row.size()==3

static func same_set(original,change)->bool:
	if not valid(change):return false
	var names=original.get("forms",{}).keys() if original is Dictionary else []
	var variants=change.get("forms",{})
	return variants.size()==names.size() and variants.has_all(names)

static func pack(row)->Array:
	var result=[ACTIONS.find(row.action),float(row.strength)]
	for p in row.pins:result.append(Vector2(p[0],p[1]))
	return result


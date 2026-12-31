extends RefCounted
## Normalized subject, artwork width and minimum vertical opening.
const STANDARD=[.5,.5,.693,.72]

static func valid(v):
	if not v is Array or v.size()!=4:return false
	for x in v:
		if not (x is int or x is float) or not is_finite(x):return false
	return v[0]>=0 and v[0]<=1 and v[1]>=0 and v[1]<=1 and v[2]>=.61 and v[2]<=1.2 and v[3]>=.69 and v[3]<=1


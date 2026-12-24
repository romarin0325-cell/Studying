extends RefCounted
## Only the battle render target is elastic. Menus, warning labels, damage
## type, input hit tests and simulation all stay in their own coordinate spaces.
## Measure elapsed frame intervals. Simulation delta is intentionally clamped.
const WINDOW=19
const MIN_SAMPLES=13
var mobile=OS.has_feature("mobile")
var last_us=0
var slow=0
var very_slow=0
var window=PackedInt32Array()
var head=0

func clear():
	last_us=0
	slow=0
	very_slow=0
	window.clear()
	head=0

func observe(now_us):
	var elapsed=now_us-last_us
	var first=last_us==0
	last_us=now_us
	if first or elapsed<=0 or elapsed>480000:return
	if window.size()==WINDOW:
		slow-=int(window[head]>=36500)
		very_slow-=int(window[head]>=62000)
		window[head]=elapsed
		head=(head+1)%WINDOW
	else:
		window.append(elapsed)
	slow+=int(elapsed>=36500)
	very_slow+=int(elapsed>=62000)

func level():
	if not mobile or window.size()<MIN_SAMPLES:return 0
	if very_slow*4>=window.size()*3:return 2
	if slow*4>=window.size()*3:return 1
	return 0

func scale_for(density,quality,load_level):
	if quality=="high":return clampf(density*1.31,1.16,2.20)
	var lite=quality=="low"
	var ratio=clampf(density,.70,1.10) if lite else clampf(density*1.08,.98,2.20)
	if load_level==2:
		ratio=minf(ratio,clampf(density,.58,1.04))
	elif load_level==1:
		ratio=minf(ratio,clampf(density*1.25,.78,1.36))
	return ratio


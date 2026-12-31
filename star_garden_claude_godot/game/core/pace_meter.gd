extends RefCounted
## Opt-in on-device benchmark. The interval clock matches the desktop test
## harness. No file writes, identifiers, uploads or simulation changes.
const SPAN=30000000
const MICROS=1000000.
var armed=false
var active=false
var report={}
var marks=PackedInt64Array()
var previous=0
var elapsed=0
var first_paint=0
var started=0
var host
var spec={}
var restarts=0

func arm():
	clear()
	armed=true

func clear():
	detach()
	armed=false
	marks.clear()
	spec={}
	report={}
	first_paint=0
	previous=0
	elapsed=0
	restarts=0

func start(app,since):
	if not armed or active:return
	armed=false
	active=true
	host=app
	started=since
	spec={"canvas":host.get_window().size,"limit":Engine.max_fps,"quality":host.store.value.settings.quality,
		"reduced":host.reduced,"simulation":host.speed,"mode":host.run.s.mode,"stage":host.run.s.chapter+1,
		"changed":false,"initial":Vector2i.ZERO,"last":Vector2i.ZERO}
	RenderingServer.frame_post_draw.connect(painted,CONNECT_ONE_SHOT)
	host.get_tree().process_frame.connect(sample)

func detach():
	if RenderingServer.frame_post_draw.is_connected(painted):
		RenderingServer.frame_post_draw.disconnect(painted)
	if is_instance_valid(host):
		var tree=host.get_tree()
		if tree and tree.process_frame.is_connected(sample):tree.process_frame.disconnect(sample)
	host=null
	active=false

func painted():
	if active:first_paint=Time.get_ticks_usec()-started

func gap():
	previous=0

func sample():
	if not active:return
	var t=Time.get_ticks_usec()
	if not host.run or host.base.page_id!="battle":
		finish()
		return
	var surface=host.get_window().size
	var target=host.base.field.size
	if spec.initial==Vector2i.ZERO:spec.initial=target
	if surface!=spec.canvas or host.speed!=spec.simulation or Engine.max_fps!=spec.limit:spec.changed=true
	spec.last=target
	if host.paused or host.suspended or host.blocked or host.stack or host.write_failed or host.guide_hold or host.entry_delay>0. or host.complete_wait>=0. or host.run.s.phase!="combat":
		gap()
		return
	tick(t)

func tick(t:int):
	if previous>0 and t>previous:
		var dt=t-previous
		marks.append(dt)
		elapsed+=dt
	elif marks:restarts+=1
	previous=t
	if elapsed>=SPAN:finish()

func finish():
	if not active:return
	detach()
	report=metrics(marks,elapsed)
	report.merge(spec,true)
	report.first_ms=first_paint*.001
	report.resumes=restarts
	marks.clear()

static func metrics(values,span):
	var n=values.size()
	var result={"seconds":span/MICROS,"frames":n,"fps":0.,"median":0.,"p95":0.,"high":0.,"bins":[],"over_50":0}
	if n==0 or span<=0:return result
	var sorted=values.duplicate()
	sorted.sort()
	result.fps=n*MICROS/span
	result.median=.0005*(sorted[(n-1)/2]+sorted[n/2])
	result.p95=sorted[ceili(n*.95)-1]*.001
	result.high=sorted[n-1]*.001
	var at=0
	var count=0
	var bound=1000000
	var last=0
	for dt in values:
		count+=1
		at+=dt
		if dt>50000:result.over_50+=1
		# No truncated intervals. A bin ends on the next frame boundary.
		if at>=bound or at==span:
			result.bins.append(count*MICROS/(at-last))
			count=0
			last=at
			bound=(at/1000000+1)*1000000
	return result


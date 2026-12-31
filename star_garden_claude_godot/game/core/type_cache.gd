extends RefCounted
## 글자는 처음 그리는 순간에 한 자씩 새겨진다. 새 화면을 여는 프레임에 수백 자가 몰리면 그 자리에서 끊긴다.
## 실제 화면을 돌며 모은 글자표(content/glyphs.json, tools/glyphs.py)를 로비에 머무는 동안 조금씩 미리 새긴다.
## 표에 없는 글자는 평소처럼 처음 그릴 때 새겨지므로 화면이 이 일을 기다리는 경우는 없다.
const A=preload("res://ui/art.gd")
# 먼저 열릴 화면부터. 출격 준비에 들어가면 전투 글자를 앞으로 당긴다.
const ORDER=["adventure","prepare","collection","summon","garden","library","sheets","battle","result","home"]
const FIGHT_FIRST=["battle","result","prepare"]
# 배율을 곱한 크기가 이보다 작으면 글자가 놓인 자리(1/4칸, 1/2칸)마다 따로 새긴다.
const QUARTER=16.
const HALF=20.
var groups={}
var queue=[]
var at=0
var wide=null
var scale=0.
var start_frame=0
# 글자표를 모을 때만 켠다(shots.gd의 noprime). 미리 새기면 어느 화면이 쓰는 글자인지 가릴 수 없다.
static var disabled=false

func suggest(app):
	if disabled or app.stream.pressure or not app.base:return
	var view=app.get_window()
	var now=view.get_oversampling()
	if wide!=app.wide or not is_equal_approx(scale,now):
		wide=app.wide
		scale=now
		_load()
	if groups.is_empty():return
	var order=[]
	if app.base.page_id=="battle":order=["result"]
	elif app.top().page_id in app.stream.STAGING or app.store.value.active:order.append_array(FIGHT_FIRST)
	for name in ORDER:
		if name not in order:order.append(name)
	queue=order.filter(func(name):return groups.has(name))
	at=0
	# 화면이 자리 잡은 뒤에 시작한다.
	start_frame=Engine.get_process_frames()+8

func _load():
	groups.clear()
	var table=JSON.parse_string(FileAccess.get_file_as_string("res://content/glyphs.json"))
	if not table is Dictionary:return
	for group in table.get("wide" if wide else "tall",[]):
		var jobs=[]
		for row in group[1]:
			var px=int(row[3])
			var size=px*scale
			var font=A.font(int(row[1]),row[0],int(row[2]))
			for i in 4:
				if not row[5][i]:continue
				# 표는 배율 1에서 모았다. 지금 배율에서 나눔 수가 달라지면 그만큼 고르거나 합친다.
				var steps=4 if px<=QUARTER else 2 if px<=HALF else 1
				var here=4 if size<=QUARTER else 2 if size<=HALF else 1
				var spots=[]
				if here<=steps:spots.append((i*here/steps)/float(here))
				else:
					for j in here/steps:spots.append((i*here/steps+j)/float(here))
				for spot in spots:jobs.append([font,px,int(row[4]),spot,row[5][i]])
		groups[group[0]]=jobs
	at=0

func idle(app):
	if queue.is_empty() or app.blocked or app.stream.pressure or app.suspended or Engine.get_process_frames()<start_frame:return
	var fighting=app.run!=null
	if fighting:
		# 싸우는 동안에는 멈췄거나 숨 돌리는 사이에만 결과 창의 글자를 새긴다.
		if app.low or app.dragging or app.hit_stop>0. or app.calm<=.45:return
	if not is_equal_approx(app.get_window().get_oversampling(),scale):return
	var until=Time.get_ticks_usec()+(900 if app.low or fighting or Engine.max_fps>60 else 1600)
	var rid=RenderingServer.canvas_item_create()
	while queue:
		var jobs=groups[queue[0]]
		if jobs.is_empty():
			groups.erase(queue.pop_front())
			at=0
			continue
		var job=jobs[-1]
		var text=job[4]
		var place=Vector2(job[3],0.)
		var font=job[0]
		var base=not is_equal_approx(scale,1.)
		while at<text.length():
			var code=text.unicode_at(at)
			at+=1
			# 배율이 1이 아니면 글줄을 짤 때 원래 크기로도 한 벌을 쓴다.
			if base and job[3]==0. and job[2]==0:font.get_char_size(code,job[1])
			if job[2]:font.draw_char_outline(rid,place,code,job[1],job[2],Color.WHITE,scale)
			else:font.draw_char(rid,place,code,job[1],Color.WHITE,scale)
			if Time.get_ticks_usec()>=until:break
		if at>=text.length():
			jobs.pop_back()
			at=0
		if Time.get_ticks_usec()>=until:break
	RenderingServer.free_rid(rid)

## 남은 글자 수. 시험과 측정에서만 쓴다.
func remaining():
	var n=0
	for name in groups:
		for job in groups[name]:n+=job[4].length()
	return n

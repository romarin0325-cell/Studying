extends "res://ui/cutin_view.gd"
## 전투 중 컷인의 시계. 띠가 나오는 동안은 전투가 멈추고, 이름표는 길 위쪽 빈 곳에 잠깐 남는다.
var begin=0.
var party={}
var idle=true
var pending=[]
var delay=4
var step=-1
var stage=0

func bind(controller):
	assemble(controller,controller.reduced)
	for id in host.s.deck:
		party[id]=A.texture("eyes-"+id)
		var hero=B.H[id]
		pending.append([id,hero.skill.name])
		if id=="rumi":pending.append([id,B.F.RUMI_DREAM.name])
		if id=="joker":pending.append([id,B.F.JOKER_NAMES.chaos])
	return self

## 이번 사용에서 전투를 멈추고 띠를 보여 줄 시간. 동료를 끌고 있을 때는 멈추지 않는다.
func pause_for(id,manual):
	if not host or not host.p.settings.cutin or host.pointer or host.end_state:return 0.
	return hold_time(id,manual,reduced,float(host.app.speed))

## 띠가 지나가는 동안. 이때는 전투도 멈춰 있다.
func holding():
	return not idle and lead>0. and host.field.clock-begin<lead

func start(item):
	if not idle and not item.manual and not auto and phase<.55:return
	begin=host.field.clock
	# 시작 띠가 남아 있으면 자리를 비켜 준다.
	if is_instance_valid(host.herald) and host.herald.current=="arrival":host.herald.stop()
	var frame=host.field.effects.atlas.specs[item.id].get("portrait",DEFAULT_FRAME)
	project(item.id,party[item.id],item.cue.get("name",B.H[item.id].skill.name),Color(B.H[item.id].color).lerp(item.color,.62),frame,not item.manual,reduced,item.seed,item.peak,item.get("lead",0.))
	idle=false
	sample()

# 남는 프레임에 글자를 미리 만들어 둔다. 필살기는 이 준비를 기다리지 않는다.
func _prime():
	var app=host.app
	if host.end_state or app.stream.pressure or app.paused:return
	if delay>0:
		delay-=1
		return
	if step!=app.steps:
		step=app.steps
		return
	var entry=pending.front()
	var hero=B.H[entry[0]]
	match stage:
		0:A.measure(entry[1],roundi(18.*px),860,"title")
		1:A.measure(hero.name,roundi(11.*px),760)
		2:
			king=hero.rarity=="UR" or hero.hidden
			thick=.36 if king else .25
			if host.p.settings.cutin and not reduced and (king or hero.rarity=="SR"):_caption(entry[0],entry[1])
	stage+=1
	if stage==3:
		pending.pop_front()
		stage=0

func _process(_dt):
	if not host or host.dormant:return
	if idle:
		if pending:_prime()
	else:sample()

func sample():
	var t=host.field.clock-begin
	if t>=life or host.end_state:
		visible=false
		idle=true
		return
	# 보스 경고가 떠 있으면 이름표는 그 아래로 내려간다.
	tag_y=6.*px
	if host.get("danger") and host.danger.visible:tag_y+=host.danger.size.y
	elif host.get("herald"):tag_y+=host.herald.alert_height()
	pose(t)

extends "res://ui/cutin_view.gd"
## The camera swap is timed to the encounter's presentation clock. It is
## interrupted for telegraphs, and a second auto cast never stacks over it.
var begin=0.
var end=0.
var party={}
var idle=true
var pending=[]
var delay=4
var step=-1
var type_pass=0

func bind(controller):
	assemble(controller,controller.reduced)
	var manual=not host.p.settings.auto
	for id in host.s.deck:
		party[id]=A.texture("eyes-"+id)
		if not host.p.settings.cutin:continue
		var hero=B.H[id]
		var king=hero.rarity=="UR" or hero.hidden
		var skill=hero.skill.name
		pending.append([id,skill,king and manual])
		if king and not host.app.low:pending.append([id,skill,not manual])
		if id=="rumi":pending.append([id,B.F.RUMI_DREAM.name,king and manual])
		if id=="joker":pending.append([id,B.F.JOKER_NAMES.chaos,king and manual])
	return self

func start(item):
	if not host.p.settings.cutin:return
	if host.s.telegraph and not item.manual:return
	if not idle and not item.manual and (phase<.48 or not auto):return
	# Select once. Never chase the units from side to side during the shot.
	var north=0.
	var south=0.
	for actor in host.field.actors.enemies.values():
		var cost=17. if actor.boss else 1.
		if actor.mid.y<211.:north+=cost
		if actor.mid.y>586.:south+=cost
	if item.main.y<180.:north+=6.
	elif item.main.y>599.:south+=6.
	# A manual ultimate needs the same clear view of the targets as an
	# automatic cast. Account for strikes whose victims have just been
	# removed from the simulation but are waiting for the blow onscreen.
	for target in item.targets:
		if target.ally:continue
		if target.to.y<213.:north+=.6
		if target.to.y>586.:south+=.6
	for f in host.field.effects.floats:
		if host.field.clock-f.birth>f.life*.47:continue
		if f.point.y<231.:north+=.5
		if f.point.y>568.:south+=.5
	from_foot=north>south
	begin=host.field.clock
	var frame=host.field.effects.atlas.specs[item.id].get("portrait",DEFAULT_FRAME)
	project(item.id,party[item.id],item.cue.get("name",B.H[item.id].skill.name),item.color,frame,not item.manual,reduced,item.seed,item.peak)
	end=begin+life
	idle=false
	sample()

# Spare frames between simulation ticks pay the first-use font cost,
# one face at a time. A cast never waits for this queue to drain.
func _prime():
	var app=host.app
	if host.end_state or app.stream.pressure or app.paused or not host.p.settings.cutin:return
	if delay>0:
		delay-=1
		return
	if step!=app.steps:
		step=app.steps
		return
	var entry=pending.front()
	match type_pass:
		0:A.measure(B.H[entry[0]].name,roundi(14.5*px),715)
		1:
			if " · " in entry[1]:A.measure(entry[1],(28. if entry[2] else 26.)*px,820)
			else:A.measure(entry[1],roundi((28. if entry[2] else 26.)*px),830,"body",-1)
		2:_caption(entry[0],entry[1],entry[2],host.field.effects.atlas.color[entry[0]])
	type_pass+=1
	if type_pass==3:
		pending.pop_front()
		type_pass=0

func _process(_dt):
	if not host or host.dormant:return
	if idle:
		if pending:_prime()
	else:sample()

func sample():
	var t=host.field.clock-begin
	if t>=life or host.end_state or (host.s.telegraph and (auto or t>.2)) or (host.pointer and auto):
		visible=false
		idle=true
		return
	pose(t)

extends Node2D
## One event clock for cinematics, delayed presentation of lethal hits,
## projectiles, recoil, sound and camera impulses. None of these queues feed
## back into encounter state. A UI command always sees the actual price.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Library=preload("res://field/library.gd")
const Volley=preload("res://field/volley.gd")
const Bursts=preload("res://field/bursts.gd")
const Numbers=preload("res://field/numbers.gd")
const Spectacle=preload("res://field/wonders.gd")
var field
var app
var atlas
var volley
var over
var under
var spells
var silhouettes
var number_layer
var lights=[]
var sparks=[]
var spark_capacity=0
var low=false
var reduced=false
var traces=[]
var rings=[]
var floats=[]
var skills=[]
var queued=[]
var masked={}
var moves={}
var bodies={}
var pre_gold:int=0
var money=[]
var shown_cues={}
var hit_tick=0.
var idx=0
var scroll=0.
var last_skill=-5.
var flashes=0
var last_light=0.
var next_wave=0
var chanting=""
var clock:
	get:return field.clock

func bind(world):
	field=world
	app=world.app
	reduced=app.reduced
	low=app.low
	atlas=Library.new(field.s.deck)
	name="Choreography"
	pre_gold=field.s.gold
	remember_caster()
	under=layer(Bursts,1)
	volley=layer(Volley,18)
	volley.material=ShaderMaterial.new()
	volley.material.shader=preload("res://field/glare.gdshader")
	silhouettes=layer(Spectacle,20,false)
	spells=layer(Spectacle,21)
	over=layer(Bursts,22)
	# Keep the counter ink out of the HDR buffer used for additive attacks.
	# The board clips its children and sits below the lens flare and warnings.
	field.texture_node.clip_contents=true
	number_layer=Numbers.new()
	field.texture_node.add_child(number_layer)
	number_layer.bind(self,0,false)
	if not low:
		for i in 3:
			var l=PointLight2D.new()
			l.name="Afterglow"
			l.texture=A._dot
			l.range_item_cull_mask=4
			l.shadow_enabled=false
			l.visible=false
			add_child(l)
			lights.append(l)
	if not low and not reduced:
		spark_capacity=5
		# On mobile, leave the first few frames of the shutter for the HUD
		# and viewport. A manual cast can still request its slot at any time.
		if not app.budget.mobile or app.entry_delay<=.4:
			for i in spark_capacity:make_emitter()

func layer(script,z,add=true):
	var l=script.new()
	add_child(l)
	l.bind(self,z,add)
	return l

func make_emitter():
	var item=preload("res://field/blossoms.gd").make()
	add_child(item)
	sparks.append(item)

func spray(pos,c,large=false):
	if not spark_capacity:return
	var slot=flashes%spark_capacity
	if slot>=sparks.size():make_emitter()
	var emitter=sparks[slot]
	flashes+=1
	emitter.position=pos
	emitter.modulate=Color(c.r*1.52,c.g*1.43,c.b*1.33,.79)
	emitter.process_material.initial_velocity_max=487. if large else 269.
	emitter.restart()
	emitter.emitting=true

func flash(pos,c,span,strength=1.):
	if not lights or low:return
	var node=lights[idx%lights.size()]
	node.position=pos
	node.texture_scale=span/64.
	node.color=c
	node.visible=true
	node.set_meta("spark",Vector2(clock,strength*(.5 if reduced else 1.)))
	node.energy=strength

func burst(kind,pos,c,duration=.57,size=90.,data={},underlay=false):
	idx+=1
	rings.append({"kind":kind,"pos":pos,"hue":c,"life":duration,"sz":size,"birth":clock,"seed":idx,"meta":data,"below":underlay})
	if rings.size()>(44 if low else 91):rings.pop_front()

func floater(text,pos,c=A.GOLD,px=25,emph=false,hit=-1,owner="",boss=false):
	var amount=0. if hit==-1 else float(text)
	if hit!=-1:
		# A simultaneous strike on a group reads as 'amount × count'. Never
		# fold a boss, a different attacker, or a different roll into the group.
		var single=null
		for i in range(floats.size()-1,-1,-1):
			var ob=floats[i]
			var age=clock-ob.birth
			if age>.195:break
			if ob.hit==-1 or ob.emph!=emph:continue
			if not boss and not ob.boss and ob.owner==owner and ob.each==amount and ob.pieces==ob.repeats and age<.092 and ob.pos.distance_squared_to(pos)<118336. and ob.hit!=hit:
				ob.value+=amount
				ob.repeats+=1
				ob.pieces+=1
				if ob.box.size==Vector2.ZERO:
					ob.pos=ob.pos.lerp(pos,1./ob.pieces)
				ob.suffix="×"+str(ob.repeats)
				ob.width=ob.digit_width+6.+A.measure(ob.suffix,ob.small,860)
				ob.dirty=true
				ob.bump=clock
				return
			if ob.hit==hit and ob.repeats==1:single=ob
		# Rapid successive hits on one recipient share a running total.
		if single:
			single.value+=amount
			single.pieces+=1
			single.text=B.digits(single.value)
			single.px=maxi(single.px,px)
			single.digit_width=A.measure(single.text,single.px,860)
			single.width=single.digit_width
			single.bump=clock
			single.dirty=true
			return
	idx+=1
	var word=str(text) if hit==-1 else B.digits(amount)
	var life=(.78 if emph else .59) if hit!=-1 else .97
	if not boss and hit!=-1 and floats.size()>=6:
		life*=.83 if emph else .75
		if px<27:px-=1
	var w=A.measure(word,px,860)
	floats.append({"text":word,"pos":pos,"color":c,"px":px,"birth":clock,"life":life,
		"seed":idx,"emph":emph,"hit":hit,"value":amount,"width":w,"boss":boss,
		"owner":owner,"each":amount,"pieces":1,"repeats":1,"small":maxi(20,roundi(px*.84)),"digit_width":w,"suffix":"",
		"anchor":pos,"point":pos,"zoom":1.,"bump":-4.,"dirty":true,"box":Rect2()})
	if floats.size()>(32 if low else 53):floats.pop_front()

func trace(kind,e,from,to,dur=.30):
	var id=e.hero
	if not atlas.color.has(id):atlas.learn(id)
	var rank=maxi(1,e.get("rank",1))
	var sz=(81. if B.H[id].shape in ["splash","cross","pulse","beam","zone"] else 63.)+rank*4.
	var angle=e.get("angle",from.angle_to_point(to))
	idx+=1
	traces.append({"kind":kind,"id":id,"color":atlas.color[id],"origin":from,"pos":to,"angle":angle,"size":sz,"form":e.get("form"),"birth":clock,"life":dur,"seed":idx})
	if traces.size()>(43 if low else 108):traces.pop_front()

func schedule(at,cb):
	if at<=clock+.001:cb.call()
	else:queued.append([at,cb])

func _retire(list):
	for i in range(list.size()-1,-1,-1):
		if clock-list[i].birth>=list[i].life:list.remove_at(i)

func advance(dt):
	if sparks.size()<spark_capacity and field.frames_count>3:make_emitter()
	_retire(traces)
	_retire(skills)
	_retire(floats)
	_retire(rings)
	if queued:
		var due=[]
		for i in range(queued.size()-1,-1,-1):
			if queued[i][0]<=clock:
				due.push_front(queued[i][1])
				queued.remove_at(i)
		for fire in due:fire.call()
	for k in masked.keys():
		if masked[k].until<=clock:masked.erase(k)
	for k in moves.keys():
		if moves[k].end<=clock:moves.erase(k)
	watch_gold()
	for l in lights:
		if not l.visible:continue
		var state=l.get_meta("spark")
		l.energy=state.y*maxf(0.,1.-(clock-state.x)*3.6)
		if l.energy<.01:l.visible=false
	for painter in [under,volley,silhouettes,spells,over,number_layer]:painter.advance(clock)

func watch_gold():
	var current=field.s.gold
	if current<pre_gold:money.clear()
	pre_gold=current
	while money and money[0].time<=clock:money.pop_front()

func shown_gold(prices):
	watch_gold()
	if money.is_empty():return field.s.gold
	var shown=maxi(0,field.s.gold-money.reduce(func(total,entry):return total+entry.value,0))
	for n in prices:
		if n>shown and n<=field.s.gold:
			money.clear()
			return field.s.gold
	return shown

func pose(u,i):
	if reduced or not skills:return null
	for j in range(skills.size()-1,-1,-1):
		var item=skills[j]
		if item.id==u.hero:
			var out=spells.pose(item,u,i,clock-item.birth)
			if out:return out
	return null

func form_change(p,id):
	var c=D.color(id)
	burst("change",p,c,.72,119.)
	spray(p,c)

func held_hp(e):
	return maxf(e.hp,masked[e.uid].hp) if e.uid in masked else e.hp

func progress(e,value):
	if e.uid not in moves:return value
	var movement=moves[e.uid]
	var t=smoothstep(movement.start,movement.end,clock)
	return lerpf(movement.source,value,t)

func _snapshot(uid):
	var body=field.actors.enemies.get(uid)
	if not body:return null
	var old=body.mob.duplicate(true)
	old.hp=body.hp
	return old

func pre_impact(info,at):
	var uid=info.uid
	if at<clock+.025:return
	var body=field.actors.enemies.get(uid)
	if not body:return
	var held=masked.get(uid,{"hp":body.hp,"until":at})
	held.until=maxf(held.until,at)
	masked[uid]=held
	if info.type=="kill":
		var old=_snapshot(uid)
		if old:field.actors.show_foe(old,held.until,old.progress)

func impact(e):
	var body=field.actors.enemies.get(e.uid)
	var pos=body.mid if body else D.lane_point(e)-Vector2(0,23)
	if e.type=="kill":
		var boss=e.boss!=null
		var c=Color(e.color) if e.get("color") else A.GOLD
		field.actors.record_death(e.uid)
		burst("kill",pos,c,.74 if boss else .41,132. if boss else 72.)
		if boss:
			spray(pos,A.GOLD,true)
			field.shake(8.,pos,.028)
			app.beat(.069,.18)
			flash(pos,A.GOLD,278.,1.6)
			app.cue("vanish")
		else:app.cue("kill",pos.x)
		return
	var crit=e.get("crit",false) or e.type=="instantKill"
	var big=e.get("big",false) or crit
	field.actors.record_hit(e.uid,1. if crit else .65 if big else .42)
	var c=Color("ffcb65") if crit else Color("fff1bd") if big else Color("d9f4ff")
	if e.type=="instantKill":floater("즉사",pos-Vector2(0,38),A.LILAC,27,true)
	else:floater(e.damage,pos-Vector2(0,34),c,31 if crit else 26 if big else 21,crit,e.uid,e.get("hero",""),body and body.boss)
	if crit and not low:burst("crit",pos,A.GOLD,.31,81.)
	var key="crit" if crit else "weight" if big else "hit"
	var resonance=app.audio.timbre.get(e.get("hero",""),1.) if app.audio else 1.
	app.cue(key,pos.x,1.,resonance)

# A summon can become the source of a second merge 175 ms later at 2x.
# Its wings and rank belong to the old piece, never to the empty square.
func detach_entrance(cell):
	for i in range(rings.size()-1,-1,-1):
		var r=rings[i]
		if r.kind not in ["merge","summon","ribbon","base"]:continue
		if r.meta.get("to",r.meta.get("index",-1))==cell:rings.remove_at(i)
	for i in range(floats.size()-1,-1,-1):
		if floats[i].get("rank_cell",-1)==cell:floats.remove_at(i)

func events(batch):
	var effects_waiting=[]
	var centre=null
	for e in batch:
		var pos=D.lane_point(e)-Vector2(0,23) if "x" in e else Vector2(360,424)
		var id=e.get("hero","")
		var col=D.color(id)
		match e.type:
			"attack":
				var hand=field.actors.launch_cue(e)
				trace("fire",e,D.unit_point(e.origin),hand,.128)
				traces.back().angle=hand.angle_to_point(D.lane_point(e.to)-Vector2(0,21))
				if not e.get("extra"):app.cue("shot_"+B.H[id].attack,D.unit_point(e.origin).x)
			"impact":trace("impact",e,pos,pos,.39 if id in ["luna","lightning_sage","red_dragon","santa","frost_witch"] else .29)
			"chain":trace("chain",e,D.lane_point(e.from)-Vector2(0,24),D.lane_point(e.to)-Vector2(0,24),.30)
			"targetLock":trace("lock",e,pos,pos,.56)
			"hit","kill","instantKill":effects_waiting.append(e)
			"skill":
				var event=plan(e,centre)
				var later=[]
				var owner=false
				for hurt in effects_waiting:
					if hurt.type!="kill":owner=hurt.hero==id and hurt.uid in event.hits
					if not owner or not hurt.uid in event.hits:
						later.append(hurt)
						continue
					var at=event.hits[hurt.uid]
					pre_impact(hurt,at)
					schedule(at,impact.bind(hurt))
				effects_waiting=later
				centre=null
			"deathhandBlast","armageddonBlast":centre=pos
			"merge":
				detach_entrance(e.from)
				detach_entrance(e.to)
				pos=D.cell(e.to)
				var prominence=clampf((e.rank-2.)*.25,.0,1.)
				var paint=A.GOLD.lerp(Color("fff4d9"),prominence*.5)
				burst("merge",pos,col,.59+prominence*.51,123.+prominence*58.,e,true)
				burst("base",pos,paint,.57+.19*prominence,94.+45.*prominence,e,true)
				spray(pos,paint,e.rank>=5)
				flash(pos,col,122.+prominence*61.,.78+.30*prominence)
				if not e.get("manual_drop",false):app.beat(.025 if e.rank>=3 else .012)
				floater("%d성"%e.rank,pos-Vector2(0,71),paint,26+e.rank*2,true)
				floats.back().rank_cell=e.to
				floats.back().life=.57+prominence*.34
				if e.refund:floater("+%d G"%e.refund,pos-Vector2(0,44),A.GOLD,19)
				app.cue("merge"+str(clampi(e.rank,2,6)),pos.x)
			"move":
				detach_entrance(e.from)
				detach_entrance(e.to)
				var drop=D.cell(e.to)
				if e.get("manual_drop",false):
					burst("base",drop,Color("87f8ed"),.136,75.,e,true)
				app.cue("exchange" if field.s.board[e.from]!=null else "move",drop.x,1. if e.get("manual_drop",false) else .58,1.+.025*((e.to+e.from)%4))
			"summon","ribbon":
				detach_entrance(e.index)
				pos=D.cell(e.index)
				var ribbon=e.type=="ribbon"
				burst("base",pos,BLUSH_COLOR if ribbon else col,.59,98.,e,true)
				burst("ribbon" if ribbon else "summon",pos,BLUSH_COLOR if ribbon else col,.58,111.,e,true)
				if ribbon:
					floater("리본 2성!",pos-Vector2(0,79),BLUSH_COLOR,24)
					floats.back().rank_cell=e.index
					app.cue("magic",pos.x)
				else:
					flash(pos,col,124.,.74)
					app.cue("summon")
			"sell":
				detach_entrance(e.index)
				pos=D.cell(e.index)
				burst("sell",pos,A.GOLD,.43,72.)
				floater("+%d G"%e.gold,pos,A.GOLD,23)
				app.cue("coin")
			"upgrade":
				for i in 25:
					var u=field.s.board[i]
					if u and u.hero==id:burst("level",D.cell(i),col,.72,116.)
				app.cue("train")
			"clear":
				next_wave=e.wave+1
				if field.s.phase!="victory":app.cue("clear")
			"leak":
				field.shake(6.,D.BASE,.013)
				burst("leak",D.BASE,A.ROSE,.76,162.)
				flash(D.BASE,A.ROSE,144.,.75)
				app.cue("leak")
			"bell":
				burst("bell",pos,BLUSH_COLOR,.76,136.)
				spray(pos,BLUSH_COLOR)
				field.shake(4.,pos)
				app.cue("bell")
			"warning":
				remember_caster()
				app.cue("warning")
			"seal":seal_burst(e.cells)
			"boss":
				app.cue("boss")
				field.shake(4.,D.BASE,.024)
				burst("base",D.BASE,A.ROSE,1.,177.,e,true)
			"bossCast":royal_strike(e)
			"phoenix","interrupt","drain","shuffle","rush","defeat":
				var special={"phoenix":"불사조의 축복","interrupt":"시전 저지","drain":"별빛 흡수","shuffle":"투신의 난무","rush":"돌진","defeat":"코어 소멸"}
				if e.type!="defeat":floater(special[e.type],Vector2(360,193),A.ICE if e.type=="interrupt" else A.FIRE,26,true)
				if e.type=="interrupt":app.cue("glass")
				if e.type=="phoenix":app.cue("blessing")
				if e.type in ["drain","shuffle","rush"]:app.cue("curse")
				if e.type in ["drain","shuffle","rush","defeat"]:field.shake(6.)
			"judgement","curse","ward","reduce":
				pos=D.unit_point(e)
				var spared=e.type=="judgement" and e.hit and field.s.board[e.index]!=null
				var word={"ward":"무효","reduce":"환원","curse":"저주","judgement":"생존" if spared else "천벌" if e.get("hit") else "회피"}
				if e.type=="judgement":col=A.GOLD
				burst(e.type,pos,A.LILAC if e.type=="curse" else col,.59,123.,e)
				floater(word[e.type],pos-Vector2(0,65),A.LILAC if e.type=="curse" else A.GOLD,25,true)
				if e.type=="judgement" and e.hit:field.shake(9.,pos)
				app.cue("curse" if e.type=="curse" or e.type=="judgement" and e.hit else "magic" if e.type=="reduce" else "ward",pos.x)
			"supportPulse":
				for p in e.targets:burst("support",D.unit_point(p),col,.34,78.)
			"sunCharge","sunSpend","jokerColor","eclose":
				app.cue("joker" if e.type=="jokerColor" else "magic",pos.x,.74)
				for p in e.get("points",[]):
					var hue=Library.JOKER[e.color] if e.type=="jokerColor" else A.GOLD
					burst("change",D.unit_point(p),hue,.49,101.)
			"bombSet","bombBlast":
				var blew=e.type=="bombBlast"
				if not blew:app.cue("bomb",pos.x,.92)
				burst("bomb" if blew else "set",pos,Color("ff6348"),.63,199. if blew else 76.,e)
				if blew:
					field.shake(6.,pos)
					app.cue("flare")
			"finisherImpact","finisherFizzle":
				var fin=e.type=="finisherImpact"
				burst("finish" if fin else "whiff",pos,col,.69 if fin else .36,169. if fin else 78.,e)
				if fin and e.kind!="echo":
					field.shake(5.,pos,.035)
					flash(pos,col,172.,1.11)
					app.beat(.031)
					app.cue("knife" if e.kind=="royal" else "glass")
					if e.kind=="mirror":floater("천면경 "+B.digits(e.damage),pos-Vector2(0,72),A.LILAC,21)
			"goldBreathImpact","crushPhase","dreamPhase":
				var size=e.get("radius",173.)
				var power=6. if e.type!="dreamPhase" or e.phase==3 else 3.
				if e.type=="dreamPhase":pos=Vector2(360,424)
				burst(e.type,pos,col,.73,size*1.73,e)
				field.shake(power,pos,.026)
				flash(pos,col,246.,1.6)
				spray(pos,col,true)
				app.beat(.03 if power>4 else .017)
				app.cue("stone" if e.type=="crushPhase" else "glass" if e.type=="dreamPhase" else "flare")
			"goldBreathRelease":
				app.cue("rising")
				flash(D.unit_point(e.origin),A.GOLD,208.,1.25)
			"goldBreathFizzle":floater("힘 소멸",D.unit_point(e),A.GOLD,22)
			"instant":burst("crit",pos,A.GOLD,.49,99.)
			"meteor","frostBreak":
				burst("change",pos,A.FIRE if e.type=="meteor" else A.SKY,.42,109.)
				app.cue("rising" if e.type=="meteor" else "ice",pos.x,.42)
	for e in effects_waiting:
		if masked.has(e.uid) and masked[e.uid].until>clock:
			var due=masked[e.uid].until
			pre_impact(e,due)
			schedule(due,impact.bind(e))
		else:impact(e)
	watch_gold()

const BLUSH_COLOR=Color("ff99cd")
func plan(e,centre):
	idx+=1
	var id=e.hero
	var spec=atlas.specs[id]
	var origin=D.unit_point(e.origin)
	var main=Vector2(360,424)
	var stamp=clock
	var manual=field.battle.has_method("manual_cast") and field.battle.manual_cast(id)
	var opulence=1. if manual or stamp-last_skill>1.05 else .61
	var accent=atlas.color[id]
	var length=spec.life
	var peak=spec.strike
	if e.kind=="dream":length=2.39
	if e.kind in ["starfall","royal"]:
		peak=clampf(B.F.FINISHER_DELAY/app.speed,.16,.36)
	if centre!=null:main=centre
	elif e.has("blast"):main=D.lane_point(e.blast)-Vector2(0,20)
	elif e.has("well"):main=D.road(e.well)-Vector2(0,19)
	elif e.locked and e.targets:main=D.lane_point(e.targets[0])-Vector2(0,23)
	elif e.kind in ["inferno","crush","applebomb","ultimate_breath","miracle_eclose","bigshow"]:main=origin
	var pts=[]
	var hits={}
	var targets=e.struck if e.has("struck") else e.targets
	for j in targets.size():
		var point=targets[j]
		var ally=e.support and not e.has("struck")
		var place=D.unit_point(point) if ally else D.lane_point(point)-Vector2(0,22)
		var offset=0.
		if e.kind in ["flurry","execute"]:offset=j*.078
		if e.kind in ["thunder","avalanche"]:offset=(j%6)*.031
		if e.kind in ["ice_court","goddess","trauma","glassfall","freeze","solarflare","bigshow"]:offset=place.distance_to(main)/1440.
		var at=peak+offset if not reduced else 0.
		if point.has("uid"):
			hits[point.uid]=stamp+at
			if point.has("p0") and not reduced:
				moves[point.uid]={"source":point.p0,"start":stamp+.08,"end":stamp+peak}
			elif point.has("from") and e.kind in ["nightmare","quake"] and not reduced:
				var from=point.from
				var travel=from.x-76. if from.y==142. else 568.+from.y-142. if from.x==644. else 1110.+644.-from.x if from.y==684. else 1678.+684.-from.y
				moves[point.uid]={"source":travel,"start":stamp+peak*.82,"end":stamp+peak+.24}
		pts.append({"uid":point.get("uid",-1),"to":place,"at":at,"ally":ally,"meta":point})
	var event={"birth":stamp,"life":length,"peak":peak,"cue":e,"origin":origin,"main":main,"targets":pts,"id":id,"kind":e.kind,
		"seed":idx,"color":accent,"hits":hits,"amount":opulence,"manual":manual,"punch":spec.punch,"voice":spec.voice}
	skills.append(event)
	if skills.size()>5:skills.pop_front()
	if e.kind=="dividend" and not reduced:money.append({"value":B.F.QUEEN_TAX,"time":stamp+.94})
	if not reduced and not e.locked:
		if manual or stamp-last_skill>2.2:
			app.beat(.036 if manual else .017,.26 if manual else .10)
		schedule(stamp+peak,_land.bind(event))
	else:
		burst("change",origin,accent,.41,88.)
		if reduced:
			for point in pts.slice(0,8):burst("support",point.to,accent,.26,68.)
	if app.audio:app.audio.cast(event)
	if field.battle.has_method("cutin"):field.battle.cutin(event)
	last_skill=stamp
	return event

func _land(event):
	if not is_instance_valid(field) or not app.run:return
	var intensity=event.amount
	var power=event.punch*intensity
	var pos=event.main
	field.shake(power,pos,(.041 if event.manual else .024)*intensity)
	if power>=4.:app.beat(minf(.076,power*.007),.088 if event.manual else .0)
	if event.kind not in ["goddess","march","echo","dream","haste","harmony","lemonade","roulette","glassfall","trauma"]:
		spray(pos,event.color,power>=5.)
	flash(pos,event.color,258.,intensity*1.36)
	app.cue(event.voice,pos.x,(1. if event.manual else .81)*sqrt(event.amount))


func remember_caster():
	var warning=field.s.telegraph
	if warning:
		var mob=field.b.find_enemy(warning.uid)
		if mob:chanting=mob.boss

func seal_burst(cells):
	if cells.is_empty():return
	if cells.size()>1:
		var centre=D.cell(cells[cells.size()/2])
		var hue=Color("ffb58f") if chanting=="beelzebub" else Color("c995ff")
		burst("sigil",centre,hue,.54,99.)
		app.cue("glass",centre.x,.82,.79)
		field.shake(2.4,centre)
	else:
		var wave=chanting=="poseidon"
		var place=D.cell(cells[0])
		burst("geyser" if wave else "pollen",place,Color("77d9ff") if wave else Color("ff9bc4"),.62,120.)
		app.cue("tide" if wave else "flower",place.x,.94,1.17)
		flash(place,Color("72deff") if wave else Color("ff95c6"),102.,.60)

func royal_strike(e):
	match e.pattern:
		"thunder":
			var columns=[]
			for i in e.get("cells",[]):
				var x=i%5
				if x in columns:continue
				columns.append(x)
				burst("column",D.cell(x+10),Color("ffe596"),.56,112.)
			field.shake(6.)
			app.cue("thunder")
		"storm":
			for i in e.get("cells",[]):burst("thunderbolt",D.cell(i),Color("a9dfff"),.48,94.)
			field.shake(3.)
			app.cue("thunder",360.,.68,1.34)
		"warp":
			app.cue("void",360.,.57,1.18)
		"starlust":
			burst("heart",D.lane_point(e),Color("ffb6dc"),.52,115.)
			app.cue("chime",e.get("x",360.),.71,.75)

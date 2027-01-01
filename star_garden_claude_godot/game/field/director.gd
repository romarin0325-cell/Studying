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
const Stage=preload("res://field/royals.gd")
const Score=preload("res://field/score.gd")
var field
var app
var atlas
var volley
var over
var under
var ground
var front
var number_layer
var ink
var guard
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
	ink=Volley.make_ink(not field.use_hdr_2d,app.bright)
	guard=Volley.make_ink(not field.use_hdr_2d,app.bright,true)
	under=layer(Bursts,1)
	volley=layer(Volley,18)
	volley.material=guard
	volley.ink=guard
	ground=layer(Stage,1)
	ground.ground=true
	front=layer(Stage,20)
	over=layer(Bursts,22)
	# Keep the counter ink out of the HDR buffer used for additive attacks.
	# The board clips its children and sits below the lens flare and warnings.
	field.texture_node.clip_contents=true
	number_layer=Numbers.new()
	field.texture_node.add_child(number_layer)
	number_layer.bind(self,0,false)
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
	if app.bright:item.material=null
	add_child(item)
	sparks.append(item)

func spray(pos,c,large=false):
	if not spark_capacity:return
	var slot=flashes%spark_capacity
	if slot>=sparks.size():make_emitter()
	var emitter=sparks[slot]
	flashes+=1
	emitter.position=pos
	emitter.modulate=Color(c.r*1.52,c.g*1.43,c.b*1.33,.79) if not app.bright else Color(c.r*c.r,c.g*c.g,c.b*c.b,1.)
	emitter.process_material.initial_velocity_max=487. if large else 269.
	emitter.restart()
	emitter.emitting=true

# 바닥에 번지는 빛. 밝은 바닥에서는 색으로, 어두운 바닥에서는 빛으로 보인다.
func flash(pos,c,span,strength=1.):
	if low:return
	burst("glow",pos,c,.34,span*1.5,{"power":clampf(strength*.62,0.,1.)},true)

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
	signal_floor()
	ink.set_shader_parameter("clock",clock)
	guard.set_shader_parameter("clock",clock)
	for painter in [under,ground,volley,front,over,number_layer]:painter.advance(clock)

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
		# 시전한 동료만이 아니라, 아군 강화는 받는 동료도 같이 움직인다.
		if item.id==u.hero or item.scope=="team" or item.act.get("team",false):
			var out=front.pose(item,u,i,clock-item.birth)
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

# 졸개는 길 한가운데에서 조금씩 비켜 걷는다. 명중과 연쇄는 길이 아니라 그려진 몸에 찍는다.
func body_at(uid,otherwise):
	var body=field.actors.enemies.get(uid)
	return body.mid if body else otherwise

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
			"impact":
				pos=body_at(e.get("on",-1),pos)
				if e.has("origin") and e.get("shape") in ["cross","pulse"]:
					trace("wake",e,D.unit_point(e.origin),pos,.32)
					traces.back().gain=1.+.075*(e.rank-1)
				trace("impact",e,pos,pos,.39 if id in ["luna","lightning_sage","red_dragon","santa","frost_witch"] else .29)
			"chain":trace("chain",e,body_at(e.on[0],D.lane_point(e.from)-Vector2(0,24)),body_at(e.on[1],D.lane_point(e.to)-Vector2(0,24)),.30)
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
				# 산타의 선물에서 나오는 동료는 상자가 열릴 때 등장한다.
				var boxed=not reduced and batch.any(func(x):return x.type=="skill" and x.get("kind","")=="gift" and int(x.get("gift",-1))==e.index)
				if boxed:schedule(clock+Score.ACT.gift.at+Stage.GIFT_OPEN,arrive.bind(e,col))
				else:arrive(e,col)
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
			"ruleWarning","ruleAwaken","ruleSleep","ruleThunder","ruleBacklash":
				field.climate.open(e.type,e)
				if e.type=="ruleWarning":app.cue("warning")
				if e.type in ["ruleBacklash","ruleThunder"]:
					var n=e.get("victims",[]).size()
					var line=e.text+" · %d명 기절"%n if n else e.text+" · 방어" if e.get("guarded",[]) else e.text+" · 회피"
					floater(line,Vector2(360,90),A.ROSE if n else A.MINT,22,true)
			"ruleStarlight":
				if e.amount>0.:
					field.climate.open(e.type,e)
					floater("별빛 +"+String.num(e.amount,3),Vector2(360,600),A.GOLD,26,true)
					floats.back().life=1.2
					app.cue("starfall")
			"ruleMoonlit":
				field.climate.open(e.type,e)
				for i in e.cells:
					floater("공격력 +%d%%"%roundi(B.trail_rules.moonlit.power*100.),D.cell(i)-Vector2(0,46),Color("b9c8ff"),20)
					floats.back().life=1.5
				app.cue("moonrise")
			"ruleShower":
				field.climate.open(e.type,e)
				floater("별빛 +%d"%e.amount if e.amount>0 else "별빛이 가득 찼습니다",Vector2(360,600),A.GOLD,26 if e.amount>0 else 21,true)
				floats.back().life=1.2
				app.cue("starfall")
			"rulePack":
				floater("두 번째 무리!",Vector2(360,193),A.FIRE,27,true)
				floats.back().life=1.2
				burst("base",D.BASE,A.FIRE,.9,150.,e,true)
				app.cue("packhorn")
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
				if blew:burst("bomb",D.lane_point(e),Color("ff5a4a"),.85,199.,e,true)
				burst("bomb" if blew else "set",pos,Color("ff5a4a"),.78 if blew else .5,199. if blew else 76.,e)
				if blew:
					field.shake(6.,pos)
					app.cue("flare")
					if app.audio:app.audio.strike("zone",1,pos.x)
			"finisherImpact","finisherFizzle":
				var fin=e.type=="finisherImpact"
				if fin and e.kind=="starfall":burst("finish",pos,Score.ACT.starfall.hue,.72,169.,e,true)
				burst("finish" if fin else "whiff",pos,Score.ACT[e.kind].hue if Score.ACT.has(e.kind) else col,.72 if fin else .36,169. if fin else 78.,e)
				if fin and e.kind!="echo":
					field.shake(5.,pos,.035)
					flash(pos,col,172.,1.11)
					app.beat(.031)
					app.cue("knife" if e.kind=="royal" else "glass")
					if app.audio:app.audio.strike("one",3 if e.kind=="royal" else 1 if e.kind=="mirror" else 0,pos.x)
					if e.kind=="mirror":floater("천면경 "+B.digits(e.damage),pos-Vector2(0,72),A.LILAC,21)
			"goldBreathImpact":
				var spot=D.lane_point(e)
				burst("goldCrater",spot,Score.ACT.ultimate_breath.hue,1.35,300.,e,true)
				burst("goldBreathImpact",spot,Score.ACT.ultimate_breath.hue,.80,300.,e)
				field.shake(13.,spot,.05)
				spray(spot,col,true)
				app.beat(.08,.10)
				app.cue("flare",spot.x)
				app.cue("stone",spot.x,.7)
				if app.audio:app.audio.strike("zone",3,spot.x)
			"crushPhase":
				var spot=D.lane_point(e)
				burst("crater",spot,Score.ACT.crush.hue,1.50,e.radius*2.,e,true)
				burst("claw",spot,Score.ACT.crush.hue,.80,e.radius*2.,e)
				field.shake(9.,spot,.032)
				app.beat(.045)
				app.cue("stone",spot.x)
				if app.audio:app.audio.strike("zone",3,spot.x,.82,e.get("phase",0)==0,true)
			"dreamPhase":
				var last=e.phase==3
				var tone=[Color("22aef2"),Color("ff86c8"),Color("9a7bff"),Color("ffc93d")][e.phase]
				burst("dreamPhase",Stage.HEART,tone,.86 if last else .56,300.,e)
				field.shake(8. if last else 3.,Stage.HEART,.03 if last else .012)
				app.beat(.06 if last else .012)
				app.cue("glass",360.,1. if last else .8,.92+.07*e.phase)
				if app.audio:app.audio.strike("all",3,360.,1. if last else .5,last)
			"goldBreathRelease":
				# 힘을 모으는 동안 원래 밝기로 돌아온 전장이 숨결과 함께 다시 가라앉는다.
				var from=D.unit_point(e.origin)
				var to=D.lane_point(e.to)
				var flight=e.total/maxf(1.,float(app.speed))
				var hue=Score.ACT.ultimate_breath.hue
				burst("goldMark",to,hue,flight+.06,300.,{"radius":e.radius,"flight":flight},true)
				burst("breathOut",from,hue,flight+.62,300.,{"dest":to,"flight":flight,"power":1.18 if e.opening else 1.})
				dusk={"birth":clock,"life":flight+.66,"act":Score.ACT.ultimate_breath}
				app.cue("rising")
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

func arrive(e,col):
	detach_entrance(e.index)
	var pos=D.cell(e.index)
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

const BLUSH_COLOR=Color("ff99cd")
func plan(e,centre):
	idx+=1
	var id=e.hero
	var spec=atlas.specs[id]
	var act=Score.ACT[e.kind]
	var origin=D.unit_point(e.origin)
	var main=Stage.HEART
	var stamp=clock
	var manual=field.battle.has_method("manual_cast") and field.battle.manual_cast(id)
	var opulence=1. if manual or stamp-last_skill>1.05 else .61
	# 컷인 띠가 지나가는 동안 전투를 멈추고, 연출은 띠가 걷힌 뒤에 시작한다.
	var screen=field.battle.get("omen")
	var lead=screen.pause_for(id,manual) if screen else 0.
	var start=stamp+lead
	var length=act.life
	var peak=act.at
	var pace=maxf(1.,float(app.speed))
	if e.kind in ["starfall","royal"]:
		peak=clampf(B.F.FINISHER_DELAY/pace,.16,.36)
	elif e.kind=="dream":length=B.F.RUMI_DREAM.phases.back().at/pace+.45
	elif e.kind=="crush":length=(B.F.CRUSH.first+B.F.CRUSH.gap*(B.F.CRUSH.hits-1))/pace+.70
	if centre!=null:main=centre+Vector2(0,23)
	elif e.has("blast"):main=D.lane_point(e.blast)
	elif e.has("well"):main=D.road(e.well)-Vector2(0,19)
	elif act.scope=="one" and e.targets:main=D.lane_point(e.targets[0])-Vector2(0,23)
	var wave=origin if act.get("from",0)==1 else Stage.HEART
	var pts=[]
	var hits={}
	var targets=e.struck if e.has("struck") else e.targets
	var chain=link(targets) if e.kind=="thunder" and targets else null
	for j in targets.size():
		var point=targets[j]
		var ally=e.support and not e.has("struck")
		var place=D.unit_point(point) if ally else D.lane_point(point)-Vector2(0,22)
		# 파도가 닿는 순간에 맞는다. 그림과 숫자가 같은 시각을 쓴다.
		var offset=0.
		match act.scope:
			"all":offset=place.distance_to(wave)/Stage.SPEED
			"pick":offset=j*(.085 if e.kind=="execute" else .062)
			"zone":offset=place.distance_to(main)/2400.
			"lap":offset=lap_of(point)*.66
		if chain:offset=chain.late[j]
		var at=peak+offset if not reduced else 0.
		if point.has("uid"):
			if not ally:hits[point.uid]=start+at
			if point.has("p0") and not reduced:
				moves[point.uid]={"source":point.p0,"start":start+.10,"end":start+peak}
			elif point.has("from") and e.kind in ["nightmare","quake"] and not reduced:
				var from=point.from
				var travel=progress_at(from)
				moves[point.uid]={"source":travel,"start":start+at,"end":start+at+.34}
		pts.append({"uid":point.get("uid",-1),"to":place,"at":at,"ally":ally,"meta":point})
	if act.get("team",false):
		for i in B.CELLS:
			var u=field.s.board[i]
			if u:pts.append({"uid":u.uid,"to":D.cell(i)-Vector2(0,13),"at":peak,"ally":true,"meta":{}})
	var event={"birth":start,"lead":lead,"life":length,"peak":peak,"cue":e,"origin":origin,"main":main,"targets":pts,"id":id,"kind":e.kind,
		"seed":idx,"color":act.hue,"hits":hits,"amount":opulence,"manual":manual,"punch":spec.punch,"voice":spec.voice,
		"tier":Score.GRADE[B.H[id].rarity],"scope":act.scope,"pace":pace,"reach":Score.reach_of(e.kind)[3],"wave":wave,"act":act,"chain":chain}
	if e.kind=="dragon":
		# A move and cast can land before actors render the new cell. Resolve
		# the combat origin once and follow this unit, even after another move.
		var slot=B.cell_at(e.origin.x,e.origin.y)
		var source=field.s.board[slot] if slot>=0 else null
		if source and source.hero==id:event.caster=source.uid
	if field.s.get("rule","")=="temple" and e.kind!="dream" and field.b.has_method("chapter_ult_factor"):
		# Combat decides which effect is amplified. A direct or summoning part is never labelled as doubled.
		var key=B.F.ACTIVE_SKILLS.get(id,e.kind)
		var factor=field.b.chapter_ult_factor(key)
		if factor>1.:
			var label="무적 시간" if key=="lemonade" else "전체 버프"
			schedule(start+(0. if reduced else peak),floater.bind("축복 · %s ×%s"%[label,String.num(factor,1).trim_suffix(".0")],Vector2(360,612),A.GOLD,23,true))
	if e.kind=="execute" and pts.size()>5:
		# Count only the targets returned by combat. Threshold marks are independent.
		schedule(start+pts[5].at,floater.bind("연쇄 +%d"%(pts.size()-5),Vector2(360,607),A.GOLD,23,true))
	skills.append(event)
	if skills.size()>5:skills.pop_front()
	if e.kind=="dividend" and not reduced:money.append({"value":B.F.QUEEN_TAX,"time":start+.94})
	if not reduced and not e.locked:
		if manual or stamp-last_skill>2.2:
			app.beat(lead+(.036 if manual else .017),.26 if manual else .10)
		schedule(start+peak,_land.bind(event))
		if app.audio and (event.reach=="team" or act.get("team",false)):schedule(start+maxf(0.,peak-app.audio.REACH_LEAD),app.audio.team_rise.bind(event))
	elif lead>0.:app.beat(lead,0.)
	if app.audio:
		# 컷인이 있으면 띠가 지나가는 소리를 먼저 내고, 기를 모으는 소리는 띠가 걷힌 뒤에 낸다.
		if lead>0.:
			app.audio.reveal_cut(event)
			schedule(start,app.audio.cast.bind(event))
		else:app.audio.cast(event)
	if field.battle.has_method("cutin"):field.battle.cutin(event)
	last_skill=stamp
	return event

# 번개의 연쇄. 화면 가장 아래쪽 적에게 벼락이 꽂히고, 길 순서대로 양옆의 적에게 튄다.
# late는 적마다 늦게 맞는 시간, pairs는 [앞 적, 뒤 적, 튀는 시간]이다.
func link(targets):
	var order=range(targets.size())
	order.sort_custom(func(a,b):return progress_at(targets[a])<progress_at(targets[b]))
	var top=0
	for i in order.size():
		if targets[order[i]].y>targets[order[top]].y:top=i
	var gap=minf(.05,.42/maxf(1.,targets.size()))
	var late=[]
	late.resize(targets.size())
	var pairs=[]
	for i in order.size():
		var wait=absi(i-top)*gap
		late[order[i]]=wait
		if i!=top:pairs.append([order[i+1 if i<top else i-1],order[i],wait])
	return {"first":order[top],"late":late,"pairs":pairs}

func progress_at(from):
	return from.x-76. if from.y==142. else 568.+from.y-142. if from.x==644. else 1110.+644.-from.x if from.y==684. else 1678.+684.-from.y

func lap_of(point):
	return clampf(progress_at(point)/B.PATH_LENGTH,0.,1.)

func _land(event):
	if not is_instance_valid(field) or not app.run:return
	var intensity=event.amount
	var power=event.punch*intensity
	var pos=event.main
	field.shake(power,pos,(.041 if event.manual else .024)*intensity)
	if power>=4.:app.beat(minf(.076,power*.007),.088 if event.manual else .0)
	app.cue(event.voice,pos.x,(1. if event.manual else .81)*sqrt(event.amount))
	if app.audio:app.audio.impact(event)

# 필살기의 범위를 바닥이 말하게 한다. 길 전체가 물들면 모든 적, 칸이 물들면 아군 전체다.
var floor_dim=-1.
var dusk={}
func signal_floor():
	var paving=field.floor_board
	var dim=0.
	var mood=Color("1a2148")
	var best=0.
	var road=null
	var tile=null
	for item in skills:
		var t=clock-item.birth
		var act=item.act
		# 컷인 띠가 걷히는 동안 전장의 어둠을 이어받는다. 사이에 한 번 밝아지면 번쩍임이 하나 는다.
		var early=item.lead*.22
		var weight=clampf((t+early)/maxf(.12,early),0.,1.)*(1.-clampf((t-item.life+.50)/.46,0.,1.))*(1. if item.manual else .66)*item.amount
		if act.dim*weight>best:
			best=act.dim*weight
			mood=act.mood
		dim=maxf(dim,act.dim*weight)
		var start=item.peak-.04
		if reduced:start=0.
		if t>=start and item.scope in ["all","lap"]:
			var age=t-start
			var a=clampf(age/.04,0.,1.)*(1.-clampf((age-.50)/.62,0.,1.))
			if a>.004:road=[item.color,item.wave,2000. if reduced or item.scope=="lap" else age*Stage.SPEED,a*(.62 if item.scope=="lap" else .92)]
		if t>=start-.06 and (item.scope=="team" or act.get("team",false)):
			var age=t-start+.06
			var a=clampf(age/.04,0.,1.)*(1.-clampf((age-.60)/.70,0.,1.))
			if a>.004:tile=[item.color,item.origin,2000. if reduced else age*980.,a]
	if dusk and not reduced:
		var t=clock-dusk.birth
		if t>=dusk.life:dusk={}
		else:
			var weight=dusk.act.dim*1.2*clampf(t/.10,0.,1.)*(1.-clampf((t-dusk.life+.42)/.42,0.,1.))
			if weight>dim:
				dim=weight
				mood=dusk.act.mood
	if low and not reduced:dim*=.8
	if dim!=floor_dim:
		floor_dim=dim
		paving.set_ink("dim",dim)
		paving.set_tone("mood",mood)
		if field.battle.has_method("vista_dim"):field.battle.vista_dim(dim,mood)
	paving.wave("road",road)
	paving.wave("tile",tile)
	paving.bless(field.s.buffs,Score)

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

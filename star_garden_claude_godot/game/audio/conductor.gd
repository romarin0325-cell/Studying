extends Node
## Musical continuity and voice budgeting. Prioritisation never consumes a
## gameplay RNG value. Real play time drives cooldowns, even at double speed.
const Almanac=preload("res://core/almanac.gd")
const BOARD=720.
## 배경음악 두 벌. "renewal"은 장소와 상황마다 곡이 다르고, "original"은 웹 원작에서 쓰던 세 곡이다.
## loop 는 곡 끝에서 되돌아갈 위치(초), rise 는 곡이 들어올 때 걸리는 시간(초)이다. loop 가 없으면 한 번만 흐른다.
const SCORES={
	"renewal":{
		"title":{"file":"music/title.ogg","name":"별이 내리는 정원","place":"타이틀","gain":-.9,"rise":1.3,"loop":21.27823},
		"lobby":{"file":"music/lobby.ogg","name":"맑은 날의 산책로","place":"홈","gain":-.7,"rise":1.,"loop":23.66881},
		"lobby_night":{"file":"music/lobby_night.ogg","name":"달빛 티타임","place":"정원 · 밤의 홈","gain":-1.2,"rise":1.4,"loop":10.3319},
		"summon":{"file":"music/summon.ogg","name":"별을 부르는 천문대","place":"소환","gain":-.9,"rise":1.,"loop":23.9874},
		"battle1":{"file":"music/battle1.ogg","name":"달빛 스텝","place":"1부 전투","gain":-1.1,"rise":.1,"loop":7.18656},
		"battle2":{"file":"music/battle2.ogg","name":"새벽을 향해","place":"2부 전투","gain":-1.1,"rise":.1,"loop":8.51471},
		"challenge":{"file":"music/challenge.ogg","name":"네온 듀얼","place":"도전 콘텐츠","gain":-1.1,"rise":.1,"loop":34.39285},
		"boss":{"file":"music/boss.ogg","name":"체크메이트","place":"보스전","gain":-.6,"rise":.08,"loop":4.19677},
		"final":{"file":"music/final.ogg","name":"별빛의 군주","place":"장의 마지막 보스 · 만월 토벌전","gain":-.4,"rise":.08,"loop":7.51827},
		"result":{"file":"music/result.ogg","name":"오늘의 승리","place":"승리","gain":-.6,"rise":.02}},
	"original":{
		"lobby":{"file":"lobby.wav","name":"원작 홈","place":"홈","gain":-1.4,"rise":1.08,"loop":0.},
		"battle":{"file":"battle.wav","name":"원작 전투","place":"전투","gain":-1.9,"rise":1.08,"loop":0.},
		"boss":{"file":"boss.wav","name":"원작 보스전","place":"보스전","gain":-1.6,"rise":.74,"loop":0.}}}
## 전투가 바뀌면 처음부터 다시 시작하는 곡. 나머지는 멈춘 자리에서 이어진다.
const FIELD_TRACKS=["battle1","battle2","challenge","boss","final","battle"]
const PITCH_FAMILIES={
	"cut":["blade","slash","shadow"],"bolt":["wind"],"comet":["comet"],"petal":["rose"],
	"dust":["star","halo","light","sun","gold","time","mirror"],"pin":["gift","cards","sugar","syringe"],
	"ash":["stone","cosmos","dark"],"drop":["water","poison"],"rime":["ice"],"ember":["fire"],
	"twig":["leaf","spore"],"electric":["lightning"]}
const TRIMS={"strikes":3,"shots":2,"interface":5,"hero":6,"danger":3}
const FAMILIES={"edge":["flurry","execute","royal"],"clock":["rewind","trauma","expose","march"],
	"ward":["goddess","mirror","echo","awaken","glassfall","freeze"],"joker":["roulette","dividend","gift","fortune","harmony"],
	"bomb":["applebomb","plague","venomplague","lemonade"],"howl":["dragon","ultimate_breath","deathhand","singularity","crush","armageddon","inferno","requiem"],
	"magic":["solarflare","haste","miracle_eclose","ice_court","dream","starfall"]}
# Arbitrate contacts once all actors have reported their hits this frame.
# No audio code is on the authoritative combat or skill clocks.
const CONTACT={"hit":1,"weight":2,"kill":3,"crit":4}
const VARIANTS=["hit","crit","weight"]
const SOFT=["rise","meteor","rising","edge","clock","magic","joker","howl","ward","bomb"]
var scene=""
var final_boss_run=0
var settings_db={}
var conf={}
var families={}
var accents={}
var tracks:Dictionary={}
var score="renewal"
var jingle=false
var calm=false
var preview=""
var fight_id=0
var cut_left=0.
var strike_left=0.
var muffle=0.
var muffler:AudioEffectLowPassFilter
var muffler_at=-1
var fetch_wait=1.6
var meter
var voices=[]
var seen:Dictionary={}
var bank={}
var last_variants={}
var rolls={}
var enabled=true
var resumed=true
var app
var current_time=.0
var duck=.0
var rng=RandomNumberGenerator.new()
var master=-1
var music=-1
var effects=-1
var arena=-1
var hold_menu=.0
var duck_target=.0
var last_watch=.0
var limit=19
var plays=0
var rejects=0
var high_water=0
var contacts=[]
var last_strength=0
var timbre={}
var chatter=0.
var missing:Dictionary={}
var dormant=false

func bind(host):
	app=host
	name="Conductor"
	master=AudioServer.get_bus_index("Master")
	music=AudioServer.get_bus_index("Music")
	effects=AudioServer.get_bus_index("Effects")
	arena=AudioServer.get_bus_index("Arena")
	for k in PITCH_FAMILIES:
		for id in PITCH_FAMILIES[k]:families["shot_"+id]=k
	# Keep the release and its landing in the same register. Rigid,
	# icy projectiles crack higher than a thrown boulder or fireball.
	var pitch={"cut":1.04,"bolt":.993,"dust":1.055,"pin":1.088,"ash":.863,"ember":.904,"rime":1.14,"drop":.957,"twig":1.11,"electric":1.06,"comet":.91,"petal":1.17}
	for id in Almanac.H:
		var attack=families.get("shot_"+Almanac.H[id].attack,"")
		timbre[id]=pitch.get(attack,1.)
	for k in FAMILIES:
		for kind in FAMILIES[k]:accents[kind]=k
	conf=Almanac.read_table("cues")
	rng.randomize()
	if music>=0:
		# 일시 정지와 컷인 동안 배경음악을 벽 너머 소리처럼 먹먹하게 만든다.
		muffler=AudioEffectLowPassFilter.new()
		muffler.cutoff_hz=20000.
		muffler.resonance=.42
		AudioServer.add_bus_effect(music,muffler)
		muffler_at=AudioServer.get_bus_effect_count(music)-1
		AudioServer.set_bus_effect_enabled(music,muffler_at,false)
	choose_score(app.prefs.get_value("audio","score","renewal"))
	for k in conf:
		bank[k]=load("res://audio/cues/"+k+".wav")
		if conf[k].has("alternates"):rolls[k]=[k]+conf[k].alternates
	for k in VARIANTS:rolls[k]=[k+"0",k+"1",k+"2",k+"3"]
	for i in 19:
		voices.append({"p":player("Voice%02d"%i,"Interface"),"key":"","group":"","priority":0,"at":.0,"duck":.0})
	apply_settings()

func player(label,bus):
	var p=AudioStreamPlayer.new()
	p.bus=bus
	p.volume_db=-72.
	p.name=label
	add_child(p)
	return p

## 배경음악 묶음을 바꾼다. 이전 곡은 바로 내리고 새 곡은 필요할 때 불러온다.
func choose_score(id):
	if not SCORES.has(id):id="renewal"
	if tracks and id==score:return
	for key in tracks:
		tracks[key].player.stop()
		tracks[key].player.queue_free()
	tracks.clear()
	score=id
	jingle=false
	preview=""
	last_watch=0.
	for key in SCORES[id]:
		var data=SCORES[id][key]
		tracks[key]={"player":player("BGM_"+key,"Music"),"gain":0.,"at":0.,"offset":data.gain,"rise":data.rise,"path":"res://audio/"+data.file,"ready":false,"asked":false,"loop":data.get("loop",-1.)}
	fetch_wait=1.6

## 곡 파일은 다른 스레드에서 읽는다. 준비되기 전에는 재생을 미룬다.
func ready_track(key) -> bool:
	var t=tracks[key]
	if t.ready:return true
	if not t.asked:
		t.asked=ResourceLoader.load_threaded_request(t.path)==OK
		return false
	var state=ResourceLoader.load_threaded_get_status(t.path)
	if state==ResourceLoader.THREAD_LOAD_LOADED:
		var stream=ResourceLoader.load_threaded_get(t.path)
		if stream is AudioStreamOggVorbis:
			stream.loop=t.loop>=0.
			stream.loop_offset=maxf(0.,t.loop)
		t.player.stream=stream
		t.ready=true
	return t.ready

func apply_settings():
	enabled=app.store.value.settings.sound
	limit=13 if app.low else 19
	var tunes=clampf(float(app.prefs.get_value("audio","music",60))*.01,0.,1.)
	var fx=clampf(float(app.prefs.get_value("audio","effects",80))*.01,0.,1.)
	settings_db={"music":tunes,"effects":fx}
	if music>=0:
		AudioServer.set_bus_volume_db(music,linear_to_db(maxf(.00001,pow(tunes,1.35))))
		AudioServer.set_bus_mute(music,not enabled or tunes==0.)
	if effects>=0:
		AudioServer.set_bus_volume_db(effects,linear_to_db(maxf(.00001,pow(fx,1.35))))
		AudioServer.set_bus_mute(effects,not enabled or fx==0.)
	if not enabled or not fx:
		contacts.clear()
		chatter=.0
		for v in voices:
			if v.p.playing:v.p.stop()
	if not enabled or not tunes:
		for key in tracks:rest(key)

func rest(key):
	var track=tracks[key]
	if track.player.playing:
		track.at=0. if key=="result" else track.player.get_playback_position()
		track.player.stop()
	track.gain=.0

func suspend(value):
	if value==dormant:return
	dormant=value
	contacts.clear()
	chatter=.0
	for k in tracks:tracks[k].player.stream_paused=value
	for slot in voices:
		if slot.p.playing:
			if value:slot.p.stop()

func track_for(fight):
	# 음악 감상에서 고른 곡이 먼저다. 전투를 멈추고 설정에서 들어와도 들린다.
	if preview and preview in tracks:return preview
	if not fight:
		final_boss_run=0
		return menu_track()
	var s=fight.s
	if fight.get_instance_id()!=fight_id:
		fight_id=fight.get_instance_id()
		jingle=false
		for key in FIELD_TRACKS:
			if key in tracks:tracks[key].at=0.
	# Silence the backing track under the final cadence. A new battle
	# downbeat after the boss falls would mask both the leak and the award.
	if s.phase in ["victory","defeat"]:return "outcome"
	var last=not s.endless and s.wave==fight.last_wave(s.mode)
	var renewal=score=="renewal"
	var great="boss"
	if renewal and (s.mode=="monthly" or last and s.mode=="main" and int(s.chapter)%9==8):great="final"
	if s.enemies.any(func(e):return e.get("boss")):
		if last:final_boss_run=fight_id
		return great
	if last and final_boss_run==fight_id:return great
	if not renewal:return "battle"
	if s.mode=="monthly":return "final"
	if s.mode!="main":return "challenge"
	return "battle1" if s.chapter<18 else "battle2"

func menu_track():
	if score!="renewal":return "lobby"
	if jingle:return "result"
	var top=app.top()
	var here=app.base.page_id if is_instance_valid(app.base) else ""
	if top and top.page_id=="splash":return "title"
	if top and top.page_id=="reveal" or here=="summon":return "summon"
	if here=="garden" or calm or not app.bright:return "lobby_night"
	return "lobby"

## 결과 화면이 열릴 때 부른다. 이기면 승리 곡을 한 번 들려주고, 지면 차분한 곡으로 바꾼다.
func conclude(won):
	jingle=won and score=="renewal" and enabled and settings_db.get("music",0.)>0.
	calm=not won
	if jingle:tracks.result.at=0.
	last_watch=0.

## 음악 감상 화면의 막대그래프. 분석기는 그 화면이 처음 열릴 때만 붙인다.
func loudness(low,high) -> float:
	if music<0:return 0.
	if not meter:
		AudioServer.add_bus_effect(music,AudioEffectSpectrumAnalyzer.new())
		meter=AudioServer.get_bus_effect_instance(music,AudioServer.get_bus_effect_count(music)-1)
	return meter.get_magnitude_for_frequency_range(low,high).length()

func progress(key) -> float:
	var t=tracks.get(key)
	if not t or not t.ready or not t.player.playing:return 0.
	return clampf(t.player.get_playback_position()/maxf(.1,t.player.stream.get_length()),0.,1.)

## 음악 감상 화면에서 고른 곡. 빈 문자열이면 원래 흐름으로 돌아간다.
func listen(key):
	preview=key
	if key in tracks:tracks[key].at=0.
	last_watch=0.

func _process(dt):
	if not enabled or not app:return
	if app.suspended!=dormant:suspend(app.suspended)
	if dormant:return
	current_time+=dt
	chatter*=exp(-dt*3.4)
	hold_menu=maxf(.0,hold_menu-dt)
	last_watch-=dt
	if last_watch<=0. or (app.run and app.complete_wait>=0. and scene!="outcome"):
		last_watch=.068
		scene=track_for(app.run)
		var top=app.top()
		if top:
			if top.page_id=="splash" and score!="renewal":scene=""
			if preview and not app.stack.any(func(n):return n.page_id=="jukebox"):preview=""
			var receipt=app.stack.any(func(n):return n.page_id=="result")
			if not receipt and (jingle or calm):
				jingle=false
				calm=false
			if tracks.has("result") and tracks.result.ready and tracks.result.gain>=1. and not tracks.result.player.playing:
				jingle=false
				if preview=="result":
					preview=""
					for page in app.stack:
						if page.page_id=="jukebox":page.refresh()
			duck_target=0. if preview else -6.5 if app.paused else 0. if jingle else -5.8 if top.page_id in ["reveal","arrival"] else -4. if top.page_id=="result" else -3.2 if app.run and app.stack else 0.
	if settings_db.music>0.:
		mix_music(dt)
		blanket(dt)
		fetch_wait-=dt
		if fetch_wait<=0.:
			fetch_wait=.45
			for key in tracks:
				if not tracks[key].ready:
					ready_track(key)
					break
	for slot in voices:
		if slot.duck>0.:
			slot.duck-=dt
			slot.p.volume_db-=dt*230.
			if slot.duck<=0.:slot.p.stop()

func mix_music(dt):
	cut_left=maxf(0.,cut_left-dt)
	strike_left=maxf(0.,strike_left-dt)
	var focus=minf(duck_target,-6.5 if strike_left>0. else -5.5 if cut_left>0. else -3.7 if hold_menu>.0 else .0)
	duck=lerpf(duck,focus,1.-exp(-dt*(12. if duck>focus else 9. if app.run else 3.7)))
	var arriving=tracks.get(scene)
	var waiting=arriving!=null and not arriving.ready and not ready_track(scene)
	# 새 곡이 짧게 치고 들어오면 앞 곡도 그만큼 빨리 비켜 준다.
	var leave=.39 if scene=="outcome" else .74 if score!="renewal" and (scene=="boss" or tracks.has("boss") and tracks.boss.gain>0.) else clampf(arriving.rise*4. if arriving else 1.,.45,1.1)
	for key in tracks:
		var track=tracks[key]
		var p=track.player
		var next=key==scene and track.ready
		if next and not p.playing and not (key=="result" and track.gain>=1.):
			p.volume_db=-76.
			p.play(clampf(track.at,0.,maxf(0.,p.stream.get_length()-.015)))
		# 이어서 흐르는 곡은 조금 더 천천히 들어온다.
		var length=(track.rise if track.at<=0. else maxf(track.rise,.55)) if next else leave
		if not next and waiting and key!=scene:continue
		track.gain=move_toward(track.gain,1. if next else .0,dt/maxf(.02,length))
		if track.gain<=0.:
			if p.playing:rest(key)
			continue
		p.volume_db=track.offset+linear_to_db(sin(PI*.5*track.gain))+duck

func blanket(dt):
	if muffler_at<0:return
	var want=0. if preview else .8 if cut_left>0. else 1. if app.paused else .42 if app.run and app.stack else 0.
	muffle=lerpf(muffle,want,1.-exp(-dt*(16. if want>muffle else 7.)))
	var on=muffle>.012
	if AudioServer.is_bus_effect_enabled(music,muffler_at)!=on:AudioServer.set_bus_effect_enabled(music,muffler_at,on)
	if on:muffler.cutoff_hz=20000.*pow(620./20000.,muffle)

func take(g,priority):
	var cap=TRIMS[g]
	if limit<19:cap=maxi(1,cap-1)
	var running=0
	var used=0
	var first=null
	var cheap=null
	var same=null
	for slot in voices:
		if not slot.p.playing:
			if first==null:first=slot
			continue
		running+=1
		if slot.group==g:
			used+=1
			if not same or slot.priority<same.priority or slot.priority==same.priority and slot.at<same.at:same=slot
		if not cheap or slot.priority<cheap.priority or slot.priority==cheap.priority and slot.at<cheap.at:cheap=slot
	if used>=cap:
		if not same or same.priority>priority or current_time-same.at<.048:return null
		return same
	if first and running<limit:
		high_water=maxi(high_water,running+1)
		return first
	return cheap if cheap and cheap.priority<priority else null

func play(key,x=360.,level=1.,tune=1.):
	if not enabled or not settings_db.effects or dormant or app.suspended:return
	if key in CONTACT:
		if not contacts:resolve_contacts.call_deferred()
		contacts.append([key,x,level,tune])
		return
	voice_on(families.get(key,key),x,level,tune)

func resolve_contacts():
	var n=contacts.size()
	if n==0:return
	if not enabled or not settings_db.effects or dormant or app.suspended:
		contacts.clear()
		return
	# Keep the material of the dominant contact. Average the leading
	# contacts' positions only. A simultaneous lethal hit retains the crit.
	var top=0
	var sum_x=0.
	var votes=0
	var cue
	for item in contacts:
		var tier=CONTACT[item[0]]
		if tier>top:
			sum_x=0.
			votes=0
			top=tier
			cue=item
		if tier==top:
			votes+=1
			sum_x+=item[1]
	contacts.clear()
	rejects+=n-1
	var punch=1.+minf(.17,.048*(n-1))
	voice_on(cue[0],sum_x/votes,cue[2]*punch,cue[3])

func voice_on(id,x,level,tune):
	var real=rolls[id][0] if id in rolls else id
	if not conf.has(real):
		if not missing.has(real):
			missing[real]=true
			push_warning("Unmapped audio cue: "+real)
		return
	var data=conf[real]
	var group=data.group
	var at=current_time*1000.
	if at-seen.get(id,-10000.)<data.gap:
		rejects+=1
		return
	var spacing=at-seen.get(group,-10000.)
	var strength=CONTACT.get(id,0)
	var breathing=81. if strength<3 else 73.
	if strength>last_strength:breathing=28. if strength==4 else 52.
	if (group=="shots" and spacing<93.) or (group=="strikes" and spacing<breathing):
		rejects+=1
		return
	var voice=take(group,data.priority)
	if not voice:
		rejects+=1
		return
	# Advance a variation only for a note that actually plays. Capped
	# voices and throttled calls must never cause an immediate repeat.
	if id in rolls:
		var pool=rolls[id]
		var n=pool.size()
		var index=(int(last_variants[id])+rng.randi_range(1,n-1))%n if id in last_variants and n>1 else rng.randi_range(0,n-1)
		real=pool[index]
		data=conf[real]
		last_variants[id]=index
	seen[id]=at
	seen[group]=at
	plays+=1
	var player_=voice.p
	if player_.playing:player_.stop()
	if group in ["hero","danger"]:
		player_.bus="Lead"
		if data.priority>=6:hold_menu=maxf(hold_menu,.72 if id in ["crown","reach_all","reach_team","reach_zone"] else .46)
	elif group=="interface":player_.bus="Interface"
	else:player_.bus="West" if x<BOARD*.32 else "East" if x>BOARD*.68 else "Arena"
	voice.at=current_time
	voice.priority=data.priority
	voice.group=group
	voice.key=real
	voice.duck=.0
	player_.stream=bank[real]
	player_.pitch_scale=clampf(tune*(1.+rng.randf_range(-data.detune,data.detune)),.62,1.71)
	var extra=.0
	if id in ["move","lift","exchange"] and spacing<89.:
		extra-=1.7 if id=="lift" else .78
	elif id.begins_with("merge") and spacing<138.:
		extra-=1.34
	if group in ["shots","strikes"]:
		if group=="strikes":
			last_strength=strength
			chatter=minf(6.,chatter+1.)
		# Pull repeated low-priority contacts back gradually. Leave the
		# opening attack and the warning/lead bus at their full dynamics.
		var density=smoothstep(1.44,4.36,chatter)
		var running=1.-smoothstep(95.,235.,spacing)
		if strength==4:
			extra-=density*1.64+running*1.02
		elif group=="shots":
			extra-=density*1.94+1.13*running
		else:
			extra-=density*3.08+3.57*running
			if strength==2 and spacing>265.:extra+=.73
		if hold_menu>.0:extra-=5.4 if strength!=4 else 3.8
		# 같은 소리가 기관총처럼 들리지 않게 크기를 조금씩 흔든다.
		extra+=rng.randf_range(-1.7,.3)
	player_.volume_db=data.gain+extra+linear_to_db(clampf(level,.01,1.21))
	player_.play()

## 필살기 컷인이 화면을 가르는 소리
func reveal_cut(event):
	cut_left=maxf(cut_left,event.get("lead",0.))
	# 동료마다 칼끝의 높이가 조금씩 다르다.
	play("cutin" if event.tier>=3 else "cutin_sr",360.,1.,.93+.02*(hash(event.id)%8))

func cast(event):
	var volume=(1. if event.manual else .81)*sqrt(event.amount)
	var rise=clampf(.295/maxf(.16,event.peak),.72,1.54)
	if not app.reduced:play("rising",event.origin.x,volume,rise)
	if event.kind in accents:play(accents[event.kind],event.origin.x,.91*volume)
	if app.reduced:
		play(event.voice,event.main.x,volume)
		impact(event)
		if event.reach=="team":team_rise(event)

## 필살기가 꽂히는 순간. 누구에게 닿는지 소리로도 구분되게 한다: 아군 강화는 치달아 오르는 하프와 화음,
## 모든 적은 양옆으로 굴러가는 파도, 범위는 단단한 폭발, 단일은 얇고 날카로운 일격. UR은 관현악 합주를 한 번 더한다.
const REACH_LEVEL=[.52,.62,.8,1.]
const REACH_LEAD=.33
const REACH_CUE={"all":"reach_all","zone":"reach_zone","one":"reach_one","pick":"reach_one"}
# 꽂히는 순간이 따로 오는 필살기. 전장의 타격 사건에서 strike()를 직접 부른다.
const LATER=["ultimate_breath","crush","dream","applebomb"]
# 불길하고 무거운 UR은 단조 합주로 맺는다.
const GRIM=["inferno","execute","dividend","venomplague","crush","rewind","singularity","fortune","ice_court"]

func impact(event):
	if not event.kind in LATER:strike(event.reach,event.tier,event.main.x,1. if event.manual else .72,true,event.kind in GRIM)

func strike(reach,tier,x,level=1.,finale=true,grim=false):
	if REACH_CUE.has(reach):play(REACH_CUE[reach],x,REACH_LEVEL[tier]*level)
	if finale and tier>=3:play("crown_dark" if grim else "crown",360.,level)
	if tier>=2 or level>=1.:strike_left=.62 if tier>=3 else .44

func team_rise(event):
	play("reach_team",360.,REACH_LEVEL[event.tier]*(1. if event.manual else .72))

func skip_reveal():
	for v in voices:
		if v.p.playing and (v.key in ["rise","meteor","gate"] or v.key.begins_with("join_")):v.duck=.071

func silence():
	enabled=false
	contacts.clear()
	set_process(false)
	for slot in voices:
		slot.p.stop()
		slot.p.stream=null
	for key in tracks:
		rest(key)
		tracks[key].player.stream=null
	if muffler_at>=0:
		if meter:AudioServer.remove_bus_effect(music,AudioServer.get_bus_effect_count(music)-1)
		AudioServer.remove_bus_effect(music,muffler_at)
		meter=null
		muffler_at=-1
	bank.clear()

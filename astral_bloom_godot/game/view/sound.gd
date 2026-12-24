extends Node
var bank={}
var stream_a=AudioStreamPlayer.new()
var stream_b=AudioStreamPlayer.new()
var players=[]
var timeline=0.
var mix_lanes=[]
var accents=[]
var solo=0
var voices=JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
var previous_bullets=0
var impact_muffle=0.
var last={}
var song=""
var target_db=-11.0
var mix
var duck=0.
var cursor=0
var muted=false
var paused=false
var fade=0.
var filter=AudioEffectLowPassFilter.new()
var limit=AudioEffectLimiter.new()
var bus=0
# Durations and gaps in milliseconds, kept independent of the audio mute state.
const HAPTICS={"hurt":[70,40,110],"bomb":[35],"spellBreak":[20,30,20],"bossDefeated":[60,50,60,50,140],"sentinelDefeated":[40,30,60],"elite":[18]}
var touches=[]

# The web edition's own effects and songs, rendered one by one from its sound engine: a band that
# drives, dry hits, long booms, and impacts that push the music down so they land.
# name: [gap between two, pitch varies, how far the music drops, for how long]
const FEEL={"shot":[.075,1],"shotheavy":[.09,0],"shotlaser":[.075,1],"hit":[.05,1],"hitheavy":[.05,0],"bossHit":[.06,1],"kill":[0.,1],"killbig":[0.,1,.5,.12],"killboss":[0.,0,.15,.85],"enemyShot":[.085,1],"graze":[.045,1],"cancel":[0.,0],"star":[.05,0],"power":[0.,0],"pickup":[0.,0],"powerup":[0.,0],"hurt":[0.,0,.12,.5],"barrier":[0.,0],"barrierBreak":[0.,0],"bomb":[0.,0,.25,1.1],"warning":[0.,0],"sentinel":[0.,0],"bossStart":[0.,0],"spellDeclare":[0.,0,.4,.6],"spellBreak":[0.,0],"spellPerfect":[0.,0],"bonusFailed":[0.,0],"laserFire":[0.,0,.6,.3],"charge":[.2,0],"hazardslam":[.07,0,.5,.15],"hazardbeam":[.07,0],"hazard":[.07,0],"danger":[0.,0],"curseBurst":[0.,0],"bell":[.08,1],"ward":[0.,0],"zone":[0.,0],"bounce":[.06,1],"roomClear":[0.,0],"sentinelDefeated":[0.,0,.15,.55],"bossDefeated":[0.,0,.15,1.1],"boombig":[0.,0,.15,.5],"boomsmall":[.05,0],"boom":[0.,0,.4,.2],"chime":[.07,1],"echo":[0.,0],"flare":[0.,0],"lock":[0.,0],"lullaby":[0.,0],"pop":[.05,1],"roar":[0.,0,.3,.6],"slash":[.04,1],"slashheavy":[.04,1],"tick":[.03,1],"whoosh":[.08,0],"zap":[0.,0]}
const LADDER=[0,2,4,7,9,12,14,16,19,21,24,26,28,31,33]
var feel_on=false
var feel_bank={}
var feel_last={}
var feel_voice=AudioStreamPlayer.new()
var level=1.
var dip=1.
var dip_until=0.
var ladder=0
var ladder_until=0.

func haptic_for(e):
	if e.type=="kill" and (e.get("elite") or e.get("miniboss")):return "elite"
	return e.type if HAPTICS.has(e.type) else ""

func pulse_pattern(kind,stamp):
	touches.clear()
	var span=HAPTICS[kind]
	for i in span.size():
		if i%2==0:touches.append([stamp,span[i]])
		stamp+=span[i]

func advance_haptics(stamp,play):
	if not mix.vibration:
		touches.clear()
		return 0
	var duration=0
	while touches and stamp>=touches[0][0]:
		var p=touches.pop_front()
		if stamp-p[0]<p[1]+50:duration=p[1]
	if play and duration>0:Input.vibrate_handheld(duration)
	return duration

func _ready():
	AudioServer.add_bus()
	bus=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"Score")
	filter.cutoff_hz=18800
	AudioServer.add_bus_effect(bus,filter)
	limit.ceiling_db=-1
	AudioServer.add_bus_effect(0,limit)
	for s in [stream_a,stream_b]:
		add_child(s)
		s.bus="Score"
		s.volume_db=-70
	add_feel_voice()
	for i in 5:
		AudioServer.add_bus()
		var b=AudioServer.bus_count-1
		var pan=AudioEffectPanner.new()
		pan.pan=(i-2)*.28
		var name2="Stage%d"%i
		AudioServer.set_bus_name(b,name2)
		AudioServer.add_bus_effect(b,pan)
		mix_lanes.append(name2)
	for i in 24:
		var p=AudioStreamPlayer.new()
		add_child(p)
		if i<17:players.append(p)
		else:accents.append(p)
	for key in ["click","back","pickup","graze","go","bloom","perfect","clear","relic","fail","heal","hit","shot","ice","spark","beam","charge","slash","burst","heavy","hurt","warning","freeze","nova","needle","ember","bough","quartz","chimeglass","velvet","watch","foe","ricochet","armour","sunshot","sweep","rift","unfold","flareup","danger"]:
		bank[key]=load("res://audio/"+key+".wav")

func add_feel_voice():
	AudioServer.add_bus()
	var b=AudioServer.bus_count-1
	AudioServer.set_bus_name(b,"Feel")
	var press=AudioEffectCompressor.new()
	press.threshold=-16.
	press.ratio=4.
	press.attack_us=3000.
	press.release_ms=160.
	press.gain=12.
	AudioServer.add_bus_effect(b,press)
	feel_voice.stream=AudioStreamPolyphonic.new()
	feel_voice.stream.polyphony=64
	feel_voice.bus="Feel"
	add_child(feel_voice)
	for key in FEEL:feel_bank[key]=load("res://audio/feel/"+key+".wav")

func song_file(key):
	var path="res://audio/feel/"+key+".ogg"
	return load(path if feel_on and ResourceLoader.exists(path) else "res://audio/"+key+".ogg")

# Swap engines without losing the beat: both editions of a song are the same length.
func set_feel(value):
	if feel_on==value:return
	feel_on=value
	AudioServer.set_bus_send(bus,"Feel" if value else "Master")
	level=1.
	dip=1.
	if song and stream_a.playing:
		var at=stream_a.get_playback_position()
		stream_a.stream=song_file(song)
		stream_a.play(at)

func feel_sfx(key,pitch=1.):
	var row=FEEL[key]
	if muted or timeline-feel_last.get(key,-9.)<row[0]:return
	feel_last[key]=timeline
	if not feel_voice.playing:feel_voice.play()
	feel_voice.get_stream_playback().play_stream(feel_bank[key],0.,0.,pitch*(randf_range(.94,1.06) if row[1] else 1.))
	if row.size()>2:
		dip=row[2]
		dip_until=timeline+row[3]

func feel_event(e):
	var k=e.type
	match k:
		"shot":k="shotheavy" if e.get("heavy") or e.get("weapon","") in ["lance","nightfall","darkglass"] else ("shotlaser" if e.get("weapon","")=="laser" else "shot")
		"hit":k="hitheavy" if e.get("heavy") else "hit"
		"kill":k="killboss" if e.get("boss") else ("killbig" if e.get("elite") or e.get("miniboss") else "kill")
		"heal","revived":k="powerup"
		"pickup":k="power" if e.get("item","")=="power" else "pickup"
		"starCollect":
			if timeline-feel_last.get("star",-9.)<FEEL.star[0]:return
			if timeline>ladder_until:ladder=0
			ladder_until=timeline+.5
			ladder=mini(14,ladder+1)
			feel_sfx("star",pow(2.,(LADDER[ladder]-LADDER[1])/12.))
			return
		"spellBreak":k="spellPerfect" if e.get("bonus",0)>0 else "spellBreak"
		"stage":k="bossStart"
		"chime":k="bell"
		"hazardFire":k="hazardslam" if e.get("style","") in ["crack","slam"] else ("hazardbeam" if e.get("style","") in ["beam","pillar"] else "hazard")
		"sfx":
			k=e.name
			if k=="boom":k="boombig" if e.get("big") else ("boomsmall" if e.get("small") else "boom")
			elif k=="slash" and e.get("heavy",true)!=false:k="slashheavy"
	if k=="hurt":impact_muffle=.5
	if k=="lullaby":impact_muffle=2.6
	if FEEL.has(k):feel_sfx(k)

func play_song(key):
	if key==song:return
	song=key
	var tmp=stream_a
	stream_a=stream_b
	stream_b=tmp
	stream_a.stop()
	stream_a.stream=song_file(key)
	stream_a.volume_db=-56
	if not muted and mix.music:stream_a.play()

func sync(settings):
	mix=settings
	muted=not settings.sound
	if muted:
		for p in players+accents:p.stop()
	if muted or not mix.music:
		stream_a.stop()
		stream_b.stop()
	elif song and not stream_a.playing:stream_a.play()

func _process(dt):
	if not mix:return
	if touches:advance_haptics(Time.get_ticks_msec(),true)
	timeline+=dt
	impact_muffle=maxf(0.,impact_muffle-dt)
	duck=max(0,duck-dt*2.25)
	level=lerpf(level,dip,1.-exp(-dt/.01)) if timeline<dip_until else lerpf(level,1.,1.-exp(-dt/.18))
	filter.cutoff_hz=lerpf(filter.cutoff_hz,1100 if paused else ((650 if feel_on else 2400) if fade>0 or impact_muffle>0 else 18400),min(1.,dt*12))
	if feel_on:stream_a.volume_db=linear_to_db(maxf(.001,level))-(9 if paused else 0)
	else:stream_a.volume_db=move_toward(stream_a.volume_db,target_db-11*duck-(9 if paused else 0),dt*86)
	if stream_b.playing:
		stream_b.volume_db-=dt*52
		if stream_b.volume_db< -48:stream_b.stop()

func shutdown():
	touches.clear()
	muted=true
	set_process(false)
	feel_bank.clear()
	for p in players+accents+[stream_a,stream_b,feel_voice]:
		p.stop()
		p.stream=null
	bank.clear()

func sfx(key,gain=-8,pitch=1.,interval=.0,pan=0.,accent=false):
	if muted or not bank.has(key):return
	if timeline-last.get(key,-100.)<interval:return
	last[key]=timeline
	var p
	if accent:
		solo=(solo+1)%accents.size()
		p=accents[solo]
	else:
		cursor=(cursor+1)%players.size()
		p=players[cursor]
	p.stream=bank[key]
	p.volume_db=gain
	p.pitch_scale=pitch
	p.bus=mix_lanes[clampi(roundi(2.+pan*2.),0,4)]
	p.play()

func gunfire(n):
	if n>previous_bullets+2 and not feel_on:sfx("foe",-25. if n<90 else -22.,randf_range(.94,1.06),.124)
	previous_bullets=n

func event(e):
	var k=e.type
	if feel_on:
		feel_event(e)
		if mix.vibration and OS.has_feature("mobile") and haptic_for(e)!="":
			pulse_pattern(haptic_for(e),Time.get_ticks_msec())
			advance_haptics(Time.get_ticks_msec(),true)
		return
	if k=="sfx":k=e.name
	var delta=randf_range(.951,1.049)
	match k:
		"shot":
			var v=voices.get(e.get("weapon",""),["shot",1,-21,.078])
			sfx(v[0],v[2],v[1]*delta,v[3])
		"hit":sfx("hit",-17 if e.get("heavy") else -21,delta,.058)
		"tick","lock":sfx("watch",-17,delta*1.17,.11)
		"bossHit":sfx("armour",-20,delta,.069)
		"kill":
			var big=e.get("elite") or e.get("miniboss") or e.get("boss")
			var x=e.get("x",225.)
			sfx("rift" if big else "burst",-7 if big else -13,delta,.056,(x-225.)/225.,big)
			if big:duck=maxf(duck,.54)
		"charge","ward":sfx("charge",-15,1,.35)
		"slash","cut","whoosh":sfx("slash",-9 if e.get("heavy") or e.get("big") else -13,delta,.116)
		"chime","zap","heal","powerup","barrier","revived":sfx("heal",-10,delta,.135)
		"laserFire":sfx("sweep",-12,delta,.18,0.,true)
		"hazardFire","curseBurst":sfx("rift",-13,delta,.15)
		"bounce","echo":sfx("ricochet",-17,delta,.114)
		"zone","flare":sfx("spark",-14,delta,.26)
		"laser","beam","spark":sfx("beam",-16,delta,.2)
		"ice","snow":sfx("ice",-14,delta,.14)
		"graze":sfx("graze",-16,delta,.13)
		"pickup","collect","cancel","starCollect","pop":sfx("pickup",-18,delta,.1)
		"bomb":
			sfx("flareup",-7,1.,.16,0.,true)
			sfx("bloom",-9,.95,.17,.16,true)
			sfx("heavy",-9,.8,.12,0.,true)
			duck=1.
		"warning","sentinel":sfx("warning",-10,1,.5,0.,true)
		"bossStart","stage":sfx("heavy",-12,1.,.42,0.,true)
		"danger","bonusFailed":sfx("danger",-13,1.,.32)
		"spellDeclare":
			sfx("unfold",-8,1.,.41,0.,true)
			duck=.78
		"spellBreak","sentinelDefeated":
			sfx("heavy",-7,1.,.32,0.,true)
			if not e.get("failed"):sfx("perfect",-7,1.,.32,0.,true)
			else:sfx("rift",-9,1.1,.15)
			duck=.97
		"roomClear","bossDefeated":sfx("clear",-8,1.,1.,0.,true)
		"hurt","barrierBreak":
			sfx("hurt" if k=="hurt" else "quartz",-6,1.,.24,0.,true)
			impact_muffle=.39
			duck=1.
		"boom","roar","explosion":sfx("heavy",-10,delta,.2)
		"lullaby","rewind":sfx("freeze",-9)
	var cue=haptic_for(e)
	if mix.vibration and OS.has_feature("mobile") and cue!="":
		var stamp=Time.get_ticks_msec()
		pulse_pattern(cue,stamp)
		advance_haptics(stamp,true)


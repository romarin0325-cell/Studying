extends Node
## Musical continuity and voice budgeting. Prioritisation never consumes a
## gameplay RNG value. Real play time drives cooldowns, even at double speed.
const Almanac=preload("res://core/almanac.gd")
const BOARD=720.
const MAIN_TRACKS={"lobby":-1.4,"battle":-1.9,"boss":-1.6}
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
	for key in MAIN_TRACKS:
		var music_player=player("BGM_"+key,"Music")
		var src="res://audio/"+key+".wav"
		music_player.stream=load(src)
		tracks[key]={"player":music_player,"gain":0.,"at":0.,"offset":MAIN_TRACKS[key]}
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
	var score=tracks[key]
	if score.player.playing:
		if key=="lobby":score.at=score.player.get_playback_position()
		score.player.stop()
	score.gain=.0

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
	if not fight:
		final_boss_run=0
		return "lobby"
	var s=fight.s
	# Silence the backing track under the final cadence. A new battle
	# downbeat after the boss falls would mask both the leak and the award.
	if s.phase in ["victory","defeat"]:return "outcome"
	var last=not s.endless and s.wave==fight.last_wave(s.mode)
	if s.enemies.any(func(e):return e.get("boss")):
		if last:final_boss_run=fight.get_instance_id()
		return "boss"
	if last and final_boss_run==fight.get_instance_id():return "boss"
	return "battle"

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
			if top.page_id=="splash":scene=""
			duck_target=-6.5 if app.paused else -5.8 if top.page_id in ["reveal","result","arrival"] else -3.2 if app.run and app.stack else 0.
	if settings_db.music>0.:
		mix_music(dt)
	for slot in voices:
		if slot.duck>0.:
			slot.duck-=dt
			slot.p.volume_db-=dt*230.
			if slot.duck<=0.:slot.p.stop()

func mix_music(dt):
	var focus=minf(duck_target,-3.7 if hold_menu>.0 else .0)
	duck=lerpf(duck,focus,1.-exp(-dt*(12. if duck>focus else 3.7)))
	for key in tracks:
		var score=tracks[key]
		var p=score.player
		var next=key==scene
		var length=.39 if scene=="outcome" else .74 if key=="boss" or scene=="boss" else 1.08
		if next and not p.playing:
			p.volume_db=-76.
			p.play(minf(score.at,p.stream.get_length()-.015))
		score.gain=move_toward(score.gain,1. if next else .0,dt/length)
		if score.gain<=0.:
			if p.playing:rest(key)
			continue
		p.volume_db=score.offset+linear_to_db(sin(PI*.5*score.gain))+duck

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
		if data.priority>=6:hold_menu=maxf(hold_menu,.46)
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
		if hold_menu>.0:extra-=3.9 if strength!=4 else 2.8
	player_.volume_db=data.gain+extra+linear_to_db(clampf(level,.01,1.21))
	player_.play()

func cast(event):
	var volume=(1. if event.manual else .81)*sqrt(event.amount)
	var rise=clampf(.295/maxf(.16,event.peak),.72,1.54)
	if not app.reduced:play("rising",event.origin.x,volume,rise)
	if event.kind in accents:play(accents[event.kind],event.origin.x,.91*volume)
	if app.reduced:play(event.voice,event.main.x,volume)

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
	bank.clear()

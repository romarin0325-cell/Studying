extends Node
## Isolated comparison mix. Lives entirely outside the player's audio library.
const PATH="res://dev/reference_audio/"
var song=AudioStreamPlayer.new()
var players=[]
var samples={}
var enabled=false
var song_key=""
var cursor=0
var cooldown=0.

func _ready():
	add_child(song)
	song.volume_db=2.1
	for j in 12:
		var p=AudioStreamPlayer.new()
		add_child(p)
		p.volume_db=0.
		players.append(p)
	for cue in ["light","heavy","kill","boss","power","pickup","graze","barrier","barrierBreak","hurt","heal","bomb","warning"]:
		samples[cue]=AudioStreamWAV.load_from_file(PATH+cue+".wav")

func set_score(on,index,boss):
	enabled=on
	if not on:
		song.stop()
		for p in players:p.stop()
		return
	var key=("card" if boss else "wave")+str(index)
	if key!=song_key:
		song.stop()
		song.stream=AudioStreamOggVorbis.load_from_file(PATH+key+".ogg")
		song.stream.loop=true
		song_key=key
	if not song.playing:song.play()
	cooldown=0.

func _process(dt):
	cooldown=maxf(0.,cooldown-dt)

func freeze(value):
	song.stream_paused=value
	for p in players:p.stream_paused=value

func event(e):
	if not enabled:return
	var cue=e.type
	match cue:
		"shot":
			if cooldown>0.:return
			cooldown=.15
			cue="heavy" if e.weapon in ["lance","melee","nightfall","darkglass"] else "light"
		"kill":cue="boss" if e.boss else "kill"
		"pickup":cue="power" if e.item=="power" else "pickup"
		"powerup","victory","bossDefeated":cue="heal"
	if not samples.has(cue):return
	var p=players[cursor]
	cursor=(cursor+1)%players.size()
	p.stream=samples[cue]
	p.play()

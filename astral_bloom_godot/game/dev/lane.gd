extends Node
## One independent flight, no campaign, no settlement, no disk access.
const Former=preload("res://dev/former.gd")
const Today=preload("res://dev/present_reference.gd")
const ClassicView=preload("res://dev/classic_view.gd")
var history
var older=false
var compositor
const Bench=preload("res://dev/bench.gd")
const Navigator=preload("res://dev/navigator.gd")
const RangeGame=preload("res://dev/range.gd")
const FIELD=preload("res://view/field.tscn")
const DT=1./60.
var ui
var archive
var art
var flare
var arena
var lens
var stage
var game
var side
var hero=0
var arm=0
var nav=Navigator.new()
var frames=0
var first_hit=-1
var damage=PackedFloat64Array()
var log_damage=[]
var manual_left=0
var cyclic=0


func bind(host,index):
	ui=host
	side=index
	archive=preload("res://state/archive.gd").new()
	archive.prefs=ui.ar.prefs
	art=preload("res://view/library.gd").new(archive)
	art.cache=ui.lib.cache
	art.paths=ui.lib.paths
	art.pending=ui.lib.pending
	flare=ui.flare
	arena=FIELD.instantiate()
	ui.add_child(arena)
	arena.material=arena.material.duplicate()
	lens=arena.get_node("Arena/Lens")
	stage=arena.get_node("Arena/Stage")
	stage.backdrop.material=stage.backdrop.material.duplicate()
	compositor=arena.material
	history=ClassicView.new()
	arena.get_node("Arena").add_child(history)
	history.bind(self)
	history.visible=false
	damage.resize(241)

func fit():
	var rect=ui.frameset[side]
	arena.position=(ui.safe.position+rect.position*ui.zoom).round()
	arena.size=(rect.size*ui.zoom).round()
	lens.zoom=Vector2.ONE*arena.size.x/450.
	lens.position=Vector2(225,450.)
	lens.force_update_scroll()

func precise():
	return false

func on_event(e):
	if older:
		history.feedback(e)
		if ui.listen==side:ui.early_score.event(e)
	else:
		stage.event(e)
		if ui.listen==side:ui.mixer.event(e)

func release():
	if not game:return
	if game.feedback.is_connected(on_event):game.feedback.disconnect(on_event)
	stage.g=null
	history.g=null
	game.release()
	game=null

func update_skin():
	archive.p.costumesEquipped={}
	var index=ui.skin[side]
	if index>=0:archive.p.costumesEquipped[str(hero)]=ui.d.COSTUMES[index].id

func start():
	release()
	var idx=ui.choice[side]
	hero=int(idx/2)
	arm=idx%2
	update_skin()
	frames=0
	first_hit=-1
	manual_left=0
	log_damage.clear()
	damage.fill(0.)
	nav=Navigator.new()
	var scene=ui.trial
	older=ui.comparison and side==0
	stage.visible=not older
	history.visible=older
	arena.material=null if older else compositor
	lens.offset=Vector2.ZERO
	if ui.comparison:
		art.prepare_stage(ui.zone)
		var args={"hero":hero,"weapon":arm,"stage":ui.zone,"height":900,"seed":ui.rng_seed,"mode":ui.mode_id()}
		game=Former.new(args) if older else Today.new(args)
		game.configure("wave" if scene==3 else ("card" if scene==4 else "still"),ui.zone,ui.card,ui.rank)
		game.feedback.connect(on_event)
		if older:
			history.begin(game)
			stage.dust.emitting=false
		else:
			stage.start(self,game)
			stage.paint(0.)
		set_paused(ui.stopped)
		return
	art.prepare_stage(ui.zone if scene>=3 else 0)
	if scene<3:
		game=Bench.shooting(hero,arm,ui.rank,"crowd" if scene==2 else "mid",ui.gap)
	elif scene==3:
		game=RangeGame.new({"hero":hero,"weapon":arm,"stage":ui.zone,"height":900,"seed":ui.rng_seed,"mode":ui.mode_id()})
		game.startStage(ui.zone,0)
		game.power=ui.rank
	else:
		game=Bench.setup_boss(hero,arm,ui.zone,ui.card,ui.rng_seed,ui.rank,ui.mode_id())
		game.player.y=690.
		game.player.targetY=690.
		game.player.invincible=1.7
	if game.weapon in ["melee","orbit"]:nav.prefer_y=.4
	game.feedback.connect(on_event)
	stage.start(self,game)
	stage.paint(0.)
	set_paused(ui.stopped)

func set_paused(hold):
	if not stage or older:return
	stage.dust.speed_scale=0. if hold else ui.SPEED[ui.rate]
	if stage.flash_tween and stage.flash_tween.is_valid():
		if hold:stage.flash_tween.pause()
		else:stage.flash_tween.play()

func command(pos):
	game.move(pos.x,pos.y)
	manual_left=90

func bloom():
	if not game:return false
	game.bombs=maxi(1,game.bombs)
	return game.bomb()

func tick():
	var g=game
	if not g:return
	frames+=1
	if ui.comparison:
		g.prepare(ui.rank)
		if manual_left>0:manual_left-=1
		elif ui.trial>=3 and ui.avoid:nav.move(g)
		else:g.move(225.,g.height-150.)
	else:
		g.power=ui.rank
		g.player.lives=3
		if manual_left>0:manual_left-=1
		elif ui.trial>=3 and ui.avoid:nav.move(g)
		else:g.move(225.,690.)
		if ui.trial==1:Bench.drive(g,frames*DT)
		if ui.trial<3:g.player.invincible=1.
		if ui.trial==4 and g.boss:
			if g.boss.cardTime+DT>=g.spell.time:
				g.declareCard(ui.card)
				g.boss.cardHp.fill(1.e9)
			g.boss.hp=1.e9
			g.boss.maxHp=1.e9
	g.update(DT)
	if g.stats.damage>0 and first_hit<0:first_hit=frames
	damage[frames%241]=g.stats.damage
	if frames%12==0:
		log_damage.append(dps())
		if log_damage.size()>72:log_damage.pop_front()
	if not ui.comparison and (g.finished or g.phase in ["clear","quiz","defeat","victory"]):
		cyclic+=1
		start()

func dps():
	var n=mini(240,frames)
	if n<=0:return 0.
	return (damage[frames%241]-damage[(frames-n)%241])*60./n

func present(dt):
	if game:
		if older:history.paint(dt)
		else:
			stage.paint(dt)
			if ui.listen==side:ui.mixer.gunfire(game.bullets.size())

func _exit_tree():
	if is_instance_valid(stage):release()

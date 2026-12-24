extends Control
const Archive=preload("res://state/archive.gd")
const Art=preload("res://view/library.gd")
const Sound=preload("res://view/sound.gd")
const Flight=preload("res://sim/engine.gd")
const Training=preload("res://sim/training.gd")
var rehearsing=false
@onready var ui=$Display
@onready var sky=$Sky
@onready var arena=$Flight
@onready var stage=$Flight/Arena/Stage
@onready var lens=$Flight/Arena/Lens
var archive=Archive.new()
var art
var sound=Sound.new()
var hero=0
var weapon=0
var stage_id=0
var random_pick=false
var flare
var game
var paused=false
var frame_held=false
var running=false
var age=0.
var seed_no=1471
var day=""
var start_id=0
var result_done=false
var event_queue=[]
var automation=false
var transition=false
var point=-9
var bomb_touch=-9
var start_pos=Vector2.ZERO
var last_pos=Vector2.ZERO
var pressed_at=0.
var motion=false
var slide=0.
var keys={}
var pad=preload("res://state/controller.gd").new()
func precise():return keys.has(KEY_SHIFT) or pad.precise()
var pointer_in=false
var last_mouse=Vector2(-100,-100)
var action_lock=false
var args=OS.get_cmdline_user_args()
var curtain=0.
var sheet=null
var overlay=null
var tutor=preload("res://state/tutor.gd").new()
var pick_before=[]
var seen_error=""
var feel_hint=false

func mark_boot(step):
	if args.has("boottrace"):print("BOOT ",Time.get_ticks_msec()," ",step)
func _ready():
	mark_boot("ready")
	automation=OS.has_feature("editor") and args.has("qa")
	var folder=ProjectSettings.globalize_path("res://../saves").simplify_path()
	if OS.has_feature("mobile") or not OS.has_feature("editor"):folder=OS.get_user_data_dir()
	if OS.has_feature("portable") and not OS.has_feature("editor"):
		folder=OS.get_executable_path().get_base_dir().path_join("../saves").simplify_path()
	if automation:folder=ProjectSettings.globalize_path("res://../work/qa-save")
	archive.load_file(folder)
	add_child(tutor)
	tutor.bind(archive)
	hero=int(archive.prefs.hero)
	if not archive.available(hero):hero=archive.available_today()[0]
	random_pick=archive.prefs.random
	mark_boot("archive")
	art=Art.new(archive)
	mark_boot("art")
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0,.14,.42,.78,1])
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.82),Color(1,1,1,.34),Color(1,1,1,.045),Color(1,1,1,0)])
	flare=GradientTexture2D.new()
	flare.width=192
	flare.height=192
	flare.gradient=grad
	flare.fill=GradientTexture2D.FILL_RADIAL
	flare.fill_from=Vector2(.5,.5)
	flare.fill_to=Vector2(1,.5)
	add_child(sound)
	sound.sync(archive.prefs)
	sound.set_feel(stage.feel.on.sound)
	mark_boot("music")
	ui.bind(self)
	Input.joy_connection_changed.connect(pad.lost.bind(self))
	resized.connect(layout)
	layout()
	mark_boot("prepare")
	art.prepare_stage(0)
	mark_boot("queued")
	set_sky()
	mark_boot("sky")
	prime_compositor()
	sound.play_song("observatory")
	mark_boot("song")
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	if automation:call_deferred("qa")
	elif archive.locked:call_deferred("warn_locked")
	mark_boot("ready-end")

# Make the driver compile its first-use variants in the boot frame.
# The actual flight canvas draws once, behind the opaque home sky. No run
# or collision state is created. Pay for the shader work before the first tap.
func prime_compositor():
	if running or not is_inside_tree():return
	arena.z_index=-1
	var h=logical_field_height()
	place_arena(h)
	stage.prime_surface(self,h)
	arena.visible=true
	arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(finish_priming,CONNECT_ONE_SHOT)

func finish_priming():
	stage.preparing=false
	arena.z_index=0
	if running:return
	arena.visible=false
	arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_DISABLED
	stage.dust.speed_scale=0.
	stage.lamp.enabled=false

func warn_locked():
	seen_error=archive.error
	action("settings")
	await RenderingServer.frame_post_draw
	if ui.page=="settings":ui.scroll=ui.maxscroll
	
func set_sky():
	sky.texture=art.get_tex("worlds",stage_id)
	sky.set_instance_shader_parameter("art_aspect",sky.texture.get_width()/float(sky.texture.get_height()))
	ui.tint=Color("e2c1ff") if random_pick else Color(archive.data.HEROES[hero].color)
	sky.set_instance_shader_parameter("accent",ui.tint)
	sky.set_instance_shader_parameter("flight",1. if running else 0.)
	sky.set_instance_shader_parameter("focus",.275 if ui.wide else .611)
	
func layout():
	if not is_node_ready() or not ui.app:return
	var safe=Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile"):
		var inset=Rect2(DisplayServer.get_display_safe_area())
		var visible_area=safe.intersection(inset)
		if visible_area.has_area():safe=visible_area
	layout_in(safe)

func layout_in(safe:Rect2):
	if not safe.has_area():return
	var aspect=safe.size.x/max(1.,safe.size.y)
	ui.wide=aspect>=1.31
	ui.H=820. if ui.wide else clamp(450./aspect,787.,1080.)
	ui.W=clamp(ui.H*aspect,1075.,1600.) if ui.wide else 450.
	ui.zoom=minf(safe.size.x/ui.W,safe.size.y/ui.H)
	# Draw commands transform a logical canvas. Match font rasterization to physical pixels.
	get_viewport().oversampling_override=clampf(ceilf(ui.zoom*4.)*.25,1.,3.5)
	var dims=Vector2(ui.W,ui.H)*ui.zoom
	ui.safe=Rect2(safe.get_center()-dims*.5,dims)
	sky.set_instance_shader_parameter("aspect",aspect)
	sky.set_instance_shader_parameter("focus",.275 if ui.wide else .611)
	if running:fit_field()
	if overlay and overlay.has_method("adjust"):overlay.adjust()
	ui.queue_redraw()

func bomb_info():
	var ids=game.artifacts if running and game else archive.active_relics()
	if "holyflame" in ids:return ["홀리플레임","모든 적에게 기본 피해 20,000 · 무적 2초. 남은 봄과 파워를 모두 소모해요."]
	if "sun" in ids:return ["코로나","황금의 태양이 모든 적에게 기본 피해 7,000을 줘요. 1초간 무적이에요."]
	var h=archive.data.HEROES[hero]
	return [h.bomb,h.bombInfo]

func remember():
	archive.prefs.hero=hero
	archive.prefs.random=random_pick
	archive.commit()

func _process(dt):
	if transition:return
	art.warm_slice(1550 if running and not paused else 2700)
	age+=min(dt,.1)
	ui.now=age
	pad.repeat(self,dt)
	if seen_error!=archive.error:
		seen_error=archive.error
		if seen_error and ui.page!="settings":
			toast("저장 중단   ·   설정에서 기록을 확인해 주세요.")
			ui.msg_until=age+4.5
	sky.set_instance_shader_parameter("time",age)
	sky.set_instance_shader_parameter("shift",clamp(last_mouse.x/ui.W-.5,-.5,.5))
	if point==-9 and abs(slide)>2:
		ui.scroll=clampf(ui.scroll+slide*dt,0,ui.maxscroll)
		slide=move_toward(slide,0.,(abs(slide)*6+88)*dt)
	ui.hot=ui.hit(last_mouse)
	ui.queue_redraw()
	if running and not (automation and (args.has("shots") or args.has("manual_ticks"))):animate_flight(dt)
	# Hold the last frame while a modal owns play. The overlay still animates.
	if running and paused!=frame_held:
		frame_held=paused
		arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ONCE if paused else SubViewport.UPDATE_ALWAYS
	if running and paused:
		if ui.banner:ui.banner.start+=dt
		for c in ui.cues:c[2]+=dt

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		quit_after_silence()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if is_instance_valid(sound):sound.touches.clear()
		keys.clear()
		pad.leave()
		point=-9
		bomb_touch=-9
		if running and not paused and not automation:pause_play()
	if what==NOTIFICATION_APPLICATION_RESUMED and running and paused:
		arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ONCE
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_node_ready():back()

func quit_after_silence(code=0):
	if transition:return
	transition=true
	set_process(false)
	if is_instance_valid(ui):
		ui.hide()
		ui.page="closing"
	if game:release_game()
	sound.shutdown()
	if get_tree():
		# A fixed-rate capture can run several times faster than the real audio driver.
		var stopped=Time.get_ticks_msec()
		await get_tree().create_timer(.13).timeout
		while Time.get_ticks_msec()-stopped<240:await get_tree().process_frame
		get_tree().quit(code)

func local_point(pos):
	return (pos-ui.safe.position)/ui.zoom

func _input(e):
	if not is_node_ready() or transition:return
	if e is InputEventJoypadMotion or e is InputEventJoypadButton:
		pad.handle(self,e)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey:
		if e.pressed and not e.echo:
			pad.leave()
			if e.keycode==KEY_F11:fullscreen();return
			if switch_feel(e.keycode):return
			if e.keycode==KEY_ESCAPE:back();get_viewport().set_input_as_handled();return
			if overlay:return
			if ui.page=="flight" and not paused:
				if e.keycode==KEY_SPACE:trigger_bomb()
				if e.keycode==KEY_P:pause_play()
			elif not overlay:
				if e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_HOME,KEY_END] and ui.maxscroll>0:
					var step=maxf(80.,(ui.clip_y1-ui.clip_y0)*.75)
					if e.keycode==KEY_PAGEUP:ui.scroll=maxf(0.,ui.scroll-step)
					elif e.keycode==KEY_PAGEDOWN:ui.scroll=minf(ui.maxscroll,ui.scroll+step)
					elif e.keycode==KEY_HOME:ui.scroll=0.
					else:ui.scroll=ui.maxscroll
					ui.focus=""
					slide=0.
				if e.keycode==KEY_TAB:pad.tab(ui,-1 if e.shift_pressed else 1)
				if e.keycode in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]:
					pad.navigate(ui,{KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[e.keycode])
				if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
					if ui.focus and ui.areas.any(func(a):return a[0]==ui.focus):action(ui.focus)
					elif ui.page=="home":action("go")
		if e.pressed:keys[e.keycode]=true
		else:keys.erase(e.keycode)
		return
	if overlay:return
	if e is InputEventMouseButton:
		if e.pressed:pad.leave()
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and e.pressed:
			ui.scroll=clamp(ui.scroll+(66 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -66),0,ui.maxscroll)
			slide=0.
			ui.focus=""
			return
		if e.button_index==MOUSE_BUTTON_LEFT:touch(-1,local_point(e.position),e.pressed)
	elif e is InputEventMouseMotion:
		last_mouse=local_point(e.position)
		motion_at(-1,last_mouse)
	elif e is InputEventScreenTouch:touch(e.index,local_point(e.position),e.pressed)
	elif e is InputEventScreenDrag:motion_at(e.index,local_point(e.position))

# F8 flips the whole trial, 1 to 6 one part of it, so a hand can tell which part it misses.
func switch_feel(key):
	var f=stage.feel
	if key==KEY_F8:
		var value=not f.on.values().any(func(v):return v)
		for part in f.on:f.on[part]=value
		toast("시험판 느낌" if value else "원래 느낌")
	elif ui.page=="flight" and key>=KEY_1 and key<KEY_1+f.PARTS.size():
		var part=f.PARTS[key-KEY_1]
		f.on[part[0]]=not f.on[part[0]]
		toast(part[1]+("  켬" if f.on[part[0]] else "  끔"))
	else:return false
	sound.set_feel(f.on.sound)
	return true

func touch(id,pos,down):
	if down:
		pad.leave()
		ui.focus=""
		var code=ui.hit(pos) if id<0 else ui.touch_hit(pos)
		if code=="bomb":
			if id!=point and bomb_touch==-9:bomb_touch=id;trigger_bomb()
			return
		if point!=-9:
			if code=="pause":pause_play()
			return
		point=id
		start_pos=pos
		last_pos=pos
		pressed_at=age
		slide=0.
		motion=false
		ui.pressed=code
		pointer_in=ui.page=="flight" and code=="" and ui.field.has_point(pos)
	else:
		if bomb_touch==id:bomb_touch=-9
		if point!=id:return
		point=-9
		var code=ui.pressed
		ui.pressed=""
		pointer_in=false
		if not motion and code and code==(ui.hit(pos) if id<0 else ui.touch_hit(pos)):
			ui.ring_at=age;ui.ring_pos=pos
			action(code)
		elif motion and ui.page=="home" and abs(pos.x-start_pos.x)>63 and abs(pos.y-start_pos.y)<80:
			var list=archive.HEROES+[-1]
			var current=list.find(-1 if random_pick else hero)
			action("hero/"+str(list[posmod(current+signi(int(start_pos.x-pos.x)),list.size())]))

func motion_at(id,pos):
	if id!=point:return
	var delta=pos-last_pos
	last_pos=pos
	if start_pos.distance_to(pos)>8:motion=true
	if running and not paused and pointer_in:
		var mult=450./ui.field.size.x
		game.move(game.player.targetX+delta.x*mult,game.player.targetY+delta.y*mult)
	elif motion and ui.maxscroll>0:
		ui.scroll=clampf(ui.scroll-delta.y,0,ui.maxscroll)
		slide=clampf(-delta.y*52,-1700,1700)

func fullscreen():
	var w=get_window()
	w.mode=Window.MODE_WINDOWED if w.mode in [Window.MODE_EXCLUSIVE_FULLSCREEN,Window.MODE_FULLSCREEN] else Window.MODE_FULLSCREEN

func select_hero(index):
	ui.direction=1 if index>hero else -1
	ui.changed=age
	random_pick=index<0
	weapon=0
	if not random_pick:hero=index
	remember()
	set_sky()

func goto_page(which):
	ui.page=which
	ui.focus=""
	pad.page(ui)
	ui.pressed=""
	ui.p=archive.p
	ui.areas.clear()
	ui.enter=age
	ui.scroll=0.
	ui.maxscroll=0.
	slide=0.
	point=-9
	pointer_in=false
	bomb_touch=-9
	keys.clear()
	ui.queue_redraw()

func toast(text):
	ui.msg=text
	ui.msg_until=age+2.4

func logical_field_height():
	return 720. if ui.wide else clampf(ui.H,650,1100)

func place_arena(h):
	var fit=minf(ui.W/450.,ui.H/h)
	var size2=Vector2(450.,h)*fit
	var pos=(Vector2(ui.W,ui.H)-size2)*.5
	if running:ui.field=Rect2(pos,size2)
	arena.position=(pos*ui.zoom+ui.safe.position).round()
	arena.size=(size2*ui.zoom).round()
	lens.zoom=Vector2.ONE*arena.size.x/450.
	arena.get_node("Arena").oversampling_override=clampf(ceilf(lens.zoom.x*4.)*.25,1.,3.5)
	lens.position=Vector2(225,h/2.)
	lens.force_update_scroll()

func fit_field():
	place_arena(game.height)
	# The combat compositor is opaque. Keep the side art only where it can be seen.
	sky.visible=not Rect2(arena.position,arena.size).encloses(Rect2(Vector2.ZERO,size))
	if paused:arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ONCE

func begin_run(practice=false):
	release_game()
	rehearsing=practice
	if stage_id>6:stage_id=archive.event()
	day=archive.today()
	start_id=stage_id
	var idx=0 if practice or stage_id==6 else stage_id
	if not practice:seed_no+=1
	var h=logical_field_height()
	var options={"hero":hero,"weapon":weapon,"stage":idx,"height":h,"mode":"normal" if practice else archive.prefs.mode,"seed":seed_no,"artifacts":[] if practice else archive.active_relics(),"challenge":not practice and stage_id==6}
	game=Training.new(options) if practice else Flight.new(options)
	game.feedback.connect(on_event)
	art.prepare_stage(idx)
	paused=false
	running=true
	result_done=false
	arena.z_index=0
	arena.visible=true
	frame_held=false
	arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.dust.speed_scale=1.
	stage.start(self,game)
	fit_field()
	goto_page("flight")
	sound.paused=false
	set_sky()
	if not feel_hint and not OS.has_feature("mobile"):
		feel_hint=true
		toast("F8   원래 느낌과 바꿔 보기")
	sound.sfx("go",-7)
	if practice:
		sky.texture=art.get_tex("worlds",0)
		sound.play_song("0-stage")
		game.reset_drill()
	else:on_event({"type":"stage","stage":idx,"room":0})
	stage.paint(0.)

func release_game():
	if not game:return
	if game.feedback.is_connected(on_event):game.feedback.disconnect(on_event)
	for array in [game.timers,game.shots,game.enemies,game.effects,game.hazards,game.lasers,game.bullets,game.pickups]:array.clear()
	game.orbitHits.clear()
	game.boss=null
	game.bombState=null
	stage.g=null
	game=null
	arena.visible=false
	sky.visible=true
	frame_held=false
	arena.get_node("Arena").render_target_update_mode=SubViewport.UPDATE_DISABLED
	running=false
	rehearsing=false
	sound.paused=false
	sound.fade=0.
	ui.banner={}
	event_queue.clear()
	ui.cues.clear()
	
func go_home():
	release_game()
	paused=false
	if random_pick or not archive.available(hero):hero=archive.available_today()[0]
	if stage_id>=7:stage_id=archive.event()
	ui.navigation.clear()
	goto_page("home")
	set_sky()
	sound.play_song("observatory")

func resume_game():
	paused=false
	sound.paused=false
	ui.navigation.clear()
	goto_page("flight")
	stage.dust.speed_scale=1.

func pause_play():
	if not running or paused or game.finished or game.phase=="quiz":return
	paused=true
	sound.paused=true
	stage.dust.speed_scale=0.
	goto_page("pause")

func trigger_bomb():
	if running and not paused and not game.finished:game.bomb()

func on_event(e):
	if not game:return
	sound.event(e)
	stage.event(e)
	match e.type:
		"drill":
			if e.step>0:sound.sfx("heal" if e.step<3 else "perfect",-10,1.+.06*e.step)
		"stage":
			sky.texture=art.get_tex("worlds",game.stageIndex)
			sound.play_song(str(game.stageIndex)+"-stage")
			ui.note("STAGE   %02d"%[game.stageIndex*3+game.room+1 if game.challenge else game.room+1],game.stage.name,game.dungeon.name,1.94,"stage")
		"warning":
			sound.play_song(str(game.stageIndex)+"-boss")
			ui.note("WARNING",game.stage.boss,game.stage.intro,2.63,"enemy")
		"sentinel":ui.note("GUARDIAN",e.name,e.attack,1.64,"enemy")
		"spellDeclare":ui.note("PHASE    %02d   /   03"%(e.phase+1),e.name,e.declare,1.58,"spell")
		"spellBreak" when stage.feel.on.boss:pass
		"spellBreak":
			ui.note("PERFECT" if e.bonus>0 else "PHASE BREAK","+"+ui.number(e.bonus) if e.bonus>0 else ("시간 종료" if e.timeout else "페이즈 격파"),"",1.12,"break")
		"bossDefeated":ui.note("SKY LIBERATED","보스 격파",game.stage.outro,2.65,"break")
		"roomClear":ui.note("STAGE   %02d"%(game.room+1),"스테이지 클리어","",1.85,"break")
		"powerup":ui.cue("POWER    "+str(int(e.power)),ui.MINT)
		"heal":ui.cue("생명 회복",ui.MINT)
		"barrier":ui.cue("보호막",ui.BLUE)
		"bomb":ui.note("B L O O M",bomb_info()[0],game.hero.name,1.06,"bloom")
		"hurt":ui.cue("피격",ui.ROSE)
		"bonusFailed":ui.cue("퍼펙트 종료",ui.ROSE)
		"revived":ui.note("SECOND WIND","다시 날아요","",1.34,"break")
		"quiz","defeat","victory":event_queue.append(e)

func _physics_process(dt):
	if not running or paused or not game or automation and (args.has("shots") or args.has("manual_ticks")):return
	var dir=Vector2(int(keys.has(KEY_RIGHT) or keys.has(KEY_D))-int(keys.has(KEY_LEFT) or keys.has(KEY_A)),int(keys.has(KEY_DOWN) or keys.has(KEY_S))-int(keys.has(KEY_UP) or keys.has(KEY_W)))
	dir=dir.normalized() if dir.length_squared()>0 else pad.movement()
	if dir.length_squared()>0:
		var base=game.hero.get("speed",1250.)
		var speed=(160 if precise() else 390)*maxf(200,base+game.loadout.speed)/base
		var move=dir*speed*dt
		game.move(game.player.x+move.x,game.player.y+move.y)
	game.update(dt)
	dispatch_events()

func dispatch_events():
	while not event_queue.is_empty() and game:
		var e=event_queue.pop_front()
		paused=true
		sound.paused=true
		match e.type:
			"quiz":
				ui.task="stage"
				ui.list_kind=e.kind
				goto_page("offer")
			"defeat":
				if game.reviveRemaining>0:
					ui.task="revive"
					ui.list_kind="grammar"
					goto_page("offer")
				else:finish(false)
			"victory":finish(true)
	
func finish(won):
	if rehearsing:
		action("drill_out")
		return
	if not result_done:
		ui.result=archive.settle(game,start_id,day,won)
		ui.result.won=won
		result_done=true
		sound.sfx("clear" if won else "fail",-7,1.,.2,0.,true)
	paused=true
	sound.paused=true
	goto_page("result")

func animate_flight(dt):
	if paused:return
	sound.fade=game.timeStop
	sound.gunfire(game.bullets.size())
	stage.paint(dt)

func action(_code):pass
func back():pass
func qa():pass
func _exit_tree():
	if art:art.pending.clear()
	if game:release_game()
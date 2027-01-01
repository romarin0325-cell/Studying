extends "res://ui/orders.gd"
const Layout=preload("res://core/battle_layout.gd")
const Terrace=preload("res://field/terrace.gd")
var ended=false
var omen
var herald
var coronation
var core_hit
var saving_age=0.
var saving_notice
var vista
var desk

func build():
	b=app.run
	if not b:return
	var chapter=B.chapter_for(s)
	var layout=Layout.plan(app.view,wide,app.tablet_board)
	area=layout.area
	rail=layout.rail
	wide=layout.wide
	backdrop(chapter,layout)
	board=place(self,TextureRect.new(),area)
	board.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	board.stretch_mode=TextureRect.STRETCH_SCALE
	board.set_meta("action","arena")
	field=Field.instantiate()
	field.use_hdr_2d=get_window().use_hdr_2d
	add_child(field)
	var ratio=get_window().size.x/float(get_window().content_scale_size.x)
	field.bind(self,board,board.size*ratio)
	soften_edges()
	coronation=place(self,preload("res://ui/coronation.gd").new(),area).bind(self)
	# 컷인 띠는 전장이 화면보다 좁아도 화면 끝에서 끝까지 지나간다.
	lane=Rect2(outer.position.x,area.position.y,(rail.position.x-20. if rail.has_area() and rail.position.x>area.position.x else outer.end.x)-outer.position.x,area.size.y)
	omen=place(self,preload("res://ui/omen.gd").new(),lane).bind(self)
	core_hit=place(self,preload("res://ui/core_hit.gd").new(),area).bind(self)
	desk_panel()
	# 승패가 난 채로 저장된 전투를 이어할 때도 조작을 열지 않는다.
	end_state=app.complete_wait>=0. or s.phase in ["victory","defeat"]
	build_orders(layout.head,layout.pack,layout.spells,layout.dock,layout.cost)
	# 시작·보스 등장·승패 글자는 경고 띠보다 앞, 일시 정지 화면보다 뒤에 놓인다.
	herald=place(self,preload("res://ui/herald.gd").new(),outer).bind(self)
	move_child(pause_overlay,-1)
	if end_state:retire_orders()
	else:
		if vm.get("selected",-1)>=0:pick(vm.selected)
		reserve_cast(vm.get("next_cast",""))
	update_hud()
	if app.entry_delay>0 and not reduced:
		app.cue("deploy")

# 전장 그림을 화면 끝까지 흐리게 잇고, 조작부가 놓이는 쪽만 옅은 판으로 가라앉힌다.
func backdrop(chapter,layout):
	var full=outer
	block(self,full,Color("dcecf8") if bright else Color("141d46"))
	vista=image(self,A.scenery(Terrace.Landmarks.place(chapter,s.get("rule","")),bright),full)
	vista.material=ShaderMaterial.new()
	vista.material.shader=preload("res://ui/vista.gdshader")
	var unit=area.size.x/D.GROUND.x
	var frame=Terrace.FRAME
	var look={
		"sdr":not get_window().use_hdr_2d,"box":Vector4(full.position.x,full.position.y,full.size.x,full.size.y),
		"frame":Vector4(area.position.x+frame.position.x*unit,area.position.y+frame.position.y*unit,frame.size.x*unit,frame.size.y*unit),
		"fade_":.30 if bright else .25,"lite":app.low
	}
	var tone=Terrace.wash_of(bright,chapter.part==2)
	look.wash=Vector3(tone.r,tone.g,tone.b)
	var veil=Color("eef6fd") if bright else Color("151f4a")
	look.veil=Vector4(veil.r,veil.g,veil.b,.90 if bright else .88)
	look.deck=Vector2(area.end.y-6.,area.end.y+34.) if not wide else Vector2(H*3.,H*3.+1.)
	look.crown=Vector2(layout.head.position.y+layout.head.size.y*.5,layout.head.end.y+22.)
	look.crown_a=0. if wide and not app.tablet_board else .55
	if wide and not app.tablet_board:look.merge({"near":0.,"lod":2.6})
	# 가장자리는 흔들림과 녹임을 생각해 넉넉히 남긴다.
	var inner=area.grow(-64.)
	look.hidden=Vector4(inner.position.x,inner.position.y,inner.end.x,inner.end.y)
	for key in look:vista.material.set_shader_parameter(key,look[key])

# 가로 화면의 조작판. 왼쪽 옆선만 살짝 기운 한 장이다.
# 전장과 띠 연출보다 앞에 놓여, 화면을 가로지르는 띠가 판 뒤로 지나간다.
func desk_panel():
	desk=null
	if app.tablet_board or not wide:return
	var full=outer
	var x=rail.position.x-22.
	var tall_=Rect2(x,full.position.y-30.,full.end.x-x+90.,full.size.y+60.)
	desk=plate(self,Rect2(tall_.position-Vector2(9,0),tall_.size),"tag",{"fill":A.AQUA,"lean":1.3,"steep":true,"corner":0.,"drop":Color("0d1b4030"),"depth":0.,"soft":18.})
	plate(self,tall_,"tag",{"fill":Color("eef6fd") if bright else Color("1b2556"),"tone":bright,"lean":1.3,"steep":true,"corner":0.})

# 전장이 화면 폭보다 좁거나 위아래가 배경과 만나는 곳은 가장자리를 녹인다.
func soften_edges():
	var full=outer
	var side=0. if area.size.x>=full.size.x-1. else 26./area.size.x
	var top=22./area.size.y
	var bottom=22./area.size.y
	if area.position.y<=full.position.y+1.:top=0.
	if area.end.y>=full.end.y-1.:bottom=0.
	board.material.set_shader_parameter("melt",Vector4(side,top,side,bottom))

func vista_dim(value,mood):
	if not is_instance_valid(vista):return
	vista.material.set_shader_parameter("dim",value)
	vista.material.set_shader_parameter("mood",Vector3(mood.r,mood.g,mood.b))

func update_hud():
	super.update_hud()
	if core_hit:core_hit.update()

func on_signal(e):
	if e.type=="leak":core_hit.hit(e)
	elif e.type=="bossApproach":herald.incoming(e.wave)
	elif e.type=="merge" and e.rank>=5:coronation.hail(e)

func cutin(item):
	omen.start(item)

func cut_busy():
	return app.hit_stop>.05 and omen.holding()

func _process(dt):
	if dormant or not is_instance_valid(field) or not app.run:return
	handle_hold(dt)
	if app.stack or app.paused or app.suspended:return
	if next_cast!="":cast_waiting()
	hud_age+=dt
	if inspect_due or hud_age>=.075:
		update_hud()
		inspect_due=false
	if end_state and app.complete_wait==0. and not saving_notice:
		saving_age+=minf(dt,.1)
		if saving_age>.36:
			# The only delay a player can still see here is the journal.
			# Put the status over the disabled commands, clear of the hit.
			var slot=Rect2(go_btn.position,auto_btn.position+auto_btn.size-go_btn.position)
			saving_notice=plate(self,slot,"royal",{"lean":10.})
			icon(saving_notice,"save",slot.size.x*.5-66.,slot.size.y*.5,21,GOLD)
			txt(saving_notice,"결과 저장 중",Rect2(Vector2(25,0),slot.size-Vector2(25,0)),18,CREAM,755)

func finale(won):
	end_state=true
	cancel_pointer()
	cancel_preview()
	retire_orders()
	update_hud()
	if reduced:app.cue("victory" if won else "defeat")
	else:herald.conclude(won,-app.finish_lag)

func retire_orders():
	pick(-1)
	for n in find_children("*","BaseButton",true,false):
		if not n.has_meta("action"):continue
		n.disabled=true
		n.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if n==strip_hotspot or n.get_meta("action")=="wave_gold":continue
		if reduced:n.modulate.a=.46
		else:n.create_tween().tween_property(n,"modulate:a",.46,.16)

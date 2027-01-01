extends "res://ui/page.gd"
const Score=preload("res://field/score.gd")
## One pointer owns the field until release. The actor UID, not only its
## square, must match on drop. A boss can remove it while it is being carried.
const D=preload("res://field/palette.gd")
const B=D.B
const Field=preload("res://scenes/Field.tscn")
const AIM={"first":"선두","boss":"보스","strong":"체력 높은 적","last":"후미","random":"무작위"}
var field
var board
var b
var s:
	get:return b.s
var area:Rect2
var rail:Rect2
var pointer={}
var placing=false
var inspect_due=false
var keyboard=12
var carry_uid=-1
var selected=-1
var cards={}
var held=""
var preview_delay=-1.
var held_stopped=false
var tip
var manual=""
var next_cast=""
var moved_once=false
var last_seen=""
var casts_seen=0
var skill_cues=[]
var end_state=false
var dormant=false
var controls={}

func input_allowed():
	return b and app.run==b and not dormant and not end_state and app.top()==self and not app.blocked and not app.suspended and not app.veiled()

func playing():
	return input_allowed() and not app.paused and not app.write_failed

func before_tick():
	field.before_tick()

func event_batch(batch):
	if placing:
		for event in batch:
			if event.type in ["move","merge"]:event.manual_drop=true
	field.command_batch(batch)
	for e in batch:
		match e.type:
			"move":
				if s.board[e.from]==null:moved_once=true
			"skill":casts_seen+=1
			"merge":
				app.vibrate(18)
			"shuffle":follow_unit()
		on_signal(e)

## 정보 칸이 보여 주는 동료의 uid. 칸 번호만 믿으면 자리가 섞인 순간 다른 동료를 회수할 수 있다.
var shown_uid=-1

func follow_unit():
	if selected<0 or shown_uid<0:return
	for i in s.board.size():
		if s.board[i] and s.board[i].uid==shown_uid:return pick(i)
	pick(-1)

func still_shown():
	if selected<0 or not s.board[selected]:return false
	if shown_uid<0 or s.board[selected].uid==shown_uid:return true
	follow_unit()
	return false

func on_signal(_e):pass
func update_hud():pass
func cutin(_item):pass
func inspect():pass

func manual_cast(id):
	return id==manual

func pick(i):
	if carry_uid!=-1:cancel_pointer()
	selected=i if i>=0 and s.board[i] else -1
	field.selected=selected
	field.update_input()
	vm.selected=selected
	inspect()

func activate(i):
	if i>=0 and s.board[i]:app.cue("unit")
	pick(-1 if selected==i else i)

func view_at(at):
	# Undo the viewport stretch, then the motion of the actual camera.
	var loc=(at-board.global_position)/board.size
	var pv=loc*D.GROUND
	if field.lens and field.lens.enabled:
		var zoom=field.lens.zoom.x
		pv=(pv-D.MIDDLE)/zoom+D.MIDDLE+field.lens.offset
	return pv

# Release applies to the live board, including two drops in the same frame.
# No tween, pending disk write or hit stop owns the pointer.
func drop_unit(origin,dest):
	placing=true
	var result=b.move(origin,dest)
	if result.ok:
		selected=dest
		field.selected=dest
		vm.selected=dest
	var ok=app.command(result,false)
	placing=false
	if ok:
		# One HUD refresh per rendered frame even when several releases
		# arrive together. Board and targeting data have already changed.
		field.update_input()
		inspect_due=true
	return ok

func _input(e):
	if not is_inside_tree() or not is_instance_valid(field) or not playing():return
	if carry_uid!=-1:
		if e is InputEventKey and e.pressed and e.keycode not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_BACK]:
			cancel_pointer()
		elif (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			cancel_pointer()
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		if app.keypad and app.keypad.active():
			if e.keycode in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:return
			app.keypad.mark.release_focus()
			app.keypad.clear()
		if app.guide and app.guide.key_event(e):get_viewport().set_input_as_handled()
		elif hotkey(e):get_viewport().set_input_as_handled()
		return
	var mouse=e is InputEventMouseButton or e is InputEventMouseMotion
	var touch=e is InputEventScreenTouch or e is InputEventScreenDrag
	if not mouse and not touch:return
	if mouse and e.device==InputEvent.DEVICE_ID_EMULATION:return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	var id=-2 if mouse else e.index
	if pointer and pointer.id!=id:return
	var at=e.position
	var pos=view_at(at)
	var i=D.at(pos)
	# The forehead can extend above the engraved cell. Only extend the
	# initial grab into dead space, never steal a neighbour's drop zone.
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and (i<0 or not s.board[i]):
		var face=D.at(pos+Vector2(0,14))
		if face>=0 and s.board[face] and absf(pos.x-D.cell(face).x)<36.:i=face
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if not pointer:return
		var current=s.board[pointer.index] if pointer.index>=0 else null
		if current and current.uid==pointer.uid and not b.charging(current) and (pointer.drag or at.distance_to(pointer.start)>maxf(2.,board.size.x*(.009 if touch else .0045))):
			if not pointer.drag:
				app._clear_toast()
				app.cue("lift")
			pointer.drag=true
			field.drag_uid=pointer.uid
			field.drag_to=pos
			if field.hover!=i and i>=0 and b.can_merge(current,s.board[i]):app.vibrate(6)
			var changed=field.hover!=i
			field.hover=i
			if changed or not field.tells.held:field.update_input()
			else:field.drop_hint.queue_redraw()
	elif e.canceled:
		cancel_pointer()
		return
	elif e.pressed:
		if pointer or not board.get_global_rect().has_point(at) or over_orders(at):return
		if app.guide and not app.guide.accepts_board(at):return
		var u=s.board[i] if i>=0 else null
		field.keyboard=-1
		field.press=i if u else -1
		field.touching=touch
		pointer={"id":id,"index":i,"uid":u.uid if u else -1,"pos":pos,"start":at,"drag":false}
		app.dragging=true
		field.update_input()
	else:
		if not pointer:return
		var old=pointer
		var from=old.index
		var live=from>=0 and s.board[from] and s.board[from].uid==old.uid
		# Android and desktop can deliver down and up with no intermediate motion.
		var dragged=old.drag or (from>=0 and old.uid>=0 and at.distance_to(old.start)>maxf(2.,board.size.x*(.009 if touch else .0045)))
		cancel_pointer(false)
		if dragged:
			if live and i>=0 and from!=i:
				if not drop_unit(from,i):field.update_input()
			else:field.update_input()
		elif old.uid>=0:
			if live:activate(from)
			else:field.update_input()
		elif board.get_global_rect().has_point(at):activate(i)
		else:field.update_input()
	get_viewport().set_input_as_handled()

# 세로 화면 비율에 따라 전장 그림의 아랫단이 정보 칸 밑으로 조금 들어간다. 겹친 곳은 정보 칸의 것이다.
func over_orders(_at):return false

func cancel_pointer(refresh=true):
	carry_uid=-1
	pointer={}
	app.dragging=false
	if not is_instance_valid(field):return
	field.hover=-1
	field.press=-1
	field.drag_uid=-1
	field.touching=false
	if refresh and not dormant:field.update_input()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(field):
		cancel_pointer()
		cancel_preview()

func step_cursor(key):
	if pointer:return
	var col=keyboard%5
	var row=keyboard/5
	match key:
		KEY_RIGHT:col=mini(4,col+1)
		KEY_LEFT:col=maxi(0,col-1)
		KEY_DOWN:row=mini(4,row+1)
		KEY_UP:row=maxi(0,row-1)
	keyboard=row*5+col
	field.keyboard=keyboard
	if carry_uid!=-1:
		if not carry_valid():
			cancel_pointer()
			pick(-1)
			return
		if field.drag_uid<0:app.cue("lift")
		field.drag_uid=carry_uid
		field.drag_to=D.cell(keyboard)
		field.hover=keyboard
		field.touching=false
		app.dragging=true
		field.update_input()
	else:
		var u=s.board[keyboard]
		app.toast("%d행 %d열   ·   %s"%[row+1,col+1,B.unit_hero(u).name if u else "빈칸"],1.1)

func carry_valid():
	return selected>=0 and s.board[selected] and s.board[selected].uid==carry_uid and not b.charging(s.board[selected])

func confirm_cursor():
	if pointer:return
	app._clear_toast()
	field.keyboard=keyboard
	if carry_uid!=-1:
		var valid=carry_valid() and selected!=keyboard
		var origin=selected
		cancel_pointer()
		if valid:
			if not drop_unit(origin,keyboard):pick(-1)
		else:pick(-1)
		return
	activate(keyboard)
	if selected>=0 and not b.charging(s.board[selected]):carry_uid=s.board[selected].uid

func hotkey(e):
	if not input_allowed():return false
	var key=e.keycode
	if key==KEY_P:
		pause()
		return true
	if not playing():return false
	if key>=KEY_1 and key<=KEY_5:cast_now(s.deck[key-KEY_1])
	elif key in [KEY_RIGHT,KEY_LEFT,KEY_UP,KEY_DOWN]:step_cursor(key)
	elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:confirm_cursor()
	elif key==KEY_S:summon_unit()
	elif key==KEY_T:train()
	elif key==KEY_A:toggle_auto()
	elif key==KEY_V:change_speed()
	else:return false
	return true

func back():
	if not input_allowed():return true
	if carry_uid!=-1:
		keyboard=selected if selected>=0 else keyboard
		field.keyboard=keyboard
		pick(-1)
	elif pointer:cancel_pointer()
	elif tip:cancel_preview()
	elif selected>=0:pick(-1)
	elif app.paused:pause()
	else:leave()
	return true

func leaving():
	dormant=true
	cancel_pointer()
	cancel_preview()

func uncovered():
	cancel_pointer()
	cancel_preview()
	update_hud()

func pause():
	if not input_allowed():return
	cancel_pointer()
	cancel_preview()
	app.pause_match(not app.paused)
	update_hud()

func leave():
	if not input_allowed():return
	cancel_pointer()
	cancel_preview()
	app.open("leave")

# 멈춘 채로 소리와 연출을 바꾼다. 진행 기록을 다루는 칸은 전투 중에는 열지 않는다.
func open_settings():
	if not input_allowed():return
	cancel_pointer()
	cancel_preview()
	app.open("settings")

func change_speed():
	if not input_allowed():return
	app.speed=2 if app.speed==1 else 1
	update_hud()

func summon_unit():
	if not playing():return
	app.command(b.summon())

func toggle_auto():
	if not input_allowed():return
	if not app.flush():return
	if act("setting",{"id":"auto","value":not p.settings.auto}).ok:
		app.auto_held=false
		update_hud()

func train():
	if not input_allowed():return
	cancel_pointer()
	cancel_preview()
	app.open("training")

func train_hero(id):
	if app.run==b and not end_state:return app.command(b.upgrade(id))
	return false

func switch_target():
	if playing() and still_shown():
		b.cycle_target(selected)
		app.command({"ok":true})

func refund():
	if playing() and still_shown() and app.command(b.sell(selected)):pick(-1)

func detail(skill=false):
	if not input_allowed() or not still_shown():return
	var u=s.board[selected]
	if not u:return
	app.open("skill_info" if skill else "unit_info",{"index":selected,"id":u.hero})

## 컷인이 전장을 가리고 전투가 멈춘 동안 누른 필살기는 하나만 받아 두었다가 이어서 쓴다.
## 바로 쓰면 앞 필살기의 컷인이 끊기고, 보이지 않는 사이에 별빛이 나간다.
func cut_busy():
	return false

func cast_waiting():
	if next_cast=="" or cut_busy() or not playing():return
	# 예약만 안전한 순간까지 보류한다. 직접 누른 입력은 아래의 기존 시전 경로를 쓴다.
	if b.has_method("rule_cast_warning") and b.rule_cast_warning(next_cast):return
	var id=next_cast
	reserve_cast("")
	cast_now(id)

# 창 크기가 바뀌어 전투 화면을 다시 만들어도 받아 둔 필살기를 잊지 않게 vm에도 적는다.
func reserve_cast(id):
	if cards.has(next_cast):cards[next_cast].reserve(false)
	next_cast=id if cards.has(id) else ""
	vm.next_cast=next_cast
	if next_cast!="":cards[next_cast].reserve(true)

func cast_now(id):
	if not playing():return
	if cut_busy():
		reserve_cast(id if next_cast!=id else "")
		return
	# 위험 시간에 플레이어가 직접 시전하면 대기 중이던 주문을 다시 시전하지 않는다.
	if next_cast==id:reserve_cast("")
	manual=id
	var success=app.command(b.cast(id))
	manual=""
	if success:app.vibrate(21)
	if not success and cards.has(id):cards[id].pulse(false)

func hold_start(id):
	cancel_preview()
	held=id
	held_stopped=false
	preview_delay=.38

func hold_cancel(id):
	if held!=id:return
	if preview_delay>=0 and preview_delay<.001:held_stopped=true
	cancel_preview()

func release_skill(id):
	if not held_stopped and (held==id or not held):cast_now(id)
	cancel_preview()
	held_stopped=false

func cancel_preview():
	held=""
	preview_delay=-1.
	if is_instance_valid(tip):
		tip.visible=false
		tip.queue_free()
	tip=null

func handle_hold(dt):
	if not input_allowed():
		if pointer or carry_uid!=-1:cancel_pointer()
		if held:cancel_preview()
		return
	if pointer and pointer.drag:
		var lifted=s.board[pointer.index]
		if not lifted or lifted.uid!=pointer.uid or b.charging(lifted):
			cancel_pointer()
			app.toast("배치가 바뀌어 이동이 취소되었습니다",1.2)
	if carry_uid!=-1 and not carry_valid():
		cancel_pointer()
		pick(-1)
	if not held or held_stopped:return
	preview_delay-=dt
	if preview_delay<=0.:
		held_stopped=true
		app.vibrate(12)
		app.cue("unit")
		peek(held)

# 카드를 길게 누르면 나오는 필살기 설명. 손을 떼면 사라진다.
func peek(id):
	var h=P.H[id]
	var u=b.best_unit(id)
	var preview=b.cast_preview(id)
	var info=preview.lines if preview else [h.skill.text]
	var boost=preview.get("boost") if preview else null
	var width=minf(390.,W-20.)
	var dye=Color(h.color)
	var base=plate(self,Rect2(0,0,width,126),"panel",{"corner":10.,"trim":Color("c6d3e6") if bright else Color("4a5da8"),"edge":1.4,"depth":8.,"soft":14.})
	tip=base
	var title=preview.name if preview and preview.get("name") else b.skill_name(id)
	var reach=Score.reach_of("dream" if id=="rumi" and u and u.rank>=5 else h.skill.type)
	var band=plate(base,Rect2(10,10,width-20,46),"tag",{"fill":Color("1b2a56") if bright else Color("2c3d86"),"corner":5.,"lean":10.})
	Day.mark(band,false)
	var cost=skill_price(id)
	var cw=A.measure(cost,17,900,"num")+34
	cutout(band,A.thumb(id),Rect2(2,2,54,42),10.,3.,Vector2(.5,.36))
	var room=width-20.-62.-cw-18.
	txt(band,title,Rect2(64,3,room,24),18,WHITE,860,LEFT,"title",false,0,true)
	var rw=A.measure(reach[0],12,860)+16.
	tag(band,Rect2(62,26,rw,16),reach[0],reach[1],11,true)
	var foot=plate(band,Rect2(width-20.-cw-8.,8,cw,30),"tag",{"fill":A.LEMON,"corner":3.,"lean":10.})
	Day.mark(foot,true)
	icon(foot,"star",16,15,16,INK)
	txt(foot,cost,Rect2(25,0,cw-31,30),17,INK,900,MID,"num")
	var y=66.
	if boost:
		tag(base,Rect2(16,y,width-32,25),boost.label,Color("0a8f74") if boost.on else MUTE,14)
		y+=32
	for line_ in info:
		y+=para(base,line_,18,y,width-36,15,INK,600,LEFT,3).size.y+5
	if boost and boost.get("hint",""):
		y+=para(base,boost.hint,18,y,width-36,14,MUTE,560).size.y+4
	line(base,16,y+2,width-32)
	var hint="%s %d성이 시전합니다"%[h.name,u.rank] if u else "전장에 소환해야 사용할 수 있습니다"
	if id=="miracle_larva" and u:hint="전장의 라바와 코쿤이 모두 우화합니다"
	txt(base,hint,Rect2(18,y+7,width-36,22),14,MUTE if u else ROSE,740,LEFT)
	base.size.y=y+38.
	var target=cards[id].get_global_rect()
	var origin=target.position-app.origin
	var x=origin.x-width-16 if wide else origin.x+(target.size.x-width)*.5
	var top=origin.y+(target.size.y-base.size.y)*.5 if wide else origin.y-base.size.y-12.
	base.position=Vector2(clampf(x,10.,W-width-10.),clampf(top,7.,H-base.size.y-7.))
	pulse_in(base,0.,Vector2(0,6),.072)

func skill_price(id):
	var cost=str(b.skill_cost(id))
	var extra=P.H[id].skill.get("goldCost",0)
	if id=="star_boy":cost+="+"
	if extra:cost+="  ·  %dG"%extra
	return cost

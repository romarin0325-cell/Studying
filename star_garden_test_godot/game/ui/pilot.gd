extends "res://ui/page.gd"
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
var moved_once=false
var last_seen=""
var casts_seen=0
var skill_cues=[]
var end_state=false
var dormant=false
var controls={}

func input_allowed():
	return b and app.run==b and not dormant and not end_state and app.top()==self and not app.blocked and not app.suspended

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
		on_signal(e)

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
		if pointer or not board.get_global_rect().has_point(at):return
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
	if selected>=0 and playing():
		b.cycle_target(selected)
		app.command({"ok":true})

func refund():
	if selected>=0 and playing() and app.command(b.sell(selected)):pick(-1)

func detail(skill=false):
	if selected<0 or not input_allowed():return
	var u=s.board[selected]
	if not u:return
	app.open("skill_info" if skill else "unit_info",{"index":selected,"id":u.hero})

func cast_now(id):
	if not playing():return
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
			app.toast("배치가 바뀌어 이동을 취소했어요",1.2)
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

func peek(id):
	var h=P.H[id]
	var u=b.best_unit(id)
	var preview=b.cast_preview(id)
	var info=preview.lines if preview else [h.skill.text]
	var boost=preview.get("boost") if preview else null
	var width=minf(386.,W-24.)
	var dye=Color(h.color)
	var base=plate(self,Rect2(0,0,width,126),"caption",{"trim":dye,"edge":1.8,"high":Color("142b48"),"low":Color("09162b")})
	tip=base
	var cost=skill_price(id)
	var cw=A.measure(cost,16,740)+30
	var title=preview.name if preview and preview.get("name") else b.skill_name(id)
	txt(base,title,Rect2(16,11,width-cw-42,28),19,CREAM,800,LEFT)
	icon(base,"star",width-cw-5,25,17,GOLD)
	txt(base,cost,Rect2(width-cw+5,11,cw-20,28),16,GOLD,740,RIGHT)
	var y=43.
	if boost:
		var c=AQUA if boost.on else MUTE
		tag(base,Rect2(15,y,width-30,25),boost.label,c,14)
		y+=30
	for line_ in info:
		y+=para(base,line_,16,y,width-32,15,WHITE,550,LEFT,2).size.y+5
	if boost and boost.get("hint",""):
		y+=para(base,boost.hint,16,y,width-32,14,SKY,500).size.y+4
	line(base,16,y+1,width-32)
	var hint="%s %d성 발동   ·   놓으면 닫힘"%[h.name,u.rank] if u else "전장에 이 동료가 있어야 합니다"
	if id=="miracle_larva" and u:hint="전장의 라바와 코쿤 모두 우화   ·   놓으면 닫힘"
	txt(base,hint,Rect2(16,y+6,width-32,24),14,dye.lightened(.29),700,LEFT)
	base.size.y=y+41.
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

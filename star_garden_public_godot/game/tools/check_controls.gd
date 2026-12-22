extends SceneTree
## Offline UI integration test. Synthetic inputs on the real battle scene.
## The fixture is in memory. No player save is opened.
const Game=preload("res://scenes/Garden.tscn")
const P=preload("res://profile/journal.gd")
const AT=1797894000000
var app
var page
var failures=0
var count=0

func _initialize():
	start.call_deferred()

func wait_frames(n):
	for i in n:await process_frame

func input_at(p,pressed,touch):
	var e=InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
	e.position=root.get_final_transform()*p
	e.pressed=pressed
	if touch:e.index=0
	else:
		e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func check(value,info):
	count+=1
	if not value:
		failures+=1
		printerr("FAIL ",info)
	return value

func press(id):
	var button=app.by_key(id)
	if not check(is_instance_valid(button),id):return false
	var p=button.get_global_rect().get_center()
	input_at(p,true,false)
	await wait_frames(2)
	input_at(p,false,false)
	await wait_frames(36)
	return true

func cell(i):
	return page.board.global_position+page.board.size*page.D.cell(i)/page.D.GROUND

func start():
	var p=P.create_profile(AT)
	p.ftue=P.fresh_ftue(true)
	p.beginner=null
	p.settings.auto=false
	p.eventSeen=P.period("event",AT).id
	app=Game.instantiate()
	app.fixture=p
	app.clock_override=AT
	app.show_title=false
	root.add_child(app)
	await wait_frames(24)
	if await press("depart"):
		if await press("begin"):
			if check(app.run!=null,"battle"):await test_moves()
	print("INPUT ",P.Edition.ID," ",root.size," checks ",count," errors ",failures)
	await app.finish_exit()
	quit(1 if failures else 0)

func test_moves():
	page=app.base
	app.guide_hold=true
	var b=app.run
	b.s.board.fill(null)
	var hero=b.s.deck[0]
	var unit=b.make_unit(hero,1)
	unit.born=-1.
	b.s.board[7]=unit
	await wait_frames(6)
	var chain=[7,8,13,12,17,16,11,6,7]
	for touch in [false,true]:
		for n in 4:
			for i in range(chain.size()-1):
				var dest=chain[i+1]
				input_at(cell(chain[i]),true,touch)
				input_at(cell(dest),false,touch)
				check(b.s.board[dest]==unit and not page.field.actors.moving.has(unit.uid),"immediate drop "+str(dest))
			await wait_frames(1)
	b.s.board[12]=b.make_unit(hero,1)
	b.s.board[13]=b.make_unit(b.s.deck[1],1)
	await wait_frames(10)
	input_at(cell(7),true,true)
	input_at(cell(12),false,true)
	check(b.s.board[12] and b.s.board[12].rank==2 and not b.s.board[7],"merge")
	input_at(cell(12),true,false)
	input_at(cell(13),false,false)
	check(b.s.board[13] and b.s.board[13].rank==2 and b.s.board[12].hero==b.s.deck[1],"swap immediately after merge")

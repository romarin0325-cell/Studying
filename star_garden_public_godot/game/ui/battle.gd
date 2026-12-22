extends "res://ui/orders.gd"
var ended=false
var fade_in=0.
var omen
var herald
var coronation
var core_hit
var saving_age=0.
var saving_notice

func build():
	b=app.run
	if not b:return
	var chapter=B.chapter_for(s)
	var warm=chapter.part==2
	block(self,screen.grow(120),Color("0b182d"))
	var backdrop=cover(self,"bright-garden" if bright else "garden",screen.grow(72),Vector2(.5,.25),Color.WHITE if bright else Color("c597a6") if warm else Color("6a7c9d"))
	if bright:
		var shell=Color("fff0da") if warm else Color("e2f4ff")
		gradient(self,screen.grow(80),[Color("fffdf8ff"),Color(shell,.93),Color(shell,.86),Color("fffaf3ff")],false,[0.,.246,.77,.952])
	else:gradient(self,screen.grow(80),[Color("1a2236b0") if warm else Color("091735b0"),Color("050e26a3"),Color("041124fc")],false,[0.,.5,1.])
	var layout=preload("res://core/battle_layout.gd").plan(app.view,wide,app.tablet_board)
	var head=layout.head
	var pack=layout.pack
	var spells=layout.spells
	var dock=layout.dock
	area=layout.area
	rail=layout.rail
	wide=layout.wide
	if app.tablet_board:
		plate(self,head.grow(6),"veil",{"trim":Color("d8bf8c72"),"corner":-12.})
	elif wide:
		plate(self,rail.grow(8),"veil",{"corner":-16,"trim":Color("d8bf8c62")})
	edge_frame()
	board=place(self,TextureRect.new(),area)
	board.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	board.stretch_mode=TextureRect.STRETCH_SCALE
	board.set_meta("action","arena")
	field=Field.instantiate()
	field.use_hdr_2d=get_window().use_hdr_2d
	add_child(field)
	var ratio=get_window().size.x/float(get_window().content_scale_size.x)
	field.bind(self,board,board.size*ratio)
	coronation=place(self,preload("res://ui/coronation.gd").new(),area).bind(self)
	omen=place(self,preload("res://ui/omen.gd").new(),area).bind(self)
	core_hit=place(self,preload("res://ui/core_hit.gd").new(),area).bind(self)
	herald=place(self,preload("res://ui/herald.gd").new(),area).bind(self)
	end_state=app.complete_wait>=0.
	build_orders(head,pack,spells,dock)
	if end_state:retire_orders()
	elif vm.get("selected",-1)>=0:pick(vm.selected)
	update_hud()
	if app.entry_delay>0 and not reduced:
		var tw=create_tween()
		board.modulate=Color(.47,.61,.78)
		tw.tween_property(board,"modulate",Color.WHITE,.42)
		app.cue("deploy")

func update_hud():
	super.update_hud()
	if core_hit:core_hit.update()

func on_signal(e):
	if e.type=="leak":core_hit.hit(e)
	elif e.type=="bossApproach":herald.incoming(e.wave)
	elif e.type=="merge" and e.rank>=5:coronation.hail(e)

func cutin(item):
	omen.start(item)

func edge_frame():
	plate(self,area.grow(4),"dark",{"corner":-8.,"trim":Color("febc69a3"),"edge":1.25})
	var x=area.get_center().x
	var n=area.size.x
	for y in [area.position.y-2,area.end.y+1.]:
		line(self,x-n*.49,y,n*.98,Color("87c4e551"))
		gradient(self,Rect2(x-n*.42,y,n*.84,2.),[Color("ffdd8b00"),Color("fff0bca1"),Color("ffdd8b00")],true)

func _process(dt):
	if dormant or not is_instance_valid(field) or not app.run:return
	handle_hold(dt)
	if app.stack or app.paused or app.suspended:return
	hud_age+=dt
	if inspect_due or hud_age>=.075 or end_state:
		update_hud()
		inspect_due=false
	if end_state and app.complete_wait==0. and not saving_notice:
		saving_age+=minf(dt,.1)
		if saving_age>.36:
			# The only delay a player can still see here is the journal.
			# Put the status over the disabled commands, clear of the hit.
			var slot=Rect2(go_btn.position,auto_btn.position+auto_btn.size-go_btn.position)
			saving_notice=plate(self,slot,"caption",{"trim":GOLD})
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
		if n==strip_hotspot:continue
		if reduced:n.modulate.a=.46
		else:n.create_tween().tween_property(n,"modulate:a",.46,.16)

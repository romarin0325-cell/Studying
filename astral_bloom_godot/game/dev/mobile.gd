extends "res://dev/harness.gd"
## Exercise InputEventScreenTouch through the real Viewport, including the built-in Controls.
## Insets and keyboard heights are simulated. This is not a device benchmark.
func touch_control(c):
	var pos=(c.get_global_rect().get_center()-ui.safe.position)/ui.zoom
	finger(3,pos,true)
	finger(3,pos,false)
	await flush(3)

func fit(panel,amount):
	var height=roundi(app.size.y*amount)
	panel.adjust(height)
	await flush()
	var region=Rect2(ui.safe.position,Vector2(ui.safe.size.x,minf(ui.safe.end.y,app.size.y-height)-ui.safe.position.y)).grow(1.)
	var a=panel.apply.get_global_rect()
	var c=panel.cancel.get_global_rect()
	var text=panel.entry.get_global_rect()
	expect(region.encloses(a) and region.encloses(c) and region.encloses(text),"keyboard %.0f%% buttons and text in safe area"%(100*amount))
	expect(not a.intersects(c) and not a.intersects(text) and not c.intersects(text),"keyboard %.0f%% no overlap"%(100*amount))
	expect(a.size.y>=minf(34.,ui.zoom*45.),"sufficient hit height")
	if panel.paste:
		var paste=panel.paste.get_global_rect()
		expect(region.encloses(paste) and not paste.intersects(text),"restore clipboard action above editor")
		expect(not paste.intersects(panel.heading.get_global_rect()) and not paste.intersects(panel.hint.get_global_rect()),"clipboard action clears hint")
	out.append({"keyboard_px":height,"bounds":str(region),"apply":str(a),"entry":str(text)})

func run(host):
	setup(host)
	ar.raw.tutorial=true
	await flush()
	var safe=Rect2(app.size*Vector2(.021,.057),app.size*Vector2(.964,.898))
	app.layout_in(safe)
	await flush()
	expect(safe.grow(1.).encloses(ui.safe),"canvas inside simulated cutout and nav bar")
	var previous=ui.safe
	app.layout_in(Rect2())
	expect(ui.safe==previous,"empty OS bounds do not collapse layout")
	await shot("notch-home")
	for area in ui.areas:
		expect(ui.touch_hit(area[1].get_center())==area[0],"direct "+area[0])
	if not ui.wide:
		var icon=mark("settings")
		var edge=icon+Vector2(23,0)
		expect(ui.hit(edge)=="" and ui.touch_hit(edge)=="settings","extra touch zone only")
		expect(ui.touch_hit(icon-Vector2(24,0))=="help","closer neighbour across the gap")
		finger(5,edge,true)
		finger(5,edge,false)
		await flush()
		expect(ui.page=="settings","edge tap opens intended panel")
		await press(KEY_ESCAPE)
		var slots=Vector2(236,77)
		finger(5,slots,true)
		finger(5,slots,false)
		await flush()
		expect(ui.page=="relics","portrait equipment inspection")
		await press(KEY_ESCAPE)
		var k=ar.prefs.mode+"-"+str(app.stage_id)
		ar.raw.best[k]=12345678
		await shot("notch-best")
		ar.raw.best.erase(k)
		var old_mode=ar.prefs.mode
		ar.prefs.mode="hard"
		app.stage_id=ar.event()
		var tag_key="hard-"+str(app.stage_id)
		ar.raw.best[tag_key]=99999999
		await shot("notch-event")
		ar.raw.best.erase(tag_key)
		ar.prefs.mode=old_mode
		app.stage_id=0
		await flush()
	await click("library","library",true)
	await click("search","",true)
	if expect(app.overlay!=null,"search control open"):
		var win=app.overlay
		win.entry.text="amenities"
		for portion in [0.,.44,.58,.65]:
			await fit(win,portion)
		await shot("notch-search")
		await touch_control(win.apply)
		expect(not app.overlay and ui.query_word=="amenities" and ui.roster.size()>0,"tap on built-in Search applies filter")
		if app.overlay:app.close_entry()
		await flush()
	await press(KEY_ESCAPE)
	await click("settings","settings",true)
	await click("restore","",true)
	if expect(app.overlay!=null,"backup dialog open"):
		var win=app.overlay
		for portion in [0.,.44,.58,.65]:
			await fit(win,portion)
		win.entry.text="{invalid"
		await touch_control(win.apply)
		expect(app.overlay and "백업을 읽을 수 없어요." in win.hint.text and win.hint.is_visible_in_tree(),"bad JSON warning visible with keyboard")
		await shot("notch-restore")
		if app.overlay:await touch_control(win.cancel)
		expect(not app.overlay and ui.page=="settings","touch cancellation")
		if app.overlay:app.close_entry()
		await flush()
	await click("notice","",true)
	if expect(app.overlay!=null,"credits open"):
		var win=app.overlay
		win.entry.scroll_vertical=0.
		var start=(win.entry.get_global_rect().get_center()-ui.safe.position)/ui.zoom
		finger(3,start,true)
		for n in 7:
			var e=InputEventScreenDrag.new()
			e.index=3
			e.position=pixel(start-Vector2(0,16*(n+1)))
			e.relative=Vector2(0,-16)*ui.zoom
			send(e)
			await flush(1)
		finger(3,start-Vector2(0,112),false)
		await flush(3)
		expect(win.entry.scroll_vertical>0,"swipe long credits")
		await touch_control(win.cancel)
		expect(not app.overlay,"touch closes credits")
		if app.overlay:app.close_entry()
		await flush()
	await press(KEY_ESCAPE)
	await click("go","flight",true)
	var g=app.game
	if g:
		await flush(4)
		var r=Rect2(app.arena.position,app.arena.size)
		expect(safe.grow(1.).encloses(r),"playfield inside OS bounds")
		var mid=ui.field.get_center()
		for area in ui.areas:
			var q=area[1].end+Vector2(1,1)
			expect(ui.hit(q)==ui.touch_hit(q),"no extra field hit zone "+area[0])
		finger(4,mid,true)
		drag(4,mid+Vector2(59,-64))
		await flush()
		expect(app.point==4 and g.player.targetX>260.,"inset relative movement")
		finger(4,mid,false)
		await shot("notch-flight")
		await click("pause","pause",true)
		await flush(3)
		var vp=app.arena.get_node("Arena")
		# UPDATE_ONCE is consumed by the rendering server. Check pixels, not just the requested mode.
		var held=vp.get_texture().get_image().get_data()
		var dot=Polygon2D.new()
		dot.polygon=PackedVector2Array([Vector2(203,310),Vector2(235,310),Vector2(235,336),Vector2(203,336)])
		dot.color=Color.MAGENTA
		dot.z_index=3500
		app.stage.add_child(dot)
		await flush(3)
		expect(app.frame_held and held==vp.get_texture().get_image().get_data(),"paused frame stays intact")
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		await flush(3)
		expect(held!=vp.get_texture().get_image().get_data(),"explicit single redraw works")
		dot.queue_free()
		app.layout()
		await flush()
		await click("resume","flight",true)
		expect(app.running and not app.paused,"resume after resize")
		await flush(3)
		expect(not app.frame_held and app.arena.get_node("Arena").render_target_update_mode==SubViewport.UPDATE_ALWAYS,"world refresh on resume")
		app.go_home()
		await flush()
		expect(app.sky.visible and not app.arena.visible,"release playfield restores home art")
	finish("mobile")

extends "res://ui/page.gd"
## Reading progress uses the same last-paragraph fraction as the web save.
## The canvas and the text scroll are independent: changing text size, viewing
## the illustration or rotating the phone restores the last reading position.
const PrintView=preload("res://ui/print_view.gd")
var who
var character
var narrative
var tex
var reading=false
var expanded=false
var pane
var col
var book
var leaf
var knob
var ink
var heading
var after
var caption
var reveal
var marked=false
var pending=-1
var save_age=.0
var ratio=0.
var rect
var sheet_width
var read_y=0.
var font_size=19
var progress
var foot
var art_mode=false
var index=0
var fresh=false
var k
var tally
var rising
var bonus
var actions
var pg_last=0
var hold=false
var first_frame=Rect2()
var display_root
var cover_turn

func build():
	who=vm.id
	expanded=vm.get("expanded",false)
	art_mode=page_id=="artwork"
	if art_mode:
		for j in P.G.CONSTELLATIONS.size():
			var entry=P.G.CONSTELLATIONS[j]
			if entry.id==who:
				k=entry
				index=j
				break
		if not k or not who in p.study.library.unlocked:
			quit.call_deferred()
			return
		draw_artwork()
		return
	character=P.H[who]
	narrative=P.stories[who]
	if not has_memory(who):
		locked()
		return
	var st=P.request_state(p,now)
	after=P.lines.AFTERWORDS.get(who) if who in st.after else null
	font_size=clampi(app.prefs.get_value("reader","size",20 if wide else 19),16,25)
	reading=vm.get("reading",false)
	tex=A.texture("memory-"+who)
	caption=narrative.title
	heading=character.name+"   ·   인연의 기억"
	pg_last=narrative.paragraphs.size()-1
	draw_memory()

func arrive():
	if page_id=="memory" and first_frame.has_area() and who in app.session.get("new_books",{}):
		app.session.new_books.erase(who)
		if not reduced:
			cover_turn=preload("res://ui/binding.gd").new()
			cover_turn.begin(self,first_frame,character)
	if reduced:return
	if first_frame.has_area() or art_mode:
		# Dim the current page before the new print develops. Applying the
		# same opacity to every layer would show two faces through the book.
		var veil=block(self,outer,Color("07142a"))
		modulate.a=.29
		var reveal_page=create_tween().set_trans(Tween.TRANS_SINE)
		reveal_page.tween_property(self,"modulate:a",1.,.055).set_ease(Tween.EASE_IN)
		reveal_page.tween_property(veil,"modulate:a",0.,.136).set_ease(Tween.EASE_OUT)
		reveal_page.tween_callback(veil.queue_free)
	else:
		modulate.a=.0
		create_tween().tween_property(self,"modulate:a",1.,.16).set_trans(Tween.TRANS_SINE)

func backdrop():
	block(self,outer,Color("050d1c"))
	if not expanded:
		cutout(self,tex,outer,0.,0.,Vector2(.45,.24),{"melt":1.,"wash":Color("16204e",.92),"wash_axis":Vector2(0.,1.),"wash_from":-1.,"wash_to":-.5})
		var size_=56 if wide else 46
		icbtn(self,Rect2(W-margin-size_,21 if wide else 16,size_,size_),"close","close",quit,"float",24)
		var span=minf(W-2*margin-size_*2-18,800.)
		var top=17. if wide else 11.
		txt(self,heading,Rect2((W-span)*.5,top,span,24),14,SKY,760)
		var px=27 if wide else 22
		var tw=minf(A.measure(caption,px,880,"title"),span)
		marker(self,(W-tw)*.5-7.,top+26.+px*.98,tw+14.,px*.32,Color("2f8fd0"))
		txt(self,caption,Rect2((W-span)*.5,top+24,span,41),px,CREAM,880,MID,"title")
	else:
		block(self,screen,Color("020714"))

func art_panel(r,whole=false):
	var fit=A.fit(r,tex)
	display_root=layer(self,screen)
	display_root.pivot_offset=fit.get_center()
	if not whole:
		plate(display_root,fit.grow(7),"plate",{"fill":Color.WHITE,"tone":true,"corner":8.,"lean":0.,"edge":0.,"facet":0.,"depth":4.,"soft":18.,"drop":Color(.02,.04,.14,.5)})
	pane=place(display_root,PrintView.new(),r,true)
	pane.name="Art"
	pane.set_meta("action","image")
	pane.bind(tex)
	pane.tapped.connect(view_toggle)
	return fit

func draw_memory():
	backdrop()
	if expanded:
		art_panel(screen,true)
		zoom_buttons()
		return
	var top=103. if wide else 91.
	var base=H-(101. if wide else 99.)
	var height=base-top
	if not reading:
		var max_width=minf(W-2.*margin,height*.87)
		first_frame=art_panel(Rect2((W-max_width)*.5,top,max_width,height))
	elif wide:
		var pad=clampf(W*.026,27.,48.)
		var width=minf(W-2.*margin,height*2.045)
		var x=(W-width)*.5
		var left=minf(width*.427,height*.708)
		art_panel(Rect2(x,top,left,height))
		reader(Rect2(x+left+pad,top-5,width-left-pad,height+10))
	else:
		var w=minf(W-2*margin,771)
		reader(Rect2((W-w)*.5,top-5,w,height+11))
	var toggle_key="image" if reading else "eye"
	icbtn(self,Rect2(margin,21 if wide else 16,56 if wide else 46,56 if wide else 46),"view",toggle_key,view_toggle,"float",23)
	var width=minf(728.,W-2*margin)
	foot=layer(self,Rect2((W-width)*.5,H-78,width,62))
	var slot1=(width-16)*.295
	var slot2=(width-16)*.411
	var on=p.lobby==who
	btn(foot,Rect2(0,0,slot1,57),"story","그림" if reading else "이야기",story_toggle,"button",17,"image" if reading else "library")
	btn(foot,Rect2(slot1+8,0,slot2,57),"lobby","홈에서 내리기" if on else "홈에 걸기",hang,"teal" if on else "button",16,"home")
	btn(foot,Rect2(slot1+slot2+16,0,width-slot1-slot2-16,57),"confirm","닫기",quit,"gold",18)

func reader(r):
	rect=r
	sheet_width=r.size.x
	var surface=plate(self,r,"panel",{"corner":14.,"lean":0.})
	Day.mark(surface,bright)
	var x=clampf(sheet_width*.06,19.,49.)
	var top=72.
	var w=sheet_width-2*x
	col=Color("22335c") if bright else Color("eaf1ff")
	ink=Color("2b6cd4") if bright else Color("7fe3f2")
	progress=txt(surface,"0%",Rect2(x,14,66,33),17,SKY,850,LEFT,"num")
	var step=47
	for i in 2:
		btn(surface,Rect2(sheet_width-x-(2-i)*(step+4),11,step,40),"larger" if i else "smaller","가",font_step.bind(1 if i else -1),"button",19 if i else 14)
	var left=x+58
	var right=sheet_width-x-117
	var width=right-left
	knob=meter(surface,Rect2(left,28,width,6),0.,SKY)
	line(surface,x,58,w,Color("d3deec") if bright else Color("4b5b97"))
	vm.erase("scroll_read")
	leaf=scroll(surface,Rect2(x,top,w,r.size.y-top-18),"read")
	book=leaf.get_parent()
	book.focus_mode=FOCUS_ALL
	read_y=12
	for line_ in narrative.paragraphs:paragraph(line_,w)
	if after:
		read_y+=21
		block(leaf,Rect2(0,read_y,w,1),Color("d3deec") if bright else Color("4b5b97"))
		read_y+=25
		pin(leaf,w*.5,read_y,"후일담",GOLD,13,true,23,MID)
		read_y+=30
		txt(leaf,after.title,Rect2(0,read_y,w,44),24,col,770,MID,"title")
		read_y+=61
		for line_ in after.paragraphs:paragraph(line_,w)
	read_y+=9
	block(leaf,Rect2(w*.42,read_y,w*.16,3),A.LEMON)
	read_y+=39
	extent(leaf,read_y)
	var page=p.memories.get(who,{}).get("page",0)
	vm.anchor=vm.get("anchor",float(page)/maxf(1.,pg_last))
	hold=true
	restore.call_deferred()

func paragraph(line_,span):
	var txt_=""
	var speaking=false
	var begins=line_.begins_with("“") or line_.begins_with('"')
	var stylized="#2462c9" if bright else "#8fe6f3"
	var pad=16. if begins else 1.
	var wrapped=A.compose(line_,span-pad-2,font_size,600)
	for ch in wrapped:
		if not speaking and ch in ['"',"“"]:
			txt_+="[color="+stylized+"]"+ch
			speaking=true
		elif speaking and ch in ['"',"”"]:
			txt_+=ch+"[/color]"
			speaking=false
		else:txt_+=ch
	if speaking:txt_+="[/color]"
	var label=rich(leaf,txt_,pad,read_y,span-pad-2,font_size,col,540,8,false)
	label.add_theme_font_override("normal_font",A.font(600))
	label.add_theme_font_size_override("normal_font_size",font_size)
	label.size.y=ceilf(label.get_content_height())+3
	if begins:block(leaf,Rect2(1,read_y+4,2,label.size.y-8),Color(ink,.54))
	read_y+=label.size.y+font_size*.81

func max_scroll():
	var bar=book.get_v_scroll_bar()
	return maxf(0.,bar.max_value-bar.page)

func restore():
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(book):return
	# ScrollContainer exposes a rounded pixel index. Keep the Range value so
	# repeated font changes and window resizes do not accumulate rounding.
	var bar=book.get_v_scroll_bar()
	bar.value=max_scroll()*vm.anchor
	hold=false
	bar.value_changed.connect(scroll_changed)
	scroll_changed(bar.value)

func scroll_changed(y):
	if hold or not is_visible_in_tree():return
	var max_y=max_scroll()
	ratio=1. if max_y<=1. else clampf(y/max_y,0.,1.)
	vm.anchor=ratio
	progress.text="%d%%"%roundi(ratio*100.)
	refill(knob,ratio)
	pending=roundi(ratio*pg_last)
	save_age=.24

func _process(dt):
	if pending<0:return
	save_age-=dt
	if save_age<=0:commit()

func commit():
	if pending<0:return
	var page=pending
	pending=-1
	if page!=p.memories.get(who,{}).get("page",-1):
		act("memory",{"id":who,"page":page})
	if page==pg_last and after and not who in P.request_state(p,now).read:
		act("requestAfterRead",{"hero":who},false)

func leaving():commit()

func font_step(step):
	commit()
	var wanted=clampi(font_size+step*2,16,25)
	if wanted==font_size:return
	app.prefs.set_value("reader","size",wanted)
	app.save_prefs()
	refresh()

func story_toggle():
	vm.reading=not reading
	vm.expanded=false
	commit()
	app.cue("page")
	refresh()

func view_toggle():
	vm.expanded=not expanded
	commit()
	refresh()

func hang():
	var on=p.lobby==who
	if act("lobby",{"id":null if on else who}).ok:
		refresh()
		note("홈 배경을 기본으로 되돌렸습니다." if on else character.name+"의 기억을 홈에 걸었습니다.")

func back():
	if expanded:
		view_toggle()
		return true
	return false

func quit():
	commit()
	app.close()

func zoom_buttons():
	icbtn(self,Rect2(W-margin-48,margin*.68+3,48,48),"shrink","shrink",view_toggle,"float",21)
	icbtn(self,Rect2(W-margin-48,H-72,48,48),"zoom_in","plus",zoom.bind(1.41),"float",20)
	icbtn(self,Rect2(W-margin-107,H-72,48,48),"zoom_out","minus",zoom.bind(1./1.41),"float",20)

func zoom(mult):
	pane.set_zoom(pane.zoom*mult)

func hotkey(e):
	if expanded:
		if e.keycode in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]:zoom(1.25)
		elif e.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]:zoom(.8)
		elif e.keycode==KEY_SPACE:view_toggle()
		else:return false
		return true
	if e.keycode==KEY_SPACE and not art_mode:
		story_toggle()
		return true
	if not reading or not book:return false
	if e.keycode in [KEY_DOWN,KEY_UP]:book.scroll_vertical+=60 if e.keycode==KEY_DOWN else -60
	elif e.keycode in [KEY_PAGEDOWN,KEY_PAGEUP]:book.scroll_vertical+=book.size.y*(.81 if e.keycode==KEY_PAGEDOWN else -.81)
	elif e.keycode==KEY_END:book.scroll_vertical=max_scroll()
	elif e.keycode==KEY_HOME:book.scroll_vertical=0
	else:return false
	return true

func locked():
	var shade=block(self,outer,Color("101d45a6") if bright else Color("050a1fcc"))
	if not app.low and not reduced and app.stack.size()<2:
		shade.material=ShaderMaterial.new()
		shade.material.shader=preload("res://ui/dusk.gdshader")
	var w=minf(W-32,475)
	var h=526
	var frame=plate(self,Rect2((W-w)*.5,(H-h)*.5,w,h),"panel",{"corner":14.,"lean":0.})
	Day.mark(frame,bright)
	txt(frame,character.name+"   ·   잠긴 기억",Rect2(15,20,w-30,24),14,SKY,760)
	txt(frame,narrative.title,Rect2(15,48,w-30,39),23,CREAM,880,MID,"title")
	art(frame,A.figure(who),Rect2(24,100,w-48,210))
	var e=p.heroes[who]
	bond_strip(frame,Rect2(w*.18,323,w*.64,28),e.bond if e.owned else 0)
	var description="호감도 %d 달성 시 해금   현재 %d"%[narrative.unlockBond,e.bond] if e.owned else "아직 보유하지 않은 동료입니다."
	txt(frame,description,Rect2(14,367,w-28,31),17,WHITE)
	if e.owned:
		btn(frame,Rect2(18,h-82,w*.42,59),"close","닫기",quit,"button",17)
		btn(frame,Rect2(25+w*.42,h-82,w*.58-43,59),"to_bond","선물하러 가기",go_bond,"gold",17)
	else:btn(frame,Rect2(18,h-82,w-36,59),"close","닫기",quit,"gold",17)

func go_bond():
	quit()
	if app.top().page_id!="bond":show_sheet("bond",{"id":who})

func draw_artwork():
	tex=A.texture("library-"+who)
	if not who in app.seen:
		app.seen.append(who)
		app.save_prefs()
		vm.fresh=true
	fresh=vm.get("fresh",false)
	caption=k.title
	heading="No. %02d   ·   "%(index+1)+k.name+("   완성" if fresh else "")
	backdrop()
	if expanded:
		art_panel(screen,true)
		zoom_buttons()
		return
	var n=P.G.CONSTELLATIONS.size()
	var count=p.study.library.unlocked.size()
	var side=wide and k.ratio<=1.
	var bottom=H-(228. if fresh else 171.)
	var top=105.
	var max_w=minf(W-2.*margin,1172.)
	var bar_w=minf(max_w,604.)
	var left=(W-max_w)*.5
	var image_area=Rect2(left,top,max_w,bottom-top)
	var base=(W-bar_w)*.5
	var y=bottom+20.
	if side:
		var gap=44.
		bar_w=max_w*.41
		base=left+max_w-bar_w
		y=H*.34
		image_area=Rect2(left,top,max_w-bar_w-gap,H-top-33)
	var frame=art_panel(image_area)
	var intro=not reduced and fresh and not vm.get("revealed",false)
	vm.revealed=true
	icbtn(self,Rect2(margin,21 if wide else 16,56 if wide else 46,56 if wide else 46),"view","eye",view_toggle,"float",22)
	if intro:
		var fade=block(self,frame,Color("051630"))
		var constellation=place(self,preload("res://ui/constellation.gd").new(),frame)
		constellation.arrange(k,k.stars.size(),false,true,true)
		var t=fade.create_tween()
		t.tween_interval(.51)
		t.tween_property(fade,"modulate:a",0.,1.26).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(constellation,"modulate:a",0.,.84).set_delay(.73)
		t.parallel().tween_callback(func():sparkle(self,frame.get_center(),GOLD,2.6)).set_delay(.59)
		t.tween_callback(fade.queue_free)
		t.tween_callback(constellation.queue_free)
		app.cue("star")
	var hint=para(self,"“"+k.line+"”",base,y,bar_w,19 if wide else 16,CREAM,680,MID,4)
	y+=hint.size.y+4
	txt(self,"루미",Rect2(base,y,bar_w,24),14,SKY,760)
	y+=31 if not side else 61
	if fresh:
		var row=layer(self,Rect2(base,y,bar_w,32))
		var step=minf(39.,(bar_w-98.)/n)
		for j in n:
			var spec=P.G.CONSTELLATIONS[j]
			var x=bar_w*.5-step*n*.5-33.+step*(j+.5)
			icon(row,"star",x,14,28 if j==index else 20,Color.WHITE if spec.id in p.study.library.unlocked else Color(.41,.55,.77,.52))
		txt(row,"%d / %d"%[count,n],Rect2(bar_w*.5+step*n*.5-26,0,76,29),17,GOLD,735)
		y+=37.
		if intro:
			pulse_in(row,1.18,Vector2(0,14),.28)
			var t=row.create_tween()
			t.tween_interval(1.51)
			t.tween_callback(func():sparkle(row,Vector2(bar_w*.5+step*(index+.5-n*.5)-33.,14),GOLD,.85))
		var next=P.G.CONSTELLATIONS[index+1] if index+1<n else null
		var msg="다음 별자리   ·   "+next.name if next else "일곱 그림이 전부 걸렸어. 고마워, 형아!"
		txt(self,msg,Rect2(base,y,bar_w,26),16,SKY,620)
		y+=48.
	var pos=y+34 if side else H-75
	btn(self,Rect2(base,pos,bar_w,55),"confirm","서재에 걸기" if fresh else "닫기",return_to_gallery if fresh else quit,"gold",18,"library" if fresh else "")

func return_to_gallery():
	var from_result=app.stack.any(func(n):return n.page_id=="result")
	quit()
	if from_result:return
	app.go("library",{"index":index,"stamp":who},true)


extends "res://tools/studio_look.gd"
## A read-only lens on the same textures, keyed AnimationPlayer and shaders.
## Use the copy field when a portrait crop or lobby focal point is approved.
const Exp=preload("res://ui/expression.gd")
const Figure=preload("res://ui/figure.gd")
const LABELS=["원화","반쯤","감기","웃음"]
const DIRECTION=["정면","뒷면","왼쪽","오른쪽"]
var id=""
var mode=""
var source=""
var hero={}
var fx={}
var bg=0
var inner=Rect2()
var left=Rect2()
var right=Rect2()
var atlas
var warmup
var actor
var still=-2
var enabled=false
var cut=[]
var frame=0
var cells=Vector2i.ONE
var boxes=[]
var left_area=Rect2()
var drag=false
var focus=Vector2.ZERO
var zoom=1.
var writing=false
var preview
var readout
var output
var player:AudioStreamPlayer
var wave=PackedFloat32Array()
var playing=false
var reference=""
signal proposed(item)
var changed_art=false
var cut_editor
var cut_point=[]
var strike_editor
var strike_data={}

func dispose():
	strike_editor=null
	strike_data={}
	cut_editor=null
	cut_point=[]
	super.dispose()

func bind(mode_,key,color_bg,staged=null,prior=null):
	dispose()
	bg=color_bg
	mode=mode_
	id=key
	hero=D.H.get(id,{})
	fx={}
	enabled=true
	frame=0
	drag=false
	cells=Vector2i.ONE
	left_area=Rect2()
	boxes=[]
	actor=null
	cut=[]
	preview=null
	playing=false
	wave.clear()
	writing=false
	player=null
	readout=null
	output=null
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	clip_contents=true
	inner=Rect2(0,0,size.x,size.y-54)
	var half=floorf(inner.size.x*.505)
	left=Rect2(0,0,half-7,inner.size.y)
	right=Rect2(half+7,0,size.x-half-7,inner.size.y)
	match mode:
		"face","sheet","crop":source="unit-"+id
		"print":source="memory-"+id
		"skill":source="eyes-"+id
		"object":source=D.R[id].atlas
		"atlas":source=id
		"sound":source=""
		_:source=""
	atlas=A.texture(source) if source in D.textures else null
	reference=D.textures[source].file if atlas else ""
	changed_art=staged!=null and mode in ["sheet","crop","print","skill"]
	if changed_art:atlas=staged
	if source and atlas==null:enabled=false
	if enabled:
		match mode:
			"face":prepare_face()
			"sheet":
				prepare_sheet()
				if prior:strike_data=prior.value
			"crop","print":
				prepare_crop()
				if prior:restore_view(prior)
			"skill":
				prepare_skill()
				if prior:cut_point=prior.value
			"object":prepare_object()
			"atlas":prepare_atlas()
			"sound":prepare_sound()
	queue_redraw()
	return reference

func _draw():
	if not enabled:
		panel(inner)
		text_at("연결된 원화를 찾을 수 없습니다.",inner.get_center()-Vector2(121,0),19,BLUSH)
		return
	match mode:
		"face":paint_face()
		"sheet":paint_sheet()
		"crop","print":paint_crop()
		"skill":paint_skill()
		"object":paint_object()
		"atlas":paint_atlas()
		"sound":paint_sound()

func _process(_dt):
	if is_instance_valid(player) and (playing or player.playing):
		playing=player.playing
		if "play" in controls:controls.play.text="멈춤" if playing else "듣기"
		queue_redraw()

func _gui_input(event):
	if not enabled:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drag=false
		if not event.pressed:return
		var p=event.position
		if mode in ["crop","print"] and left_area.has_point(p):
			drag=true
			shift_point(p)
		elif mode=="face" and left.has_point(p):greet()
		elif mode=="atlas" and left_area.has_point(p):
			var xy=Vector2i((p-left_area.position)*Vector2(cells)/left_area.size)
			choose_frame(xy.y*cells.x+xy.x)
		elif mode=="sound" and inner.has_point(p):
			var place=clampf((p.x-27.)/(inner.size.x-54.),0.,1.)
			player.play(player.stream.get_length()*place)
		else:
			for i in boxes.size():
				if boxes[i].has_point(p):
					if mode=="face":pose(i-1)
					elif mode=="sheet":choose_frame(i)
					break
	elif event is InputEventMouseMotion and drag and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		shift_point(event.position)

func keycode(code):
	if not enabled:return
	if strike_editor:
		if code==KEY_SPACE:strike_editor.play()
		elif code in [KEY_LEFT,KEY_RIGHT]:strike_editor.select(strike_editor.view+(1 if code==KEY_RIGHT else -1))
	elif mode=="face":
		if code==KEY_SPACE:greet()
		elif code>=KEY_1 and code<=KEY_4:pose(code-KEY_1-1)
		elif code==KEY_0:pose(-2)
	elif mode in ["sheet","atlas"] and code in [KEY_LEFT,KEY_RIGHT]:choose_frame(frame+(1 if code==KEY_RIGHT else -1))
	elif mode=="skill" and cut_editor and code==KEY_SPACE:cut_editor.play()
	elif mode in ["sound","skill"] and code==KEY_SPACE:listen()

func cell_image(key,tex,area):
	var cell=attach(TextureRect.new(),key,area)
	cell.texture=tex
	cell.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	cell.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cell.mouse_filter=MOUSE_FILTER_IGNORE
	cell.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return cell

func prepare_face():
	actor=Figure.new().configure(self,id,left.grow(-27.))
	var model=actor.expression
	var f=hero.art.frame
	var crop=Rect2(clampf(f.x-113,0,286),clampf(f.y-29,0,395),226,117)
	var window=A.cut(atlas,Rect2(crop.position*atlas.get_size()/1024.,crop.size*atlas.get_size()/1024.))
	var available=right.size.y-2*13
	var h=floorf((available-3*26)/4.)
	var row_w=(right.size.x-12)*.5
	preview=cell_image("lens",window,Rect2(right.position+Vector2(4,21),Vector2(right.size.x-8,2*h)))
	if model.art:preview.material=model.art
	for j in 4:
		var pos=right.position+Vector2((row_w+12)*(j%2),2*h+39+(h+39)*(j/2))
		var box_=Rect2(pos,Vector2(row_w,h+26))
		boxes.append(box_)
		var cell=cell_image("sample"+str(j),window,Rect2(pos+Vector2(2,23),Vector2(row_w-4,h)))
		if model.art:
			cell.material=model.art.duplicate()
			cell.material.set_shader_parameter("pose",j-1)
		elif j>0:cell.visible=false
	var rail=inner.end.y+12
	button("auto","자동",Rect2(0,rail,87,39),pose.bind(-2),true)
	for j in 4:
		button("pose"+str(j),LABELS[j],Rect2(95+j*91,rail,83,39),pose.bind(j-1)).disabled=j>0 and not model.art
	button("greet","인사",Rect2(461,rail,101,39),greet,false,"love")
	pose(-2)

func paint_face():
	sheet(bg,left)
	var hi=INK if bg==1 else LIGHT
	var available=actor.expression.art!=null
	sheet(bg,Rect2(right.position,Vector2(right.size.x,boxes[0].position.y-13)))
	text_at("확대",right.position+Vector2(14,15),13,hi,720)
	for k in 4:
		var r=boxes[k]
		sheet(bg,r)
		text_at(LABELS[k],r.position+Vector2(14,14),13,hi,730)
		if k-1==still:draw_style_box(box(Color.TRANSPARENT,AQUA,2,8),r)
		if not available and k>0:text_at("미등록",r.get_center()-Vector2(20,0),14,hi)
	text_at("원화 + 표정 시트" if available else "원화만 표시  ·  위치 검토 필요",Vector2(16,18),14,hi if available else Color("ed6999"),650)
	text_at("숫자 1–4로 고정    0 자동    Space 인사",Vector2(597,inner.end.y+31),15,WASH)

func pose(number):
	if not actor or not actor.expression.art:return
	still=number
	actor.expression.stop()
	actor.expression.cel=maxi(-1,number)
	actor.idle=number==-2
	actor.set_process(actor.idle)
	if actor.idle:actor.expression.due=1.25
	else:
		actor.reset_pose()
	style(controls.auto,still==-2)
	for j in 4:style(controls["pose"+str(j)],still==j-1)
	queue_redraw()

func greet():
	pose(-2)
	actor.hop()

func prepare_sheet():
	cells=Vector2i(2,2)
	left_area=A.fit(left.grow(-12),atlas)
	for i in 4:
		boxes.append(Rect2(left_area.position+Vector2(i%2,i/2)*left_area.size*.5,left_area.size*.5))
		cut.append(A.cut(atlas,Rect2(Vector2(i%2,i/2)*atlas.get_size()*.5,atlas.get_size()*.5)))
	for i in 4:
		button("dir"+str(i),DIRECTION[i],Rect2(91*i,inner.end.y+12,83,39),choose_frame.bind(i),i==0)
	button("stance","공격 동작",Rect2(size.x-134,inner.end.y+12,134,39),edit_strike,true,"play",15)
	choose_frame(0)

func edit_strike():
	if strike_editor:return
	for item in controls.values():item.hide()
	strike_editor=attach(preload("res://tools/studio_strike.gd").new(),"strike_editor",Rect2(Vector2.ZERO,size))
	strike_editor.open(self,strike_data)

func close_strike():
	strike_data=strike_editor.value()
	choose_frame(strike_editor.view)
	controls.erase("strike_editor")
	strike_editor.hide()
	strike_editor.queue_free()
	strike_editor=null
	for item in controls.values():item.show()
	controls.stance.grab_focus()

func choose_frame(n):
	frame=posmod(n,cells.x*cells.y)
	if mode=="sheet":
		for i in 4:style(controls["dir"+str(i)],frame==i)
	if mode=="atlas":
		readout.text="%d  /  %d"%[frame+1,cells.x*cells.y]
		preview=A.frame(source,frame,0.)
	queue_redraw()

func paint_sheet():
	sheet(bg,left)
	draw_texture_rect(atlas,left_area,false)
	for j in boxes.size():
		var r=boxes[j]
		draw_rect(r,AQUA if j==frame else Color("738799a1"),false,2. if j==frame else 1.)
	sheet(bg,right)
	var image_rect=spot(cut[frame],right.grow(-14))
	var pivot=image_rect.position+image_rect.size*Vector2(.5,hero.art.foot)
	draw_line(Vector2(right.position.x+10,pivot.y),Vector2(right.end.x-10,pivot.y),Color("ffa782aa"),1.)
	draw_circle(pivot,5.,Color("ffd699"),false,2.,true)
	text_at("원본 한 칸   %d × %d    ·    발 위치 %.4f    ·    ← →"%[atlas.get_width()/2,atlas.get_height()/2,hero.art.foot],Vector2(382,inner.end.y+32),15,WASH)


func prepare_crop():
	var rail=inner.end.y+12
	warmup=D.read_table("compositions").get(id,[.5,.21]) if mode=="print" else null
	var crop=mode=="crop"
	preview=A.cut(atlas,Rect2(Vector2.ZERO,atlas.get_size()*.5)) if crop else atlas
	left_area=A.fit(left.grow(-11),preview)
	output=field("snippet",Rect2(101,rail,size.x-357,39),true)
	button("reset","원위치",Rect2(0,rail,92,39),reset_crop,false,"reload")
	button("copy","복사",Rect2(size.x-247,rail,94,39),copy_crop,false,"copy")
	button("propose","수정안에 담기",Rect2(size.x-144,rail,144,39),propose,true,"plus")
	if crop:
		var offset=Vector2(right.position.x+28,right.end.y-128)
		var slider=attach(HSlider.new(),"scale",Rect2(offset+Vector2(71,0),Vector2(right.size.x-198,26)))
		slider.min_value=.5
		slider.max_value=minf(2.4,512./hero.art.frame.size)
		slider.step=.01
		slider.value_changed.connect(func(v):
			zoom=v
			refresh_crop())
	reset_crop()

func proposal():
	if mode=="sheet":
		return {"id":id,"kind":"stance","value":strike_editor.value() if strike_editor else strike_data}
	if mode=="skill":
		return {"id":id,"kind":"skill","value":cut_editor.value() if cut_editor else cut_point}
	var value=JSON.parse_string("{"+output.text+"}")
	if mode=="crop":
		value=value.catalog
		value.x=int(value.x)
		value.y=int(value.y)
	else:value=value[id]
	return {"id":id,"kind":mode,"value":value}

func propose():
	proposed.emit(proposal())

func restore_view(item):
	var v=item.value
	if mode=="sheet":
		strike_data=v
		choose_frame(item.get("view",0))
		edit_strike()
		strike_editor.cursor=item.get("time",-.023)
		strike_editor.load_variant(item.get("variant",0))
		if not item.get("slow",true):strike_editor.speed()
		return
	if mode=="skill":
		cut_point=v
		edit_frame()
		cut_editor.alternate=item.get("special",false)
		cut_editor.cursor=item.get("position",.261)
		cut_editor.select(item.get("setting",0))
		return
	if mode=="crop":
		focus=Vector2(hero.art.frame.x+v.x,hero.art.frame.y+v.y)
		zoom=v.zoom
		controls.scale.set_value_no_signal(zoom)
	else:focus=Vector2(v[0],v[1])
	refresh_crop()

func reset_crop():
	if mode=="crop":
		var f=hero.art.frame
		var c=hero.art.get("catalog",{})
		focus=Vector2(f.x+c.get("x",0),f.y+c.get("y",-3))
		zoom=c.get("zoom",1.19)
		controls.scale.set_value_no_signal(zoom)
	else:focus=Vector2(warmup[0],warmup[1])
	refresh_crop()

func shift_point(point):
	var where=((point-left_area.position)/left_area.size).clamp(Vector2.ZERO,Vector2.ONE)
	focus=(where*512.).round() if mode=="crop" else (where*1000.).round()/1000.
	refresh_crop()

func refresh_crop():
	controls.copy.text="복사"
	if mode=="crop":
		var f=hero.art.frame
		var k=atlas.get_width()/1024.
		var span=mini(int(atlas.get_width()/2),roundi(f.size*zoom*k))
		var corner=(focus*k-Vector2.ONE*(span*.5)).round().clamp(Vector2.ZERO,Vector2.ONE*(atlas.get_width()*.5-span))
		cut=[A.cut(atlas,Rect2(corner,Vector2.ONE*span))]
		output.text='"catalog": {"x": %d, "y": %d, "zoom": %.2f}'%[int(focus.x)-f.x,int(focus.y)-f.y,zoom]
	else:
		output.text='"%s": [%.3f, %.3f]'%[id,focus.x,focus.y]
		cut=[]
		for view in [Vector2(430,931),Vector2(1382,864)]:
			var land=view.x>view.y
			var framed=A.mounted(view,atlas.get_size(),land,87. if land else 69.,[focus.x,focus.y])
			var key="wide_print" if land else "phone_print"
			var frame_=print_box(view)
			cut.append(frame_)
			var image
			if key in controls:image=controls[key]
			else:
				image=cell_image(key,atlas,Rect2(frame_.position,view))
				image.stretch_mode=TextureRect.STRETCH_SCALE
				image.scale=frame_.size/view
				image.material=ShaderMaterial.new()
				image.material.shader=preload("res://ui/matting.gdshader")
				image.material.set_shader_parameter("drift",0.)
			image.material.set_shader_parameter("display",framed)
			image.material.set_shader_parameter("gallery",framed)
	queue_redraw()

func print_box(view):
	var land=view.x>view.y
	var area=right.grow(-24)
	var span=area.size.x*.355
	var width=area.size.x-span-11 if land else span
	var r=Rect2(area.position+Vector2(span+11 if land else 0.,63),Vector2(width,area.size.y-156.))
	return A.fit(r,view,Vector2(.5,0.))

func copy_crop():
	DisplayServer.clipboard_set(output.text)
	controls.copy.text="복사됨"

func paint_crop():
	sheet(bg,left)
	draw_texture_rect(preview,left_area,false)
	var norm=focus/512. if mode=="crop" else focus
	var point=left_area.position+left_area.size*norm
	if mode=="crop":
		var area=cut[0].region
		var scale_=left_area.size.x*2./atlas.get_width()
		var border=Rect2(left_area.position+area.position*scale_,area.size*scale_)
		draw_rect(border.grow(1.),INK,false,3.)
		draw_rect(border,AQUA,false,1.25)
	draw_circle(point,9.,INK,false,4.,true)
	draw_circle(point,9.,AQUA,false,1.6,true)
	draw_circle(point,2.,LIGHT,true,-1,true)
	panel(right)
	var area=right.grow(-24)
	if mode=="crop":
		var unit=minf((area.size.x-16)*.5,area.size.y-214.)
		var x=area.position.x
		var offset=right.end.y-115.
		text_at("왼쪽 그림을 끌어 도감의 중심을 정합니다.",area.position+Vector2(0,10),17,LIGHT,655)
		for i in 2:
			var tile=Rect2(x+i*(unit+16),area.position.y+61,unit,unit)
			sheet(bg,tile)
			spot(A.thumb(id) if i==0 else cut[0],tile)
			text_at("현재 도감" if i==0 else "수정안",Vector2(tile.position.x,tile.position.y-14),14,AQUA if i else WASH)
			var small=Rect2(tile.position.x+2,tile.end.y+7,54,54)
			spot(A.thumb(id) if i==0 else cut[0],small)
			text_at("54 px",Vector2(small.end.x+9,small.position.y+28),14,WASH)
		text_at("범위",Vector2(x,offset),15,LIGHT)
		text_at("%.2f"%zoom,Vector2(area.end.x-48,offset),15,AQUA)
		text_at("companions.json   /   art.catalog",Vector2(x,right.end.y-69),15,GOLD)
	else:
		text_at("눈 위치를 찍어 두 비율로 구도를 확인합니다.",area.position+Vector2(0,10),17,LIGHT,655)
		for i in 2:
			var frame_=cut[i]
			draw_rect(frame_.grow(1.),RIM,false,1.)
			text_at("세로" if i==0 else "가로",frame_.position-Vector2(0,13),14,WASH)
			controls["wide_print" if i else "phone_print"].material.set_shader_parameter("light",float(bg==1))
		text_at("compositions.json   /   "+id,Vector2(area.position.x,right.end.y-69),15,GOLD)
	text_at("수정안에 담은 좌표는 새 작업본에 적용합니다.",Vector2(area.position.x,right.end.y-38),15,WASH)

func prepare_skill():
	fx=D.read_table("effects")[id]
	for key in ["projectile","contact","emblem"]:
		var tile=fx[key]
		cut.append(A.frame(tile[0],tile[1]))
	for i in 3:
		var area=fx_box(i)
		var stamp=cell_image("fx"+str(i),cut[i],Rect2(area.position+Vector2(12,34),area.size-Vector2(24,72)))
		stamp.material=A._add
	new_player("res://audio/cues/"+fx.voice+".wav")
	button("play","듣기",Rect2(0,inner.end.y+12,99,39),listen,false,"sound")

	button("frame","컷인 구도",Rect2(size.x-122,inner.end.y+12,122,39),edit_frame,true,"",15)

func edit_frame():
	if cut_editor:return
	if player.playing:player.stop()
	for node in controls.values():node.hide()
	cut_editor=attach(preload("res://tools/studio_cut.gd").new(),"frame_editor",Rect2(Vector2.ZERO,size))
	cut_editor.open(self,cut_point)

func close_frame():
	cut_point=cut_editor.value()
	controls.erase("frame_editor")
	cut_editor.queue_free()
	cut_editor.hide()
	cut_editor=null
	for node in controls.values():node.show()
	controls.frame.grab_focus()

func fx_box(i):
	var top=floorf(inner.size.y*.458)+13
	var w=(size.x-26)/3.
	return Rect2(i*(w+13),top,w,inner.end.y-top)

func paint_skill():
	var band=Rect2(0,0,size.x,floorf(inner.size.y*.458))
	sheet(bg,band)
	spot(atlas,band.grow(-2))
	for j in 3:
		var area=fx_box(j)
		sheet(2 if bg==2 else 0,area)
		var tile=fx[["projectile","contact","emblem"][j]]
		var hue=LIGHT
		text_at(["발사체","명중","문장"][j],area.position+Vector2(16,21),16,hue,720)
		text_at("가산",Vector2(area.end.x-48,area.position.y+21),13,WASH)
		text_at("%s   ·   %d"%[tile[0],tile[1]],Vector2(area.position.x+16,area.end.y-19),14,hue)
	var y=inner.end.y+31
	text_at(fx.voice+"    /    "+hero.skill.name,Vector2(114,y),16,GOLD,670,"body",HORIZONTAL_ALIGNMENT_LEFT,size.x-495)
	text_at("충격  %.2f초     재생  %.2f초     강도  %.1f"%[fx.strike,fx.life,fx.punch],Vector2(size.x-366,y),14,WASH)

func prepare_object():
	var info=D.R[id]
	preview=A.frame(info.atlas,info.icon,0)
	cut=[A.thumb(id,"relics")]
	var sub=A.region.get("single",{}).get(info.atlas,{}).get(str(info.icon))
	reference=sub if sub else reference

func paint_object():
	var info=D.R[id]
	sheet(bg,left)
	spot(preview,left.grow(-30))
	panel(right)
	var area=right.grow(-28)
	text_at("도감용 크기",area.position+Vector2(0,12),17,WASH)
	var radius=168.
	for width in [164,74,36]:
		spot(cut[0],Rect2(area.position+Vector2(radius-168.,45.+(164-width)*.5),Vector2.ONE*width))
		radius+=width+36
	var p=area.position+Vector2(0,263)
	text_at("효과",p,17,AQUA)
	for line in A.compose(info.text,area.size.x-10,19).split("\n"):
		p.y+=32.
		text_at(line,p,19,LIGHT)
	text_at("%s  /  %d     ·     %d × %d px"%[info.atlas,info.icon,preview.get_width(),preview.get_height()],Vector2(0,inner.end.y+30),16,WASH)


func prepare_atlas():
	var a=D.textures[id].grid
	cells=Vector2i(a[0],a[1])
	left_area=A.fit(left.grow(-15.),atlas)
	var y=inner.end.y+12
	button("prior","이전",Rect2(0,y,88,39),func():choose_frame(frame-1),false,"prev")
	readout=attach(Label.new(),"cell_no",Rect2(92,y,105,39))
	readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	readout.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	button("next","다음",Rect2(201,y,88,39),func():choose_frame(frame+1),false,"next")
	controls.prior.disabled=cells==Vector2i.ONE
	controls.next.disabled=cells==Vector2i.ONE
	choose_frame(0)

func paint_atlas():
	sheet(bg,left)
	draw_texture_rect(atlas,left_area,false)
	var part=left_area.size/Vector2(cells)
	for j in cells.y:
		for i in cells.x:
			var r=Rect2(left_area.position+Vector2(i,j)*part,part)
			draw_rect(r,Color("929cb677"),false,1.)
	var window=Rect2(left_area.position+Vector2(frame%cells.x,frame/cells.x)*part,part)
	draw_rect(window.grow(1),INK,false,4.)
	draw_rect(window,AQUA,false,2.)
	sheet(bg,right)
	spot(preview,right.grow(-12))
	text_at("셀 번호 %d    ·    격자 %d × %d    ·    %d × %d px    ·    클릭 또는 ← →"%[frame,cells.x,cells.y,preview.get_width(),preview.get_height()],Vector2(329,inner.end.y+31),16,WASH)

func new_player(file):
	player=AudioStreamPlayer.new()
	add_child(player)
	player.stream=load(file)
	player.volume_db=-10
	player.max_polyphony=1

func listen():
	if player.playing:player.stop()
	else:player.play()

func prepare_sound():
	fx=D.read_table("cues").get(id.get_file(),{}) if id.begins_with("cues/") else {}
	reference="res://audio/"+id+".wav"
	if not FileAccess.file_exists(reference):reference="res://audio/"+id+".ogg"
	new_player(reference)
	if fx:player.volume_db=clampf(fx.gain,-36.,-7.)
	if reference.ends_with(".ogg"):
		# 압축된 곡은 재생기로 풀어 파형을 그린다.
		var playback=player.stream.instantiate_playback()
		playback.start()
		var each=maxi(1,int(player.stream.get_length()*AudioServer.get_mix_rate()/396.))
		for i in 396:
			var peak=0.
			for v in playback.mix_audio(1.,each):peak=maxf(peak,maxf(absf(v.x),absf(v.y)))
			wave.append(peak)
	var pcm=FileAccess.get_file_as_bytes(reference) if reference.ends_with(".wav") else PackedByteArray()
	# These source files are 16-bit little-endian PCM. Imports may be compressed.
	var pos=12
	var first=0
	var count=0
	while pos+8<=pcm.size():
		var name_=pcm.slice(pos,pos+4).get_string_from_ascii()
		var n=pcm.decode_u32(pos+4)
		if name_=="fmt " and pos+24<=pcm.size():
			if pcm.decode_u16(pos+8)!=1 or pcm.decode_u16(pos+22)!=16:break
		if name_=="data":
			first=pos+8
			count=mini(n,pcm.size()-first)/2
			break
		pos+=8+n+(n%2)
	if count:
		for i in 396:
			var a=i*count/396
			var b=(i+1)*count/396
			var peak=0
			for k in range(a,b,maxi(1,(b-a)/520)):
				peak=maxi(peak,absi(pcm.decode_s16(first+k*2)))
			wave.append(peak/32768.)
	button("play","듣기",Rect2(0,inner.end.y+12,99,39),listen,false,"sound")

func paint_sound():
	panel(inner)
	var info=player.stream
	var t=player.get_playback_position() if player.playing else 0.
	var end=info.get_length()
	var q=t/maxf(.001,end)
	var h=inner.size.y*.5
	var w=(size.x-54.)/396.
	var made="WAV    /    %s    /    %s Hz"%["스테레오" if info.stereo else "모노",info.mix_rate] if info is AudioStreamWAV else "OGG    /    반복 시작 %.2f초"%info.loop_offset if info.loop else "OGG    /    반복 없음"
	text_at(made,Vector2(28,36),16,WASH,580)
	text_at("%.2f   /   %.2f 초"%[t,end],Vector2(inner.end.x-182,36),17,GOLD)
	draw_line(Vector2(27,h),Vector2(size.x-27,h),RIM,1.)
	for j in wave.size():
		var amp=maxf(1.,wave[j]*(h-74.))
		var x=27+(j+.5)*w
		draw_line(Vector2(x,h-amp),Vector2(x,h+amp),GOLD if j/396.<q else AQUA,maxf(1.,w*.62))
	if not wave:text_at("파형을 만들 수 없는 형식입니다.",Vector2(27,h+31),17,WASH)
	if player.playing:
		var at=27+q*(size.x-54)
		draw_line(Vector2(at,69),Vector2(at,inner.end.y-69),LIGHT,1.5)
	if fx:
		text_at("효과음   ·   %s     볼륨  %s dB     우선순위  %d     최소 간격  %d ms"%[fx.group,fx.gain,fx.priority,fx.gap],Vector2(27,inner.end.y-38),17,LIGHT)
	else:text_at("배경 음악   ·   미리듣기  −10 dB",Vector2(27,inner.end.y-38),17,LIGHT)
	text_at("파형을 눌러 해당 위치에서 듣기    ·    Space 재생 / 정지",Vector2(118,inner.end.y+32),16,WASH)


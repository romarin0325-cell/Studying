extends "res://tools/studio_look.gd"
## Read-only visual comparison and review of a proposed batch. The separate
## Edition worker has no access to the preview textures or game state.
const Edition=preload("res://tools/edition.gd")
const TITLES={"crop":"도감 초상","print":"추억 구도","image":"그림 교체","skill":"컷인 구도","stance":"기본 공격"}
const SIZE=Vector2(1056,644)
var main
var group
var candidate={}
var list=[]
var earlier
var later
var subject=""
var splits=Vector2i.ONE
var focus_cell=-1
var stage="list"
var message=""
var caption=""
var active=0
var worker
var builder
var outcome={}
var began=0
var comparing=false
var split=.5
var drag=false
var dark=2
var zoom=1.
var center_uv=Vector2(.5,.5)
var sliding=false
var sending=false

func show_group(host,modal):
	main=host
	group=modal
	size=SIZE
	position=(host.size-SIZE)*.5
	mouse_filter=MOUSE_FILTER_STOP
	host.resized.connect(center)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func center():
	position=(main.size-SIZE)*.5

func go_back():
	if worker or sending:return
	if stage=="image" and main.plan:
		review()
	else:close()

func close():
	if worker or sending:return
	main.release_editor()
	group.queue_free()

func choose():
	if not subject:return
	sending=true
	var browser=FileDialog.new()
	var ext=D.textures[subject].file.get_extension()
	browser.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	browser.access=FileDialog.ACCESS_FILESYSTEM
	browser.use_native_dialog=true
	browser.filters=PackedStringArray(["*."+ext+" ; "+ext.to_upper()])
	browser.title="비교할 그림 선택   ·   "+subject
	browser.transient=true
	browser.exclusive=true
	add_child(browser)
	browser.file_selected.connect(func(path):
		sending=false
		browser.queue_free()
		set_picture(subject,path))
	browser.canceled.connect(func():
		sending=false
		browser.queue_free())
	browser.popup_centered_ratio(.77)

func set_picture(key,file=""):
	dispose()
	stage="image"
	subject=key
	candidate={}
	focus_cell=-1
	comparing=false
	split=.5
	drag=false
	fit()
	earlier=A.texture(key)
	later=null
	var spec=D.textures[key]
	splits=Vector2i(spec.grid[0],spec.grid[1])
	caption="그림 비교    /    "+key
	message="교체할 그림을 끌어 놓거나 파일을 선택하세요."
	if file:
		var r=Edition.inspect(key,spec,file)
		if "issue" in r:message=r.issue
		else:
			var img=r.image
			img.generate_mipmaps()
			later=ImageTexture.create_from_image(img)
			candidate={"kind":"image","id":key,"input":file,"digest":r.digest,"previous":r.previous,"size":[r.width,r.height]}
			message=file.get_file()
			if key.begins_with("unit-"):message+="     ·     교체 후 눈과 장식 위치를 검수하기 전까지 기존 표정은 꺼집니다."
	button("back","닫기",Rect2(914,22,110,40),go_back)
	button("fit","화면 맞춤",Rect2(529,22,121,40),fit)
	button("matrix","바탕",Rect2(803,22,98,40),cycle_base)
	button("compare","겹쳐 보기",Rect2(663,22,127,40),overlay).disabled=not later
	button("open","파일 선택",Rect2(31,566,140,47),choose,false,"open",17)
	button("all","전체",Rect2(204,566,90,47),select_cell.bind(-1),true)
	var multi=splits.x*splits.y>1
	button("prev","이전 칸",Rect2(308,566,100,47),step_cell.bind(-1)).disabled=not multi
	button("next","다음 칸",Rect2(420,566,100,47),step_cell.bind(1)).disabled=not multi
	button("save","수정안에 담기",Rect2(821,566,203,47),save,true,"check",17).disabled=not later
	controls.back.grab_focus()
	queue_redraw()

func cycle_base():
	dark=posmod(dark+1,3)
	queue_redraw()

func overlay():
	comparing=not comparing
	style(controls.compare,comparing)
	controls.compare.text="나란히 보기" if comparing else "겹쳐 보기"
	queue_redraw()

func step_cell(sign_):
	var count=splits.x*splits.y
	select_cell((0 if sign_>0 else count-1) if focus_cell<0 else posmod(focus_cell+sign_,count))

func select_cell(index):
	focus_cell=index
	fit()
	style(controls.all,focus_cell<0)
	queue_redraw()

func save():
	if candidate:
		main.plan["image/"+subject]=candidate.duplicate()
		review()

func fit():
	zoom=1.
	center_uv=Vector2(.5,.5)
	sliding=false
	queue_redraw()

func fit_size(tex,r):
	var span=tex.get_size() if focus_cell<0 else tex.get_size()/Vector2(splits)
	return span*minf((r.size.x-10.)/span.x,(r.size.y-10.)/span.y)

func _gui_input(e):
	if stage!="image" or not e is InputEventMouse:return
	var inside=Rect2(32,118,992,356).has_point(e.position)
	var rhs=e.position.x>=532 and not comparing
	var r=Rect2(532 if rhs else 32,118,992 if comparing else 492,356)
	var extent=fit_size(later if rhs and later else earlier,r)
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed and inside:
			var prev=zoom
			zoom=clampf(zoom*(1.4 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.4),1.,14.)
			center_uv=(center_uv+(e.position-r.get_center())/extent*(1./prev-1./zoom)).clamp(Vector2.ZERO,Vector2.ONE)
			if zoom<1.01:fit()
			queue_redraw()
			accept_event()
			return
		if e.button_index==MOUSE_BUTTON_RIGHT:sliding=inside and e.pressed and zoom>1.
		if e.button_index==MOUSE_BUTTON_LEFT:
			if inside and e.double_click:
				fit()
				drag=false
				return
			drag=inside and e.pressed and comparing
	if sliding and e is InputEventMouseMotion:
		center_uv=(center_uv-e.relative/extent/zoom).clamp(Vector2.ZERO,Vector2.ONE)
		queue_redraw()
		accept_event()
	elif drag and comparing:
		split=clampf((e.position.x-32.)/992.,0.,1.)
		queue_redraw()
		accept_event()

func picture(tex,r,other=false):
	if not tex:return
	var uv=Rect2(Vector2.ZERO,tex.get_size())
	if focus_cell>=0:
		uv.size=uv.size/Vector2(splits)
		uv.position=uv.size*Vector2(focus_cell%splits.x,focus_cell/splits.x)
	var ratio=minf((r.size.x-10.)/uv.size.x,(r.size.y-10.)/uv.size.y)*zoom
	var box_=Rect2(r.get_center()-uv.size*ratio*center_uv,uv.size*ratio)
	var limit=r
	if comparing:
		if other:limit.position.x+=limit.size.x*split
		limit.size.x*=1.-split if other else split
	var part=box_.intersection(limit)
	if part.has_area():
		var from=Rect2(uv.position+(part.position-box_.position)/ratio,part.size/ratio)
		draw_texture_rect_region(tex,part,from)
	if focus_cell<0 and not comparing and splits.x*splits.y>1 and zoom<=1.:
		for i in range(1,mini(64,splits.x)):
			var x=box_.position.x+box_.size.x*i/splits.x
			draw_dashed_line(Vector2(x,box_.position.y),Vector2(x,box_.end.y),Color(AQUA,.67),1.,4.)
		for i in range(1,mini(64,splits.y)):
			var y=box_.position.y+box_.size.y*i/splits.y
			draw_dashed_line(Vector2(box_.position.x,y),Vector2(box_.end.x,y),Color(AQUA,.67),1.,4.)

func paint_picture():
	var w=492
	var r=Rect2(32,118,w,356)
	var r2=Rect2(532,118,w,356)
	for i in 2:
		var tex=later if i else earlier
		var hint=("교체안" if i else "기준 그림")+"    ·    "
		if tex:hint+="%d × %d px"%[tex.get_width(),tex.get_height()]
		else:hint+=D.textures[subject].file.get_extension().to_upper()
		text_at(hint,Vector2(r2.position.x+33 if i else r.position.x,93),17,AQUA if i else WASH,690)
	if comparing:
		r.size.x=992.
		sheet(dark,r)
		picture(earlier,r)
		picture(later,r,true)
		var x=r.position.x+r.size.x*split
		draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),AQUA,2)
		draw_circle(Vector2(x,r.get_center().y),8.,INK)
		draw_circle(Vector2(x,r.get_center().y),6.,AQUA)
	else:
		sheet(dark,r)
		sheet(dark,r2)
		picture(earlier,r)
		picture(later,r2,true)
		if not later:
			text_at("여기에 그림을 놓으세요",Vector2(r2.position.x,r2.get_center().y),20,LIGHT,700,"body",HORIZONTAL_ALIGNMENT_CENTER,r2.size.x)
	var name_="%d × %d 격자"%[splits.x,splits.y]
	if focus_cell>=0:
		name_=("%d / %d"%[focus_cell+1,splits.x*splits.y])
		if subject.begins_with("unit-"):name_+="   "+["정면","뒷면","왼쪽","오른쪽"][focus_cell]
	text_at(name_+"    ·    %.1f배"%zoom,Vector2(542,589),16,WASH,610)
	text_at(message,Vector2(32,496),16,AQUA if candidate else GOLD,590,"body",HORIZONTAL_ALIGNMENT_LEFT,990)
	text_at("휠로 확대     ·     오른쪽 버튼으로 이동     ·     더블 클릭으로 화면 맞춤"+("     ·     경계선을 끌어 비교" if comparing else ""),Vector2(32,529),15,WASH,550)

func review():
	dispose()
	drag=false
	stage="list"
	caption="수정안    /    %d건"%main.plan.size()
	candidate={}
	earlier=null
	later=null
	list=main.plan.keys()
	active=clampi(active,0,maxi(0,list.size()-1))
	var box_=attach(ItemList.new(),"list",Rect2(33,93,992,326),17)
	box_.add_theme_stylebox_override("panel",box(INK,RIM,1,7,16))
	box_.add_theme_stylebox_override("selected",box(Color("234e54"),AQUA,1,5))
	box_.add_theme_stylebox_override("selected_focus",box(Color("234e54"),AQUA,1,5))
	box_.add_theme_color_override("font_hovered_color",LIGHT)
	box_.add_theme_constant_override("v_separation",13)
	for k in list:
		var item=main.plan[k]
		var label=TITLES[item.kind]+"      "+(D.H[item.id].name+"  ·  " if item.id in D.H else "")+item.id
		var details=""
		match item.kind:
			"image":details=item.input.get_file()+"    %d × %d px"%[item.size[0],item.size[1]]
			"stance":
				var schema=preload("res://core/attack_frame.gd")
				details="%s   ·   강도 %.2f   ·   %d방향"%[schema.NAMES[schema.ACTIONS.find(item.value.action)],item.value.strength,4+4*item.value.get("forms",{}).size()]
			"skill":details="초점  %.3f, %.3f     너비  %.3f     최소 높이  %.3f"%item.value
			"crop":details="중심   %d, %d     범위   %.2f"%[item.value.x,item.value.y,item.value.zoom]
			"print":details="초점   %.3f, %.3f"%[item.value[0],item.value[1]]
		box_.add_item(label+"          "+details)
		box_.set_item_custom_fg_color(box_.item_count-1,AQUA if item.kind=="image" else LIGHT)
	box_.item_selected.connect(func(n):active=n)
	if list:
		box_.select(active)
		box_.ensure_current_is_visible()
	button("dismiss","돌아가기",Rect2(884,23,140,42),close,false,"back")
	button("remove","선택 빼기",Rect2(32,565,140,48),remove_one,false,"minus",16).disabled=list.is_empty()
	button("build","새 작업본 만들기",Rect2(770,565,254,48),build,true,"copy",17).disabled=list.is_empty()
	controls.dismiss.grab_focus()
	main.update_badge()
	queue_redraw()


func remove_one():
	if list:
		main.plan.erase(list[active])
		review()

func build():
	if not main.plan or worker:return
	dispose()
	stage="making"
	caption="작업본 생성"
	began=Time.get_ticks_msec()
	worker=Thread.new()
	builder=Edition.new()
	if worker.start(builder.create.bind(main.plan.duplicate(true),main.baseline.duplicate()),Thread.PRIORITY_LOW)!=OK:
		worker=null
		result_page({"ok":false,"message":"작업을 시작할 수 없습니다.","path":""})
	queue_redraw()

func _process(_dt):
	if not worker:return
	if worker.is_alive():
		queue_redraw()
		return
	var results=worker.wait_to_finish()
	worker=null
	builder=null
	if results is Dictionary:result_page(results)
	else:result_page({"ok":false,"message":"생성 도중 오류가 생겼습니다.","path":""})

func result_page(info):
	dispose()
	outcome=info
	stage="result"
	caption="새 작업본이 준비되었습니다" if outcome.ok else "작업본을 만들지 못했습니다"
	var log=attach(RichTextLabel.new(),"report",Rect2(36,96,979,346))
	log.add_theme_font_override("normal_font",A.font(580))
	log.add_theme_font_size_override("normal_font_size",19)
	log.add_theme_color_override("default_color",LIGHT)
	log.add_theme_constant_override("line_separation",10)
	log.selection_enabled=true
	if outcome.ok:
		var hints="\n".join(outcome.notes)
		log.text="수정 %d건     ·     파일 %d개 대조     ·     파생 이미지 재생성 및 데이터 검사 통과\n\n"%[list.size(),outcome.files]
		if hints:log.text+=hints+"\n\n"
		log.text+="아래 경로의 project.godot을 Godot 편집기로 가져오세요.\n편집기 저장 폴더와 Android 시험 패키지는 이 사본에만 쓰도록 분리했습니다.\n원화 검수실에서 그림과 구도를 확인한 후 기준표를 갱신하세요.\n변경 목록과 검수 내역은 작업본 옆에 있습니다. 지금 열려 있는 프로젝트는 그대로입니다."
		main.plan.clear()
	else:
		log.text=outcome.message+"\n\n기준 프로젝트는 그대로입니다. 수정 목록을 확인하고 다시 시도하세요."
		if outcome.path:log.text+="\n이 폴더는 진단용으로 남았습니다. 작업본으로 사용하지 마세요."
	if outcome.path:
		var file=outcome.project.path_join("project.godot") if outcome.ok else outcome.path
		var destination=field("path",Rect2(36,472,823,45),true,16)
		destination.text=file
		# On long paths the timestamp and project name distinguish drafts.
		destination.caret_column=file.length()
		destination.tooltip_text=file
		if outcome.ok:
			button("locate","폴더에서 보기",Rect2(36,567,192,45),func():
				var status=OS.shell_show_in_file_manager(file)
				if status!=OK:
					log.text+="\n폴더를 열 수 없습니다. 경로 복사를 이용하세요."
					controls.locate.disabled=true)

		button("copy","경로 복사",Rect2(870,472,149,45),func():
			DisplayServer.clipboard_set(file)
			controls.copy.text="복사됨",false,"copy")
	if not outcome.ok:button("retry","수정 목록",Rect2(36,567,160,45),review)
	button("leave","닫기",Rect2(825,567,194,45),close,true)
	controls.leave.grab_focus()
	main.update_badge()
	queue_redraw()

func _exit_tree():
	if worker and worker.is_started():worker.wait_to_finish()

func _draw():
	panel(Rect2(Vector2.ZERO,SIZE),PANEL,RIM,12)
	text_at(caption,Vector2(32,43),24,GOLD,755,"title",HORIZONTAL_ALIGNMENT_LEFT,484 if stage=="image" else 725)
	draw_line(Vector2(32,74),Vector2(1024,74),RIM)
	match stage:
		"image":paint_picture()
		"list":
			if not list:text_at("도감 초상과 추억 구도에서 조정한 값을 담거나, 교체할 그림을 선택하세요.",Vector2(32,454),17,AQUA,625)
			else:text_at("검수실을 닫으면 아직 만들지 않은 수정안은 사라집니다.",Vector2(32,454),17,GOLD,650)
			text_at("프로젝트 옆 GardenDrafts에 독립 사본을 만들고 파생 이미지를 다시 검사합니다.",Vector2(32,490),17,LIGHT,650)
			text_at("현재 프로젝트와 저장 기록은 바뀌지 않습니다. 새 작업본의 기준표는 검토 후 갱신하세요.",Vector2(32,520),16,WASH,590)
		"making":
			var elapsed=(Time.get_ticks_msec()-began)*.001
			var a=elapsed*2.
			draw_arc(Vector2(SIZE.x*.5,208),37,a,a+4.45,42,AQUA,4,true)
			text_at(builder.status(),Vector2(32,337),24,LIGHT,665,"body",HORIZONTAL_ALIGNMENT_CENTER,992)
			text_at("완료될 때까지 이 창을 열어 두세요.    %d초"%int(elapsed),Vector2(32,382),17,WASH,550,"body",HORIZONTAL_ALIGNMENT_CENTER,992)


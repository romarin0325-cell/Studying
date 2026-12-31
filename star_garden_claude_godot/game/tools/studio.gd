extends "res://tools/studio_look.gd"
## F6 from tools/Studio.tscn. This authoring scene is excluded from player builds.
const Changes=preload("res://tools/studio_changes.gd")
const Edition=preload("res://tools/edition.gd")
const Desk=preload("res://tools/studio_desk.gd")
const Scan=preload("res://tools/catalog_scan.gd")
const Conductor=preload("res://audio/conductor.gd")
const KINDS=["동료","유물","이미지","소리"]
const VIEWS=["face","sheet","crop","print","skill"]
const CAPTIONS=["표정","네 방향","도감 초상","추억 구도","필살기"]
const THEMES=["밤","종이","격자"]
const EDGE=248
const START=273
var bank=0
var theme_id=0
var current="rumi"
var data=[]
var pick=["rumi","hourglass","creatures","lobby"]
var mode=0
var library
var tabs=[]
var filter
var desk
var note
var monitor:Thread
var result=""
var count=0
var subtitle=""
var headline=""
var summary=""
var stats=""
var sync=false
var old_size=Vector2.ZERO
var status="데이터 검사"
var ok=true
var running=false
var sound_keys=[]
# 배경 음악: 확장자를 뺀 경로 → 곡 정보. 새 곡과 원작 곡을 모두 싣는다.
var music={}
var editor
var plan={}
var baseline={}
var picture_key=""
var cached={}
var pending_position

func _ready():
	if RenderingServer.get_current_rendering_method()=="gl_compatibility":
		get_window().use_hdr_2d=false
	get_window().title="별빛 정원  |  원화 검수실"
	get_window().min_size=Vector2i(900,565)
	get_window().content_scale_size=Vector2i(1260,786)
	get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	# Keep the folder in the selection key. Music and effects may share a name.
	for book in Conductor.SCORES.values():
		for track in book.values():music[track.file.get_basename()]=track
	sound_keys=music.keys()
	for cue in D.read_table("cues"):
		sound_keys.append("cues/"+cue)
	baseline=Edition.base()
	get_window().files_dropped.connect(dropped)
	resized.connect(queue_layout)
	make.call_deferred()

func queue_layout():
	if sync or editor:return
	sync=true
	make.call_deferred()

func make():
	sync=false
	if editor:return
	if size.x<1024 or size.y<640 or (size==old_size and desk!=null):return
	var query=filter.text if is_instance_valid(filter) else ""
	old_size=size
	var old_review=desk.proposal() if is_instance_valid(desk) and desk.visible and (desk.mode in ["print","crop"] and desk.output or desk.cut_editor or desk.strike_editor) else null
	if old_review and desk.strike_editor:
		old_review.time=desk.strike_editor.cursor
		old_review.variant=desk.strike_editor.variant
		old_review.view=desk.strike_editor.view
		old_review.slow=desk.strike_editor.slow
	if old_review and desk.cut_editor:
		old_review.position=desk.cut_editor.cursor
		old_review.setting=desk.cut_editor.preview_mode
		old_review.special=desk.cut_editor.alternate
	dispose()
	var span=size.x-START-24
	var left=17
	for i in KINDS.size():
		button("bank"+str(i),KINDS[i],Rect2(left+i%2*110,89+(i/2)*41,104,35),change_set.bind(i),i==bank)
	filter=field("query",Rect2(left,182,214,40))
	filter.placeholder_text="이름 또는 ID로 찾기"
	filter.clear_button_enabled=true
	filter.text=query
	filter.text_changed.connect(refresh)
	library=attach(ItemList.new(),"catalog",Rect2(12,239,224,size.y-289),15)
	library.auto_height=false
	library.allow_reselect=true
	library.fixed_icon_size=Vector2i(40,40)
	library.add_theme_stylebox_override("panel",box(Color.TRANSPARENT))
	library.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,RIM,1))
	library.add_theme_stylebox_override("selected",box(Color("256165"),AQUA,1,6))
	library.add_theme_stylebox_override("selected_focus",box(Color("256165"),AQUA,1,6))
	library.add_theme_color_override("font_hovered_color",Color.WHITE)
	library.add_theme_constant_override("v_separation",6)
	library.add_theme_constant_override("h_separation",11)
	library.add_theme_constant_override("icon_margin",10)
	library.item_selected.connect(pick_row)
	tabs=[]
	for i in VIEWS.size():
		tabs.append(button("mode"+str(i),CAPTIONS[i],Rect2(START+i*109,17,101,37),set_mode.bind(i),mode==i))
	button("scan",status,Rect2(size.x-193,16,169,39),show_scan,false,"check")
	button("theme0","밤",Rect2(size.x-241,103,67,34),change_bg.bind(0))
	button("theme1","종이",Rect2(size.x-166,103,67,34),change_bg.bind(1))
	button("theme2","격자",Rect2(size.x-91,103,67,34),change_bg.bind(2))
	desk=attach(Desk.new(),"desk",Rect2(START,160,span,size.y-230))
	controls.desk.clip_contents=true
	desk.proposed.connect(store_crop)
	note=field("file",Rect2(START,size.y-53,span-373,36),true,14)
	button("path","경로 복사",Rect2(size.x-389,size.y-53,95,36),copy_path,false,"",14)
	button("replace","그림 교체",Rect2(size.x-285,size.y-53,118,36),compare_image,false,"image",15)
	button("pending","수정안",Rect2(size.x-158,size.y-53,134,36),show_pending,true,"list",15)
	refresh(query)
	if old_review and current==old_review.id and (old_review.kind==desk.mode or old_review.kind=="stance" and desk.mode=="sheet"):desk.restore_view(old_review)
	refresh_status()
	update_badge()

func copy_path():
	DisplayServer.clipboard_set(note.text)
	controls.path.text="복사됨"

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_rect(Rect2(0,0,EDGE,size.y),Color("0e1f33"))
	draw_line(Vector2(EDGE,0),Vector2(EDGE,size.y),RIM,1.)
	draw_line(Vector2(0,70),Vector2(size.x,70),RIM,1.)
	A.ico(self,"quill",Vector2(35,35),29,GOLD)
	text_at("별빛 정원",Vector2(59,34),23,GOLD,750,"title")
	text_at("원화 검수실",Vector2(151,36),14,WASH,540)
	if bank!=0:
		text_at(["","유물 도감","원본 시트와 분할 영역","배경 음악과 효과음"][bank],Vector2(START,35),21,GOLD,700,"title")
	if not library:return
	text_at("%d  /  %d      ·      %s"%( [library.item_count,count,["동료","유물","이미지","소리"][bank]] ),Vector2(24,size.y-25),15,WASH)
	var width=size.x-START-278
	if not current:
		text_at("검색 결과가 없습니다.",Vector2(START,115),19,WASH)
		return
	text_at(headline,Vector2(START,103),25,LIGHT,740,"body",HORIZONTAL_ALIGNMENT_LEFT,width)
	text_at(subtitle,Vector2(START,135),15,WASH,525,"body",HORIZONTAL_ALIGNMENT_LEFT,width)
	if bank==3:text_at("미리듣기",Vector2(size.x-119,118),16,AQUA,650)
	if stats:text_at(stats,Vector2(size.x-403,36),14,AQUA if ok else BLUSH,570)

func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo:return
	if not is_instance_valid(desk):return
	if editor:
		if event.keycode==KEY_ESCAPE:
			editor.go_back()
			get_viewport().set_input_as_handled()
		return
	if has_node("Inspection"):
		if event.keycode==KEY_ESCAPE:
			close_review(get_node("Inspection"),false)
			get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:return
	if current and (((desk.mode in ["face","skill","sound"] or desk.strike_editor) and event.keycode==KEY_SPACE) or (desk.mode=="face" and event.keycode in [KEY_0,KEY_1,KEY_2,KEY_3,KEY_4]) or (desk.mode in ["sheet","atlas"] and event.keycode in [KEY_LEFT,KEY_RIGHT])):
		desk.keycode(event.keycode)
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event):
	if editor or has_node("Inspection"):return
	if not event.pressed or event.echo or not is_instance_valid(desk):return
	if event.keycode==KEY_ESCAPE and desk.strike_editor:
		desk.strike_editor.leave()
	elif event.keycode==KEY_ESCAPE and desk.cut_editor:
		desk.cut_editor.leave()
	elif event.keycode==KEY_F and event.ctrl_pressed:
		filter.grab_focus()
		filter.select_all()
	elif event.keycode==KEY_ESCAPE:
		if filter.text:
			filter.clear()
			refresh("")
		library.grab_focus()
	elif event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN] and library.item_count>0:
		var n=library.get_selected_items()
		var i=posmod((n[0] if not n.is_empty() else 0)+(1 if event.keycode==KEY_PAGEDOWN else -1),library.item_count)
		library.select(i)
		library.ensure_current_is_visible()
		pick_row(i)

func change_set(n):
	bank=n
	filter.clear()
	refresh("")

func change_bg(n):
	theme_id=n
	for j in 3:style(controls["theme"+str(j)],j==theme_id)
	desk.bg=n
	if desk.cut_editor:desk.cut_editor.queue_redraw()
	if desk.strike_editor:desk.strike_editor.queue_redraw()
	desk.queue_redraw()

func refresh(query):
	library.clear()
	for i in 4:style(controls["bank"+str(i)],bank==i)
	for i in VIEWS.size():
		tabs[i].visible=bank==0
		tabs[i].disabled=false
	for i in 3:controls["theme"+str(i)].visible=bank!=3
	var keys=[D.H.keys(),D.R.keys(),D.textures.keys(),sound_keys][bank]
	if bank==2:keys.sort()
	count=keys.size()
	data=[]
	var target=0
	for k in keys:
		var title=k
		var book=""
		if bank==0:
			title=D.H[k].name
			book="faces"
		elif bank==1:
			title=D.R[k].name
			book="relics"
		elif bank==3:
			title=k.get_file()
			if k in music:title="%s   ·   %s"%[music[k].name,music[k].place]
		if query.strip_edges() and not (k+" "+title).to_lower().contains(query.strip_edges().to_lower()):continue
		if k==pick[bank]:target=data.size()
		var icon=null
		if book and k in A.region.sheets[book].frames:icon=A.thumb(k,book)
		elif bank==3:icon=A.icon("sound")
		elif bank==2:icon=A.icon("image")
		var idx=library.add_item(title,icon)
		library.set_item_tooltip(idx,title+"    /    "+k)
		if bank==0:library.set_item_custom_fg_color(idx,A.GRADE[D.H[k].rarity])
		data.append(k)
	if data:
		library.select(target)
		library.ensure_current_is_visible()
		pick_row(target)
	else:
		current=""
		for i in tabs:i.disabled=true
		desk.dispose()
		desk.visible=false
		note.text=""
		controls.path.disabled=true
		controls.replace.disabled=true
		picture_key=""
		queue_redraw()

func set_mode(n):
	if not current:return
	mode=n
	load_source()

func pick_row(index):
	if index<0 or index>=data.size():return
	current=data[index]
	pick[bank]=current
	load_source()

func load_source():
	for j in tabs.size():style(tabs[j],mode==j)
	desk.visible=true
	controls.path.disabled=false
	controls.path.text="경로 복사"
	var view=[VIEWS[mode],"object","atlas","sound"][bank]
	var source_for_edit=("memory-" if view=="print" else "eyes-" if view=="skill" else "unit-")+current
	var staged=preview_texture(source_for_edit) if view in ["print","crop","sheet","skill"] else null
	var file=desk.bind(view,current,theme_id,staged,plan.get(("stance" if view=="sheet" else view)+"/"+current))
	picture_key=desk.source if file and desk.source in D.textures else ""
	controls.replace.disabled=not picture_key or file.get_extension().to_lower() not in ["png","webp"]
	note.text=file
	note.caret_column=0
	headline=current
	subtitle=""
	if bank<2:
		var item=(D.H if bank==0 else D.R)[current]
		headline=item.name+("     ·     "+item.title if bank==0 else "")
		subtitle=item.rarity+"      /      "+current
	elif bank==3:
		headline=music[current].name if current in music else current.get_file()
		subtitle="배경 음악      /      audio/"+music[current].file if current in music else "효과음      /      audio/cues"
	if desk.atlas:
		subtitle+=("      ·      " if subtitle else "")+str(desk.atlas.get_width())+" × "+str(desk.atlas.get_height())+" px"
		if bank==0 and view=="face":
			subtitle+="      ·      "+("표정 연결됨" if desk.actor.expression.art else "원화 우선")
	if desk.changed_art:subtitle+="      ·      교체안 미리보기"
	elif file and FileAccess.file_exists(file):
		var source_file=FileAccess.open(file,FileAccess.READ)
		if source_file:
			subtitle+="      ·      "+String.humanize_size(source_file.get_length())
			source_file.close()
	change_bg(theme_id)
	queue_redraw()


func refresh_status():
	controls.scan.text=status
	controls.scan.disabled=running
	queue_redraw()

func show_scan():
	if running:return
	if result:
		present()
		return
	running=true
	status="검사 중…"
	stats=""
	refresh_status()
	monitor=Thread.new()
	if monitor.start(run_scan,Thread.PRIORITY_LOW)!=OK:
		running=false
		status="다시 검사"
		refresh_status()

static func run_scan():
	var inspector=Scan.new()
	var valid=inspector.scan()
	var changes=inspector.changes() if valid else []
	var counts="%d개의 표      %d개 파일"%[inspector.records.size(),inspector.raw_files.size()]
	var rows=["검사 범위    "+counts,""]
	for e in inspector.problems:rows.append("오류     "+e)
	for n in inspector.notices:rows.append("확인     "+n)
	for item in changes:rows.append("변경     "+item)
	if not inspector.issue_count and not changes and not inspector.notices:rows.append("모든 자료가 기준표와 일치합니다.")
	if changes:rows.append("\n새로 추가하거나 바꾼 자료를 검토한 뒤 catalog_check.gd로 기준표를 기록하세요.")
	return [inspector.issue_count,inspector.notices.size(),changes.size(),"\n".join(rows)]

func _process(_dt):
	if not running or not monitor or monitor.is_alive():return
	var report=monitor.wait_to_finish()
	running=false
	if report:
		ok=not (report[0] or report[1] or report[2])
		result=report[3]
		stats="오류 %d     확인 %d     변경 %d"%[report[0],report[1],report[2]]
		status="결과 보기"
	else:status="검사 실패"
	refresh_status()
	if result and not editor:present()

func _exit_tree():
	if monitor and monitor.is_started():monitor.wait_to_finish()

func present():
	if has_node("Inspection"):return
	var modal=ColorRect.new()
	add_child(modal)
	modal.name="Inspection"
	modal.color=Color("030916c4")
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center=Control.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left=-370
	center.offset_right=370
	center.offset_top=-264
	center.offset_bottom=264
	modal.add_child(center)
	var bg=Panel.new()
	bg.add_theme_stylebox_override("panel",box(PANEL,RIM,1,12))
	center.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message=RichTextLabel.new()
	message.add_theme_font_override("normal_font",A.font(550))
	message.add_theme_font_size_override("normal_font_size",17)
	message.add_theme_color_override("default_color",LIGHT)
	message.add_theme_constant_override("line_separation",6)
	message.position=Vector2(32,27)
	message.size=Vector2(679,403)
	message.text=stats+"\n\n"+result
	message.selection_enabled=true
	center.add_child(message)
	for k in 2:
		var action=Button.new()
		action.position=Vector2(33 if k==0 else 578,454)
		action.size=Vector2(130,44)
		action.text="다시 검사" if k==0 else "닫기"
		action.add_theme_font_override("font",A.font(690))
		action.add_theme_font_size_override("font_size",16)
		style(action,k==1)
		center.add_child(action)
		action.pressed.connect(close_review.bind(modal,k==0))
		if k==1:action.grab_focus()

func close_review(modal,again):
	modal.queue_free()
	controls.scan.grab_focus()
	if again:
		result=""
		show_scan()


func update_badge():
	controls.pending.text="수정안    %d"%plan.size()
	style(controls.pending,not plan.is_empty())

func preview_texture(key):
	var item=plan.get("image/"+key)
	if not item:return null
	if cached.get("digest","")==item.digest:return cached.picture
	var result_=Edition.inspect(key,D.textures[key],item.input)
	if "issue" in result_ or result_.digest!=item.digest:return null
	result_.image.generate_mipmaps()
	cached={"digest":item.digest,"picture":ImageTexture.create_from_image(result_.image)}
	return cached.picture

func begin_edit():
	if editor or running or has_node("Inspection"):return false
	var modal=ColorRect.new()
	add_child(modal)
	modal.name="Changes"
	modal.color=Color("030916db")
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter=MOUSE_FILTER_STOP
	get_viewport().gui_release_focus()
	editor=Changes.new()
	modal.add_child(editor)
	editor.show_group(self,modal)
	return true

func show_pending():
	if begin_edit():editor.review()

func store_crop(item):
	if not begin_edit():return
	plan[item.kind+"/"+item.id]=item
	editor.review()

func dropped(files):
	if files.size()!=1 or not picture_key:return
	if editor:
		if editor.stage=="image" and not editor.sending:editor.set_picture(editor.subject,files[0])
	else:compare_image(files[0])

func compare_image(file=""):
	if not picture_key or not begin_edit():return
	if not file and plan.has("image/"+picture_key):file=plan["image/"+picture_key].input
	editor.set_picture(picture_key,file)

func release_editor():
	editor=null
	cached.clear()
	update_badge()
	controls.pending.grab_focus()
	if current:load_source()
	if old_size!=size:queue_layout()


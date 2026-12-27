extends Control
## A real editable field for IME composition, clipboard and soft-keyboard input.
var app
var card=Panel.new()
var heading=Label.new()
var hint=Label.new()
var entry
var apply=Button.new()
var paste:Button
var cancel=Button.new()
var mode
var pad
var last_height=-1

func style(bg,edge):
	var box=StyleBoxFlat.new()
	box.bg_color=Color(bg)
	box.border_color=Color(edge)
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left=10
	box.content_margin_top=7
	box.content_margin_right=10
	box.content_margin_bottom=7
	return box

func present(host,purpose,body):
	app=host
	mode=purpose
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade=ColorRect.new()
	add_child(shade)
	shade.color=Color("040817bf")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(card)
	card.add_theme_stylebox_override("panel",style("101e35","576380"))
	heading.text={"notice":"크레딧 · 라이선스","search":"도서관 검색","restore":"백업 복원","backup":"백업 내보내기","key":"과외 설정"}[mode]
	hint.text={"notice":"그림과 음악의 출처, 게임에 쓰인 엔진과 글꼴의 라이선스예요.","search":"찾고 싶은 단어나 뜻을 입력하세요.","restore":"백업 내용을 모두 붙여넣으세요. 복원하기 전에 먼저 보여 드려요.","backup":"아래 내용을 복사해 보관하세요. 저장 폴더에도 파일이 있어요.","key":"API 키는 게임 저장 파일에 포함되지 않아요."}[mode]
	if mode=="backup" and OS.has_feature("mobile"):hint.text="앱을 지우면 보관한 파일도 사라져요. 내용을 복사해 따로 보관하세요."
	if mode=="restore":
		paste=Button.new()
		paste.text="붙여넣기"
		paste.pressed.connect(paste_backup)
		paste.add_theme_font_override("font",app.ui.face(700))
		paste.add_theme_font_size_override("font_size",15)
		paste.add_theme_stylebox_override("normal",style("153449","529da6"))
		paste.add_theme_stylebox_override("hover",style("20465e","9eeff0"))
		paste.add_theme_stylebox_override("pressed",style("33556d","9eeff0"))
		paste.add_theme_color_override("font_color",Color("bafff5"))
		card.add_child(paste)
	hint.add_theme_color_override("font_color",Color("b7c9e1"))
	if mode in ["backup","restore","notice"]:
		entry=TextEdit.new()
		entry.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
		entry.editable=mode=="restore"
		entry.placeholder_text="JSON"
	else:
		entry=LineEdit.new()
		entry.secret=mode=="key"
		entry.clear_button_enabled=true
		entry.text_submitted.connect(func(_value):submit())
	entry.text=body
	entry.add_theme_stylebox_override("normal",style("091328","5d7190"))
	entry.add_theme_stylebox_override("read_only",style("091328","5d7190"))
	cancel.text="닫기" if mode in ["backup","notice"] else "취소"
	apply.text={"notice":"복사","search":"검색","restore":"미리 보기","backup":"복사","key":"확인"}[mode]
	cancel.pressed.connect(app.close_entry)
	apply.pressed.connect(submit)
	for c in [heading,hint,entry,cancel,apply]:
		card.add_child(c)
		c.add_theme_font_override("font",app.ui.face(700 if c in [heading,cancel,apply] else 500))
	for b in [cancel,apply]:
		b.add_theme_stylebox_override("normal",style("f5d894","ffecc2") if b==apply else style("192f4e","4a5e7c"))
		if b==apply:b.add_theme_color_override("font_color",Color("0b1730"))
		b.add_theme_stylebox_override("hover",style("296174","6fe5ec"))
		b.add_theme_stylebox_override("pressed",style("39526e","ffecc2"))
	adjust()
	if mode not in ["backup","notice"] and not (mode=="restore" and OS.has_feature("mobile")):entry.grab_focus()

# Reading the clipboard is a separate, explicit action. Never render arbitrary clipboard text.
func paste_backup():
	if mode!="restore":return
	var value=DisplayServer.clipboard_get()
	if value.strip_edges().is_empty() or not app.archive.read_backup(value):
		set_hint("복사한 백업을 찾지 못했어요. 내용을 모두 복사했는지 확인해 주세요.")
		hint.add_theme_color_override("font_color",Color("ffbb9a"))
		return
	if OS.has_feature("mobile"):DisplayServer.virtual_keyboard_hide()
	entry.release_focus()
	entry.text=value
	entry.set_caret_line(0)
	entry.scroll_vertical=0
	hint.add_theme_color_override("font_color",Color("a4f2e1"))
	set_hint("붙여넣었어요. 미리 보기에서 기록을 확인한 뒤 복원하세요.")

func set_hint(text):
	# Korean word boundaries must survive both the wide card and the keyboard inset.
	hint.text="\n".join(app.ui.lines_for(text,15,500,card.size.x-42))

func _process(_dt):
	if OS.has_feature("mobile") and last_height!=DisplayServer.virtual_keyboard_get_height():adjust()

func adjust(keyboard_height=-1):
	last_height=keyboard_height if keyboard_height>=0 else (DisplayServer.virtual_keyboard_get_height() if OS.has_feature("mobile") else 0)
	var safe=app.ui.safe
	var available=minf(safe.end.y,app.size.y-max(0,last_height))-safe.position.y
	if available<1. or safe.size.x<1.:return
	var z=minf(clampf(app.ui.zoom,.67,2.45),minf(available/232.,safe.size.x/345.))
	var w=minf(safe.size.x/z-20.,580.)
	var h=minf(available/z-22.,560. if entry is TextEdit else 274.)
	card.scale=Vector2.ONE*z
	card.position=Vector2(safe.get_center().x-w*.5*z,safe.position.y+max(4,(available-h*z)*.5))
	card.size=Vector2(w,h)
	var tight=h<268.
	for c in [heading,hint,entry,cancel,apply]:
		c.add_theme_font_size_override("font_size",22 if c==heading else (15 if c==hint or c==entry and entry is TextEdit else 17))
	heading.position=Vector2(20,9 if tight else 15)
	if paste:
		paste.position=Vector2(w-131,3 if tight else 8)
		paste.size=Vector2(111,38 if tight else 43)
	hint.position=Vector2(20,42 if tight else 55)
	set_hint(hint.text.replace("\n"," "))
	hint.size=Vector2(w-40,51)
	entry.position=Vector2(20,96 if tight else 113)
	entry.size=Vector2(w-40,maxf(46.,h-entry.position.y-(76. if tight else 87.)))
	cancel.position=Vector2(20,h-65)
	apply.position=Vector2(w/2.+5,h-65)
	cancel.size=Vector2(w*.5-25,46)
	apply.size=cancel.size

func submit():
	if mode in ["backup","notice"]:
		DisplayServer.clipboard_set(entry.text)
		hint.text="복사했어요."
		return
	app.accept_entry(mode,entry.text)

extends "res://ui/painter.gd"
## Registration is a separate desktop tool. It never opens the player's save.
const Register=preload("res://dev/intake.gd")
const VIEW=Rect2(708,135,426,426)
const HOST=Rect2(642,89,605,587)
const RECTS=[Rect2(38,198,289,47),Rect2(344,198,238,47),Rect2(38,294,250,48),Rect2(303,294,279,48),Rect2(38,393,544,48)]
const EXAMPLES=["소문자 ID    예)   iris-light","표시 이름","영문 표기","칭호","수호자가 홈 화면에서 할 말"]
const WIDTHS=[48,20,22,26,52]
var draft_tool=Register.new()
var is_outfit=false
var inputs=[]
var cursor=0
var category=0
var wearers=[]
var tiers=[]
var roster=[]
var concealed=false
var anchor=Vector2(.5,.35)
var tex
var ask=false
var saved=false
var note=""
var danger=false
var status=""
var selected_file=""
var held=""
var enabled=false

func _ready():
	font_main=load("res://type/NotoSansKR.ttf")
	font_show=load("res://type/Cinzel.ttf")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	W=1280.
	H=800.
	for i in EXAMPLES.size():
		var control=LineEdit.new()
		add_child(control)
		inputs.append(control)
		control.placeholder_text=EXAMPLES[i]
		control.max_length=WIDTHS[i]
		control.clear_button_enabled=true
		control.add_theme_font_override("font",face(500))
		control.add_theme_font_size_override("font_size",17)
		control.add_theme_color_override("font_color",MILK)
		control.add_theme_color_override("font_placeholder_color",BLUE)
		control.add_theme_color_override("caret_color",GOLD)
		control.add_theme_color_override("selection_color",Color("396384"))
		for label in ["normal","focus"]:
			var box=StyleBoxFlat.new()
			box.set_border_width_all(1)
			box.border_color=LINE if label=="normal" else MINT
			box.bg_color=Color("101c31")
			box.content_margin_left=12.
			box.content_margin_right=12.
			control.add_theme_stylebox_override(label,box)
		control.text_changed.connect(func(_s):queue_redraw())
	resized.connect(arrange)
	arrange()
	reload_data()

func reload_data():
	enabled=draft_tool.load_tables()
	saved=false
	ask=false
	if enabled:
		roster=draft_tool.docs[Register.TABLES[2]].HEROES
		wearers=range(roster.size()).filter(func(i):return not roster[i].get("hidden",false))
		tiers=draft_tool.docs[Register.TABLES[2]].COSTUME_TIERS.filter(func(t):return t.id!="miracle")
		cursor=0
		category=0
		concealed=false
		for edit in inputs:edit.clear()
		draft_tool.image=null
		tex=null
		selected_file=""
		anchor=Vector2(.5,.35)
		say("PNG를 준비한 뒤 오른쪽에 놓으세요. 입력한 내용은 마지막 확인 뒤에 저장됩니다.")
	else:say(draft_tool.error,true)
	arrange()

func arrange():
	if size.x<=0 or size.y<=0:return
	zoom=minf(size.x/W,size.y/H)
	var dims=Vector2(W,H)*zoom
	safe=Rect2((size-dims)*.5,dims)
	get_viewport().oversampling_override=clampf(ceilf(zoom*4.)*.25,1.,3.5)
	for i in inputs.size():
		var field_box=RECTS[i]
		var edit=inputs[i]
		edit.visible=enabled and not ask and not saved and (not is_outfit or i<2)
		edit.position=(safe.position+field_box.position*zoom).round()
		edit.size=field_box.size
		edit.scale=Vector2.ONE*zoom
	queue_redraw()

func say(copy,bad=false):
	note=copy
	danger=bad
	queue_redraw()

func drop(files):
	if ask or saved or not enabled:return
	if files.size()!=1:say("한 번에 한 장씩 놓아 주세요.",true);return
	if not draft_tool.load_image(files[0]):
		tex=null
		selected_file=""
		say(draft_tool.error,true)
		return
	var im=draft_tool.image.duplicate()
	im.generate_mipmaps()
	tex=ImageTexture.create_from_image(im)
	anchor=Vector2(.5,.35)
	selected_file=files[0].get_file()
	say("눈 사이를 눌러 작은 초상을 맞추세요. 원본 그림은 늘어나거나 잘리지 않습니다.")

func owner_index():
	return wearers[cursor] if is_outfit else cursor

func route(code):
	if code=="cancel" and ask:
		draft_tool.abort()
		ask=false
		say("취소했습니다. 목록과 그림은 바뀌지 않았습니다.")
	elif code=="apply" and ask:
		if draft_tool.commit():
			saved=true
			say("추가했습니다. 에셋 반영을 실행한 뒤 확인해 주세요.    이력   "+draft_tool.receipt)
		else:say(draft_tool.error,true)
		ask=false
	elif saved and code=="again":reload_data()
	elif ask or saved or not enabled:return
	elif code=="hero" or code=="outfit":
		if (code=="outfit")!=is_outfit:
			is_outfit=code=="outfit"
			cursor=0
			say("의상실에서 사용할 수호자와 판매 등급을 골라 주세요." if is_outfit else "수호자의 무기와 능력을 정하세요.")
	elif code=="prev" or code=="next":
		cursor=posmod(cursor+(1 if code=="next" else -1),wearers.size() if is_outfit else roster.size())
	elif code.begins_with("tier/"):category=int(code.get_slice("/",1))
	elif code=="hidden" or code=="regular":concealed=code=="hidden"
	elif code=="check":
		var values=inputs.map(func(t):return t.text.strip_edges())
		if draft_tool.prepare("costumes" if is_outfit else "heroes",values[0],values[1],values[2],values[3],values[4],owner_index(),tiers[category].id,anchor,concealed):
			ask=true
			say("목록 끝에 항목 한 개를 추가합니다. 원본 파일 3개는 work/asset-history에 보관합니다.")
		else:say(draft_tool.error,true)
	arrange()

func _input(e):
	if e is InputEventKey and e.keycode==KEY_ESCAPE and e.pressed and not e.echo and ask:route("cancel")
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT:return
	var pt=(e.position-safe.position)/zoom
	if e.pressed:
		held=hit(pt)
		if VIEW.has_point(pt) and tex and not (ask or saved):
			anchor=(pt-VIEW.position)/VIEW.size
			queue_redraw()
	else:
		var action=hit(pt)
		if action and action==held:route(action)
		held=""

func preview():
	border(HOST,Color("0e1a30"),LINE,10)
	txt("얼굴 중심",666,113,16,MILK,700)
	txt(selected_file if tex else "입고 폴더   /   투명 PNG",783,113,14,BLUE,500,429,R)
	for j in 16:
		for k in 16:
			var r=VIEW.size/16
			fill(Rect2(VIEW.position+r*Vector2(k,j),r+Vector2(.2,.2)),Color("192942") if (j+k)%2==0 else Color("132138"))
	if tex:
		picture(tex,VIEW.get_center(),VIEW.size.x)
		var spot=VIEW.position+VIEW.size*anchor
		if not ask and not saved:
			disk(spot,15,Color.TRANSPARENT,INK,3)
			disk(spot,15,Color.TRANSPARENT,LEMON,1.7)
			for i in 4:
				var unit=Vector2.from_angle(i*PI*.5)
				bar(spot+unit*8,spot+unit*22,LEMON,1.4)
		var glass=Rect2(688,577,83,83)
		fill(glass,INK)
		crop(tex,glass,anchor,.445)
		draw_rect(glass,alpha(GOLD,.8),false,1)
		txt("메뉴 초상     ·     %d × %d px"%[tex.get_width(),tex.get_height()],796,600,16,MILK,700)
		txt("X   %.4f           Y   %.4f"%[anchor.x,anchor.y],796,637,15,BLUE,500)
	else:
		glint(VIEW.get_center()-Vector2(0,49),28,GOLD)
		txt("여기에 PNG를 놓으세요",VIEW.position.x,353,20,MILK,700,426,C)
		txt("투명한 정사각형   ·   한 변 4,096 px 이하",VIEW.position.x,387,15,BLUE,500,426,C)
		txt("원화의 비율을 유지하고 빈 공간은 투명하게 두세요.",668,615,15,BLUE,500,545,C)

func form():
	keycap("hero",Rect2(38,90,265,53),"새 수호자",2 if not is_outfit else 0,18)
	keycap("outfit",Rect2(317,90,265,53),"새 의상",2 if is_outfit else 0,18)
	for i in 2 if is_outfit else 5:txt(["고유 ID","이름","영문 표기","칭호","한마디"][i],RECTS[i].position.x,RECTS[i].position.y-20,15,BLUE,600)
	var y=309 if is_outfit else 499
	var parent=roster[owner_index()]
	txt("착용할 수호자" if is_outfit else "능력과 연출을 가져올 수호자",38,y-22,15,BLUE,600)
	keycap("prev",Rect2(38,y,66,51),"‹",0,26)
	keycap("next",Rect2(516,y,66,51),"›",0,26)
	txt(parent.name,107,y+25,20,MILK,800,401,C)
	if is_outfit:
		txt("판매 등급",38,411,15,BLUE,600)
		for i in tiers.size():
			var w=559./tiers.size()
			keycap("tier/"+str(i),Rect2(38+w*i,435,w-15,54),tiers[i].name,2 if i==category else 0)
		body("선택한 등급의 무작위 목록과 미라클 선택 목록에 함께 들어갑니다. 같은 등급 안에서는 각 의상의 추첨 확률이 같습니다.",38,530,541,16,BLUE,500,26)
		txt("전투 능력과 저장된 기존 의상은 유지됩니다.",38,642,16,MINT,600)
	else:
		txt("무기    "+parent.weapons[0].name+"   /   "+parent.weapons[1].name+"       BLOOM    "+parent.bomb,38,570,15,MINT,500,543)
		keycap("regular",Rect2(38,604,265,48),"일반 수호자",0 if concealed else 2)
		keycap("hidden",Rect2(317,604,265,48),"랜덤 전용",2 if concealed else 0)
		txt("랜덤 만남에만 등장하며 의상실에는 표시되지 않습니다." if concealed else "일요일에 기본 개방됩니다. 다른 요일은 퀴즈로 해금합니다.",38,675,14,BLUE,500,540)

func review():
	var data=draft_tool.draft
	txt("등록 완료" if saved else "등록할 내용을 확인하세요",38,126,27,MILK,800)
	txt(("의상    " if is_outfit else "수호자    ")+data.item.name,38,202,24,MINT,800,544)
	txt(data.item.id,38,249,16,BLUE,600,540)
	rule(38,278,544)
	var rows=["착용 수호자     "+data.parent,"판매 등급     "+tiers[category].name] if is_outfit else ["능력 원본     "+data.parent,"등장     "+("랜덤 전용" if concealed else "일반"),data.item.en+"     "+data.item.title,data.item.quote]
	rows.append("목록     "+data.group+"["+str(data.row)+"]")
	rows.append("이미지     "+data.file)
	for i in rows.size():txt(rows[i],38,314+i*43,16,MILK,600,538)
	body("창을 닫고 ‘에셋 반영’을 실행하세요. Windows와 Android 실행본도 변경하려면 ‘실행본 다시 빌드’를 사용하세요." if saved else "기존 순서와 저장 키는 유지됩니다. 새 항목이 추가되면 해당 목록의 무작위 추첨 확률이 달라집니다.",38,598,535,16,BLUE,500,26)

func _draw():
	canvas()
	areas.clear()
	fill(Rect2(-1500,-800,4300,2500),Color("050c1a"))
	fill(Rect2(0,0,W,H),DEEP)
	glint(Vector2(48,39),16,GOLD)
	txt("ASTRAL BLOOM",81,39,20,LEMON,-600)
	txt("에셋 등록",290,39,21,MILK,800)
	if enabled and not saved:txt("수호자   %d      의상   %d"%[roster.size(),draft_tool.docs[Register.TABLES[2]].COSTUMES.size()],885,39,15,BLUE,600,344,R)
	rule(38,72,1207)
	if enabled:
		preview()
		if ask or saved:review()
		else:form()
	rule(38,703,1207)
	body(note,38,729,742,15,ROSE if danger else MINT,500,22)
	if not enabled:return
	if ask:
		keycap("cancel",Rect2(817,725,186,50),"취소")
		keycap("apply",Rect2(1019,725,223,50),"등록 확정",1,18)
	elif saved:keycap("again",Rect2(950,725,292,50),"다음 항목 추가",1,18)
	else:keycap("check",Rect2(950,725,292,50),"등록 전 확인",1,18)

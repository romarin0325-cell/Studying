extends "res://ui/painter.gd"
const Inventory=preload("res://dev/inventory.gd")
const Writer=preload("res://dev/asset_edit.gd")
const Archive=preload("res://state/archive.gd")
const Artwork=preload("res://view/library.gd")
const VIEW=Rect2(622,186,630,436)
const MODES=["게임","웹 배포본","보정 전","좌우 비교"]
var writer=Writer.new()
var inventory
var rows=[]
var category=0
var sheet=0
var row={}
var full_texture
var baseline
var registered
var bg=0
var mode=0
var ratio=1.
var pan=Vector2.ZERO
var last=Vector2.ZERO
var dragging=false
var seam=.5
var moving_bar=false
var box=Rect2()
var adjust=false
var anchor=Vector2.ZERO
var pending=PackedByteArray()
var ask=""
var seen=""
var marks_hash=""
var status=""
var danger=false
var base_folder=""
var pointer=-5
var fade_timer

func _ready():
	ar=Archive.new()
	d=ar.data
	lib=Artwork.new(ar)
	preview_ready()
	font_main=load("res://type/NotoSansKR.ttf")
	font_show=load("res://type/Cinzel.ttf")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	inventory=Inventory.new(ar,lib.urls,lib.marks)
	base_folder=writer.base+"/work/"
	W=1280.
	H=800.
	resized.connect(update_layout)
	update_layout()
	open_category(0)

func preview_ready():
	marks_hash=FileAccess.get_sha256("res://data/presentation.json")

func update_layout():
	if size.x<=0:return
	zoom=minf(size.x/W,size.y/H)
	var dims=Vector2(W,H)*zoom
	safe=Rect2((size-dims)*.5,dims)
	queue_redraw()

func say(text,bad=false):
	status=text
	danger=bad
	fade_timer=get_tree().create_timer(6.)
	var timer=fade_timer
	fade_timer.timeout.connect(func():
		if timer==fade_timer:
			status=""
			queue_redraw())
	queue_redraw()

func open_category(index):
	category=index
	rows=inventory.rows.filter(func(it):return index==0 or it.tab==index)
	sheet=0
	select_row(0)

func image_from_disk(path):
	if not FileAccess.file_exists(path):return null
	var im=Image.load_from_file(path)
	if not im or im.is_empty():return null
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func select_row(i):
	if rows.is_empty():return
	selected=clampi(i,0,rows.size()-1)
	sheet=selected/16
	row=rows[selected]
	var suffix=row.path.trim_prefix("res://art/")
	full_texture=lib.get_tex(row.group,row.index)
	seen=FileAccess.get_sha256(row.path)
	baseline=image_from_disk(base_folder+"baseline/shooter/generated-assets/"+suffix.get_basename()+".webp")
	var high=base_folder+"native-ink/"+suffix
	registered=image_from_disk(high if FileAccess.file_exists(high) else base_folder+"masters/"+suffix)
	if (mode in [1,3] and not baseline) or (mode==2 and not registered):mode=0
	anchor=Vector2(row.point[0],row.point[1]) if row.point else Vector2.ZERO
	adjust=false
	pending.clear()
	ask=""
	status=""
	reset_view()

func reset_view():
	pan=Vector2.ZERO
	seam=.5
	ratio=1.
	queue_redraw()

func source_tex():
	return baseline if mode==1 else (registered if mode==2 else full_texture)

func scaled_rect():
	var dims=source_tex().get_size()
	var fit=minf((VIEW.size.x-20.)/dims.x,(VIEW.size.y-20.)/dims.y)
	dims*=fit*ratio
	return Rect2(VIEW.get_center()-dims*.5+pan,dims)

func enlarge(factor,at):
	var former=ratio
	ratio=clampf(ratio*factor,1.,9.)
	pan=(pan+VIEW.get_center()-at)*ratio/former+at-VIEW.get_center()
	if ratio==1.:pan=Vector2.ZERO
	limit_pan()
	queue_redraw()

func limit_pan():
	var bound=(scaled_rect().size-VIEW.size).max(Vector2.ZERO)*.5
	pan=pan.clamp(-bound,bound)

func display_tex(tex,rect,mask):
	if tex==null:return
	var right=mask.intersection(rect)
	if not right.has_area():return
	var ratio2=tex.get_size()/rect.size
	var src=Rect2((right.position-rect.position)*ratio2,right.size*ratio2)
	draw_texture_rect_region(tex,right,src)

func draw_album():
	txt("ASTRAL   BLOOM",24,30,17,GOLD,-700)
	txt("원화실",230,30,23,MILK,800)
	txt("등록 이미지   %d장"%inventory.rows.size(),338,32,15,BLUE,500)
	txt("A R T     /     0 1",1082,31,15,GOLD,-600,168,R)
	var x=24.
	for i in Inventory.TABS.size():
		var dims=130. if i==3 else 107.
		keycap("group/"+str(i),Rect2(x,64,dims,41),Inventory.TABS[i],2 if category==i else 0,16)
		x+=dims+9
	txt("%d개"%rows.size(),x+8,86,17,BLUE,600,125,R)
	for j in 16:
		var idx=j+sheet*16
		if idx>=rows.size():break
		var it=rows[idx]
		var id="item/"+str(idx)
		var r=Rect2(24+(j%4)*145,131+(j/4)*144,136,135)
		var tex=lib.get_tex(it.group,it.index)
		var pt=r.position+Vector2(68,54)
		border(r,Color("223b55") if idx==selected else INK,GOLD if idx==selected else (MINT if active(id) else LINE),6,1.6 if idx==selected else 1.)
		var width=min(125.,102.*tex.get_width()/tex.get_height())
		picture(tex,pt,width)
		rule(r.position.x+6,r.end.y-29,124,GOLD if selected==idx else LINE)
		txt(it.label,r.position.x+5,r.end.y-15,14,LEMON if selected==idx else MILK,600,126,C)
		target(id,r)
	keycap("prev" if sheet>0 else "",Rect2(24,720,135,45),"이전")
	txt("%02d    /    %02d"%[sheet+1,ceili(rows.size()/16.)],178,743,16,MILK,700,251,C)
	keycap("next" if (sheet+1)*16<rows.size() else "",Rect2(459,720,136,45),"다음")

func shade():
	fill(VIEW,[Color("0b1221"),Color("dededc"),Color("1d2d42")][bg])
	if bg==2:
		for j in 19:
			for k in 27:
				if (k+j)%2==0:fill(Rect2(VIEW.position+Vector2(k*24,j*24),Vector2(24,24)).intersection(VIEW),Color("364760"))

func draw_stage():
	if row.is_empty():return
	txt(row.label,622,151,23,MILK,800,211)
	for i in 4:
		var allowed=i==0 or (i==2 and registered!=null) or (i in [1,3] and baseline!=null)
		keycap("mode/"+str(i) if allowed else "",Rect2(840+i*104,129,99,43),MODES[i],2 if i==mode else 0,15)
	shade()
	box=scaled_rect()
	if mode==3:
		var split=VIEW.position.x+seam*VIEW.size.x
		display_tex(baseline,box,Rect2(VIEW.position,Vector2(split-VIEW.position.x,VIEW.size.y)))
		display_tex(full_texture,box,Rect2(Vector2(split,VIEW.position.y),Vector2(VIEW.end.x-split,VIEW.size.y)))
		bar(Vector2(split,VIEW.position.y),Vector2(split,VIEW.end.y),GOLD,1.7)
		gem(Vector2(split,VIEW.get_center().y),8,12,GOLD)
		caption("웹   ·   %d px"%baseline.get_width(),VIEW.position.x+7,VIEW.position.y+7,128)
		caption("게임   ·   %d px"%full_texture.get_width(),VIEW.end.x-148,VIEW.position.y+7,141)
	else:
		display_tex(source_tex(),box,VIEW)
	if adjust:
		var eye=box.position+box.size*anchor
		if VIEW.grow(-14).has_point(eye):
			disk(eye,9,Color.TRANSPARENT,MINT,1.5)
			bar(eye+Vector2.LEFT*14,eye+Vector2.RIGHT*14,MINT,1.1)
			bar(eye+Vector2.UP*14,eye+Vector2.DOWN*14,MINT,1.1)
		var preview=Rect2(VIEW.position+Vector2(12,12),Vector2(125,125))
		fill(preview,DEEP)
		crop(full_texture,preview,anchor,.39)
		draw_rect(preview,MINT,false,1.5)
		caption("%.3f   /   %.3f"%[anchor.x,anchor.y],preview.position.x,preview.end.y+3,125)
	draw_rect(VIEW,LINE,false,1.)
	var src=source_tex()
	txt("%s    /    %d × %d    /    %.1f×"%[row.key,src.get_width(),src.get_height(),ratio],622,646,16,MINT,600,440)
	txt(row.path,622,673,15,BLUE,500,620)
	keycap("bg",Rect2(1118,632,134,38),["남색 배경","밝은 배경","격자 배경"][bg],0,14)
	keycap("reset",Rect2(622,703,99,43),"화면 맞춤",0,14)
	keycap("edit" if row.point else "",Rect2(730,703,117,43),"위치 편집" if not adjust else "편집 종료",2 if adjust else 0,15)
	keycap("save" if adjust else "",Rect2(856,703,106,43),"좌표 저장",1 if adjust else 0,15)
	keycap("copy",Rect2(971,703,115,43),"경로 복사",0,15)
	keycap("reload",Rect2(1095,703,157,43),"다시 불러오기",0,15)
	var hint="휠로 확대   ·   드래그로 이동   ·   입고 폴더의 PNG를 여기에 놓으면 교체 전 확인"
	if adjust:hint="얼굴 중심을 클릭한 뒤 좌표를 저장하세요. 게임 속 정사각형 초상 구도가 바뀝니다."
	elif mode==3:hint="왼쪽은 웹 배포본, 오른쪽은 현재 게임입니다. 가운데 금색 선을 끌어 보세요."
	txt(status if status else hint,622,772,15,ROSE if status and danger else (GOLD if status else BLUE),500,630)

func caption(text,x,y,w):
	fill(Rect2(x,y,w,27),Color("071023ee"))
	txt(text,x+4,y+13.5,14,LEMON,700,w-8,C)

func _draw():
	if not inventory:return
	canvas()
	areas.clear()
	fill(Rect2(-1300,-800,4000,2400),Color("050c1a"))
	fill(Rect2(0,0,W,H),DEEP)
	fill(Rect2(0,52,W,63),Color("101e34"))
	rule(0,115,W,LINE)
	bar(Vector2(608,120),Vector2(608,H),LINE)
	draw_album()
	draw_stage()
	if ask:
		areas.clear()
		fill(Rect2(0,0,W,H),Color("00051bcc"))
		var is_image=ask=="image"
		var modal=Rect2(302,138,676,524)
		border(modal,PAPER,LEMON)
		txt("이 이미지로 교체할까요?" if is_image else "얼굴 중심 좌표를 저장할까요?",331,183,24,MILK,800,617,C)
		txt(row.label+"    ·    "+row.path if is_image else row.label+"    ·    "+row.key,331,220,15,BLUE,500,617,C)
		var prior=lib.get_tex(row.group,row.index)
		for j in 2:
			var tex=full_texture if j else prior
			var at=Vector2(478+324*j,380)
			var panel=Rect2(at-Vector2(144,126),Vector2(288,252))
			fill(panel,DEEP)
			if is_image:
				picture(tex,at,min(280.,246.*tex.get_width()/tex.get_height()))
			else:
				var uv=anchor if j else Vector2(row.point[0],row.point[1])
				crop(tex,panel,uv,.42)
			txt(("변경 후" if j else "현재")+"      %d × %d"%[tex.get_width(),tex.get_height()],at.x-135,529,15,MINT if j else BLUE,600,270,C)
		txt("저장 전 파일은 work/asset-history에 별도 보관합니다.",328,565,15,GOLD,500,624,C)
		keycap("cancel",Rect2(333,595,301,44),"취소")
		keycap("apply",Rect2(646,595,301,44),"이미지 교체" if is_image else "좌표 저장",1)

func drop(list):
	if ask or list.size()!=1 or not writer.inside_drop(list[0]):
		say("프로젝트의 입고 폴더에 넣은 PNG 한 장만 선택하세요.",true)
		return
	var im=Image.load_from_file(list[0])
	if not im or im.is_empty() or not im.get_used_rect().has_area():
		say("비어 있거나 읽을 수 없는 이미지입니다.",true)
		return
	var prev=lib.get_tex(row.group,row.index)
	if absf(im.get_width()/float(im.get_height())-prev.get_width()/float(prev.get_height()))>.002:
		say("가로세로 비율이 다릅니다. 원본과 같은 비율의 캔버스를 사용하세요.",true)
		return
	if maxi(im.get_width(),im.get_height())>4096:
		say("긴 변이 4,096픽셀 이하인 이미지로 준비하세요.",true)
		return
	if not im.detect_alpha() and prev.get_image().detect_alpha()!=Image.ALPHA_NONE:
		say("투명 배경이 필요한 그림입니다. 알파 채널을 확인하세요.",true)
		return
	pending=FileAccess.get_file_as_bytes(list[0])
	if pending.size()<8 or pending.slice(0,8)!=PackedByteArray([137,80,78,71,13,10,26,10]):
		pending.clear()
		say("PNG 파일 형식을 확인하세요.",true)
		return
	im.generate_mipmaps()
	full_texture=ImageTexture.create_from_image(im)
	ask="image"
	mode=0
	queue_redraw()

func apply_change():
	var success=false
	var picture_change=ask=="image"
	if picture_change:
		success=writer.save(row.path.trim_prefix("res://"),pending,seen)
		if success:
			lib.cache[row.path]=full_texture
			lib.paths.erase(row.path)
	elif ask=="point":
		var m=lib.marks.duplicate(true)
		var xy=[snapped(anchor.x,.0001),snapped(anchor.y,.0001)]
		if row.path==lib.urls.dark:m.dark=xy
		elif row.group=="bosses":m.bosses[row.index].eyes=xy
		else:m[row.group][row.index]=xy
		var data=JSON.stringify(m,"  ",false).to_utf8_buffer()
		success=writer.save("data/presentation.json",data,marks_hash)
		if success:
			lib.marks=m
			row.point=xy
			preview_ready()
	select_row(selected)
	if success:say("저장했습니다. 원화실을 닫고 ‘에셋 반영’을 실행하면 배포용 리소스까지 다시 만듭니다." if picture_change else "얼굴 중심 좌표가 저장됐습니다. 게임을 다시 열면 적용됩니다.")
	else:say(writer.error,true)

func dispatch(code):
	if code=="" or not row:return
	var key=code.get_slice("/",0)
	var val=int(code.get_slice("/",1))
	if ask and key not in ["apply","cancel"]:return
	match key:
		"group":open_category(val)
		"item":select_row(val)
		"next":select_row((sheet+1)*16)
		"prev":select_row((sheet-1)*16)
		"mode":
			mode=val
			adjust=false
			limit_pan()
		"bg":bg=(bg+1)%3
		"edit":
			if not row.point:return
			mode=0
			adjust=not adjust
			anchor=Vector2(row.point[0],row.point[1])
		"save":
			if adjust:ask="point"
		"apply":apply_change()
		"cancel":select_row(selected)
		"copy":
			DisplayServer.clipboard_set(ProjectSettings.globalize_path(row.path))
			say("현재 이미지 주소를 복사했습니다.")
		"reload":
			var key_path=row.path
			var path=ProjectSettings.globalize_path(key_path)
			var tex=image_from_disk(path)
			if not tex:
				say("이미지를 다시 열 수 없습니다.",true)
				return
			lib.cache[key_path]=tex
			lib.marks=JSON.parse_string(FileAccess.get_file_as_string("res://data/presentation.json"))
			preview_ready()
			inventory=Inventory.new(ar,lib.urls,lib.marks)
			var idx=selected
			open_category(category)
			select_row(idx)
			say("선택한 PNG와 얼굴 좌표를 다시 불러왔습니다.")
		"reset":reset_view()
	queue_redraw()

func drag(point):
	var delta=point-last
	last=point
	if moving_bar:
		seam=clampf((point.x-VIEW.position.x)/VIEW.size.x,.04,.96)
	elif dragging:
		pan+=delta
		limit_pan()
	else:
		var k=hit(point)
		if k==hot:return
		hot=k
	queue_redraw()

func tap(point,down):
	var b=hit(point)
	if down:
		last=point
		pressed=b
		if not ask and VIEW.has_point(point):
			if adjust and box.has_point(point):
				anchor=((point-box.position)/box.size).clamp(Vector2.ZERO,Vector2.ONE)
			elif mode==3 and abs(point.x-VIEW.position.x-seam*VIEW.size.x)<25:moving_bar=true
			else:dragging=true
	else:
		dragging=false
		moving_bar=false
		if b==pressed:dispatch(b)
		pressed=""
	queue_redraw()

func _input(e):
	if not inventory:return
	if e is InputEventMouseButton:
		var pos=(e.position-safe.position)/zoom
		if e.button_index==MOUSE_BUTTON_LEFT:tap(pos,e.pressed)
		elif e.pressed and not ask and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var up=e.button_index==MOUSE_BUTTON_WHEEL_UP
			if VIEW.has_point(pos):enlarge(1.22 if up else 1./1.22,pos)
			elif pos.x<605 and ((up and sheet>0) or (not up and (sheet+1)*16<rows.size())):dispatch("prev" if up else "next")
	elif e is InputEventMouseMotion:drag((e.position-safe.position)/zoom)
	elif e is InputEventScreenTouch:
		if e.pressed and pointer<0:pointer=e.index
		if pointer==e.index:
			tap((e.position-safe.position)/zoom,e.pressed)
			if not e.pressed:pointer=-5
	elif e is InputEventScreenDrag and pointer==e.index:drag((e.position-safe.position)/zoom)
	elif e is InputEventKey and e.pressed and not e.echo:
		if ask:
			if e.keycode==KEY_ESCAPE:dispatch("cancel")
			return
		match e.keycode:
			KEY_RIGHT:select_row(selected+1)
			KEY_LEFT:select_row(selected-1)
			KEY_DOWN:select_row(selected+4)
			KEY_UP:select_row(selected-4)
			KEY_SPACE:
				if baseline:dispatch("mode/0" if mode==3 else "mode/3")
			KEY_R:dispatch("reset")
			KEY_B:dispatch("bg")
			KEY_ESCAPE:
				if adjust:dispatch("edit")
				else:get_tree().quit()

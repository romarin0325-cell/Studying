extends Control
## A page lays out once in points at the chosen aspect ratio, using the native
## canvas transform and display scale to render all text at device resolution.
const P=preload("res://profile/journal.gd")
const A=preload("res://ui/art.gd")
const Day=preload("res://ui/porcelain.gd")
var sunlit=false
const Plate=preload("res://ui/plate.gd")
const CREAM=A.MILK
const WHITE=A.ICE
const GOLD=A.GOLD
const MUTE=A.QUIET
const AQUA=A.MINT
const SKY=A.SKY
const LILAC=A.LILAC
const ROSE=A.ROSE
const INK=A.INK
const WHEAT=A.WHEAT
const DEEP=A.SHADE
const MID=HORIZONTAL_ALIGNMENT_CENTER
const LEFT=HORIZONTAL_ALIGNMENT_LEFT
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
var app
var vm:Dictionary
var page_id=""
var W:float
var H:float
var wide:bool
var tall:bool
var bright:bool
var small:bool
var compact:bool
var margin:float
var p:Dictionary:
	get:return app.store.value
var now:int:
	get:return app.now()
var screen:Rect2:
	get:return Rect2(0,0,W,H)
var outer:Rect2:
	get:return Rect2(-app.origin,Vector2(get_window().content_scale_size))
var reduced:bool:
	get:return app.reduced
var _scrollers={}

func mount(host,key,data):
	app=host
	page_id=key
	vm=data
	name="Page_"+key.validate_node_name()
	mouse_filter=MOUSE_FILTER_STOP
	size=app.view
	position=app.origin
	W=size.x
	H=size.y
	wide=app.wide
	tall=H>850 and not wide
	small=H<795 and not wide
	compact=wide and H<806
	margin=clampf(W*.037,32.,86.) if wide else clampf(W*.036,14.,26.)
	bright=app.bright
	A.day=bright
	sunlit=bright
	# 연출 화면은 어두운 무대 위에 흰 글자를 쓴다. 나머지는 테마를 따른다.
	Day.mark(self,bright and not key in ["postcard","memory","artwork","arrival"])
	if app.PAGES.has(page_id) or page_id=="splash":paint_margins()
	build()
	return self

# 글자가 얹히는 등급 표. 테두리와 액자는 GRADE_FILL의 밝은 색을 그대로 쓴다.
const BADGE_FILL={"C":[Color("546891"),Color("465982")],"R":[Color("2474db"),Color("1a58c0")],"SR":[Color("8b50ea"),Color("6830cc")],"UR":[Color("ffd24a"),Color("ff9a5e")]}
const GRADE_FILL={"C":[Color("8c9dbd"),Color("6f82a6")],"R":[Color("57b2ff"),Color("2f83ec")],"SR":[Color("b985ff"),Color("8447e6")],"UR":[Color("ffc23a"),Color("ff7d5c")]}
# 채운 꼬리표와 게이지는 글자용 진한 색 대신 이 색을 쓴다.
const TAG_FILL={"ffe36a":Color("ffdb3c"),"6cf0cd":Color("22c79d"),"8fe0ff":Color("1d67cd"),"ff9db5":Color("c8264e"),"b9c7e8":Color("5d7099"),"ffffff":Color("24407f"),"f4f8ff":Color("30499a"),"cdb6ff":Color("7c46e4"),"ffb37c":Color("ff9a4d"),"8798bb":Color("51648d"),"4ea3ff":Color("1d67cd"),"ad75ff":Color("7c46e4"),"ffb629":Color("ff9b2f")}
const METER_INK=Day.METER
const SLOPE=.18 # 그림판의 기운 모서리. 단추와 같은 각도다.

func build():pass
func second():pass
func back():return false
func leaving():pass

func place(parent,n,rect,hit=false):
	n.position=rect.position
	n.size=rect.size.max(Vector2.ZERO)
	if not hit:n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n

func layer(parent,rect,clip=false):
	var n=Control.new()
	n.clip_contents=clip
	return place(parent,n,rect)

func block(parent,rect,c):
	var n=ColorRect.new()
	n.color=c
	return place(parent,n,rect)

func plate(parent,rect,style="plate",params={}):
	return click(parent,rect,"",null,style,params)

func click(parent,rect,key,action,style="none",params={}):
	var btn=Plate.new()
	place(parent,btn,rect)
	btn.sunlit=sunlit
	btn.configure(key,style,action,app,params)
	return btn

func btn(parent,rect,key,title,action,style="button",px=17,glyph="",ink=null,params={}):
	var b=click(parent,rect,key,action,style,params)
	var col=ink if ink!=null else Day.INK3 if style=="off" else WHITE
	var f=800
	var span=rect.size.x
	var hn=rect.size.y
	if glyph:
		var gn=clampf(px*1.25,15.,hn*.62)
		var tw=minf(span-gn-22.,A.measure(title,px,f)+2.)
		# 표식 그림은 양옆에 여백을 품고 있어 그만큼 왼쪽으로 당겨야 눈에 가운데로 보인다.
		var x=(span-gn-7.-tw)*.5-gn*.12
		if glyph in A.MONO:icon(b,glyph,x+gn*.5,hn*.5,gn,col)
		else:icon(b,glyph,x+gn*.5,hn*.5,gn*1.18)
		txt(b,title,Rect2(x+gn+7,0,tw+3,hn),px,col,f)
	else:
		txt(b,title,Rect2(9,0,span-18,hn),px,col,f)
	return b

func icbtn(parent,rect,key,glyph,action,style="float",n=21,col=WHITE):
	var b=click(parent,rect,key,action,style)
	icon(b,glyph,rect.size.x*.5,rect.size.y*.5,n,col)
	return b

func txt(parent,value,rect,px=16,c=WHITE,weight=600,align=MID,family="body",shadow=0,track=0,fit_text=true):
	var n=Label.new()
	n.text=str(value)
	n.clip_text=true
	n.horizontal_alignment=align
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	n.language="ko"
	n.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	var paper=Day.on(parent)
	c=Day.text(c) if paper else Day.light(c)
	if paper:
		shadow=0
		weight=mini(900,weight+30)
	var f=A.font(weight,family,track)
	var font_size=roundi(px)
	if fit_text and n.text.length()>=2:
		var bound=rect.size.x-1
		var floor_=maxi(A.least(n.text),roundi(px*.71))
		while font_size>floor_ and f.get_string_size(n.text,LEFT,-1,font_size).x>bound:
			font_size-=1
	n.add_theme_font_override("font",f)
	n.add_theme_font_size_override("font_size",font_size)
	n.add_theme_color_override("font_color",c)
	if shadow:
		n.add_theme_constant_override("shadow_offset_x",0)
		n.add_theme_constant_override("shadow_offset_y",1)
		n.add_theme_constant_override("shadow_outline_size",3)
		n.add_theme_color_override("font_shadow_color",Color("0d1b4099"))
	# Height includes ascenders and descenders even for a short caption.
	var h=maxf(ceilf(f.get_height(font_size)),rect.size.y)
	place(parent,n,Rect2(rect.position+Vector2(0,(rect.size.y-h)*.5),Vector2(rect.size.x,h)))
	# 트리에 들어가기 전의 Label은 기본 크기 16의 줄 높이(23)를 최소 높이로 잡는다. 그대로 두면 작은 글자의
	# 칸이 아래로만 늘어나 배지와 단추에서 글자가 1~3px 내려앉는다. 들어간 뒤에 높이를 되돌린다.
	if n.size.y>h:
		if n.is_inside_tree():n.size.y=h
		else:
			var grown=n.size.y
			n.ready.connect(func():if n.size.y==grown:n.size.y=h,CONNECT_ONE_SHOT)
	return n

## 그림 위에 얹는 글자. 바탕을 가리지 않고 외곽선으로 읽히게 한다.
func over(parent,value,rect,px=16,c=Color.WHITE,edge=Color("1b2a56"),weight=800,align=MID,family="title",thick=6,track=0):
	var n=txt(parent,value,rect,px,WHITE,weight,align,family,0,track)
	n.add_theme_color_override("font_color",c)
	n.add_theme_color_override("font_outline_color",edge)
	n.add_theme_constant_override("outline_size",thick)
	n.clip_text=false
	return n

## 제목 아래에 깔리는 노란 표시. 화면마다 하나씩만 쓴다.
func marker(parent,x,y,w,h=9.,c=null):
	if c==null:c=A.LEMON if Day.on(parent) else Color("2b8dbd")
	return plate(parent,Rect2(x,y,w,h),"gold",{"fill":c,"drop":Color.TRANSPARENT,"corner":1.5,"lean":22.,"facet":0.})

func titled(parent,value,x,y,w,px=22,kicker="",align=LEFT,kicker_ink=SKY):
	if kicker:
		txt(parent,kicker,Rect2(x,y,w,16),12,kicker_ink,840,align,"body",0,0)
		y+=17
	var tw=minf(w,A.measure(value,px,800,"title"))
	var left=x if align==LEFT else x+(w-tw)*.5
	marker(parent,left-3,y+px*1.03,tw+9,px*.38)
	txt(parent,value,Rect2(x,y,w,px*1.42),px,WHITE,800,align,"title")
	return y+px*1.42

## 판과 같은 기울기로 잘린 그림.
func cutout(parent,tex,rect,lean=0.,corner=7.,focus=Vector2(.5,.5),params={}):
	var t=A.texture(tex) if tex is String else tex
	var n=image(parent,A.cover(t,rect.size,focus),rect)
	n.material=ShaderMaterial.new()
	n.material.shader=preload("res://ui/photo.gdshader")
	var given={"extent":rect.size,"lean":lean*rect.size.y/50.,"corner":corner,"dusk":0.}
	if app.low:given.redraw=0.
	given.merge(params,true)
	for k in given:n.material.set_shader_parameter(k,given[k])
	return n

## 그림 왼쪽 위 모서리에 붙는 스테이지 번호.
func stage_flag(parent,no,h=62.,corner=13.):
	var px=roundi(h*.74)
	var small_=roundi(h*.26)
	var lead=h*.39+A.measure("STAGE",small_,850,"slant",1)+h*.13
	var nw=A.measure(str(no),px,900,"num")
	var flag=cutout(parent,A.gradient([Color("3a57a8"),Color("283e84")]),Rect2(0,0,lead+nw+h*.52,h),0.,corner,Vector2(.5,.5),{"slash":h*SLOPE,"round":Vector4(1,0,0,0)})
	Day.mark(flag,false)
	txt(flag,"STAGE",Rect2(h*.39,h*.31,lead,small_*1.5),small_,GOLD,850,LEFT,"slant",0,1)
	txt(flag,no,Rect2(lead,h*.03,nw+12.,h*.92),px,WHITE,900,LEFT,"num")
	return flag

# 그림 속 발판(그림 높이의 foot 지점)이 at에 오도록 잘라 box를 채운다.
func staged(parent,key,box,foot,at,height,lean=0.,params={}):
	var tex=A.texture(key)
	var ts=Vector2(tex.get_size())
	var s=maxf(height/ts.y,maxf(box.size.x/ts.x,box.size.y/ts.y))
	var span=ts*s
	var origin=at-span*Vector2(.5,foot)
	origin.x=clampf(origin.x,box.end.x-span.x,box.position.x)
	origin.y=clampf(origin.y,box.end.y-span.y,box.position.y)
	return cutout(parent,A.cut(tex,Rect2((box.position-origin)/s,box.size/s)),box,lean,0.,Vector2(.5,.5),params)

func duo(parent,id,x,y,n,ink=null,accent=null,gap=null):
	var paper=Day.on(parent)
	var a=ink if ink!=null else Color("24407f") if paper else Color.WHITE
	var b=accent if accent!=null else A.AQUA if paper else Color("5fe3f4")
	var g=gap if gap!=null else Color.WHITE if paper else Color("24407f")
	var out=image(parent,A.icon("duo-"+id),A.center(Vector2(x,y),n))
	out.material=A.duo(a,b,g)
	return out

## 작은 꼬리표. 글자 폭에 맞춰 놓고 실제 폭을 돌려준다.
func pin(parent,x,y,value,c=SKY,px=12,solid=true,h=0.,align=LEFT):
	var hh=h if h>0. else px*1.62
	var w=ceilf(A.measure(value,px,800))+px*1.25
	var left=x if align==LEFT else x-w if align==RIGHT else x-w*.5
	tag(parent,Rect2(left,y,w,hh),value,c,px,solid)
	return w

func para(parent,value,x,y,w,px=16,c=WHITE,weight=500,align=LEFT,spacing=4,family="body"):
	# 엔진의 자동 줄바꿈은 한글을 글자 사이에서 끊는다. 띄어쓰기에서만 줄을 바꾼다.
	var n=txt(parent,A.compose(value,w,px,weight,family),Rect2(x,y,w,px*2),px,c,weight,align,family,0,0,false)
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	n.add_theme_constant_override("line_spacing",spacing)
	n.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	n.size.y=ceilf(n.get_line_count()*(n.get_line_height()+spacing)-spacing+2)
	return n

func ribbon_text(parent,value,x,y,w,c=GOLD,px=12):
	return txt(parent,value,Rect2(x,y,w,22),px,c,700,MID,"roman",1,2)

func image(parent,tex,rect,mod=Color.WHITE):
	var n=TextureRect.new()
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_SCALE
	n.texture=tex
	n.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.modulate=mod
	place(parent,n,rect)
	n.pivot_offset=n.size*.5
	return n

func cover(parent,key,rect,focus=Vector2(.5,.5),mod=Color.WHITE):
	var tex=A.texture(key) if key is String else key
	return image(parent,A.cover(tex,rect.size,focus),rect,mod)

func art(parent,tex,rect,anchor=Vector2(.5,.5),mod=Color.WHITE):
	var t=A.texture(tex) if tex is String else tex
	return image(parent,t,A.fit(rect,t,anchor),mod)

func icon(parent,id,x,y,n,mod=Color.WHITE):
	if id in A.DUO:
		var art_=duo(parent,id,x,y,n)
		art_.modulate.a=mod.a
		return art_
	if id in A.MONO:mod=Day.ink(parent,mod)
	return image(parent,A.icon(id),A.center(Vector2(x,y),n),mod)

func gradient(parent,rect,colors,horizontal=false,stops=[]):
	return image(parent,A.gradient(colors,horizontal,stops),rect)

func haze(parent,x,y,w,h,c,_gain=1.,_soft=false):
	# 빛 번짐은 전장과 소환 연출에만 쓴다. 화면 부품 뒤에는 깔지 않는다.
	var n=layer(parent,A.center(Vector2(x,y),Vector2(w,h)))
	n.modulate=Color(c,c.a)
	n.visible=false
	return n

func halo(parent,x,y,w,h,c,gain=1.,soft=false):
	var n=image(parent,A._light if soft else A._dot,A.center(Vector2(x,y),Vector2(w,h)),A.tint(c,c.a,gain))
	n.material=A._add
	return n

func glint(parent,x,y,n,_c=GOLD,_duration=0.):
	var node=layer(parent,A.center(Vector2(x,y),n))
	node.visible=false
	return node

func line(parent,x,y,w,_c=Color("c9b28670"),h=1.):
	return block(parent,Rect2(x,y,w,h),Color("d5e0ee") if Day.on(parent) else Color("ffffff26"))

func rule(parent,x,y,w,_c=WHEAT):
	return line(parent,x,y,w)

## track 은 막대의 빈 부분 색. 어두운 그림 위처럼 기본색이 묻히는 자리에서만 넘긴다.
func meter(parent,rect,ratio,c=AQUA,track=null):
	var look={"corner":minf(3.,rect.size.y*.5),"lean":0. if rect.size.y<6. else 14.}
	if track!=null:look.fill=track
	var back=plate(parent,rect,"meter",look)
	var on_paper=Day.on(parent)
	var tone=METER_INK.get(c.to_html(false),c) if on_paper else c
	var fill=plate(back,Rect2(0,0,maxf(rect.size.y*.6,rect.size.x*clampf(ratio,0.,1.)),rect.size.y),"meter",{"fill":tone,"corner":minf(3.,rect.size.y*.5),"lean":0. if rect.size.y<6. else 14.})
	fill.visible=ratio>0.
	return fill

## 이미 놓은 막대의 값을 바꾼다. 0이면 숨으므로 길이만 바꾸면 다시 나타나지 않는다.
func refill(fill,ratio):
	fill.visible=ratio>0.
	fill.size.x=maxf(fill.size.y*.6,fill.get_parent().size.x*clampf(ratio,0.,1.))

func tag(parent,rect,value,c=GOLD,px=13,solid=false):
	var paper=Day.on(parent)
	var fill=c
	var ink=WHITE
	if solid:
		fill=TAG_FILL.get(c.to_html(false),c)
	elif paper:
		var deep=Day.text(c)
		fill=deep.lerp(Color.WHITE,.86)
		ink=c
	else:
		# 비치는 면으로 두면 아래 단추 색에 따라 글자가 묻힌다. 남색에 역할 색을 조금 섞어 불투명하게 둔다.
		fill=Color("18235f").lerp(c,.15)
		ink=c
	var light_=Day.lum(fill)>.34 if solid else paper
	var f=plate(parent,rect,"tag",{"fill":fill,"tone":light_,"corner":minf(3.,rect.size.y*.18),"lean":10.})
	txt(f,value,Rect2(Vector2(2,0),rect.size-Vector2(4,0)),px,ink,800)
	return f

func badge(parent,grade,x,y,n=34):
	var f=plate(parent,Rect2(x,y,n,n*.56),"tag",{"fill":BADGE_FILL[grade],"tone":grade=="UR","corner":n*.08,"lean":10.})
	txt(f,grade,Rect2(0,0,n-1,n*.56),maxi(14,roundi(n*.40)),Color.WHITE,900,MID,"slant")
	return f

func dot(parent,x,y,n=12):
	return plate(parent,A.center(Vector2(x,y),n+3),"dot")

func portrait(parent,id,x,y,n,key="",action=null,locked=false,_style="plate",book="faces",ring=null):
	var rare=P.H[id].rarity
	var color=A.GRADE[rare] if ring==null else ring
	var rect=A.center(Vector2(x,y),n)
	var pair=A.tints(rare)
	var frame=click(parent,rect,key,action,"plate",{"fill":pair,"tone":A.day,"corner":maxf(4.,n*.11),"trim":Color(color,.95),"edge":maxf(1.,n*.022)})
	var face=image(frame,A.thumb(id,book),Rect2(n*.055,n*.045,n*.89,n*.89))
	if n>=40.:plate(frame,Rect2(n*.09,n-maxf(3.,n*.062)-n*.045,n*.82,maxf(3.,n*.062)),"tag",{"fill":color,"corner":1.5,"lean":14.})
	if locked:
		face.modulate=Color(.42,.48,.66,.62)
		icon(frame,"lock",n*.5,n*.5,minf(n*.4,20),CREAM)
	return frame

# 보스 등장 순서. press가 있으면 초상을 눌러 특성을 볼 수 있다.
func lineup(parent,rect,ids,face=60.,press=Callable(),every=3,skip=0):
	var w=rect.size.x
	var step=w/ids.size()
	var n=minf(step-8.,face)
	# 긴 이름은 줄여 쓰지 않고 두 줄로 나눈다.
	var names=ids.map(func(key):
		var full=P.C.BOSSES[key].name
		return full.replace(" ","\n") if A.measure(full,14,740)>step-4. else full)
	var h=n+45.+(16. if names.any(func(v):return "\n" in v) else 0.)
	var row=plate(parent,Rect2(rect.position,Vector2(w,h)),"plate")
	block(row,Rect2(step*.5,n*.5+7,w-step,3),Color("cfdcec") if bright else Color("46579a"))
	for i in ids.size():
		var key=ids[i]
		var cx=(i+.5)*step
		image(row,A.boss(key),A.center(Vector2(cx,n*.5+8),n))
		var few=ids.size()<5
		pin(row,cx,n-9 if few else n-10,"%d웨이브"%(every*(skip+i+1)) if few else str(every*(skip+i+1)),WHITE,12 if few else 14,true,18 if few else 20,MID)
		var two=names[i].split("\n")
		for j in two.size():txt(row,two[j],Rect2(cx-step*.5+1,n+13+j*17,step-2,24),14,CREAM,740)
		if press.is_valid():click(row,Rect2(cx-step*.5+2,2,step-4,h-4),"boss_%d"%i,press.bind(key))
	return h

func scroll(parent,rect,id="main",initial=null):
	var wrap=preload("res://ui/scroll_list.gd").new()
	wrap.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	wrap.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	wrap.scroll_deadzone=8
	# Keyboard traversal calls ensure_control_visible explicitly. Moving a
	# clipped card at touch-down changes the origin of an intended swipe.
	wrap.follow_focus=false
	wrap.name="Scroll_"+id
	place(parent,wrap,rect,true)
	var content=layer(wrap,Rect2(0,0,rect.size.x,1))
	content.custom_minimum_size=Vector2(rect.size.x,1)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var rail=preload("res://ui/scroll_rail.gd").new()
	parent.add_child(rail)
	rail.attach(wrap,bright and id!="sheet" and id!="read")
	_scrollers[id]=wrap
	var at=vm.get("scroll_"+id,0) if initial==null else initial
	if at>0:wrap.set_deferred("scroll_vertical",at)
	return content

func extent(content,y):
	content.custom_minimum_size.y=ceilf(y)
	content.size.y=ceilf(y)

func remember():
	for k in _scrollers:
		if is_instance_valid(_scrollers[k]):vm["scroll_"+k]=_scrollers[k].scroll_vertical

func pulse_in(n,delay=0.,offset=Vector2(0,10),speed=.24):
	if reduced:return
	var start=n.position
	n.position+=offset
	n.modulate.a=0.
	var tw=n.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n,"position",start,speed).set_delay(delay)
	tw.tween_property(n,"modulate:a",1.,speed*.74).set_delay(delay)

func press_once(n):
	if n is BaseButton:
		n.disabled=true
		n.modulate=Color(.86,.89,.95,1.) if Day.on(n) else Color(.70,.74,.84,.85)

func fmt(n):
	if n==null:return "—"
	if n>=999995000000:return _compact(n/1000000000000.)+"조"
	if n>=99999500:return _compact(n/100000000.)+"억"
	if n>=100000:return _compact(n/10000.)+"만"
	return P.fmt(n)

## 공격력 표기. 화면마다 같은 자리 수(정수)로 보인다.
func strength(n):
	return fmt(roundi(n))

func _compact(n):
	return ("%.1f"%n).trim_suffix(".0")

func clock(ms):
	var m=ceili(maxf(0.,ms)/60000.)
	return "%d:%02d"%[m/60,m%60]

func duration(ms):
	var t=ceili(maxf(0.,ms)/1000.)
	if t>=86400:return "%d일 %02d:%02d"%[t/86400,t/3600%24,t/60%60]
	return "%02d:%02d:%02d"%[t/3600,t/60%60,t%60]

func mode_name(mode,side=""):
	match mode:
		"weekly":return "유성 드래프트"
		"monthly":return "만월 토벌전"
		"oath":return "별빛 서약"
		"twin":return "쌍성 원정"+(" · "+P.E.TWIN_SIDE[side].short if P.E.TWIN_SIDE.has(side) else "")
	return "메인"

## 보스 특성을 한 줄에 하나씩 나눈다. 괄호로 단 조건은 따로 떼어 작게 쓴다.
func boss_points(id) -> Array:
	var out=[]
	for part in str(P.C.BOSSES[id].get("trait","")).split(" · "):
		var at=part.find(" (")
		out.append(part if at<0 else part.substr(0,at))
		if at>=0:out.append(part.substr(at+1))
	return out

func boss_of(stage):
	return P.C.BOSSES[P.chapters[stage-1].bosses[0]]

func act(cmd,args={},failure=true):
	return app.act(cmd,args,failure)

func show_sheet(id,args={}):
	app.open(id,args)

func refresh():
	return app.refresh(self)

func close_sheet():
	app.close()

func note(text):
	app.toast(text)

func feature(key):
	return P.feature_open(p,key)

func tabs(parent,rect,entries:Dictionary,selected,choose:Callable,px=16,prefix="tab_",locked=[]):
	var result={}
	var track=plate(parent,rect,"track")
	var inset=4.
	var w=(rect.size.x-inset*2.)/entries.size()
	var x=inset
	for k in entries:
		var chosen=k==selected
		var b=btn(track,Rect2(x,inset,w,rect.size.y-inset*2.),prefix+k,entries[k],choose.bind(k),"active" if chosen else "tab",px,"lock" if k in locked else "",WHITE if chosen else MUTE)
		b.sound="select"
		result[k]=b
		x+=w
	return result

## 낱말 단위로 줄을 나누고, 정해진 줄 수를 넘으면 마지막 줄 끝을 줄임표로 닫는다.
func short_text(value,width_,px,weight,lines):
	var rows=A.compose(value,width_,px,weight).split("\n")
	if rows.size()<=lines:return "\n".join(rows)
	rows=rows.slice(0,lines)
	var last=rows[lines-1]
	while last and A.measure(last+"…",px,weight)>width_-6.:last=last.substr(0,last.rfind(" ") if " " in last else 0)
	rows[lines-1]=last.rstrip(" ,.")+"…"
	return "\n".join(rows)

func five(parent,area,deck,select=null,prefix="member_",hide_text=false):
	var gap=area.size.x*.013
	var w=(area.size.x-gap*4)/5.
	var n=minf(w,area.size.y-(0. if hide_text else 25.))
	var box=layer(parent,area)
	box.set_meta("action",prefix+"line")
	for i in 5:
		var x=i*(w+gap)
		var id=deck[i] if deck.size()>i else ""
		var item=P.H.get(id,{})
		var cb=select.bind(id) if select else (show_sheet.bind("hero",{"id":id}) if id else show_sheet.bind("formation"))
		var b=click(box,Rect2(x,0,w,area.size.y),prefix+str(i),cb)
		var col=A.GRADE[item.rarity] if item else MUTE
		if item:
			var frame=plate(b,Rect2(0,0,w,n),"tag",{"fill":GRADE_FILL[item.rarity],"corner":7.,"lean":7.,"facet":0.,"drop":Color("24407f2e"),"depth":2.,"soft":6.})
			cutout(frame,A.thumb(id,"cards"),Rect2(2,2,w-4,n-4),7.,5.,Vector2(.5,.38))
			if not hide_text:badge(frame,item.rarity,-1,n-19,33)
		else:
			plate(b,Rect2(0,0,w,n),"dark",{"lean":7.})
			icon(b,"plus",w*.5,n*.5,23,MUTE)
		if not hide_text:txt(b,item.get("name","비어 있음"),Rect2(0,n+1,w,24),14,col if item else MUTE,650)
	return box

# 유물 한 줄: 이름, 수치, 조건. 좁은 세 칸에 수치만 적으면 '감속 중인 적에게' 같은 조건이 빠져
# 모든 피해가 느는 것처럼 읽힌다.
# 세로가 넉넉한 휴대폰에서는 손가락에 맞게 줄을 키운다.
var relic_rows: float:
	get:return 134. if not wide and app.view.y>=900. else 101.

## levels: 출격할 때 적어 둔 유물 단계. 진행 중인 전투에는 그 뒤에 강화한 단계가 적용되지 않는다.
func relic_slots(parent,area,ids,select=null,prefix="equipped_",levels={}):
	var box=layer(parent,area)
	box.set_meta("action",prefix+"line")
	var rh=(area.size.y-8.)/3.
	var wide_=area.size.x
	var name_w=0.
	for id in ids:
		if id:name_w=maxf(name_w,A.measure(P.R[id].name,14,780))
	for i in 3:
		var id=ids[i] if ids.size()>i else ""
		var cb=select.bind(id) if select else show_sheet.bind("relic",{"id":id}) if id else show_sheet.bind("formation",{"tab":"relic"})
		var b=click(box,Rect2(0,i*(rh+4.),wide_,rh),prefix+str(i),cb,"plate" if id else "dark",{"depth":1.,"soft":3.})
		if not id:
			icon(b,"plus",21,rh*.5,14,MUTE)
			txt(b,"유물 장착",Rect2(39,0,120,rh),14,MUTE,640,LEFT)
			continue
		plate(b,Rect2(0,6,3.5,rh-12.),"tag",{"fill":A.GRADE[P.R[id].rarity],"lean":0.,"corner":1.5,"drop":Color.TRANSPARENT})
		var pic=minf(rh-2.,31.)
		art(b,A.thumb(id,"relics"),Rect2(8,(rh-pic)*.5,pic,pic))
		var gist=relic_gist(id,levels.get(id,P.relic_level(p.relics[id])))
		var x=pic+15.
		txt(b,P.R[id].name,Rect2(x,0,name_w+6.,rh),14,WHITE,780,LEFT)
		x+=name_w+12.
		var gain=A.measure(gist[0],14,800)
		txt(b,gist[0],Rect2(x,0,gain+6.,rh),14,SKY,800,LEFT)
		var room=wide_-x-gain-20.
		var px=13
		while px>12 and A.measure(gist[1],px,640)>room:px-=1
		txt(b,gist[1],Rect2(wide_-room-10.,0,room,rh),px,MUTE,640,RIGHT)
	return box

func suited_requests(deck):
	var items=[]
	for e in P.request_state(p,now).active:
		if e.done:continue
		var g=P.Q[e.id].goal
		if g.has("rarities"):
			if deck.all(func(id):return P.H[id].rarity in g.rarities):items.append(e)
		else:
			var hero=g.get("with",g.get("hero","night_rabbit" if g.get("flag")=="moonlit" else "ash" if g.get("flag")=="spared" else null))
			var needed=hero if hero is Array else [hero]
			if needed.all(func(id):return id in deck):items.append(e)
	return items

func relic_tokens(id,level):
	var tokens=[]
	for token in P.R[id].get("scale",[]):
		var old=token if token is String else token.t
		var integral=token is Dictionary and token.get("int",false)
		var pos=0
		while pos<old.length() and (old[pos].is_valid_int() or old[pos]=="."):pos+=1
		if not pos:continue
		var v=float(old.substr(0,pos))*P.relic_scale(level)
		if token is Dictionary and token.has("max"):v=minf(v,token.max)
		tokens.append([old,(str(roundi(v)) if integral else _compact(v))+old.substr(pos)])
	return tokens

func replace_tokens(value,tokens,bb=false):
	var pos=0
	var out=""
	for a in tokens:
		var at=value.find(a[0],pos)
		if at<0:continue
		out+=value.substr(pos,at-pos)
		out+=("[color=#8fe0ff]"+str(a[1])+"[/color]") if bb else str(a[1])
		pos=at+a[0].length()
	return out+value.substr(pos)

func relic_text(id,level,bb=false):
	return replace_tokens(P.R[id].text,relic_tokens(id,level),bb)

## 좁은 자리에 쓰는 두 줄 요약: [수치, 조건]. 수치는 설명과 같은 강화 배율을 따른다.
func relic_gist(id,level):
	var out=[]
	for part in P.R[id].gist:
		var i=0
		for token in relic_tokens(id,level):
			part=part.replace("{%d}"%i,token[1])
			i+=1
		out.append(part)
	return out

var choice_power={}
func hero_order(a,b):
	var pa=choice_power[a]
	var pb=choice_power[b]
	return pa>pb if pa!=pb else P.rarity(a,P.H)>P.rarity(b,P.H)

func relic_order(a,b):
	var ra=P.rarity(a,P.R)
	var rb=P.rarity(b,P.R)
	return ra>rb if ra!=rb else p.relics[a].enhance>p.relics[b].enhance

func owned_heroes():
	var ids=P.available(p)
	var bonus=P.collection_bonus(p.relics)
	choice_power.clear()
	for id in ids:choice_power[id]=P.combat_power(id,p.heroes[id],p.beds,bonus)
	ids.sort_custom(hero_order)
	return ids

func owned_relics():
	var ids=P.R.keys().filter(func(id):return p.relics[id].owned)
	ids.sort_custom(relic_order)
	return ids

func hero_choice(parent,rect,id,cb,on=false,key="",xtra="",disabled=false):
	var h=P.H[id]
	var b=click(parent,rect,key if key else "pick_"+id,cb,"active" if on else "plate")
	var w=rect.size.x
	var row_h=rect.size.y
	portrait(b,id,38,row_h*.5,53)
	var title=txt(b,h.name,Rect2(76,10,w-170,24),18,CREAM,750,LEFT)
	badge(b,h.rarity,minf(w-78,85+A.measure(h.name,18,750)),12,31)
	var sub="%s · 전투력 %s"%[h.role,fmt(P.power_of(p,id))]
	if P.away(p,id):sub+=" · 파견 중"
	txt(b,xtra if xtra else sub,Rect2(76,35,w-115,24),14,SKY if on else MUTE,570,LEFT)
	icon(b,"lock" if disabled else "check" if on else "next" if xtra else "plus",w-23,row_h*.5,21 if not xtra else 15,AQUA if on else MUTE)
	if disabled:b.modulate.a=.5
	return b

func relic_choice(parent,rect,id,cb,on=false,key="",disabled=false):
	var r=P.R[id]
	var lv=P.relic_level(p.relics[id])
	var b=click(parent,rect,key if key else "pick_"+id,cb,"active" if on else "plate")
	var w=rect.size.x
	art(b,A.thumb(id,"relics"),Rect2(9,10,58,58))
	txt(b,r.name+"   Lv. "+str(lv),Rect2(76,9,w-158,24),17,A.GRADE[r.rarity],750,LEFT)
	badge(b,r.rarity,w-78,12,30)
	var description=para(b,relic_text(id,lv),76,36,w-115,14,WHITE if on else MUTE,520,LEFT,2)
	b.size.y=maxf(rect.size.y,description.position.y+description.size.y+11)
	icon(b,"lock" if disabled else "check" if on else "plus",w-23,b.size.y*.5,21,AQUA if on else MUTE)
	if disabled:b.modulate.a=.5
	return b


func rich(parent,value,x,y,w,px=16,c=WHITE,weight=540,spacing=4,keywords=true,align=LEFT):
	var n=RichTextLabel.new()
	n.bbcode_enabled=true
	n.fit_content=true
	n.scroll_active=false
	n.selection_enabled=false
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.language="ko"
	n.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	n.add_theme_font_override("normal_font",A.font(weight))
	n.add_theme_font_override("bold_font",A.font(800))
	n.add_theme_font_size_override("normal_font_size",px)
	n.add_theme_font_size_override("bold_font_size",px)
	n.add_theme_constant_override("line_separation",spacing)
	var paper=Day.on(parent)
	n.add_theme_color_override("default_color",Day.ink(parent,c))
	n.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	n.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	n.meta_underlined=true
	var text=A.compose(value,w,px,weight+60,"body",true)
	var has_link=false
	if keywords:
		for entry in P.glossary.STATUS:
			if not text.contains(entry.name):continue
			has_link=true
			text=text.replace(entry.name,"[url="+entry.id+"][color=#8fe0ff]"+entry.name+"[/color][/url]")
	if paper:
		for match_ in ["8fe0ff","ffe36a","6cf0cd","ff9db5","cdb6ff","ffb37c","93dcff","ffdc91","73f2d4","ff97b0","91daff","c7b4ff","ffcb79","78f8e0"]:
			text=text.replace("[color=#"+match_+"]","[color=#"+Day.text(Color(match_)).to_html(false)+"]")
	if align==MID:text="[center]"+text+"[/center]"
	elif align==RIGHT:text="[right]"+text+"[/right]"
	n.text=text
	n.mouse_filter=MOUSE_FILTER_PASS if has_link else MOUSE_FILTER_IGNORE
	if has_link:n.meta_clicked.connect(func(id):app.open("status",{"id":str(id)}))
	place(parent,n,Rect2(x,y,w,20),has_link)
	n.size.y=ceilf(n.get_content_height())+2
	return n


func sparkle(parent,center,color=GOLD,intensity=1.):
	if not reduced:return preload("res://ui/blossom.gd").new().ignite(parent,center,color,intensity)
	return null

func kst_time(at,with_date=false):
	var day=P.calendar(at).day
	var m=posmod(int(at/60000.)+9*60,1440)
	var short="%02d:%02d"%[m/60,m%60]
	return ("%s "%day.substr(5).replace("-","/") if with_date else "")+short

func guardian_times(id):
	var current=P.calendar(now)
	var slots=P.guardian_slots(id,now,3 if current.guardian==id else 2)
	var result=[]
	for item in slots:
		if item.start<=now:continue
		result.append(kst_time(item.start,P.calendar(item.start).day!=current.day))
	return "   ·   ".join(result)

func has_memory(id):
	return id in P.stories and p.heroes[id].owned and p.heroes[id].bond>=P.stories[id].unlockBond

func bond_strip(parent,box,level,count=10):
	var n=minf(box.size.x/count,box.size.y)
	var start=box.position.x+n*.5
	var empty=Color("c9d6e8") if Day.on(parent) else Color("ffffff40")
	for i in count:
		var x=start+i*((box.size.x-n)/maxf(1.,count-1.))
		var on=i<level
		var piece=image(parent,A.icon("love"),A.center(Vector2(x,box.get_center().y),n-1),Color("ff5f83") if on else empty)
		piece.name="heart_%d"%i

func paint_margins():
	# Leave pointer geometry in the safe rectangle. Continue the sky behind
	# system bars and asymmetric camera cutouts without stretching a portrait.
	var paper=outer
	if screen==paper:return
	block(self,paper,Color("eaf5fd") if bright else Color("141d44"))
	if paper.position.y<0.:
		block(self,Rect2(paper.position,Vector2(paper.size.x,-paper.position.y+.5)),Color("24407f") if bright else Color("101838"))
	if paper.end.y>H:
		block(self,Rect2(paper.position.x,H-.5,paper.size.x,paper.end.y-H+.5),Color("ffffff") if bright else Color("1b2656"))

## 밤 테마에서 낮 그림을 밤 장면으로 바꾼다.
func moonlit(node,keep=.30,gain=1.):
	if bright:return node
	node.material=ShaderMaterial.new()
	node.material.shader=preload("res://ui/night.gdshader")
	node.material.set_shader_parameter("keep",keep)
	node.material.set_shader_parameter("gain",gain)
	return node

## 화면 바탕. 그림이 필요 없는 화면에만 쓴다.
func skyfield(where=null,area=null):
	var host_=where if where!=null else self
	var n=ColorRect.new()
	n.material=ShaderMaterial.new()
	n.material.shader=preload("res://ui/skyfield.gdshader")
	var box=area if area!=null else outer
	place(host_,n,box)
	n.material.set_shader_parameter("extent",box.size)
	n.material.set_shader_parameter("high",Color("f3faff") if bright else Color("202c66"))
	n.material.set_shader_parameter("low",Color("cfe7f8") if bright else Color("121a40"))
	n.material.set_shader_parameter("facet",Color("ffffffb0") if bright else Color("3d53a066"))
	n.material.set_shader_parameter("unit",190. if wide else 150.)
	n.material.set_shader_parameter("drift",0. if reduced else 1.)
	return n


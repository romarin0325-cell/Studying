extends "res://ui/page.gd"
## Stacked dialogs preserve their scroll positions and the uncommitted choices
## of their parent. Long text and lists pan independently of the action row.
const Blur=preload("res://ui/dusk.gdshader")
var surface
var dim
var body
var foot
var top_bar
var panel_w
var panel_h
var bw
var bh
var y=0.
var pad=20.
var hh=80.
var fh=80.
var scroll_host
var closable=true
var resize_content=true
var decorative
var left_badge
var icon_btn
var shown=false
var head_band
var foot_band
var foot_line
var more_below
# 넓은 화면의 2단 창. 왼쪽 aside 폭은 그림(aside_box), 오른쪽은 본문이다.
var aside=0.
var aside_box

func arrive():
	if reduced or not surface:return
	surface.pivot_offset=Vector2(panel_w*.5,panel_h)
	surface.scale=Vector2(.985,.97)
	var tweener=surface.create_tween().set_parallel()
	tweener.tween_property(surface,"scale",Vector2.ONE,.24).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	pulse_in(surface,0.,Vector2(0,34),.24)

func frame(title,kicker="",max_w=560,max_h=820,options={}):
	closable=options.get("closable",true)
	resize_content=options.get("fit",true)
	dim=block(self,outer,Color("101d45a6") if bright else Color("050a1fcc"))
	if not app.low and not reduced and app.stack.size()<2:
		dim.material=ShaderMaterial.new()
		dim.material.shader=Blur
	if closable and options.get("outside",true):
		click(self,screen,"dismiss",dismiss)
	pad=options.get("pad",24 if wide else 17)
	panel_w=minf(max_w,W-(64 if wide else 20))
	panel_h=minf(max_h,H-(54 if wide else 32))
	hh=options.get("head",78. if kicker else 64.)
	fh=options.get("foot",80.)
	aside=options.get("aside",0.) if wide else 0.
	bw=panel_w-aside-2*pad
	bh=panel_h-hh-fh
	surface=plate(self,Rect2((W-panel_w)*.5,(H-panel_h)*.5,panel_w,panel_h),"panel")
	surface.mouse_filter=MOUSE_FILTER_STOP
	# 머리띠: 옅은 하늘색 면과 접힌 무늬로 본문과 구분한다.
	if aside>0.:
		resize_content=false
		aside_box=layer(surface,Rect2(1,1,aside,panel_h-2))
	else:
		head_band=plate(surface,Rect2(1,1,panel_w-2,hh-2),"tag",{"fill":[Color("e6f5fc"),Color("f2f9fe")] if bright else [Color("30428c"),Color("2a3a7a")],"corner":13.,"round":Vector4(1,1,0,0),"lean":0.})
		Day.mark(head_band,bright)
	var ox=aside+pad
	top_bar=layer(surface,Rect2(ox,0,bw,hh))
	var left=0.
	if options.get("icon",""):
		icon(top_bar,options.icon,19,hh*.5,38)
		left=49.
	if not options.get("bare",false):
		var px=(30 if aside>0. else 25) if wide else 23
		var ty=(27. if kicker else 14.)
		if kicker:
			txt(top_bar,kicker,Rect2(left+1,11,bw-left-52,18),13,SKY,760,LEFT)
		var tw=minf(bw-left-52.,A.measure(title,px,800,"title"))
		if options.get("mark",true):marker(top_bar,left-3,ty+px*1.02,tw+10,px*.37)
		txt(top_bar,title,Rect2(left,ty,bw-left-(48 if closable else 0),px*1.44),px,CREAM,800,LEFT,"title")
	if closable:
		icon_btn=icbtn(top_bar,Rect2(bw-36,hh*.5-22,44,44),"close","close",dismiss,"none",21)
		icon_btn.sound="dismiss"
	body=scroll(surface,Rect2(ox,hh,bw,bh),"sheet")
	scroll_host=body.get_parent()
	if fh>1. and aside>0.:
		foot_line=line(surface,ox,panel_h-fh,bw)
	elif fh>30.: # 단추가 없는 창에는 빈 단추 줄을 그리지 않고 아래 여백만 둔다.
		foot_band=plate(surface,Rect2(1,panel_h-fh,panel_w-2,fh-1),"tag",{"fill":Color("f0f6fc") if bright else Color("1c2656"),"corner":13.,"round":Vector4(0,0,1,1),"lean":0.})
		foot_line=line(surface,1,panel_h-fh,panel_w-2)
	foot=layer(surface,Rect2(ox,panel_h-fh,bw,fh))
	y=14.
	shown=true

func dismiss():
	if not back():close_sheet()

func back():return not closable

func end(gap=10.):
	extent(body,y+gap)
	if resize_content and y+gap<bh:
		var shrink=bh-y-gap
		panel_h-=shrink
		bh-=shrink
		surface.size.y=panel_h
		surface.position.y=(H-panel_h)*.5
		scroll_host.size.y=bh
		foot.position.y=panel_h-fh
		if foot_band:
			foot_band.position.y=panel_h-fh
			foot_line.position.y=panel_h-fh
	if y+gap>bh+1:
		# 아래에 더 있다는 표시. 단추 줄은 움직이지 않는다.
		# 목록 위치를 옮긴 시트(편성·서약)도 있으므로 실제 스크롤 영역의 아래 끝에 맞춘다. 끝까지 내리면 숨긴다.
		more_below=gradient(surface,Rect2(aside+pad,scroll_host.position.y+scroll_host.size.y-14,bw,14),[Color("ffffff00"),Color("ffffffee")] if bright else [Color("1f2b5d00"),Color("1f2b5dee")])
		var bar=scroll_host.get_v_scroll_bar()
		more_below.set_meta("fade",true)
		bar.value_changed.connect(func(at):if is_instance_valid(more_below):more_below.visible=at<bar.max_value-bar.page-3.)

## 2단 창의 높이를 본문 길이에 맞춘다. 왼쪽 그림을 그리기 전에 부른다.
func fit_aside(least=600.,gap=10.):
	var want=clampf(hh+y+gap+fh,least,panel_h)
	bh+=want-panel_h
	panel_h=want
	surface.size.y=want
	surface.position.y=(H-want)*.5
	scroll_host.size.y=bh
	foot.position.y=want-fh
	if foot_line:foot_line.position.y=want-fh
	aside_box.size.y=want-2.

## 2단 창의 왼쪽 그림. 오른쪽 끝은 단추와 같은 각도로 기울고, 그 옆에 가는 색띠를 하나 세운다.
func stage_art(tex,band,params={}):
	var h=aside_box.size.y
	var w=aside-14.
	var slant=h*SLOPE
	var given={"slash":slant,"round":Vector4(1,0,0,1)}
	given.merge(params,true)
	var art_=cutout(aside_box,tex,Rect2(0,0,w,h),0.,13.,Vector2(.5,.5),given)
	plate(aside_box,Rect2(w+5.-slant,0,slant+7.,h),"tag",{"fill":band,"lean":SLOPE*50.,"steep":true,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
	return art_

func section(t,right="",col=SKY):
	var bar_=plate(body,Rect2(0,y+7,5,17),"tag",{"fill":A.AQUA,"corner":1.,"lean":10.})
	bar_.name="mark"
	txt(body,t,Rect2(13,y,bw*.72,31),17,CREAM,800,LEFT)
	if right:txt(body,right,Rect2(bw*.48,y,bw*.52,31),14,col,780,RIGHT)
	y+=38.

func space(n=12.):y+=n

func prose(value,c=MUTE,px=16,align=LEFT,weight=520,after=10):
	var label=para(body,A.compose(value,bw-2,px,weight),1,y,bw-2,px,c,weight,align,4)
	y+=label.size.y+after
	return label

func divider():
	y+=6
	line(body,0,y,bw)
	y+=16

func row_button(key,label,handler,skin="button",ic="",px=17,height=50):
	var b=btn(body,Rect2(0,y,bw,height),key,label,handler,skin,px,ic)
	y+=height+9.
	return b

func primary(label="확인",cb=null,key="confirm",skin="gold",ic="",size_px=19):
	return btn(foot,Rect2(0,9,bw,fh-26),key,label,cb if cb else dismiss,skin,size_px,ic)

func actions(a,b,left_width=.42,px=17):
	var w=(bw-10.)*left_width
	var controls=[]
	for i in 2:
		var data=a if i==0 else b
		var box=Rect2(0. if i==0 else w+10.,9.,w if i==0 else bw-10.-w,fh-26.)
		controls.append(btn(foot,box,data[0],data[1],data[2],data[3] if data.size()>3 else ("button" if i==0 else "gold"),px,data[4] if data.size()>4 else ""))
	return controls

func choice_row(key,title,sub,cb,selected=false,glyph="",arrow=true,h=68.):
	var b=click(body,Rect2(0,y,bw,h),key,cb,"active" if selected else "plate")
	var x=16 if not glyph else 61
	if glyph:icon(b,glyph,33,h*.5,39)
	txt(b,title,Rect2(x,8 if sub else 0,bw-x-43,28 if sub else h),18,GOLD if selected else WHITE,700,LEFT)
	if sub:txt(b,sub,Rect2(x,34,bw-x-36,24),14,MUTE,560,LEFT)
	if arrow:icon(b,"check" if selected else "next",bw-23,h*.5,18,AQUA if selected else MUTE)
	y+=h+9.
	return b

func uncovered():
	refresh()

func request_row(entry):
	var q=P.Q[entry.id]
	var target=P.request_goal(entry.id)
	var c=click(body,Rect2(0,y,bw,96),"request_"+entry.id,show_sheet.bind("request",{"id":entry.id}),"jade" if entry.done else "plate")
	portrait(c,q.hero,39,44,57)
	var status="감사 받기" if entry.done else "새 부탁" if not entry.seen else "%d / %d"%[mini(target,entry.count),target]
	txt(c,q.title,Rect2(80,10,bw-172,27),17,CREAM,735,LEFT)
	tag(c,Rect2(bw-83,10,72,26),status,AQUA if entry.done else GOLD,15,true)
	var desc=para(c,q.hint,80,43,bw-94,15,MUTE,560,LEFT,3)
	c.size.y=maxf(89.,desc.position.y+desc.size.y+13.)
	y+=c.size.y+9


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

func arrive():
	if reduced or not surface:return
	surface.pivot_offset=Vector2(panel_w*.5,panel_h*.55)
	surface.scale=Vector2.ONE*.968
	var tweener=surface.create_tween().set_parallel()
	tweener.tween_property(surface,"scale",Vector2.ONE,.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pulse_in(surface,0.,Vector2(0,22),.22)

func frame(title,kicker="",max_w=560,max_h=820,options={}):
	closable=options.get("closable",true)
	resize_content=options.get("fit",true)
	dim=block(self,outer,Color("010816ce"))
	if not app.low and not reduced and app.stack.size()<2:
		dim.material=ShaderMaterial.new()
		dim.material.shader=Blur
	if closable and options.get("outside",true):
		click(self,screen,"dismiss",dismiss)
	pad=options.get("pad",22 if wide else 17)
	panel_w=minf(max_w,W-(64 if wide else 22))
	panel_h=minf(max_h,H-(54 if wide else 32))
	hh=options.get("head",77. if kicker else 66.)
	fh=options.get("foot",82.)
	bw=panel_w-2*pad
	bh=panel_h-hh-fh
	surface=plate(self,Rect2((W-panel_w)*.5,(H-panel_h)*.5,panel_w,panel_h),"panel",{"corner":-16.})
	surface.mouse_filter=MOUSE_FILTER_STOP
	top_bar=layer(surface,Rect2(pad,0,bw,hh))
	var heading=0
	if options.get("icon",""):
		icon(top_bar,options.icon,25,hh*.52,47)
		heading=57
	if kicker:
		txt(top_bar,kicker,Rect2(heading+2,11,bw-heading-57,21),14,GOLD,640,LEFT)
	txt(top_bar,title,Rect2(heading+1,29 if kicker else 11,bw-heading-(53 if closable else 0),41),26 if wide else 24,CREAM,700,LEFT,"title")
	if closable:
		icon_btn=icbtn(top_bar,Rect2(bw-42,hh*.5-21,44,44),"close","close",dismiss,"float",19)
		icon_btn.sound="dismiss"
	gradient(top_bar,Rect2(-3,hh-2,bw+6,1),[Color(WHEAT,.69),Color(WHEAT,.12)],true)
	glint(top_bar,bw*.63,hh-2,8,Color(GOLD,.8))
	body=scroll(surface,Rect2(pad,hh,bw,bh),"sheet")
	scroll_host=body.get_parent()
	foot=layer(surface,Rect2(pad,panel_h-fh,bw,fh))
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
	if y+gap>bh+1:
		# Edge shadows indicate that the footer remains fixed while swiping.
		gradient(surface,Rect2(pad,hh+bh-12,bw,12),[Color("19325500"),Color("19325526") if sunlit else Color("06182d84")])

func section(t,right="",col=GOLD):
	txt(body,t,Rect2(1,y,bw*.74,31),18,CREAM,750,LEFT)
	if right:txt(body,right,Rect2(bw*.48,y,bw*.52,31),15,col,650,RIGHT)
	y+=39.

func space(n=12.):y+=n

func prose(value,c=MUTE,px=16,align=LEFT,weight=520,after=10):
	var label=para(body,A.compose(value,bw-2,px,weight),1,y,bw-2,px,c,weight,align,4)
	y+=label.size.y+after
	return label

func divider():
	y+=6
	line(body,0,y,bw,Color("83b5db37"))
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
	tag(c,Rect2(bw-83,10,72,26),status,AQUA if entry.done else GOLD,15,entry.done)
	var desc=para(c,q.hint,80,43,bw-94,15,MUTE,560,LEFT,3)
	c.size.y=maxf(89.,desc.position.y+desc.size.y+13.)
	y+=c.size.y+9


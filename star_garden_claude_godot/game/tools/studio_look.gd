extends Control
## Authoring surface. Never instantiates the game, its clock, or its store.
const A=preload("res://ui/art.gd")
const D=A.D
const INK=Color("081421")
const PANEL=Color("101f33")
const RIM=Color("314762")
const LIGHT=Color("ede8dd")
const WASH=Color("9cb4ca")
const AQUA=Color("92f2d7")
const GOLD=Color("f6d599")
const BLUSH=Color("ffa7bb")
const BG=[Color("13223b"),Color("f2ebdc"),Color("3a4356")]
var controls={}

static func box(bg=INK,stroke=Color.TRANSPARENT,width=0,radius=6,padding=4):
	var sb=StyleBoxFlat.new()
	sb.bg_color=bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(width)
	sb.border_color=stroke
	sb.content_margin_left=padding
	sb.content_margin_right=padding
	sb.content_margin_top=2
	sb.content_margin_bottom=2
	return sb

func attach(node,key="",rect=Rect2(),body=15):
	if key:
		controls[key]=node
		node.name=key
	add_child(node)
	node.position=rect.position
	node.size=rect.size
	node.add_theme_font_override("font",A.font(585))
	node.add_theme_font_size_override("font_size",body)
	node.add_theme_color_override("font_color",LIGHT)
	node.add_theme_color_override("font_selected_color",Color.WHITE)
	node.add_theme_color_override("font_focus_color",Color("fff7c9"))
	if node is ItemList:
		node.add_theme_stylebox_override("hovered",box(Color("1a3850")))
		for state in ["hovered_selected","hovered_selected_focus"]:
			node.add_theme_stylebox_override(state,box(Color("24505a"),AQUA,1,6))
		node.add_theme_color_override("font_hovered_selected_color",Color.WHITE)
	return node

func text_at(value,p,px=15,color=LIGHT,weight=600,family="body",align=HORIZONTAL_ALIGNMENT_LEFT,space=-1):
	var font=A.font(weight,family)
	var at=(p+Vector2(0,font.get_ascent(px)-font.get_height(px)*.5)).round()
	draw_string(font,at,str(value),align,space,px,color)

func panel(rect,bg=PANEL,outline=RIM,radius=8):
	draw_style_box(box(bg,outline,1,radius),rect)

func field(key,rect,read=false,body=15):
	var n=attach(LineEdit.new(),key,rect,body)
	n.editable=not read
	n.select_all_on_focus=true
	n.add_theme_stylebox_override("normal",box(INK,RIM,1,6,11))
	n.add_theme_stylebox_override("read_only",box(INK,RIM,1,6,11))
	n.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,AQUA,1,6,11))
	n.add_theme_color_override("font_uneditable_color",WASH)
	n.add_theme_color_override("font_placeholder_color",WASH)
	n.add_theme_color_override("caret_color",AQUA)
	return n

func style(node,active=false):
	node.add_theme_stylebox_override("normal",box(Color("22474e") if active else Color("142840"),AQUA if active else RIM,1))
	node.add_theme_stylebox_override("hover",box(Color("29435b"),WASH,1))
	node.add_theme_stylebox_override("pressed",box(Color("295955"),AQUA,1))
	node.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,GOLD,1))
	node.add_theme_color_override("font_color",AQUA if active else LIGHT)
	node.add_theme_color_override("font_hover_color",Color.WHITE)
	node.add_theme_color_override("font_pressed_color",AQUA)
	node.add_theme_color_override("font_focus_color",Color.WHITE)
	node.add_theme_color_override("font_disabled_color",Color("67849b"))

func button(key,value,rect,cb,selected=false,ico="",body=15):
	var node=attach(Button.new(),key,rect,body)
	node.text=value
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if ico:
		node.icon=A.icon(ico)
		node.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		node.add_theme_constant_override("icon_max_width",16)
		node.add_theme_constant_override("h_separation",4)
	style(node,selected)
	node.pressed.connect(cb)
	return node

func spot(tex,where,anchor=Vector2(.5,.5),color=Color.WHITE):
	var rect=A.fit(where,tex,anchor)
	draw_texture_rect(tex,rect,false,color)
	return rect

func sheet(bg,area):
	var fill=BG[bg]
	panel(area,fill)
	if bg==2:
		for j in ceili(area.size.y/18.):
			for i in range(j%2,ceili(area.size.x/18.),2):
				var xy=area.position+Vector2(i,j)*18
				if area.end.x-xy.x<2. or area.end.y-xy.y<2.:continue
				draw_rect(Rect2(xy+Vector2.ONE,Vector2(minf(18.,area.end.x-xy.x-2.),minf(18.,area.end.y-xy.y-2.))),Color("495971"))

func dispose():
	for c in get_children():
		remove_child(c)
		c.queue_free()
	controls.clear()


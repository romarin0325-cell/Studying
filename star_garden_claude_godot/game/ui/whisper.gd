extends Control
## 대사 창. 흰 창에 남색 이름표를 단다. 왼쪽 단추 줄과 동료의 실제 크기를 보고
## 놓을 자리와 꼬리 방향을 정한다.
const Day=preload("res://ui/porcelain.gd")
var direction:=Vector2.RIGHT
var tip=0.
var tint:Color
var sideward=false
var pane:Rect2
var message
var on_leave=Callable()

func prepare(host,line):
	var w=host.W
	var h=host.H
	var pad=host.edge
	tint=Color(host.hero.color)
	sideward=host.wide
	var center=w*.5
	var head=Rect2()
	if host.partner:
		head=Rect2(host.partner.position+host.partner.sprite_origin,host.partner.sprite.size)
	var span=minf(334.,w-pad*2.)
	var px=16
	var limit=host.head_h+(125 if is_instance_valid(host.visited) else 65)
	var cue_x=pad+72.
	if sideward:
		var edge_=maxf(336.+pad,center-maxf(227.,head.size.x*.5+30.))
		span=minf(416.,edge_-pad)
		center=edge_-span*.5
		px=19
	else:
		span=minf(410.,w-cue_x-pad-3.)
	var top=true
	if host.partner:host.partner.clearance=INF
	Day.mark(self,true)
	message=host.para(self,"",22,17,span-44,px,Color.WHITE,600,HORIZONTAL_ALIGNMENT_CENTER,4)
	resize_text(host,line,span,px)
	if sideward:
		direction=Vector2.RIGHT
		tip=.54
		var y=lerpf(191.,host.bottom-365.-size.y,.52)
		position=Vector2(center-size.x*.5,y).round()
	elif head.has_area() and head.position.y-limit-size.y>28.:
		# Leave the whole left rail free for daily missions and library.
		direction=Vector2.DOWN
		var space=29. if host.reduced else 25.+head.size.y*(.154 if host.partner.floaty else .107)
		position=Vector2(clampf(center-size.x*.5,cue_x,w-size.x-pad),maxf(limit,head.position.y-size.y-space)).round()
		host.partner.clearance=head.position.y-position.y-size.y-21.
		tip=clampf((center-position.x)/size.x,.2,.8)
	else:
		top=false
		direction=Vector2.UP
		tip=.5
		resize_text(host,line,minf(w-pad*2,486.),px)
		position=Vector2(center-size.x*.5,host.base_y-size.y-9).round()
	pane=Rect2(position,size)
	var name_w=host.A.measure(host.hero.name,14,800)+30.
	var label=host.plate(self,Rect2(12,-12,name_w,25),"royal",{"lean":9.,"corner":4.,"depth":1.,"soft":3.})
	host.txt(label,host.hero.name,Rect2(4,0,name_w-8,25),14,Color.WHITE,800)
	host.avoid_caption(pane)
	on_leave=func():
		if is_instance_valid(host) and host.caption==self and host.is_inside_tree() and not host.is_queued_for_deletion():
			if is_instance_valid(host.partner):host.partner.clearance=INF
			host.avoid_caption(Rect2())
	tree_exiting.connect(uncover)
	pivot_offset=size*Vector2(1.,tip) if sideward else size*Vector2(tip,1. if top else 0.)
	var tw=create_tween()
	if not host.reduced:
		scale=Vector2(.88,.79)
		modulate.a=.0
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self,"modulate:a",1.,.10)
		tw.parallel().tween_property(self,"scale",Vector2(1.015,1.024),.16)
		tw.tween_property(self,"scale",Vector2.ONE,.107)
	tw.tween_interval(clampf(2.85+str(line).length()*.083,4.45,10.0))
	tw.tween_property(self,"modulate:a",0.,.23)
	tw.tween_callback(queue_free)
	queue_redraw()
	return self

func resize_text(host,line,span,px):
	var width=clampf(ceilf(host.A.measure(line,px,630))+51.,144.,span)
	message.size.x=width-44.
	message.text=host.A.compose(line,width-44.,px,630)
	message.size.y=ceilf(message.get_line_count()*(message.get_line_height()+3)-3+2)
	size=Vector2(width,message.size.y+31)
	message.position=Vector2(22,18)

func uncover():
	if on_leave.is_valid():on_leave.call()
	on_leave=Callable()

func _draw():
	var plate=StyleBoxFlat.new()
	plate.set_corner_radius_all(12)
	plate.set_border_width_all(1)
	plate.bg_color=Color.WHITE
	plate.border_color=Color("c3d3e8")
	plate.shadow_color=Color("1b2a5638")
	plate.shadow_offset=Vector2(0.,3.)
	plate.shadow_size=7
	plate.anti_aliasing_size=.7
	draw_style_box(plate,Rect2(Vector2.ZERO,size))
	var perp=Vector2(direction.y,-direction.x)
	var c=pivot_offset
	var a=c-1.5*direction-9.*perp
	var b=c+3.*perp+direction*12.
	var d=c-1.5*direction+9.*perp
	draw_colored_polygon(PackedVector2Array([a,b,d]),Color.WHITE)

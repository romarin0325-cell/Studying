extends Control
## Reply parchment. The direction is set from the space left by the two rows
## of lobby shortcuts and the partner's actual bounding box.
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
	message=host.para(self,"",22,13,span-44,px,Color("372940"),630,HORIZONTAL_ALIGNMENT_CENTER,3)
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
	size=Vector2(width,message.size.y+25)
	message.position=Vector2(22,13)

func uncover():
	if on_leave.is_valid():on_leave.call()
	on_leave=Callable()

func _draw():
	var paper=Color("fff9e9").lerp(tint.lightened(.7),.20)
	var edge=Color("a86c34").lerp(tint.darkened(.53),.19)
	var plate=StyleBoxFlat.new()
	plate.set_corner_radius_all(17)
	plate.set_border_width_all(2)
	plate.bg_color=paper
	plate.border_color=edge.darkened(.14)
	plate.shadow_color=Color("1c153969")
	plate.shadow_offset=Vector2(0.,3.)
	plate.shadow_size=6
	draw_style_box(plate,Rect2(Vector2.ZERO,size))
	var gold=StyleBoxFlat.new()
	gold.set_corner_radius_all(13)
	gold.draw_center=false
	gold.set_border_width_all(1)
	gold.border_color=Color("e8c084")
	draw_style_box(gold,Rect2(Vector2.ZERO,size).grow(-4.))
	var perp=Vector2(direction.y,-direction.x)
	var c=pivot_offset
	var a=c-5.5*direction-11.*perp
	var b=c+4.*perp+direction*13.
	var d=c-5.5*direction+11.*perp
	draw_colored_polygon(PackedVector2Array([a,b,d]),paper)
	draw_polyline(PackedVector2Array([a.lerp(b,.218),b,d.lerp(b,.218)]),edge.darkened(.14),1.65,true)
	for x in [11.,size.x-11.]:
		var t=Vector2(x,size.y*.5)
		var shape=PackedVector2Array([t+Vector2(-2.55,0),t+Vector2(0,-5),t+Vector2(2.55,0),t+Vector2(0,5)])
		draw_colored_polygon(shape,edge)
		draw_circle(t,1.24,tint,true,-1,true)

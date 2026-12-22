extends Node2D
## Readability layer above bullets. Primary point is the exact collision radius.
func _draw():
	var view=get_parent()
	var g=view.g
	if not g:return
	var p=g.player
	var at=Vector2(p.x,p.y)
	var r=p.radius
	var color=Color("9affed") if p.invincible>0 else Color("ff4272")
	if view.hurt_flash>0:
		var alpha=view.hurt_flash*.5
		for side in [-1,1]:
			var edge=0 if side<0 else 450
			draw_line(Vector2(edge,0),Vector2(edge,g.height),Color(1,.13,.29,alpha),17,true)
	draw_circle(at,r+2.6,Color("060a1b"),true,-1,true)
	draw_circle(at,r+1.2,Color.WHITE,true,-1,true)
	draw_circle(at,r,color,true,-1,true)
	draw_circle(at,r*.44,Color.WHITE,true,-1,true)
	var danger=view.get_node("Bullets").near_core
	if danger>.012:
		for k in 8:
			var begin=k*TAU/8.+view.clock*3.5
			draw_arc(at,r+9,begin,begin+.42,7,Color(.025,.042,.14,.86*danger),3.45,true)
			draw_arc(at,r+9,begin,begin+.42,7,Color(1.,1.,.95,.92*danger),1.34,true)
	if view.app.precise():
		draw_arc(at,22,0,TAU,44,Color(1,1,1,.5),1.,true)
		for k in 4:
			var u=Vector2.from_angle(k*PI*.5)
			draw_line(at+u*(r+3),at+u*14,Color.WHITE,1.2,true)

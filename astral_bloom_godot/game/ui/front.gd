extends "res://ui/panels.gd"
var sightline=ShaderMaterial.new()
var priming=3
func update_sightline():
	# Prewarm canvas shader variants on the first menu. Transparent cut-outs
	# stay outside the frame until needed, even when a PC banner just opened.
	if priming>0 and not app.running:
		priming-=1
		if not sightline.shader:sightline.shader=preload("res://ui/sightline.gdshader")
		material=sightline
		set_instance_shader_parameter("pilot_px",Vector2(-2048,-2048))
		return
	if not app.running or page!="flight" or wide and not banner:
		material=null
		return
	if not sightline.shader:sightline.shader=preload("res://ui/sightline.gdshader")
	if material!=sightline:material=sightline
	var g=app.game
	var point=Vector2(g.player.x,g.player.y)-app.lens.position+Vector2(225,g.height*.5)
	set_instance_shader_parameter("pilot_px",safe.position+zoom*(field.position+point*field.size.x/450.))
	set_instance_shader_parameter("feather_px",68.*zoom*field.size.x/450.)
func _draw():
	if not app or app.transition:return
	update_sightline()
	canvas()
	p=ar.p
	areas.clear()
	if app.running and page=='flight':hud()
	if page=="home":
		stars()
		home()
	elif page!="flight":
		pages()
	if now-ring_at<.35:
		var t=(now-ring_at)/.35
		disk(ring_pos,6+24*t,Color.TRANSPARENT,alpha(MINT,.84*(1-t)),1.5)
	if msg_until>now:
		var t=msg
		var w=min(W-26,face(600).get_string_size(t,L,-1,15).x+45)
		border(Rect2((W-w)*.5,54,w,42),INK,GOLD)
		txt(t,(W-w)*.5+8,75,15,MILK,600,w-16,C)
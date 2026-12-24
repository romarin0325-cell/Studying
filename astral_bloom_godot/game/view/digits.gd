extends Node2D
## Ink on top of the flares, below enemy projectiles and the player's core.
func _draw():
	var view=get_parent()
	var g=view.g
	if not g:return
	var font=view.font
	var numbers=[]
	for q in g.fx.popups:
		var at=view.xy(q)
		if at.distance_to(view.xy(g.player))<45:continue
		var px=20 if q.big else 14
		if q.big and view.feel.on.hit:px=int(21*(1.+maxf(0.,.35-(q.max-q.life))*1.6))
		# Let nearby small hits coalesce, keeping digits off the portrait and HUD.
		if not view.app.ui.wide and q.x<144 and q.y<(252 if g.boss else 196):continue
		if q.y<79 and g.boss:continue
		var px_pos=clampf(q.x,33,417)
		if g.boss and view.xy(g.boss).distance_to(at)<63:px_pos=clampf(px_pos+(62 if q.x<340 else -62),34,416)
		var left=Vector2(px_pos-58,q.y)
		var obscured=false
		for past in numbers:
			if absf(left.x-past.x)<43 and absf(left.y-past.y)<px+3:obscured=true;break
		if obscured:continue
		numbers.append(left)
		draw_string_outline(font,left,str(q.text),HORIZONTAL_ALIGNMENT_CENTER,116,px,4,view.fade(view.DARK,q.life*4.))
		draw_string(font,left,str(q.text),HORIZONTAL_ALIGNMENT_CENTER,116,px,view.fade(Color(q.color),q.life*4.))


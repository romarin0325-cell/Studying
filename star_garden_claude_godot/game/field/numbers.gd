extends "res://field/brush.gd"
## Keep clear space around real glyphs. All labels glide at the same speed.
## Reserve a gap when the text appears or when its digit count changes.
const SPEED=48.
var blocks=[]
var protected_zones=[]

func advance(t):
	clock=t
	field.lens.force_update_scroll()
	transform=Transform2D(0.,field.texture_node.size/BOARD,0.,Vector2.ZERO)*field.get_canvas_transform()
	blocks.clear()
	protected_zones.clear()
	var tele=field.s.telegraph
	if tele and tele.pattern!="shuffle":
		for i in tele.cells:
			var zone=A.center(D.cell(i),Vector2(96,96))
			protected_zones.append(zone)
			blocks.append(Rect2(zone.position,zone.size+Vector2(0,25)))
	for f in fx.floats:
		var age=t-f.birth
		var k=clampf(age/f.life,0.,1.)
		var dy=0. if reduced else SPEED*age
		var pulse=(.17 if f.emph else .07)*bell(k,0.,.35)
		var update=.085*bell(t-f.bump,0.,.13)
		f.zoom=1. if reduced else .72+.28*swell(k,0.,.19)+pulse+update
		var displaced=false
		if f.hit!=-1 and f.box.has_area():
			for danger in protected_zones:
				if f.box.intersects(danger):
					displaced=true
					break
		if f.dirty or displaced:
			var half=Vector2(f.width*(.587 if f.emph else .56)+4.,f.px*.52+2.)
			if f.emph:half.x+=5.
			if f.box.size==Vector2.ZERO:
				var prefer=f.pos
				f.anchor=room(prefer,half,f,t)
				f.box=A.center(f.anchor,half*2.)
			else:
				var current=f.anchor-Vector2(0,dy)
				if displaced or half.x>f.box.size.x*.5:
					var diff=room(current,half,f,t)-current
					if displaced or diff.length()<76.:f.anchor+=diff
				f.box.size=half*2.
			f.dirty=false
		f.point=f.anchor-Vector2(0,dy)
		f.box.position=f.point-f.box.size*.5
		if k<.81:blocks.append(f.box)
	queue_redraw()

func room(point,half,f,t):
	var margin=half.x+5.
	var a=margin
	var b=720.-margin
	if a>=b:return Vector2(360,point.y)
	var min_y=half.y+5.
	if not reduced:min_y+=SPEED*maxf(0.,f.life*.84-t+f.birth)
	var aim=point.clamp(Vector2(a,min_y),Vector2(b,752.-half.y))
	var best=aim
	var price=INF
	var regions=[]
	if field.actors.royal:
		# Sweep the face along the lane for the visible life of the number.
		# The label itself floats upward. Work in that moving reference frame.
		var seconds=maxf(.03,f.life*.82-t+f.birth)
		for actor in field.actors.enemies.values():
			if not actor.boss:continue
			var w=actor.width
			var face=Rect2(actor.foot-Vector2(.26*w,.81*w),Vector2(.52,.79)*w).grow(8.)
			var e=actor.mob
			var step=seconds*e.speed*field.app.speed*(1.4 if e.rage>0. else 1.)
			var drift=Vector2.DOWN*seconds*SPEED if not reduced else Vector2.ZERO
			var next=Rect2(face.position+D.road(e.progress+step)-actor.point+drift,face.size)
			regions.append(face.merge(next))
	# 적 머리 위의 중첩 수도 숫자로 가리지 않는다.
	for item in field.actors.enemies.values():
		var e=item.mob
		if absf(item.point.x-aim.x)>=150.:continue
		var n=int(e.divine>0)+int(e.poison>0)+int(e.exposed>0)
		var over=item.point-Vector2(0,item.width*.84)
		if n:regions.append(A.center(over-Vector2(0,16.),Vector2(n*23.+2.,19.)))
		# 체력 막대도 비켜 간다. 떼로 몰려 있을 때 막대, 중첩, 숫자가 한곳에 엉키지 않게 한다.
		if not e.boss and item.hp<e.maxHp:regions.append(A.center(over,Vector2(40.,7.)))
	if not field.actors.royal and field.s.queue.any(func(ticket):return ticket.kind=="boss"):
		# A small foe can be struck in the gateway just before a boss spawns.
		regions.append(Rect2(29,15,122,110))
	# A star label rises into the next row. Put it in a gap beside an
	# occupied square, allowing for its drift over the next few frames.
	if f.has("rank_cell"):
		var speed=.0 if reduced else SPEED*maxf(.0,f.life*.79-t+f.birth)
		for j in 25:
			if not field.s.board[j] or j==f.rank_cell:continue
			var face=D.cell(j)-Vector2(0,16)
			if absf(face.y-aim.y)>99.+speed:continue
			regions.append(Rect2(face-Vector2(24,19),Vector2(48,38+speed)))
	regions.append_array(blocks)
	# A running total can grow after younger counters have found their place.
	# Respect their current positions while expanding the old label.
	if f.box.has_area():
		for g in fx.floats:
			if g.seed<=f.seed or not g.box.has_area() or t-g.birth>.80*g.life:continue
			regions.append(g.box)
	var interval=half.y+15.
	for row in [0,-1,1,-2,2,-3,3,-4,4]:
		var y=aim.y+row*interval
		if y<min_y-.01 or y>769.-half.y:continue
		var penalty=absf(y-aim.y)*1.37
		if row>0 and f.hit!=-1:penalty*=1.28
		if penalty>=price:continue
		var x1=aim.x
		var x2=aim.x
		# Scan a row in both directions. An interval is always escaped
		# monotonically. Gaps stay vacant when earlier labels expire.
		for pass_ in regions.size()+1:
			var moved=false
			for zone in regions:
				if zone.position.y-half.y>=y or zone.end.y+half.y<=y:continue
				var lo=zone.position.x-half.x
				var hi=zone.end.x+half.x
				if x1>lo and x1<hi:
					x1=lo-.2
					moved=true
				if x2>lo and x2<hi:
					x2=hi+.2
					moved=true
			if not moved or (x1<a and x2>b):break
		for x in [x1,x2]:
			if x<a or x>b:continue
			var v=absf(x-aim.x)+penalty
			if v<price:
				price=v
				best=Vector2(x,y)
		if price<.1:break
	return best

func _draw():
	if not field:return
	if not reduced:
		for f in fx.floats:
			if f.hit==-1 or not f.emph:continue
			var age=clock-f.birth
			var pos=f.pos+Vector2(0,33.)
			if age>.19 or pos.distance_squared_to(f.point)<6500.:continue
			var a=1.-age/.19
			var delta=f.point-pos
			var line=PackedVector2Array([pos,pos+delta*.64,pos+delta*.85])
			draw_polyline_colors(line,PackedColorArray([Color(f.color,.0),Color(f.color,.68*a),Color(f.color,.13*a)]),2.,true)
	for f in fx.floats:
		var k=clampf((clock-f.birth)/f.life,0.,1.)
		var n=f.px
		var dir=1 if f.seed%2 else -1
		var spot=f.point
		var a=ramp(k,0.,.042)*(1.-ramp(k,.64,1.))
		var color=f.color.lerp(Color.WHITE,.65*bell(k,0.,.28))
		var size=f.zoom
		var width=f.width
		draw_set_transform(spot,-dir*.076*bell(k) if f.emph else 0.,Vector2.ONE*size)
		var font=A.font(860)
		var pen=Vector2(-width*.5,font.get_ascent(n)-font.get_height(n)*.5).round()
		if f.emph and not reduced:
			draw_texture_rect(A._dot,A.center(Vector2.ZERO,Vector2(width+34,65)),false,Color("a7591a42")*Color(1,1,1,a))
		draw_string_outline(font,pen+Vector2(0,2),f.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,8 if n>=28 else 7,Color(.022,.014,.08,a*.9))
		draw_string_outline(font,pen,f.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,7 if n>=28 else 6,Color(.028,.048,.117,a))
		draw_string(font,pen,f.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,Color(color,a))
		if f.repeats>1:
			var small=f.small
			var start=Vector2(-width*.5+f.digit_width+6,font.get_ascent(small)-font.get_height(small)*.5+1).round()
			if f.repeats>=3:
				var x=start.x+(width-f.digit_width-6.)*.5
				draw_texture_rect(A._dot,A.center(Vector2(x,1),Vector2(width-f.digit_width+43,44)),false,Color(.016,.026,.084,a*.69))
			draw_string_outline(font,start+Vector2(0,2),f.suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,small,7,Color(.04,.017,.094,a*.9))
			draw_string_outline(font,start,f.suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,small,6,Color(.02,.047,.118,a))
			draw_string(font,start,f.suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,small,Color(A.MILK if f.emph else A.SKY,a))
		draw_set_transform(Vector2.ZERO)

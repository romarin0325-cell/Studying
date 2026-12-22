extends Node2D
## Ground-level information. Warning cell boundaries are repeated above the
## actors so the player always sees which unit will be hit.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Tactics=preload("res://ui/counterplay.gd")
const LIVE=Color("89ffdc")
const THREAT={"seal":Color("f0aaff"),"stun1":Color("ff96d3"),"storm":Color("93deff"),"judgement":Color("ffdf76"),"thunder":Color("fff495"),"shuffle":Color("ff956c")}
var field
var pulse=0.
var available=[]
var plan={}
var held
var signature=""
var bomb
var clock_tex
var view_time=0.
var wards=preload("res://field/ward.gd").new()

func bind(world):
	field=world
	wards.show_behind_parent=true
	add_child(wards)
	if "toffee_apple" in field.s.deck:bomb=A.frame("effects-applebomb",0)
	if "cinderella" in field.s.deck:clock_tex=A.icon("time")

func advance(t):
	view_time=t if not field.app.reduced else 1.
	pulse=.5+.5*sin(view_time*5)
	wards.advance(field.s.zones,view_time,field.app.low or field.initial_level==2,field.app.reduced)
	if field.drag_uid>=0:
		held=field.b.find_unit(field.drag_uid)
		plan=Tactics.placement(field.b,held,field.hover)
	elif plan:
		plan={}
		held=null
	var key=str(field.s.goldCharge.get("source",0) if field.s.goldCharge else 0)+"-"
	for u in field.s.board:key+=("%s."%str(u.uid) if u else "_")
	if signature!=key:
		signature=key
		available.clear()
		for i in 25:
			var u=field.s.board[i]
			if u and field.s.board.any(func(v):return field.b.can_merge(u,v)):available.append(i)
	queue_redraw()

func _draw():
	if not field:return
	var s=field.s
	for i in s.oathMods.get("closed",[]):
		cell_fill(i,Color("18203ed9"),Color("8772abcc"),1.6)
		A.ico(self,"lock",D.cell(i),30,Color("d8b8ef99"))
	if wards.anchors:wards.accents(self,field.effects.atlas,view_time,field.app.reduced)
	for charge in s.bombs:
		var pos=D.road(charge.progress)-Vector2(0,12)
		D.glow(self,pos,78.,Color("ff957f85"))
		draw_arc(pos,26.+pulse*5.,0,TAU,26,Color("ffc48fd0"),1.8,true)
		if bomb:D.draw_frame(self,bomb,pos,52.,1.,.06*sin(view_time*4.))
	for id in field.actors.enemies:
		var e=field.actors.enemies[id]
		if e.boss:
			var aura=B.C.BOSSES[e.mob.boss].get("aura",0)
			if aura:
				draw_circle(e.point,aura,Color(e.color,.052))
				draw_arc(e.point,aura,0,TAU,52,Color(e.color,.53),1.7,true)
	for i in available:
		var p=D.cell(i)
		for dir in [-1.,1.]:
			draw_polyline(PackedVector2Array([p+Vector2(18.,41.)*dir,p+Vector2(33.,41.)*dir,p+Vector2(41.,33.)*dir,p+Vector2(41.,18.)*dir]),Color(A.GOLD,.62+.24*pulse),3.,true)
	for uid in field.actors.poses:
		var item=field.actors.poses[uid]
		var u=item.hero
		if item.id=="cinderella" and not u.get("cursed") and field.b.best_unit(item.id)==u:
			var center=item.cell-Vector2(0,11)
			draw_circle(center,44.,Color("6756888a"))
			draw_arc(center,44.,0.,TAU,44,A.GOLD,1.6,true)
			for i in 12:
				var v=Vector2.from_angle((i-3)*TAU/12.)
				draw_line(center+v*38,center+v*43,A.GOLD,2.,true)
			var hand=Vector2.from_angle((u.get("clock",0)-3)*TAU/12.)
			draw_line(center,center+hand*48,A.GOLD,2.4,true)
			D.star(self,center+hand*48,7,A.GOLD)
		elif item.id=="joker":
			var tint={"red":Color("ff7377"),"blue":A.SKY,"green":LIVE,"white":A.ICE,"black":A.LILAC,"chaos":A.GOLD}.get(s.jokerColor,A.ICE)
			D.glow(self,item.cell,122.,Color(tint,.42))
			draw_arc(item.cell,39,0,TAU,36,Color(tint,.8),3.,true)
	var selected=field.press if field.press>=0 else field.selected
	if selected>=0 and selected<25 and s.board[selected]:
		var u=s.board[selected]
		var pos=field.hover if plan.has("unit") else selected
		var phantom=plan.get("unit",u)
		var layout=plan.get("layout",s.board)
		var center=D.cell(pos)
		draw_range(center,phantom,pos)
		if B.unit_hero(phantom).trait.type in ["hasteAura","powerAura","harmonyAura","critAura","accelerate"] or phantom.hero=="cure_master":
			for j in B.ADJ[pos]:
				if layout[j]:draw_line(center,D.cell(j),Color(D.color(phantom.hero),.75),5,true)
		cell_fill(selected,Color("ffdf8230"),A.GOLD,3.8)
		for j in 25:
			if field.b.can_merge(u,s.board[j]):
				cell_fill(j,Color(LIVE,.27+pulse*.12),LIVE,4.)
				D.glow(self,D.cell(j),106.,Color(LIVE,.5))
		if field.hover>=0:
			var okay=plan.has("unit") or field.hover==selected
			cell_fill(field.hover,Color(A.GOLD,.4) if okay else Color(A.ROSE,.53),A.GOLD if okay else A.ROSE,4.2)
	var warn=s.telegraph
	if warn and warn.pattern in THREAT:
		var col=THREAT[warn.pattern]
		var ratio=clampf((warn.ends-s.time)/warn.total,0.,1.)
		var rhythm=0.5+0.5*sin(view_time*(15. if warn.ends-s.time<1. else 8.5))
		for i in warn.cells:
			var pos=D.cell(i)
			if warn.pattern=="shuffle":
				cell_fill(i,Color(col,.08+.1*rhythm),Color(col,.72),2.5)
				continue
			var state=Tactics.status(field.b,i,warn.pattern,s.board)
			if state==Tactics.EMPTY:
				cell_fill(i,Color(col,.13+.055*rhythm),Color(col,.37),1.8)
				# Negative space is still inside the blast. Short chevrons point
				# along a line attack, without competing with occupied cells.
				var axis=Vector2.RIGHT if warn.pattern=="seal" else Vector2.DOWN
				if warn.pattern in ["seal","thunder"]:
					draw_polyline(PackedVector2Array([pos+axis.rotated(2.2)*12.,pos+axis*5.,pos+axis.rotated(-2.2)*12.]),Color(col,.57),3.,true)
				else:draw_arc(pos,32.,-PI*.5,TAU*ratio-PI*.5,28,Color(col,.86),2.8,true)
			else:
				var tint=col if state==Tactics.TARGET else LIVE
				cell_fill(i,Color(tint,.23+.12*rhythm),Color(tint,.87),3.1)
				D.glow(self,pos,100.,Color(tint,.27))
			if warn.pattern=="judgement":
				draw_line(Vector2(pos.x,0),pos,Color(col,.23+(1.-ratio)*.29),31.+17.*(1.-ratio))

func draw_range(center,u,origin=-1):
	var h=B.unit_hero(u)
	var radius=h.range
	var tint=A.MINT
	if h.shape=="pulse":radius=h.radius
	draw_circle(center,radius,Color(tint,.077))
	draw_arc(center,radius,0,TAU,96,Color(tint,.80),2.6,true)
	if h.shape in ["beam","cross"]:
		var v=Vector2.from_angle(u.aim)
		if h.shape=="cross":v=Vector2.RIGHT
		for k in (4 if h.shape=="cross" else 1):
			var to=center+v*radius
			draw_line(center,to,Color(tint,.11),h.radius*2)
			for direction in [-1.,1.]:
				var q=v.orthogonal()*direction*h.radius
				draw_line(center+q,to+q,Color(tint,.52),1.7,true)
			v=v.orthogonal()
	elif h.shape in ["splash","zone","bounce","chain"]:
		var enemy=field.b.choose_target(u,false,origin)
		if enemy and enemy.has("progress"):
			var mark=D.road(enemy.progress)
			draw_line(center,mark,Color(tint,.45),1.8,true)
			draw_arc(mark,h.radius,0,TAU,48,Color(tint,.89),2.,true)

func cell_fill(i,fill,stroke,n):
	var polygon=D.masks[i]
	draw_colored_polygon(polygon,fill)
	draw_polyline(D.outline(polygon),stroke,n,true)



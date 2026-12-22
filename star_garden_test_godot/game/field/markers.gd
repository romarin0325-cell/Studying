extends Node2D
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Tactics=preload("res://ui/counterplay.gd")
const SIGNS=preload("res://field/tells.gd").THREAT
var field
var t=0.
var gems={}
var ranks={}
var intervals={}
var personal={}
var next_update=-1.
var frames=[]
var flags=[]

func bind(f):
	field=f
	for k in ["star","lock","gem","check","love","spark","up","shield"]:
		if k!="shield":gems[k]=A.icon(k)
	for i in [0,1,2]:
		frames.append(A.frame("fx-emblems",i))
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func advance(clock):
	t=clock if not field.app.reduced else 1.
	if next_update<=clock:
		next_update=clock+.18
		personal.clear()
		for i in B.CELLS:
			var u=field.s.board[i]
			if not u:continue
			var tr=field.b.personal_trait(u,i,false)
			if tr.active:personal[u.uid]=tr.key
	queue_redraw()

func _draw():
	if not field:return
	var s=field.s
	var wave=.5+.5*sin(t*5.)
	for uid in field.actors.poses:
		var item=field.actors.poses[uid]
		var u=item.hero
		var p=item.cell
		var foot=item.foot
		var rank=u.rank
		var point=p+Vector2(0,34)
		if field.actors.moving.has(uid):point=foot+Vector2(0,8)
		var width=rank*12+12
		var rail=D.octagon(point,Vector2(width*.5,8.),4.)
		draw_colored_polygon(rail,Color("ffd374") if rank==6 else Color("051229e0"))
		draw_polyline(D.outline(rail),Color(A.GOLD,.66) if rank>=3 else Color(item.color,.73),1.,true)
		var c=A.GOLD if rank>1 else Color("ffefba")
		if rank>=4:c=Color("fff6ad")
		if rank==6:
			c=Color("442111")
			draw_polyline(D.outline(rail),Color("fff3ca"),1.6,true)
			D.star(self,point+Vector2(width*.43,-7.),8.+wave*2.,A.MILK,.29,4,t*.64)
		for j in rank:
			var pos=point+Vector2((j-(rank-1)*.5)*12.,-.2)
			A.ico(self,"star",pos,13.,c)
		if item.index in field.tells.available:
			# Keep eligibility in the lower right. The top corners belong
			# to raised weapons, hair, ears and advance warnings.
			var anchor=p+Vector2(32,13)
			draw_circle(anchor,10.,Color("0c1a32e1"),true,-1,true)
			draw_arc(anchor,10.,0,TAU,16,A.GOLD,1.3,true)
			A.ico(self,"plus",anchor,15.,A.GOLD)
		if item.focus and field.drag_uid<0:
			A.ico(self,"spark",p-Vector2(0,77+5.*wave),22.,A.GOLD)
		if field.b.invincible(item.index):
			var pos=foot-Vector2(0,38)
			draw_arc(pos,42,0,TAU,38,Color("b9fff7cc"),1.8,true)
			draw_arc(pos,39,t*.8,t*.8+1.,13,Color("ffe2a4ce"),2.3,true)
		if item.stun:
			var pos=p-Vector2(0,33)
			if u.get("cursed",false):
				for j in [-1,1]:
					draw_line(pos+Vector2(-31,9+j*22),pos+Vector2(31,9-j*22),Color("673389e5"),7.,true)
					draw_line(pos+Vector2(-31,9+j*22),pos+Vector2(31,9-j*22),Color("f4b4ff"),1.9,true)
			else:
				for i in 3:
					var theta=t*5.2+i*TAU/3.
					D.star(self,pos+Vector2(cos(theta)*23,sin(theta)*10),7.,A.GOLD,.42,5,t)
			var ratio=clampf(u.disabled/3.2,0.,1.)
			draw_arc(pos,24.,-PI*.5,-PI*.5+ratio*TAU,32,Color("eed8ff"),2.6,true)
		if item.charge and field.b.charging(u):
			var charge=s.goldCharge
			var ratio=clampf((charge.ends-s.time)/B.F.GOLD_DRAGON.charge,0.,1.)
			draw_arc(p,45.,-PI*.5,-PI*.5+(1.-ratio)*TAU,40,A.GOLD,3.7,true)
			A.draw_label(self,"%.1f"%(ratio*B.F.GOLD_DRAGON.charge),p-Vector2(0,60),20,A.GOLD,800,"body",1,4)
		if uid in personal and not item.stun:
			var k=p+Vector2(-32,19)
			draw_circle(k,9.5,Color("0b1634ea"),true,-1,true)
			A.ico(self,"up",k,14.,item.color.lightened(.18))
		if u.windup>0 and not item.stun and (field.app.low or field.app.reduced):
			D.star(self,item.hand,8.,item.color.lightened(.41),.26,4,.16)
	for uid in field.actors.enemies:
		var item=field.actors.enemies[uid]
		var e=item.mob
		var w=94. if e.boss else 42.
		var hh=7. if e.boss else 5.
		var center=item.point-Vector2(0,item.width*.84)
		center.y=maxf(14.,center.y)
		# Badly wounded underlings can be in the boss's footprint. Keep
		# their health markers from painting a stripe across its face.
		if not e.boss and field.actors.royal:
			var inside=false
			for bounds in field.actors.royal:
				if bounds.grow(11.).has_point(center):inside=true
			if inside:continue
		var ratio=clampf(float(item.hp)/e.maxHp,0.,1.)
		if e.boss or ratio<.999 or e.shield>0:
			var bar=A.center(center,Vector2(w,hh))
			draw_rect(bar.grow(2.),Color("08142bd7"))
			draw_rect(Rect2(bar.position,Vector2(w*ratio,hh)),Color("ffa168") if e.boss else (Color("77efad") if ratio>.34 else Color("ff667c")))
			if e.shield>0:draw_rect(Rect2(bar.position-Vector2(0,4),Vector2(w*clampf(float(e.shield)/e.maxHp,0.,1.),3)),Color("c6e9ff"))
		draw_status(item,center)
	for f in s.finishers:
		if f.target in field.actors.enemies:
			var pos=field.actors.enemies[f.target].mid
			var col=D.color(f.hero)
			draw_arc(pos,30.,-PI*.5,-PI*.5+TAU*clampf(float(f.life)/f.total,0.,1.),32,Color(col,.93),2.8,true)
			if f.kind!="echo":A.ico(self,"target",pos,44.,Color(col,.86))
	if s.telegraph:warning(s.telegraph)
	if field.keyboard>=0:
		draw_polyline(D.outline(D.masks[field.keyboard]),A.ICE,3.,true)


func draw_status(item,center):
	var e=item.mob
	var pos=item.mid
	var width=item.width
	var k=e.uid*.49
	if e.freeze>0:
		draw_colored_polygon(D.octagon(pos,Vector2(.36,.37)*width,width*.2),Color("54c5ff66"))
		for i in 3:
			var radius=Vector2.from_angle(PI*i/3.+.25)*width*.3
			draw_line(pos-radius,pos+radius,Color("d3faffbb"),2.,true)
	elif e.stun>0:
		for j in 3:
			var a=t*6+k+j*TAU/3.
			D.star(self,center+Vector2(16*cos(a),7*sin(a)+11),5.,A.GOLD)
	elif e.slow>0:
		D.ellipse(self,item.point,width*.29,.34,Color("99ddffaa"),2.2)
	if e.burn>0:
		for j in 3:
			var life=fposmod(t*2.5+k+j*.38,1.)
			var p=pos+Vector2(width*(j-1)*.19,9.-life*width*.45)
			D.glow(self,p,33.*(1.-life*.3),Color("ff8431c5"))
			D.star(self,p,6.*(1.-life),Color("ffe8a6"))
	flags.clear()
	if e.divine>0:flags.append([e.divine,Color("ffe3a6"),"spark"])
	if e.poison>0:flags.append([e.poison,Color("a9fa81"),"gem"])
	if e.exposed>0:flags.append([0,Color("ff95d9"),"target"])
	for i in flags.size():
		var note=flags[i]
		var x=center+Vector2((i-.5*(flags.size()-1))*25,-17)
		if x.y<10:x.y=center.y+17
		draw_circle(x,10.5,Color("07162be0"),true,-1,true)
		if note[0]:A.draw_label(self,note[0],x,14,note[1],800)
		else:A.ico(self,note[2],x,16.,note[1])

func warning(tele):
	var left=maxf(0.,tele.ends-field.s.time)
	var urgency=1.-clampf(left/tele.total,0.,1.)
	var c=SIGNS.get(tele.pattern,A.ROSE)
	if tele.pattern not in Tactics.AREA:return
	for i in tele.cells:
		var p=D.cell(i)
		var state=Tactics.status(field.b,i,tele.pattern,field.s.board)
		if state==Tactics.EMPTY:
			draw_polyline(D.outline(D.masks[i]),Color(c,.7),1.9+urgency,true)
			continue
		var safe=state!=Tactics.TARGET
		var rim=A.MINT if safe else c
		draw_polyline(D.outline(D.masks[i]),rim,3.+urgency*1.5,true)
		var badge=p+Vector2(-28,-27)
		draw_circle(badge,16.,Color("051224"),true,-1,true)
		draw_circle(badge,14.,Color("0c6c62") if safe else Color("ab1e3f"),true,-1,true)
		draw_arc(badge,14.,-PI*.5,TAU*(1.-urgency)-PI*.5,24,rim,2.6,true)
		if safe:A.ico(self,"check",badge,21.,A.MINT)
		else:A.draw_label(self,"!",badge,24,Color.WHITE,900)
		if tele.pattern=="judgement" and not safe:
			for k in 4:
				var a=k*TAU*.25
				var v=Vector2.from_angle(a)
				var tip=p+v*(36.-urgency*11.)
				draw_colored_polygon(PackedVector2Array([tip,tip+v.rotated(.61)*10.,tip+v.rotated(-.61)*10.]),c)



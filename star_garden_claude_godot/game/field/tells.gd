extends Node2D
## 바닥에 깔리는 정보. 위험은 산호색이 칸을 채워 오르고, 선택과 이동은 하늘색, 합성은 레몬색이다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Tactics=preload("res://ui/counterplay.gd")
const Pin=preload("res://field/pins.gd")
const LIVE=Color("16b389")
const LEMON=Pin.LEMON
const CORAL=Color("ff3f6b")
const AQUA=Pin.AQUA
# 실제로 맞는 자리. 범위 공격 표시와 같은 색이다.
const STRIKE=Color("ff9320")
const THREAT={"seal":CORAL,"stun1":CORAL,"storm":CORAL,"judgement":CORAL,"thunder":CORAL,"shuffle":Color("8d63f2")}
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
var reach

func bind(world):
	field=world
	wards.show_behind_parent=true
	add_child(wards)
	reach=ColorRect.new()
	reach.size=Vector2(720,780)
	reach.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reach.show_behind_parent=true
	reach.visible=false
	reach.material=ShaderMaterial.new()
	reach.material.shader=preload("res://field/reach.gdshader")
	add_child(reach)
	# 사거리는 바닥 색이므로 장판보다 아래에 깐다.
	move_child(reach,0)
	if "toffee_apple" in field.s.deck:bomb=A.frame("effects-applebomb",0)
	if "cinderella" in field.s.deck:clock_tex=A.icon("time")

func advance(t):
	view_time=t if not field.app.reduced else 1.
	pulse=.5+.5*sin(view_time*5)
	if reach.visible:reach.material.set_shader_parameter("clock",view_time)
	wards.advance(field.s.zones,view_time,field.app.low or field.initial_level==2,field.app.reduced,field.app.bright)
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
	reach.visible=false
	var s=field.s
	for i in s.oathMods.get("closed",[]):
		cell_fill(i,Color("26366c",.82),Color("8fa0d6"),2.)
		A.ico(self,"lock",D.cell(i),30,Color("cfd8f7"))
	if wards.anchors:wards.accents(self,field.effects.atlas,view_time,field.app.reduced)
	for charge in s.bombs:
		var pos=D.road(charge.progress)-Vector2(0,12)
		D.glow(self,pos,82.,Color("ff5f83",.55))
		draw_arc(pos,27.+pulse*5.,0,TAU,30,Color.WHITE,4.4,true)
		draw_arc(pos,27.+pulse*5.,0,TAU,30,CORAL,2.4,true)
		if bomb:D.draw_frame(self,bomb,pos,52.,1.,.06*sin(view_time*4.))
	for id in field.actors.enemies:
		var e=field.actors.enemies[id]
		if e.boss:
			var aura=B.C.BOSSES[e.mob.boss].get("aura",0)
			if aura:
				draw_circle(e.point,aura,Color(e.color,.10))
				draw_arc(e.point,aura,0,TAU,60,Color(1,1,1,.75),4.,true)
				draw_arc(e.point,aura,0,TAU,60,Color(e.color),2.,true)
	# 합성할 수 있는 칸은 바닥이 레몬색으로 은은하게 밝다.
	for i in available:
		if field.drag_uid<0:cell_fill(i,Color(LEMON,.10+.08*pulse),Color(LEMON,.95),3.)
	for uid in field.actors.poses:
		var item=field.actors.poses[uid]
		var u=item.hero
		if item.id=="cinderella" and not u.get("cursed") and field.b.best_unit(item.id)==u:
			var center=item.cell-Vector2(0,11)
			draw_circle(center,44.,Color(1,1,1,.22))
			draw_arc(center,44.,0.,TAU,48,Color.WHITE,5.,true)
			draw_arc(center,44.,0.,TAU,48,Color("ff74c4"),2.4,true)
			for i in 12:
				var v=Vector2.from_angle((i-3)*TAU/12.)
				draw_line(center+v*(34. if i%3==0 else 37.),center+v*41,Color("7a4fd0"),2.6 if i%3==0 else 1.6,true)
			var hand=Vector2.from_angle((u.get("clock",0)-3)*TAU/12.)
			draw_line(center,center+hand*40,Color("ff4fae"),3.4,true)
			D.star(self,center+hand*42,8,Color("ff4fae"))
		elif item.id=="joker":
			var tint={"red":Color("ff5a5f"),"blue":Color("38a7ff"),"green":Color("2fc98a"),"white":Color("ffffff"),"black":Color("8d63f2"),"chaos":LEMON}.get(s.jokerColor,Color.WHITE)
			D.glow(self,item.cell,126.,Color(tint,.5))
			draw_arc(item.cell,39,0,TAU,40,Color.WHITE,5.,true)
			draw_arc(item.cell,39,0,TAU,40,tint,3.,true)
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
				if layout[j]:
					draw_line(center,D.cell(j),Color.WHITE,8,true)
					draw_line(center,D.cell(j),D.color(phantom.hero),4.6,true)
		cell_fill(selected,Color(AQUA,.24),AQUA,4.,true)
		for j in 25:
			if field.b.can_merge(u,s.board[j]):cell_fill(j,Color(LEMON,.42+pulse*.24),LEMON,4.4,true)
		if field.hover>=0:
			var okay=plan.has("unit") or field.hover==selected
			var joined=okay and plan.get("kind","")=="merge"
			cell_fill(field.hover,Color(LEMON if joined else AQUA if okay else CORAL,.5),LEMON if joined else AQUA if okay else CORAL,4.6,true)
	var warn=s.telegraph
	if warn and warn.pattern in THREAT:danger(warn)

# 장르에서 익숙한 예고: 빗금 친 칸이 가운데부터 차오르고, 다 차면 떨어진다.
func danger(warn):
	var left=maxf(0.,warn.ends-field.s.time)
	var done=1.-clampf(left/warn.total,0.,1.)
	var beat=.5+.5*sin(view_time*(20. if left<1. else 9.))
	for i in warn.cells:
		var pos=D.cell(i)
		if warn.pattern=="shuffle":
			cell_fill(i,Color("8d63f2",.16+.14*beat),Color("8d63f2"),2.6)
			continue
		var state=Tactics.status(field.b,i,warn.pattern,field.s.board)
		var tint=LIVE if state in [Tactics.GUARDED,Tactics.LAST] else CORAL
		cell_fill(i,Color(tint,.26+.10*beat),Color(tint,.95),3.2)
		hatch(pos,Color(1,1,1,.20))
		if tint==CORAL:
			draw_set_transform(pos*(1.-done),0.,Vector2.ONE*done)
			draw_colored_polygon(D.masks[i],Color(CORAL,.42))
			draw_set_transform(Vector2.ZERO)
		if warn.pattern=="judgement":
			var w=30.+22.*done
			draw_rect(Rect2(pos.x-w*.5,0,w,pos.y),Color(CORAL,.14+done*.22))
			draw_rect(Rect2(pos.x-w*.12,0,w*.24,pos.y),Color(1,1,1,.24+done*.34))

func hatch(pos,c):
	for k in 4:
		var x=-41.+k*24.
		draw_colored_polygon(PackedVector2Array([pos+Vector2(maxf(x,-41.),41.-maxf(0.,-41.-x)),pos+Vector2(minf(x+10.,41.),41.),pos+Vector2(minf(x+46.,41.),41.-(minf(x+46.,41.)-minf(x+10.,41.))*82./36.),pos+Vector2(minf(x+36.,41.),41.-(minf(x+36.,41.)-maxf(x,-41.))*82./36.)]),c)

func draw_range(center,u,origin=-1):
	var h=B.unit_hero(u)
	var radius=h.range
	var tint=AQUA
	if h.shape=="pulse":radius=h.radius
	# 화염의현자는 사거리와 상관없이 길 위의 아무 곳에나 불을 놓는다. 조준선 대신 길 전체를 밝힌다.
	if u.hero=="flame_sage":
		reach.visible=true
		reach.material.set_shader_parameter("center",center)
		reach.material.set_shader_parameter("radius",2000.)
		var aim=field.b.choose_target(u,false,origin)
		if aim and aim.has("progress"):landing(D.road(aim.progress),h.radius,.22)
		return
	draw_circle(center,radius,Color(tint,.07))
	# 적은 길로만 다닌다. 사거리가 닿는 길을 밝혀 이 자리에서 어디를 때리는지 바로 보이게 한다.
	if h.shape!="cross":
		reach.visible=true
		reach.material.set_shader_parameter("center",center)
		reach.material.set_shader_parameter("radius",float(radius))
	# 사거리는 얇은 점선, 맞는 자리는 채운 면이다. 같은 모양의 원 두 개가 겹치면 어느 쪽인지 알 수 없다.
	dashes(center,radius,Color(1,1,1,.88),5.6)
	dashes(center,radius,tint,3.)
	if h.shape in ["beam","cross"]:
		var v=Vector2.from_angle(u.aim)
		if h.shape=="cross":v=Vector2.RIGHT
		for k in (4 if h.shape=="cross" else 1):
			var to=center+v*radius
			draw_line(center,to,Color(STRIKE,.17),h.radius)
			for direction in [-1.,1.]:
				var q=v.orthogonal()*direction*h.radius*.5
				draw_line(center+q,to+q,Color(STRIKE,.78),1.8,true)
			v=v.orthogonal()
	elif h.shape in ["splash","zone","bounce","chain"]:
		var enemy=field.b.choose_target(u,false,origin)
		if enemy and enemy.has("progress"):
			var mark=D.road(enemy.progress)
			var span=center.distance_to(mark)
			if span>h.radius+34.:
				var way=(mark-center)/span
				draw_line(center+way*30.,mark-way*h.radius,Color(1,1,1,.85),4.4,true)
				draw_line(center+way*30.,mark-way*h.radius,STRIKE,2.2,true)
			landing(mark,h.radius,.24 if h.shape in ["splash","zone"] else .10)

# 다음 공격이 실제로 닿는 원
func landing(mark,radius,fill):
	draw_circle(mark,radius,Color(STRIKE,fill))
	draw_arc(mark,radius,0,TAU,48,Color.WHITE,5.,true)
	draw_arc(mark,radius,0,TAU,48,STRIKE,2.8,true)

func dashes(center,radius,c,w):
	var n=maxi(12,roundi(TAU*radius/27.))
	var line=PackedVector2Array()
	for i in n:
		var a=TAU*i/n
		var b=a+TAU/n*.34
		line.append_array([center+Vector2.from_angle(a)*radius,center+Vector2.from_angle(b)*radius,center+Vector2.from_angle(b)*radius,center+Vector2.from_angle(b*2.-a)*radius])
	draw_multiline(line,c,w,true)

func cell_fill(i,fill,stroke,n,framed=false):
	var polygon=D.masks[i]
	draw_colored_polygon(polygon,fill)
	if framed:draw_polyline(D.outline(polygon),Color.WHITE,n+2.6,true)
	draw_polyline(D.outline(polygon),stroke,n,true)



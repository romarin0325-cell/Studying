extends Node2D
## 캐릭터 위에 얹는 정보. 성급, 합성 가능, 체력, 상태 이상, 위험 예고.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const Pin=preload("res://field/pins.gd")
const Tactics=preload("res://ui/counterplay.gd")
var field
var t=0.
var personal={}
var trails={}
var next_update=-1.
var flags=[]
var flames

func bind(f):
	field=f
	for i in 6:Pin.rank(i+1)
	Pin.merge()
	Pin.bonus()
	Pin.danger()
	Pin.safe()
	Pin.crown()
	Pin.aim()
	flames=A.texture("fx-flames")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func advance(clock):
	var dt=clampf(clock-t,0.,.1)
	t=clock
	if next_update<=clock:
		next_update=clock+.18
		personal.clear()
		for i in B.CELLS:
			var u=field.s.board[i]
			if not u:continue
			var tr=field.b.personal_trait(u,i,false)
			if tr.active:personal[u.uid]=tr.key
		for uid in trails.keys():
			if uid not in field.actors.enemies:trails.erase(uid)
	# 잃은 체력은 잠깐 남았다가 줄어든다.
	for uid in field.actors.enemies:
		var item=field.actors.enemies[uid]
		var now=clampf(float(item.hp)/item.mob.maxHp,0.,1.)
		var old=trails.get(uid,now)
		trails[uid]=now if field.app.reduced else maxf(now,old-dt*(.28+(old-now)*2.6))
	queue_redraw()

func _draw():
	if not field:return
	var s=field.s
	var still=field.app.reduced
	var clock=1. if still else t
	var wave=.5+.5*sin(clock*5.)
	for uid in field.actors.enemies:enemy(uid,field.actors.enemies[uid],clock)
	for uid in field.actors.poses:
		var item=field.actors.poses[uid]
		var u=item.hero
		var p=item.cell
		var foot=item.foot
		var point=p+Vector2(0,35)
		if field.actors.moving.has(uid):point=foot+Vector2(0,9)
		Pin.stick(self,Pin.rank(clampi(u.rank,1,6)),point)
		if item.index in field.tells.available:
			var bob=0. if still else absf(sin(clock*3.4+item.index*.5))*2.6
			Pin.stick(self,Pin.merge(),p+Vector2(31,15.-bob))
		elif uid in personal and not item.stun:
			Pin.stick(self,Pin.bonus(),p+Vector2(32,16))
		if field.b.invincible(item.index):
			var pos=foot-Vector2(0,38)
			draw_circle(pos,42.,Color(Pin.AQUA,.13))
			draw_arc(pos,42.,0,TAU,40,Color(1,1,1,.9),3.,true)
			draw_arc(pos,42.,clock*1.4,clock*1.4+1.9,18,Pin.AQUA,3.4,true)
		if item.stun:stunned(item,p-Vector2(0,33),clock)
		if item.charge and field.b.charging(u):
			var charge=s.goldCharge
			var ratio=clampf((charge.ends-s.time)/B.F.GOLD_DRAGON.charge,0.,1.)
			var pos=p-Vector2(0,24)
			draw_arc(pos,46.,0,TAU,44,Color(Pin.NAVY,.7),7.,true)
			draw_arc(pos,46.,-PI*.5,-PI*.5+(1.-ratio)*TAU,44,Pin.LEMON,4.4,true)
			A.draw_label(self,"%.1f"%(ratio*B.F.GOLD_DRAGON.charge),p-Vector2(0,82),21,Pin.LEMON,900,"num",1,6,-1,Pin.NAVY)
		if u.windup>0 and not item.stun and (field.app.low or still):
			D.star(self,item.hand,8.,item.color.lightened(.41),.26,4,.16)
	for f in s.finishers:
		if f.target in field.actors.enemies:
			var pos=field.actors.enemies[f.target].mid
			var col=D.color(f.hero)
			draw_arc(pos,31.,0,TAU,36,Color(Pin.NAVY,.55),6.,true)
			draw_arc(pos,31.,-PI*.5,-PI*.5+TAU*clampf(float(f.life)/f.total,0.,1.),36,col.lightened(.2),3.6,true)
			if f.kind!="echo":Pin.stick(self,Pin.aim(),pos,1.7+.12*wave,col.lightened(.35))
	if s.telegraph:warning(s.telegraph,clock)
	if field.keyboard>=0:
		draw_polyline(D.outline(D.masks[field.keyboard]),Color.WHITE,6.,true)
		draw_polyline(D.outline(D.masks[field.keyboard]),Pin.AQUA,3.4,true)

func stunned(item,pos,clock):
	var u=item.hero
	var ratio=clampf(u.disabled/3.2,0.,1.)
	if u.get("cursed",false):
		for j in [-1,1]:
			draw_line(pos+Vector2(-29,j*22),pos+Vector2(29,-j*22),Color.WHITE,9.,true)
			draw_line(pos+Vector2(-29,j*22),pos+Vector2(29,-j*22),Pin.VIOLET,5.6,true)
	else:
		for i in 3:
			var theta=clock*5.2+i*TAU/3.
			var at=pos+Vector2(cos(theta)*25,sin(theta)*9.-14.)
			D.star(self,at,9.,Pin.NAVY,.5,5,clock)
			D.star(self,at,6.6,Pin.LEMON,.5,5,clock)
	draw_arc(pos,27.,-PI*.5,-PI*.5+ratio*TAU,34,Color(Pin.NAVY,.8),6.,true)
	draw_arc(pos,27.,-PI*.5,-PI*.5+ratio*TAU,34,Color("f2e6ff"),3.,true)

func enemy(uid,item,clock):
	var e=item.mob
	var center=item.point-Vector2(0,item.width*.84)
	center.y=maxf(14.,center.y)
	# 보스 얼굴 앞을 지나는 졸개의 체력 바는 그리지 않는다.
	if not e.boss and field.actors.royal:
		for bounds in field.actors.royal:
			if bounds.grow(11.).has_point(center):return
	var ratio=clampf(float(item.hp)/e.maxHp,0.,1.)
	if e.boss:
		Pin.bar(self,center,92.,8.,ratio,trails.get(uid,ratio),Pin.CORAL,clampf(float(e.shield)/e.maxHp,0.,1.))
		Pin.stick(self,Pin.crown(),center-Vector2(52,0),1.12)
	elif ratio<.999 or e.shield>0:
		Pin.bar(self,center,40.,5.,ratio,trails.get(uid,ratio),Pin.CORAL,clampf(float(e.shield)/e.maxHp,0.,1.))
	draw_status(item,center,clock)

func draw_status(item,center,clock):
	var e=item.mob
	var pos=item.mid
	var width=item.width
	var k=e.uid*.49
	if e.freeze>0:
		var half=Vector2(.37,.40)*width
		var ice=D.octagon(pos,half,width*.17)
		draw_colored_polygon(ice,Color("8fe2ff",.42))
		draw_colored_polygon(PackedVector2Array([pos+half*Vector2(-.72,-.98),pos+half*Vector2(-.16,-.98),pos+half*Vector2(-.62,.98),pos+half*Vector2(-.98,.98)]),Color(1,1,1,.40))
		draw_polyline(D.outline(ice),Color(1,1,1,.92),2.4,true)
	elif e.stun>0:
		for j in 3:
			var a=clock*6+k+j*TAU/3.
			var at=center+Vector2(17*cos(a),6*sin(a)+12)
			D.star(self,at,7.,Pin.NAVY,.5,5,a)
			D.star(self,at,5.,Pin.LEMON,.5,5,a)
	elif e.slow>0:
		D.ellipse(self,item.point,width*.31,.34,Color("58c4ff",.95),3.)
		D.ellipse(self,item.point,width*.22,.34,Color(1,1,1,.7),1.6)
	if e.burn>0:
		# 몸 아래와 등에 붙은 불꽃
		var beat=int(clock*9.+e.uid*3)
		blaze(item.point+Vector2(width*(.04 if e.uid%2 else -.04),7),width*.54,beat,.95)
		blaze(pos+Vector2(width*(-.20 if item.flip else .20)*-1.,-width*.02),width*.26,beat+3,.95)
	flags.clear()
	if e.divine>0:flags.append([e.divine,Pin.LEMON,Pin.NAVY])
	if e.poison>0:flags.append([e.poison,Color("7ddb3f"),Pin.NAVY])
	if e.exposed>0:flags.append([0,Color("ff5fa8"),Color.WHITE])
	for i in flags.size():
		var note=flags[i]
		var at=center+Vector2((i-.5*(flags.size()-1))*23,-16)
		if at.y<10:at.y=center.y+17
		Pin.chip(self,at,17.,15.,note[1])
		if note[0]:A.draw_label(self,note[0],at,14,note[2],900,"num")
		else:Pin.stick(self,Pin.aim(),at,.62)

func blaze(foot,w,beat,alpha):
	var i=posmod(beat,8)
	var n=Vector2(w,w*.68)
	draw_texture_rect_region(flames,Rect2(foot-Vector2(w*.5,n.y),n),Rect2(Vector2(i%4,i/4)*Vector2(200,136),Vector2(200,136)),Color(1,1,1,alpha))

func warning(tele,clock):
	var left=maxf(0.,tele.ends-field.s.time)
	if tele.pattern not in Tactics.AREA:return
	var beat=0. if field.app.reduced else .5+.5*sin(clock*(22. if left<1. else 10.))
	for i in tele.cells:
		var state=Tactics.status(field.b,i,tele.pattern,field.s.board)
		if state==Tactics.EMPTY:continue
		var risky=state==Tactics.TARGET
		draw_polyline(D.outline(D.masks[i]),Color.WHITE,6.4,true)
		draw_polyline(D.outline(D.masks[i]),Pin.CORAL if risky else Color("16b389"),3.8,true)
		Pin.stick(self,Pin.danger() if risky else Pin.safe(),D.cell(i)+Vector2(-32,-33),1.+(.12*beat if risky else 0.))

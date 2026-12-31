extends Control
## 한 장의 아홉 스테이지를 잇는 길. 그림 위에 흰 길과 둥근 표지만 올린다.
## 단추와 같은 좌표로 그리므로 화면 크기가 바뀌어도 그림과 누르는 자리가 어긋나지 않는다.
const D=preload("res://field/palette.gd")
const Day=preload("res://ui/porcelain.gd")
const A=D.A
const P=D.B
const PHONE=[Vector2(.175,.80),Vector2(.50,.845),Vector2(.825,.77),Vector2(.80,.47),Vector2(.49,.53),Vector2(.185,.44),Vector2(.20,.12),Vector2(.515,.20),Vector2(.82,.10)]
const LAND=[Vector2(.095,.72),Vector2(.33,.83),Vector2(.585,.75),Vector2(.855,.66),Vector2(.655,.40),Vector2(.385,.46),Vector2(.105,.30),Vector2(.36,.09),Vector2(.80,.12)]
var points=[]
var splines=[]
var roads=[]
var t=.0
var next=.0
var host
var first
var current
var goal=-1
var day=false
var done=0
var titles=[]
var art=[]
var buttons=[]
var locked=[]
var perfect=[]
var radius=42.
var focus=-1

func mount(layer,chapter):
	host=layer
	first=chapter*P.C.CHAPTER_STAGES+1
	current=mini(layer.p.cleared+1,P.C.MAIN_STAGES)
	done=layer.p.cleared
	# 끝까지 깬 뒤에는 퍼펙트가 남은 곳을 가리키고, 그마저 없으면 어디도 강조하지 않는다.
	goal=layer.P.goal_stage(layer.p) if done<P.C.MAIN_STAGES or layer.p.perfect.size()<P.C.MAIN_STAGES else -1
	day=host.bright
	var wide=host.wide or size.x/size.y>1.33
	var atlas=LAND if wide else PHONE
	radius=clampf(minf(size.x*(.072 if wide else .108),size.y*(.098 if wide else .088)),26.,56. if wide else 47.)
	var cap=52. if host.wide else 46.
	radius=minf(radius,floorf((size.y-3.*cap-24.)/6.))
	var height=radius*2.+cap
	var pitch=height+3.
	var top=radius+13.
	var foot=size.y-radius-cap-2.
	var slots=[]
	for item in atlas:slots.append(clampf(item.y*size.y,top,foot))
	var cols=[[7,5,1],[8,4,2]] if wide else [[6,5,0],[7,4,1],[8,3,2]]
	for col in cols:
		slots[col[0]]=clampf(slots[col[0]],top,foot-2.*pitch)
		slots[col[1]]=clampf(slots[col[1]],slots[col[0]]+pitch,foot-pitch)
		slots[col[2]]=clampf(slots[col[2]],slots[col[1]]+pitch,foot)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in atlas.size():
		points.append(Vector2(atlas[i].x*size.x,slots[i]).round())
		var level=first+i
		var loc=P.chapters[level-1]
		titles.append([P.C.BOSSES[loc.bosses[0]].name,loc.name])
		art.append(A.boss(loc.bosses[0]))
		locked.append(level>current)
		perfect.append(level in host.p.perfect)
		var span=clampf(size.x*(.217 if wide else .302),91.,175.)
		var box=Rect2(points[i]-Vector2(span*.5,radius+6.),Vector2(span,height+4.))
		var action=host.click(self,box,"stage_"+str(level),host.select_stage.bind(level))
		host.app.stream.on_press(action,host.app.stream.stage_art.bind(level))
		action.no_zoom=true
		action.sound="map" if not locked[i] else "deny"
		action.mouse_entered.connect(hover.bind(i))
		action.mouse_exited.connect(leave_point.bind(i))
		action.focus_entered.connect(hover.bind(i))
		action.focus_exited.connect(leave_point.bind(i))
		buttons.append(action)
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		var delta=b-a
		var normal=delta.orthogonal().normalized()
		var rise=[0,1,-1,1,-1,1,1,-1,1][i]*clampf(delta.length()*.13,10.,44.)
		var curve=PackedVector2Array()
		for j in 37:curve.append(a.bezier_interpolate(a+delta*.3+normal*rise,a+delta*.73+normal*rise*.55,b,j/36.))
		splines.append(curve)
	var zones=[]
	for i in points.size():zones.append(label_zone(i))
	for curve in splines:roads.append(open_road(curve.slice(4,33),zones))
	set_process(not layer.reduced)
	queue_redraw()
	return self

## 이름과 장소가 놓이는 자리. 길은 이 안으로 지나가지 않는다.
func label_zone(i) -> Rect2:
	var px=name_size(i)
	var w=maxf(A.measure(titles[i][0],px,850),A.measure(titles[i][1],14 if host.wide else 12,700))+10.
	var y=radius+18.
	return Rect2(Vector2(inside(points[i].x,w),points[i].y)+Vector2(-w*.5,y-px*.62),Vector2(w,px*1.24+(19. if host.wide else 16.)))

# 가장자리 동료의 긴 이름이 화면 끝에 닿지 않게 안쪽으로 당긴다.
func inside(x,w) -> float:
	return clampf(x,w*.5+4.,maxf(w*.5+4.,size.x-w*.5-4.))

func name_size(i) -> int:
	var ww=minf(buttons[i].size.x-2.,size.x*(.235 if host.wide else .315))
	var px=19 if host.wide else 16
	while px>12 and A.measure(titles[i][0],px,820)>ww:px-=1
	return px

static func open_road(curve,zones) -> Array:
	var runs=[]
	var part=PackedVector2Array()
	for at in curve:
		if zones.any(func(z):return z.has_point(at)):
			if part.size()>1:runs.append(part)
			part=PackedVector2Array()
		else:part.append(at)
	if part.size()>1:runs.append(part)
	return runs

func hover(i):
	focus=i
	queue_redraw()
	if host.wide:host.preview_stage(first+i)

func leave_point(i):
	if focus==i:
		focus=-1
		queue_redraw()

func _process(dt):
	if host.app.stack:return
	t+=dt
	if t>next:
		next=t+1./40.
		queue_redraw()

# 다음 목표로 이어지는 마지막 길만 밝게 켜고, 지나온 길은 옅게 남긴다.
func _draw():
	if not host:return
	for i in splines.size():
		if first+i<current:
			var lead=first+i==current-1 and current==done+1
			for trim in roads[i]:
				if lead:
					draw_polyline(shifted(trim,Vector2(0,2.5)),Color("1b2a5633"),11.,true)
					draw_polyline(trim,Color.WHITE,10.,true)
					draw_polyline(trim,Color("ffcf1f"),5.,true)
				else:
					draw_polyline(trim,Color(1,1,1,.86 if day else .34),6.,true)
					draw_polyline(trim,Color("8fdcea") if day else Color("4bb6d6"),2.4,true)
			if lead and not host.reduced:
				for trim in roads[i]:
					var steps=trim.size()-1
					for j in 3:
						var k=fposmod(t*.55+j/3.,1.)
						var f=k*steps
						var a=int(f)
						var q=trim[a].lerp(trim[mini(a+1,steps)],f-a)
						draw_circle(q,4.2,Color(1,1,1,sin(k*PI)),true,-1.,true)
		else:
			for trim in roads[i]:
				for j in range(1,trim.size(),3):
					draw_circle(trim[j]+Vector2(0,1.5),3.1,Color("1b2a5629"),true,-1.,true)
					draw_circle(trim[j],3.1,Color(1,1,1,.9 if day else .6),true,-1.,true)
	for i in points.size():stamp(i)

func shifted(pts,by):
	var out=PackedVector2Array()
	for q in pts:out.append(q+by)
	return out

func stamp(i):
	var at=points[i]
	var level=first+i
	var here=level==goal
	var open_=not locked[i]
	var cleared_=level<=done
	var state=buttons[i].light
	var n=radius*rank(i)*(1.+state*.05)
	if t<.6 and not host.reduced:
		var u=clampf((t-.028*i)/.34,0.,1.)
		n*=1.-pow(1.-u,3.)+.10*sin(PI*u)*(1.-u)
		if u<=0.:return
	var rim=Color("ffd21f") if here else Color("27c3de") if cleared_ else Color("9fb1cf") if day else Color("56689f")
	if here and not host.reduced:
		var k=fposmod(t*.62,1.)
		draw_arc(at,n+3.+k*19.,0.,TAU,48,Color(Color("ffd21f"),(1.-k)*.85),3.2*(1.-k)+.6,true)
	draw_circle(at+Vector2(0,4),n+4.5,Color("1b2a5630"),true,-1.,true)
	draw_circle(at,n+4.,Color.WHITE if open_ or day else Color("7f90c4"),true,-1.,true)
	draw_circle(at,n+1.,rim,true,-1.,true)
	var inner=Color("fff3bf") if here else Color("e3f7fb") if cleared_ else Color("dbe4f0")
	if not day:inner=Color("6a5a2c") if here else Color("2c5a80") if cleared_ else Color("34416f")
	draw_circle(at,n-2.,inner,true,-1.,true)
	var bob=0. if host.reduced or not here else sin(t*2.4)*2.
	var tint=Color.WHITE if open_ else Color(.62,.68,.82,.80)
	draw_texture_rect(art[i],A.center(at+Vector2(0,bob-n*.02),(n-1.)*2.),false,tint)
	# 번호표
	var label="%d"%level
	var px=roundi(clampf(n*.42,14.,20.))
	var w=A.measure(label,px,900,"num")+px*.95
	var h=px*1.34
	var c=at+Vector2(-n*.70,-n*.74)
	var k_=h*.10
	var shape=PackedVector2Array([c+Vector2(-w*.5+k_,-h*.5),c+Vector2(w*.5+k_,-h*.5),c+Vector2(w*.5-k_,h*.5),c+Vector2(-w*.5-k_,h*.5)])
	draw_polyline(PackedVector2Array([shape[0],shape[1],shape[2],shape[3],shape[0],shape[1]]),Color.WHITE if day or open_ else Color("7f90c4"),3.,true)
	draw_colored_polygon(shape,Color("ffd21f") if here else Color("2c4590") if open_ else Color("5f7099"))
	A.draw_label(self,label,c+Vector2(0,.5),px,Color("1b2a56") if here else Color.WHITE,900,"num")
	# 상태표
	var seal=at+Vector2(n*.72,n*.66)
	var sr=clampf(n*.31,10.,15.)
	if perfect[i]:A.ico(self,"perfect-mark",seal,sr*2.5)
	elif cleared_:
		draw_circle(seal,sr+2.,Color.WHITE,true,-1.,true)
		draw_circle(seal,sr,Color("22b8d4"),true,-1.,true)
		A.ico(self,"check",seal,sr*1.25,Color.WHITE)
	elif not open_:
		draw_circle(seal,sr+2.,Color.WHITE if day else Color("7f90c4"),true,-1.,true)
		draw_circle(seal,sr,Color("5f7099"),true,-1.,true)
		A.ico(self,"lock",seal,sr*1.15,Color.WHITE)
	var wide=host.wide
	var size_=name_size(i)
	var ink=Color("1b2a56") if day else Color.WHITE
	var ring=Color(1,1,1,.92) if day else Color("121a40e0")
	# 지나온 자리는 이름만 남긴다. 장소 이름은 다음 목표와 아직 모르는 자리에만 붙인다.
	var y=n+(17. if here else 13.)
	caption(titles[i][0],at+Vector2(0,y),size_+(2 if here else -1 if cleared_ else 0),ink if open_ or not day else Color("56688f"),880 if here else 780 if cleared_ else 820,ring,6)
	if not cleared_:caption(titles[i][1],at+Vector2(0,y+size_+3),14 if wide else 12,Color("40557f") if day else Color("eef3ff"),740,ring,5)

## 지나온 곳은 작게, 다음 목표는 크게.
func rank(i) -> float:
	var level=first+i
	return 1.20 if level==goal else .84 if level<=done else .94

func caption(value,at,px,ink,weight,ring,thick):
	var f=A.font(weight)
	var w=ceilf(f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	var at_=(Vector2(inside(at.x,w+10.),at.y)+Vector2(-w*.5,f.get_ascent(px)-f.get_height(px)*.5)).round()
	draw_string_outline(f,at_,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,thick,ring)
	draw_string(f,at_,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

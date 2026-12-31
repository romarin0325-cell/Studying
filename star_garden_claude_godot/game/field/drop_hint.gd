extends Node2D
## 끌고 있는 동료와 놓을 칸. 동료는 손끝을 바로 따라오고, 결과는 짧은 낱말로 알려 준다.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const VERB={"move":"이동","merge":"합성","swap":"교체","hold":"제자리","charge":"대상 충전 중","closed":"닫힌 칸","wait":"이동 불가","away":"놓으면 취소"}
var field
var focus=""
var art
var line_text=""
var result_text=""
var box=Rect2()
var font_px=16
var bearing=Vector2.ZERO
var pointer=Vector2.ZERO
var accent=Color.WHITE
var alert=Color.WHITE
var flare_at=-1.
var previous=""
var flares=false
var target=-1
var count=1
var motion=false
var lifted
var last_lifted=""

func bind(world):
	field=world
	visible=false
	motion=not world.app.reduced
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	name="Placement"

func sync():
	if field.drag_uid<0 or not field.tells.held:
		if visible:
			visible=false
			previous=""
		return
	visible=true
	var plan=field.tells.plan
	var source=field.tells.held
	var source_id=field.b.unit_form(source)
	if not source_id:source_id=source.hero
	if source_id!=last_lifted:
		lifted=A.figure(source_id)
		last_lifted=source_id
	var unit=plan.get("unit",field.tells.held)
	var id=field.b.unit_form(unit)
	if not id:id=unit.hero
	if focus!=id:
		focus=id
		art=A.figure(id)
	target=field.hover
	var kind=plan.kind
	var tag=kind+str(target)
	if tag!=previous:
		flare_at=field.clock
		previous=tag
	count=unit.rank
	flares=kind=="merge"
	accent=A.LEMON if flares else A.AQUA if plan.has("unit") else A.CORAL if kind in ["wait","charge","closed"] else Color("cfd8f7")
	alert=accent
	var h=B.unit_hero(unit)
	result_text=h.name
	line_text=VERB[kind]
	if kind=="wait":line_text+="  %.1f초"%(ceilf(plan.wait*10.)*.1)
	elif kind=="swap":
		var peer=field.s.board[target]
		if peer:
			var capped=unit.rank==peer.rank and unit.rank>=field.b.rank_cap() and (unit.hero==peer.hero or unit.hero=="rumi" or peer.hero=="rumi")
			line_text+="  ·  "+("성급 상한" if capped else B.unit_hero(peer).name)
	if plan.get("refund",0)>0:result_text+="  +%dG"%plan.refund
	if plan.risk>=0:
		if kind=="swap":line_text=VERB[kind]
		line_text+="  ·  "+("위험 %d명"%plan.risk if plan.risk else "모두 안전")
		alert=Color("8ff0cf") if not plan.risk else Color("ff9db4")
	elif not plan.has("unit"):alert=accent
	if guided() and target>=0:
		var goal=field.app.guide.overlay.source.finish
		if target!=goal:
			var dx=goal%5-target%5
			var dy=goal/5-target/5
			line_text=(("오른쪽" if dx>0 else "왼쪽")+" %d칸"%absi(dx)) if dx else (("아래" if dy>0 else "위")+" %d칸"%absi(dy))
			alert=Color("8fe0ff")
	queue_redraw()

func guided():
	var g=field.app.guide
	return field.battle and field.battle.carry_uid!=-1 and g and g.active and g.overlay.current_mode=="drag" and g.overlay.source is Dictionary


func _draw():
	if not lifted or not field.tells.held:return
	var span=field.texture_node.size
	var k=span.x/720.
	var physical=field.display_pixels.x/maxf(1.,span.x)
	var d=clampf(maxf(k,12.5/(24.*physical)),.50,1.)
	var tr=Transform2D(0.,span/D.GROUND,0.,Vector2.ZERO)*field.get_canvas_transform()
	pointer=tr*field.drag_to
	bearing=tr*D.cell(target) if target>=0 else pointer
	var blue=Color("1b2a56")
	var age=clampf((field.clock-flare_at)/.13,0.,1.) if motion else 1.
	var beat=1.-age
	if target>=0:
		var centre=bearing
		for dir in [Vector2.ONE,Vector2(-1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
			var flip=dir*k
			var corner=PackedVector2Array([centre+Vector2(20,42)*flip,centre+Vector2(35,42)*flip,centre+Vector2(42,35)*flip,centre+Vector2(42,20)*flip])
			draw_polyline(corner,Color.WHITE,8.6*k,true)
			draw_polyline(corner,accent if accent!=A.LEMON else Color("ffb81f"),(5.+beat*2.)*k,true)
	var occupied=target>=0 and field.s.board[target] and field.s.board[target].uid!=field.drag_uid
	var lift=83. if field.touching else 66. if occupied else 23.
	var center=pointer-Vector2(0,lift)*k
	var r=46.*k
	center=center.clamp(Vector2(r,r),span-Vector2(r,r))
	if occupied or field.touching:
		var end=bearing-Vector2(0,30.)*k
		draw_line(center,end,Color(1,1,1,.92),6.*k,true)
		draw_line(center,end,accent,3.*k,true)
		draw_circle(end,8.*k,Color.WHITE,true,-1,true)
		draw_circle(end,5.*k,accent,true,-1,true)
	D.glow(self,center,130.*k,Color(accent,.45))
	var rect=A.fit(A.center(center,Vector2(120.,91.)*k),lifted)
	draw_texture_rect(lifted,Rect2(rect.position+Vector2(0,4)*k,rect.size),false,Color("01183888"))
	draw_texture_rect(lifted,rect,false)
	# The short verb is stable, with extra detail only for a decision.
	var caption=line_text
	if flares:caption="합성   "+result_text+"  "+str(count)+"성"+("   "+line_text.trim_prefix("합성  ·  ") if field.tells.plan.risk>=0 else "")
	elif field.tells.plan.kind=="hold" and not guided():caption=""
	if not caption:return
	font_px=roundi(d*22.)
	var w=A.measure(caption,font_px,840)+34.*d
	while w>span.x-12 and font_px>12:
		font_px-=1
		w=A.measure(caption,font_px,840)+34.*d
	var dim=Vector2(w,38.*d).ceil()
	var label=center-Vector2(0,53.*k+dim.y*.5)
	if label.y<dim.y*.5+2.:label=Vector2(center.x,center.y+49.*k+dim.y*.5)
	label=label.clamp(dim*.5+Vector2.ONE*3.,span-dim*.5-Vector2.ONE*3.).round()
	box=A.center(label,dim)
	A.slab(self,box,A.LEMON if flares else blue,4.*d,.2,Color.WHITE,maxi(1,roundi(2.*d)))
	A.draw_label(self,caption,label,font_px,blue if flares else alert if alert!=A.AQUA else Color.WHITE,840)

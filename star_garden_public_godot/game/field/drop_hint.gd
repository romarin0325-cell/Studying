extends Node2D
## Readable on the physical HUD even when the battle target is undersampled.
## The lifted unit remains attached to the pointer. The socket, not the
## lifted illustration, identifies the destination.
const D=preload("res://field/palette.gd")
const A=D.A
const B=D.B
const VERB={"move":"이동","merge":"합성","swap":"교대","hold":"제자리","charge":"대상 충전 중","closed":"닫힌 칸","wait":"이동 대기","away":"놓으면 취소"}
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
	accent=A.GOLD if flares else A.SKY if plan.has("unit") else A.ROSE if kind in ["wait","charge","closed"] else A.QUIET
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
		alert=A.MINT if not plan.risk else Color("ffb0c3")
	elif not plan.has("unit"):alert=accent
	if guided() and target>=0:
		var goal=field.app.guide.overlay.source.finish
		if target!=goal:
			var dx=goal%5-target%5
			var dy=goal/5-target/5
			line_text=(("오른쪽" if dx>0 else "왼쪽")+" %d칸"%absi(dx)) if dx else (("아래" if dy>0 else "위")+" %d칸"%absi(dy))
			alert=A.SKY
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
	var blue=Color("091937f4")
	var age=clampf((field.clock-flare_at)/.13,0.,1.) if motion else 1.
	var beat=1.-age
	if target>=0:
		var centre=bearing
		for dir in [Vector2.ONE,Vector2(-1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
			var flip=dir*k
			var corner=PackedVector2Array([centre+Vector2(20,42)*flip,centre+Vector2(35,42)*flip,centre+Vector2(42,35)*flip,centre+Vector2(42,20)*flip])
			draw_polyline(corner,blue,7.*k,true)
			draw_polyline(corner,alert,(4.+beat*2.)*k,true)
	var occupied=target>=0 and field.s.board[target] and field.s.board[target].uid!=field.drag_uid
	var lift=83. if field.touching else 66. if occupied else 23.
	var center=pointer-Vector2(0,lift)*k
	var r=46.*k
	center=center.clamp(Vector2(r,r),span-Vector2(r,r))
	if occupied or field.touching:
		var end=bearing-Vector2(0,30.)*k
		draw_line(center,end,blue,6.*k,true)
		draw_line(center,end,alert,2.7*k,true)
		D.star(self,end,9.*k,alert,.48)
	D.glow(self,center,130.*k,Color(accent,.58))
	var rect=A.fit(A.center(center,Vector2(120.,91.)*k),lifted)
	draw_texture_rect(lifted,Rect2(rect.position+Vector2(0,4)*k,rect.size),false,Color("01183888"))
	draw_texture_rect(lifted,rect,false)
	# The short verb is stable, with extra detail only for a decision.
	var caption=line_text
	if flares:caption="합성   "+result_text+"  "+str(count)+"성"+("   "+line_text.trim_prefix("합성  ·  ") if field.tells.plan.risk>=0 else "")
	elif field.tells.plan.kind=="hold" and not guided():caption=""
	if not caption:return
	font_px=roundi(d*23.)
	var w=A.measure(caption,font_px,780)+30.*d
	while w>span.x-12 and font_px>12:
		font_px-=1
		w=A.measure(caption,font_px,780)+30.*d
	var dim=Vector2(w,38.*d).ceil()
	var label=center-Vector2(0,53.*k+dim.y*.5)
	if label.y<dim.y*.5+2.:label=Vector2(center.x,center.y+49.*k+dim.y*.5)
	label=label.clamp(dim*.5+Vector2.ONE*3.,span-dim*.5-Vector2.ONE*3.).round()
	box=A.center(label,dim)
	var outline=D.octagon(label,dim*.5,9.*d)
	draw_colored_polygon(outline,blue)
	draw_polyline(D.outline(outline),accent,1.8*d,true)
	A.draw_label(self,caption,label,font_px,alert,780)

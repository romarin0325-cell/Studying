extends Control
## Each line has one accessible button. Only visible rows paint the portrait,
## role and stats. Drawing and focus do not own or mutate the pending squad.
const D=preload("res://field/palette.gd")
const A=D.A
var ink
var title=""
var grade=""
var foil:Color
var hero=true
var on=false
var icon_id=""
var rows=PackedStringArray()
var row_px=15
var title_px=18
var dim=Vector2.ZERO
var item_id=""
var role=""
var estimate=""
var active_slot=-1

func set_text(value,width):
	rows=A.compose(value,width,row_px,565).split("\n")
	# User-supplied equipment names or unusually long effects can contain
	# a word wider than the entire line. Keep every glyph present.
	var exact=PackedStringArray()
	for line in rows:
		while A.measure(line,row_px,565)>width and line.length()>1:
			var lo=1
			var hi=line.length()
			while hi>lo+1:
				var n=(lo+hi)/2
				if A.measure(line.left(n),row_px,565)>width:hi=n
				else:lo=n
			exact.append(line.left(lo))
			line=line.substr(lo)
		exact.append(line)
	rows=exact

func setup(page,id,party,hero_tab,power=0):
	var entry=page.P.H[id] if hero_tab else page.P.R[id]
	item_id=id
	hero=hero_tab
	active_slot=party.find(id)
	on=active_slot>=0
	icon_id="check" if on else "swap" if party.size()==(5 if hero else 3) else "plus"
	grade=entry.rarity
	foil=A.GRADE[grade]
	title=entry.name
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ink=A.thumb(id,"faces" if hero else "relics")
	var width=size.x-126.
	var title_width=width-37.
	if hero:
		role=entry.role
		estimate=page.fmt(power)
		if page.P.away(page.p,id):role+=" · 파견 중"
		var stat=role+" · 전투력 "+estimate
		if A.measure(stat,row_px,565)>width:row_px=14
		set_text(stat,width)
	else:
		var lv=page.P.relic_level(page.p.relics[id])
		title+="   Lv. "+str(lv)
		row_px=15 if page.wide else 14
		var effect=page.relic_text(id,lv)
		set_text(effect,width)
	while title_px>11 and A.measure(title,title_px,765)>title_width:title_px-=1
	dim=Vector2(A.measure(title,title_px,765),A.font(565).get_height(row_px))
	var height=maxf(size.y,43.+rows.size()*(ceilf(dim.y)+2.))
	size.y=height
	get_parent().size.y=height
	return self

func _draw():
	if not ink:return
	var cy=roundf(size.y*.5)
	var center=Vector2(38,cy)
	var image_size=51. if hero else 56.
	if hero:
		var rim=D.octagon(center,Vector2(26.5,26.5),6.5)
		var hi=foil.darkened(.53)
		var lo=foil.darkened(.87)
		draw_polygon(rim,PackedColorArray([hi,hi,hi,lo,lo,lo,lo,hi]))
		draw_polyline(D.outline(rim),Color(foil,.9),1.15,true)
	else:
		D.glow(self,center,Vector2(72.,66.),Color(foil,.17))
	draw_texture_rect(ink,A.fit(A.center(center,image_size),ink),false)
	var x=76.
	A.draw_label(self,title,Vector2(x,21),title_px,A.MILK if hero else foil,765,"body",0)
	var stamp=Vector2(x+dim.x+24,21)
	var strip=D.octagon(stamp,Vector2(15,9),3.5)
	draw_colored_polygon(strip,foil)
	A.draw_label(self,grade,stamp,12,A.INK,840)
	var y=35.+ceilf(dim.y*.5)
	for line in rows:
		A.draw_label(self,line,Vector2(x,y),row_px,A.ICE if on else Color("c0d1e0"),565,"body",0)
		y+=ceilf(dim.y)+2.
	var spot=Vector2(size.x-24.,cy)
	if on:
		draw_circle(spot,14.,Color("0b2639"),true,-1.,true)
		draw_arc(spot,14.,0.,TAU,24,A.MINT,1.,true)
		A.ico(self,icon_id,spot,18,A.MINT)
	else:
		A.ico(self,icon_id,spot,21.,Color("b4c7db"))


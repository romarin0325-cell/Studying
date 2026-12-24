extends "res://ui/shell.gd"
## The same inventory drives the touch grid, keyboard traversal and desktop
## inspection stand. Browsing never marks a locked memory as read.
const Astrolabe=preload("res://ui/astrolabe.gd")
const Miniature=preload("res://ui/miniature.gd")
var prints=[]
var kind="hero"
var rarity="all"
var heroes=[]
var all_ids=[]
var shown=[]
var table
var catalog
var owned=0
var open_art=0
var open_memory=0
var shelf
var content
var y=.0
var bw=.0
var preview_area
var preview
var current=""
var last_stand=-200000
var print_surface:TextureRect
var tablet=false
var guide_key=""

func build():
	kind=vm.get("tab","hero")
	if kind=="relic" and not feature("relic"):kind="hero"
	rarity=vm.get("filter","all")
	table=p.relics if kind=="relic" else p.heroes
	catalog=P.R if kind=="relic" else P.H
	heroes=P.H.keys().filter(func(id):return P.draft_eligible(p,id))
	all_ids=P.R.keys() if kind=="relic" else heroes
	open_memory=heroes.filter(has_memory).size()
	open_art=p.study.library.unlocked.size()
	owned=heroes.filter(func(id):return p.heroes[id].owned).size()
	sky("event-twin",.32)
	var w=minf(inside.size.x,1680. if wide else 796.)
	var x=(W-w)*.5
	var start=head_h+12.
	var stand_w=clampf(w*.315,356.,541.) if wide else .0
	var gap=30. if wide else .0
	bw=w-stand_w-gap
	var right=x+stand_w+gap
	if wide:preview_area=Rect2(x,start,stand_w,bottom-start-17.)
	shelf=layer(self,Rect2(right,start,bw,bottom-start))
	var labels={"hero":"동료  %d/%d"%[owned,heroes.size()]}
	if feature("relic"):labels.relic="유물  %d/%d"%[p.relics.values().filter(func(e):return e.owned).size(),P.R.size()]
	labels.album="기억  %d/%d"%[open_memory+open_art,heroes.size()+P.G.CONSTELLATIONS.size()]
	tabs(shelf,Rect2(0,0,bw,50 if wide else 47),labels,kind,select_tab,18 if wide else 16)
	y=66 if wide else 59
	if kind=="album":
		shown=heroes.duplicate()
		shown.sort_custom(memory_order)
		gallery()
	else:
		shown=all_ids.filter(func(id):return rarity=="all" or catalog[id].rarity==rarity)
		shown.sort_custom(book_order)
		if kind=="relic":relic_header()
		filter_row()
		inventory()
	reveal_book()
	if wide:
		var first=vm.get("peek",p.partner if kind=="hero" else "")
		if not first in shown:first=shown[0] if shown else ""
		if first:preview_item(first)
	shell()

func select_tab(key):
	if kind==key and rarity=="all":return
	vm.tab=key
	vm.filter="all"
	vm.erase("peek")
	refresh()

func filter_book(grade):
	vm.filter=grade if grade!=rarity else "all"
	vm.erase("peek")
	var scroll_box=content.get_parent()
	scroll_box.scroll_vertical=0
	refresh()

func book_order(a,b):
	if table[a].owned!=table[b].owned:return table[a].owned
	var pa=P.rarity(a,catalog)
	var pb=P.rarity(b,catalog)
	return pa>pb if pa!=pb else all_ids.find(a)<all_ids.find(b)

func memory_order(a,b):
	if has_memory(a)!=has_memory(b):return has_memory(a)
	if p.heroes[a].bond!=p.heroes[b].bond:return p.heroes[a].bond>p.heroes[b].bond
	return heroes.find(a)<heroes.find(b)

func filter_row():
	var gap=6. if not wide else 11.
	var h=48.
	var w=(bw-3.*gap)/4.
	for i in 4:
		var grade=P.C.RARITIES[i]
		var items=all_ids.filter(func(id):return catalog[id].rarity==grade)
		var have=items.filter(func(id):return table[id].owned).size()
		var on=rarity==grade
		var col=A.GRADE[grade]
		var shade={"trim":Color(col,.99 if on else .44),"corner":-6.,"edge":1.5 if on else 1.}
		if not bright:shade.high=col.darkened(.62 if on else .89)
		var cell=click(shelf,Rect2(i*(w+gap),y,w,h),"filter_"+grade,filter_book.bind(grade),"active" if on else "dark",shade)
		var n=minf(w*.38,48.)
		var group_w=minf(w,139.)
		var x=(w-group_w)*.5
		badge(cell,grade,x+6,h*.5-n*.29,n)
		txt(cell,"%d/%d"%[have,items.size()],Rect2(x+n+8,0,group_w-n-10,h),16,col if on else WHITE,665)
		if have==items.size() and have>0:
			plate(cell,Rect2(w-15,-5,18,18),"jade",{"corner":9.})
			icon(cell,"check",w-6,4,13,AQUA)
		if on:block(cell,Rect2(13,h-3,w-26,2),col)
	y+=h+13

func relic_header():
	var equipped_w=bw*(.66 if wide else .69)
	var h=69.
	var gap=7.
	var w=(equipped_w-gap*2.)/3.
	for i in 3:
		var id=p.equipped[i] if p.equipped.size()>i else ""
		var cb=show_sheet.bind("relic",{"id":id}) if id else show_sheet.bind("formation",{"tab":"relic","weekly":true})
		var slot=click(shelf,Rect2(i*(w+gap),y,w,h),"equipped_"+str(i),cb,"plate" if id else "dark")
		if id:
			art(slot,A.thumb(id,"relics"),Rect2(0,3,w,42))
			txt(slot,P.R[id].name,Rect2(5,43,w-10,23),14,CREAM,665)
		else:
			icon(slot,"plus",w*.5,23,23,MUTE)
			txt(slot,"빈 칸",Rect2(4,38,w-8,23),15,MUTE,640)
	var size_=bw-equipped_w-8
	var bonus=click(shelf,Rect2(equipped_w+8,y,size_,h),"relic_info",show_sheet.bind("relic_info"),"velvet")
	txt(bonus,"수집 보너스",Rect2(4,8,size_-27,22),15,CREAM,625)
	icon(bonus,"info",size_-18,19,17,GOLD)
	txt(bonus,"+%.1f%%"%(P.collection_bonus(p.relics)*100.),Rect2(5,29,size_-10,33),22,GOLD,790)
	y+=h+13

func scroller():
	content=scroll(shelf,Rect2(0,y,bw,shelf.size.y-y-6.),kind)
	y=2.

func inventory():
	scroller()
	var cols=clampi(floori(bw/(139. if wide else 125.)),3,8 if wide else 6)
	var gap=12. if wide else 9.
	var w=(bw-gap*(cols-1))/cols
	var h=minf(w*(1.12 if kind=="relic" else 1.21),225.)
	for i in shown.size():
		var rect=Rect2(i%cols*(w+gap),y+i/cols*(h+gap),w,h)
		tile(shown[i],rect,i)
	y+=ceili(float(shown.size())/cols)*(h+gap)
	if not shown:
		txt(content,"이 등급의 항목이 없어요.",Rect2(10,y+40,bw-20,48),18,MUTE)
		y+=127
	if kind=="hero" and not P.late_open(P.unlock_stage(p)):
		var caption="스테이지 %d 클리어 후 동료 %d명 추가"%[P.C.LATE_UNLOCK_STAGE,P.H.size()-heroes.size()]
		btn(content,Rect2(0,y,bw,61),"late",caption,show_sheet.bind("late",{"teaser":true}),"dark",16,"lock",MUTE)
		y+=72
	extent(content,y+24.)

func tile(id,rect,index):
	var h=catalog[id]
	var e=table[id]
	var col=A.GRADE[h.rarity]
	var relic=kind=="relic"
	var worn=relic and id in p.equipped
	var upgrade=e.owned and e.copies>=(P.relic_cost(h.rarity,e.enhance) if relic else P.duplicate_cost(e.enhance))
	var tone=col.lerp(Color(h.color),.33)
	var w=rect.size.x
	var skin={"corner":-w*.071,"trim":Color(col,.9 if e.owned else .33),"edge":1.35,"high":tone.darkened(.64 if e.owned else .85),"low":Color("09152a"),"inlay":3. if e.owned and h.rarity in ["UR","SR"] else .0}
	if bright:
		skin.high=Color("fffdf8") if e.owned else Color("faf7f1")
		skin.low=Color("c2daf3").lerp(tone,.30) if e.owned else Color("d7dfe8")
		skin.trim=Day.text(col).lerp(Color("b3c6dc"),.26) if e.owned else Color("a3b5c6")
	var c=click(content,rect,kind+"_"+id,open_item.bind(id),"plate",skin)
	bind_hover(c,id)
	var badge_=""
	if e.owned and (e.enhance or relic):
		badge_="Lv.%d"%P.relic_level(e) if relic else "+%d"%e.enhance
	var status="check" if worn else ""
	if not relic:
		if P.away(p,id):status="파견"
		elif id==p.partner:status="heart"
	print_card(c,id,badge_,status,upgrade)
	if index<13 and not vm.get("browsed",false) and kind=="hero":pulse_in(c,.025*(index/3),Vector2(0,15),.32)

func print_card(button,id,sign,status,boost):
	var tile=Miniature.new()
	tile.visible=false
	place(button,tile,Rect2(Vector2.ZERO,button.size))
	tile.mount(self,id,sign,status,boost)
	prints.append([button.position.y,tile])

func reveal_range(at):
	var limit=content.get_parent().size.y+at
	for pair in prints:
		var tile=pair[1]
		# One extra row is inked in the direction of a fling. Move the
		# drawing, never the accessible button, out of view.
		var show_now=pair[0]+tile.size.y*1.4>=at and pair[0]-tile.size.y*.42<=limit
		if show_now!=tile.visible:tile.visible=show_now

func reveal_book():
	var wrap=content.get_parent()
	wrap.get_v_scroll_bar().value_changed.connect(reveal_range)
	reveal_range(vm.get("scroll_"+kind,0))
	_sync_visible.call_deferred()

func _sync_visible():
	if is_inside_tree() and not is_queued_for_deletion():
		reveal_range(content.get_parent().scroll_vertical)

func bind_hover(c,id):
	if wide:
		c.mouse_entered.connect(preview_item.bind(id))
		c.focus_entered.connect(preview_item.bind(id))

func open_item(id):
	vm.browsed=true
	vm.peek=id
	var dest=kind
	if kind=="album":
		dest="memory"
	show_sheet(dest,{"id":id})

func uncovered():
	refresh()

func gallery():
	scroller()
	var l=p.study.library
	var whole=P.G.CONSTELLATIONS
	var head=btn(content,Rect2(bw-144,y+3,144,46),"library","별의 서재",app.go.bind("library"),"royal",16,"library")
	album_heading("인연의 기억   %d / %d"%[open_memory,heroes.size()],"호감도 10에 그림과 이야기가 열립니다.")
	var cols=clampi(floori(bw/(137. if wide else 96.)),4,9)
	var gap=10. if wide else 7.
	var w=(bw-gap*(cols-1))/cols
	var h=w*1.52
	for i in shown.size():
		var id=shown[i]
		var item=P.H[id]
		var on=has_memory(id)
		var e=p.heroes[id]
		var r=Rect2(i%cols*(w+gap),y+i/cols*(h+gap),w,h)
		var c=click(content,r,"memory_"+id,open_item.bind(id),"plate",{"corner":-6.,"trim":Color(GOLD,.86) if on else Color("88aacd6a")})
		bind_hover(c,id)
		print_card(c,id,"","호감도 "+str(e.bond) if e.owned else "",false)
	y+=ceili(float(shown.size())/cols)*(h+gap)+21
	album_heading("별자리 그림   %d / %d"%[open_art,whole.size()],"원정에서 별을 모아 별자리를 완성하세요." if P.PUBLIC else "오답 노트에서 복습해 별자리를 완성하세요.")
	for i in whole.size():
		var item=whole[i]
		var on=item.id in l.unlocked
		var r=Rect2(i%cols*(w+gap),y+i/cols*(h+gap),w,h)
		var c=click(content,r,"art_"+item.id,show_sheet.bind("artwork",{"id":item.id}) if on else app.go.bind("library",{"index":i}),"velvet" if on else "dark")
		if on:
			var tex=A.texture("library-"+item.id)
			cover(c,tex,Rect2(2,2,w-4,h-4),Vector2(.5,.47),Color(.57,.66,.79,.73))
			art(c,tex,Rect2(2,7,w-4,h-33))
		else:
			icon(c,"star" if i==l.index else "lock",w*.5,h*.45,w*.49,Color.WHITE if i==l.index else MUTE)
		gradient(c,Rect2(2,h-45,w-4,43),[Color("ffffff00"),Color("f1f8fff0")] if sunlit and not on else [Color("07162d00"),Color("061325ef")])
		txt(c,item.name if on else "No. %02d"%(i+1),Rect2(5,h-33,w-10,27),15,CREAM if on else MUTE,730)
	y+=ceili(float(whole.size())/cols)*(h+gap)+36
	extent(content,y)

func album_heading(title,description):
	var color=A.AZURE if bright else WHITE
	txt(content,title,Rect2(0,y,bw-147,38),22,color,755,LEFT,"title")
	txt(content,description,Rect2(1,y+37,bw-9,26),16,A.AZURE if bright else MUTE,580,LEFT)
	y+=78

func _replace_print(texture,id):
	if current!=id or not is_instance_valid(print_surface) or not is_inside_tree() or is_queued_for_deletion():return
	if kind!="album" or not has_memory(id):return
	var rect=A.box(P.portraits.memory[id])
	var ratio=texture.get_size()/Vector2(1024.,1536.)
	var dims=rect.size*ratio
	var span=print_surface.size
	var fitted=span/maxf(span.x/dims.x,span.y/dims.y)
	print_surface.texture=A.cut(texture,Rect2(rect.position*ratio+(dims-fitted)*Vector2(.5,.18),fitted))

func _matches_stand(id,owner):
	return is_inside_tree() and not is_queued_for_deletion() and current==id and is_instance_valid(owner) and is_instance_valid(preview) and preview.is_ancestor_of(owner)

func _band_ready(tex,id,band):
	if _matches_stand(id,band):
		band.texture=A.cover(tex,band.size)
		if not reduced:
			band.modulate.a=.0
			band.create_tween().tween_property(band,"modulate:a",.47,.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _portrait_ready(tex,id,slot,band):
	if not tex or not _matches_stand(id,slot):return
	# Retain the texture through configuration. The figure uses the very
	# same resource at its normal scale, with its own gestures and blinks.
	var poster=slot.get_node_or_null("Silhouette")
	if poster:
		poster.hide()
		poster.queue_free()
	Doll.new().configure(slot,id,Rect2(Vector2.ZERO,slot.size),reduced)
	if not band.texture:
		app.stream.inspect_picture(P.textures["eyes-"+id].file,_band_ready.bind(id,band),true)

func _stand_figure(canvas,id,box,band):
	var slot=layer(canvas,box)
	var ink=P.textures["eyes-"+id].file
	var coat="" if reduced or box.size.y<160 else preload("res://ui/drape.gd").path_for(id)
	var path=coat if coat else P.textures["unit-"+id].file
	if ResourceLoader.has_cached(ink):
		band.texture=A.cover(load(ink),band.size)
	if ResourceLoader.has_cached(path):
		_portrait_ready(load(path),id,slot,band)
	elif ResourceLoader.has_cached(A.region.sheets.figures.file):
		# The temporary foreground contains the very same complete front
		# drawing. Match its pivot against the full-size artist's bounds.
		var frame=A.fit(Rect2(Vector2.ZERO,slot.size),A.box(A.region.figures[id]).size,Vector2(.5,1.))
		var print_=image(slot,A.thumb(id,"figures"),frame)
		print_.name="Silhouette"
		app.stream.inspect_picture(path,_portrait_ready.bind(id,slot,band))
	else:
		# Conserve memory on platforms that don't hold the printed sheet.
		_portrait_ready(load(path),id,slot,band)
	# No fade from black while the pointer crosses a row. A new face
	# remains visible even if the pointer is already over the next card.
	if not reduced and Time.get_ticks_usec()-last_stand>150000:
		slot.position.y+=4.
		slot.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(slot,"position:y",box.position.y,.16)
	last_stand=Time.get_ticks_usec()

func preview_item(id):
	if id==current or not is_inside_tree() or not is_visible_in_tree():return
	current=id
	vm.peek=id
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
	var item=catalog[id]
	var entry=table[id]
	var shade=A.GRADE[item.rarity]
	var w=preview_area.size.x
	var h=preview_area.size.y
	var relic=kind=="relic"
	var memory=kind=="album"
	var on=has_memory(id) if memory else entry.owned
	preview=click(self,preview_area,"stand",open_item.bind(id),"panel",{"trim":shade,"high":shade.darkened(.79),"low":Color("06142a"),"corner":-14.})
	var canvas=layer(preview,Rect2(8,8,w-16,h-16),true)
	var shape=canvas.size
	var span=shape.x
	var bottom_=shape.y
	var room=Rect2(Vector2.ZERO,shape)
	var title_y=h*.64 if not memory else h*.728
	if memory and on:
		# Both the card and the painting have the same aspect ratio.
		# Compose the crop in atlas coordinates, then refine it in place.
		var small=A.thumb(id,"album")
		var crop=A.cover(small,room.size,Vector2(.5,.18)).region
		crop.position+=small.region.position
		print_surface=image(canvas,A.cut(small.atlas,crop),room)
		app.stream.inspect_picture(P.textures["memory-"+id].file,_replace_print.bind(id))
		gradient(canvas,room,[Color("10143500"),Color("0f123428"),Color("040e22ee"),Color("050f22fc")],false,[0.,.45,.79,1.])
	else:
		var bg=Color(item.color).lerp(shade,.45)
		var col=Color(bg,.58)
		var band
		if not relic:
			band=image(canvas,null,Rect2(0,0,span,title_y*.47),Color(1.,.98,.93,.47))
			gradient(canvas,Rect2(0,0,span,title_y*.48),[Color("08163325"),Color("0c173685"),Color(bg.darkened(.84),.98)])
		var center=Vector2(span*.5,title_y*.53)
		var n=minf(span*.92,title_y*.88)
		haze(canvas,center.x,center.y,n*1.9,n*1.79,col)
		var halo=place(canvas,Astrolabe.new(),A.center(center,n))
		halo.set_ring(shade,2.5,reduced,1.,.67)
		haze(canvas,center.x,title_y*.95,n*1.6,n*.19,Color(shade,.48))
		if relic:
			var p0=art(canvas,A.frame(item.atlas,item.icon),A.center(center,n*.78))
			pulse_in(p0,0.,Vector2(0,11),.22)
		else:
			_stand_figure(canvas,id,Rect2(16,title_y*.092,span-32,title_y*.86),band)
		for j in 6:
			var point=center+Vector2.from_angle(j*PI/3.+.37)*n*.49
			glint(canvas,point.x,point.y,17.+3*(j%3),shade,1.+j*.13)
	badge(canvas,item.rarity,11,14,62)
	if not entry.owned:
		tag(canvas,Rect2(span-97,13,83,33),"미보유",MUTE,16)
	elif memory:
		tag(canvas,Rect2(span-121,13,109,33),"호감도 "+str(entry.bond),ROSE,16)
	elif relic:
		tag(canvas,Rect2(span-94,13,81,33),"Lv. %d"%P.relic_level(entry),GOLD,17)
	else:
		tag(canvas,Rect2(span-149,13,136,33),"전투력 "+fmt(P.power_of(p,id)),GOLD,17)
	if not memory:rule(canvas,18,title_y,span-36,shade)
	var title=P.stories[id].title if memory else item.name
	txt(canvas,title,Rect2(10,title_y+3,span-20,47),28 if not memory else 24,CREAM,770,MID,"title",2)
	var role=item.name if memory else ("장착 효과" if entry.owned else "유물") if relic else item.role
	txt(canvas,role,Rect2(12,title_y+49,span-24,25),17,shade,670)
	if not memory:
		var subtitle=relic_text(id,maxi(1,P.relic_level(entry))) if relic else item.skill.name+"   ·   "+item.skill.text
		var max_h=bottom_-title_y-155
		if max_h>34:
			var lines=A.compose(subtitle,span-38,16,520)
			var body_text=para(canvas,lines,19,title_y+86,span-38,16,WHITE,520,MID,3)
			if body_text.size.y>max_h:
				body_text.size.y=max_h
				body_text.max_lines_visible=maxi(1,int(max_h/float(body_text.get_line_height()+3)))
				body_text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var instruction="인연의 기억" if memory and on else "호감도 보기" if memory and entry.owned else "자세히 보기"
	var plate_=plate(canvas,Rect2(13,bottom_-64,span-26,51),"royal" if memory else "jade")
	txt(plate_,instruction,Rect2(6,0,span-38,50),17,GOLD if memory else WHITE,710)
	icon(plate_,"next",span-51,25,20,shade)

extends "res://ui/shell.gd"
## The same inventory drives the touch grid, keyboard traversal and desktop
## inspection stand. Browsing never marks a locked memory as read.
const Astrolabe=preload("res://ui/astrolabe.gd")
const Miniature=preload("res://ui/miniature.gd")
var prints=[]
var tiles={}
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
var drawn_bright=true
var drawn

func build():
	drawn_bright=app.bright
	drawn=app.store.value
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
	var gap=6. if not wide else 10.
	var h=46.
	# 맨 앞의 전체가 켜져 있어야 나머지가 골라 보는 단추로 읽힌다.
	var lead=52. if not wide else 92.
	click_all(Rect2(0,y,lead,h))
	var w=(bw-lead-4.*gap)/4.
	for i in 4:
		var grade=P.C.RARITIES[i]
		var items=all_ids.filter(func(id):return catalog[id].rarity==grade)
		var have=items.filter(func(id):return table[id].owned).size()
		var on=rarity==grade
		var cell=click(shelf,Rect2(lead+gap+i*(w+gap),y,w,h),"filter_"+grade,filter_book.bind(grade),"active" if on else "plate",{"lean":0.,"corner":8.})
		var n=minf(w*.36,42.)
		var full=have==items.size() and have>0
		var px=16 if wide else 14
		var tw=A.measure("%d/%d"%[have,items.size()],px,850,"num")
		var x=(w-n-9.-tw)*.5
		badge(cell,grade,x,h*.44-n*.28,n)
		txt(cell,"%d/%d"%[have,items.size()],Rect2(x+n+7.,0,tw+6.,h*.88),px,WHITE if on or full else MUTE,850,LEFT,"num")
		plate(cell,Rect2(8,h-7,w-16,3),"meter",{"corner":1.5,"lean":0.})
		plate(cell,Rect2(8,h-7,maxf(3.,(w-16)*have/maxf(1.,items.size())),3),"meter",{"fill":A.GRADE[grade],"corner":1.5,"lean":0.})
	y+=h+12

func click_all(r):
	var on=rarity=="all"
	var cell=click(shelf,r,"filter_all",filter_book.bind("all"),"active" if on else "plate",{"lean":0.,"corner":8.})
	txt(cell,"전체",Rect2(Vector2.ZERO,r.size),17 if wide else 15,WHITE if on else MUTE,820)

func relic_header():
	var equipped_w=bw*(.66 if wide else .69)
	var h=70.
	var gap=7.
	var w=(equipped_w-gap*2.)/3.
	for i in 3:
		var id=p.equipped[i] if p.equipped.size()>i else ""
		var cb=show_sheet.bind("relic",{"id":id}) if id else show_sheet.bind("formation",{"tab":"relic","weekly":true})
		var slot=click(shelf,Rect2(i*(w+gap),y,w,h),"equipped_"+str(i),cb,"plate" if id else "dark")
		if id:
			plate(slot,Rect2(0,h-4,w,4),"tag",{"fill":A.GRADE[P.R[id].rarity],"round":Vector4(0,0,1,1),"corner":8.,"lean":0.})
			art(slot,A.thumb(id,"relics"),Rect2(0,5,w,38))
			txt(slot,P.R[id].name,Rect2(4,42,w-8,22),14,CREAM,730)
		else:
			icon(slot,"plus",w*.5,25,20,MUTE)
			txt(slot,"빈 칸",Rect2(4,38,w-8,23),14,MUTE,640)
	var size_=bw-equipped_w-8
	var bonus=click(shelf,Rect2(equipped_w+8,y,size_,h),"relic_info",show_sheet.bind("relic_info"),"royal",{"lean":0.})
	txt(bonus,"수집 보너스",Rect2(6,9,size_-27,20),14,WHITE,680)
	icon(bonus,"info",size_-17,19,16,MUTE)
	txt(bonus,"+%.1f%%"%(P.collection_bonus(p.relics)*100.),Rect2(5,29,size_-10,33),24,GOLD,900,MID,"num")
	y+=h+12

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
		txt(content,"해당 등급이 없습니다.",Rect2(10,y+40,bw-20,48),18,MUTE)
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
	var c=click(content,rect,kind+"_"+id,open_item.bind(id),"plate",{"fill":A.tints(h.rarity,e.owned),"tone":bright,"trim":Color(col,.95) if e.owned else Color("c3d0e2") if bright else Color("3c4b85"),"edge":1.4 if e.owned else 1.})
	bind_hover(c,id)
	if not relic:app.stream.on_press(c,app.stream.hero_art.bind(app,id))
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
	tiles[id]=tile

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
	# 정보만 보고 돌아왔으면 그대로 둔다. 강화나 선물로 기록이 바뀌었을 때만 다시 짓는다.
	if not is_same(drawn,app.store.value) or drawn_bright!=app.bright:refresh()

func gallery():
	scroller()
	var l=p.study.library
	var whole=P.G.CONSTELLATIONS
	var head=btn(content,Rect2(bw-144,y+3,144,46),"library","별의 서재",app.go.bind("library"),"sky",16,"library")
	album_heading("인연의 기억   %d / %d"%[open_memory,heroes.size()],"호감도 10 달성 시 그림과 이야기가 해금됩니다." if wide else "호감도 10 달성 시 해금")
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
		var c=click(content,r,"memory_"+id,open_item.bind(id),"plate" if on else "dark",{"edge":1.4})
		bind_hover(c,id)
		print_card(c,id,"","호감도 "+str(e.bond) if e.owned else "",false)
	y+=ceili(float(shown.size())/cols)*(h+gap)+21
	album_heading("별자리 그림   %d / %d"%[open_art,whole.size()],"스테이지를 클리어해 별자리를 완성하세요." if P.PUBLIC else "오답 노트를 복습해 별자리를 완성하세요.")
	for i in whole.size():
		var item=whole[i]
		var on=item.id in l.unlocked
		var r=Rect2(i%cols*(w+gap),y+i/cols*(h+gap),w,h)
		var c=click(content,r,"art_"+item.id,show_sheet.bind("artwork",{"id":item.id}) if on else app.go.bind("library",{"index":i}),"night",{"facet":0.} if on else {})
		if on:
			var tex=A.texture("library-"+item.id)
			cover(c,tex,Rect2(2,2,w-4,h-4),Vector2(.5,.47),Color(.57,.66,.79,.73))
			art(c,tex,Rect2(2,7,w-4,h-33))
		else:
			icon(c,"spark" if i==l.index else "lock",w*.5,h*.42,w*.34,GOLD if i==l.index else MUTE)
		if on:gradient(c,Rect2(2,h-45,w-4,43),[Color("0e173c00"),Color("0e173cf2")])
		txt(c,item.name if on else "No. %02d"%(i+1),Rect2(5,h-31,w-10,24),14,CREAM if on else MUTE,760)
	y+=ceili(float(whole.size())/cols)*(h+gap)+36
	extent(content,y)

func album_heading(title,description):
	titled(content,title,2,y,bw-155,20)
	# 오른쪽 단추 밑으로 글이 지나가지 않게 그 앞에서 끝낸다.
	txt(content,description,Rect2(2,y+36,bw-155,24),15,MUTE,600,LEFT,"body",0,0,true)
	y+=72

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

func preview_item(id):
	if id==current or not is_inside_tree() or not is_visible_in_tree():return
	if is_instance_valid(tiles.get(current)):tiles[current].chosen=false
	if is_instance_valid(tiles.get(id)):tiles[id].chosen=true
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
	preview=click(self,preview_area,"stand",open_item.bind(id),"panel",{"corner":8.,"depth":5.,"soft":12.})
	var canvas=layer(preview,Rect2(2,2,w-4,h-4),true)
	var span=w-4
	var bottom_=h-4
	var room=Rect2(0,0,span,bottom_)
	if memory and on:
		# 카드와 그림의 비율이 같다. 도감 조각을 먼저 깔고 큰 그림이 오면 바꾼다.
		var small=A.thumb(id,"album")
		var crop=A.cover(small,room.size,Vector2(.5,.18)).region
		crop.position+=small.region.position
		print_surface=image(canvas,A.cut(small.atlas,crop),room)
		app.stream.inspect_picture(P.textures["memory-"+id].file,_replace_print.bind(id))
		gradient(canvas,Rect2(0,bottom_*.62,span,bottom_*.38),[Color("0e173c00"),Color("0e173cd9"),Color("0e173cf5")],false,[0.,.55,1.])
		var plate_=layer(canvas,Rect2(0,bottom_-150,span,150))
		Day.mark(plate_,false)
		badge(canvas,item.rarity,12,13,50)
		pin(canvas,span-12,14,"호감도 "+str(entry.bond),ROSE,14,true,27,RIGHT)
		txt(plate_,P.stories[id].title,Rect2(18,18,span-36,38),25,CREAM,820,LEFT,"title")
		txt(plate_,item.name,Rect2(18,53,span-36,24),16,MUTE,680,LEFT)
		btn(plate_,Rect2(16,90,span-32,46),"","인연의 기억",null,"teal",17,"image")
		return
	var stage_h=bottom_*(.62 if not memory else .74)
	if not relic:
		bust_stand(canvas,id,Rect2(0,0,span,stage_h),on)
		stand_plate(canvas,id,stage_h,span,bottom_,item,entry,relic,memory)
		return
	var pair=A.tints(item.rarity,on)
	gradient(canvas,Rect2(0,0,span,stage_h),[pair[0].lerp(Color.WHITE,.4) if bright else pair[0].darkened(.25),pair[1] if bright else pair[1].darkened(.2)])
	for i in 3:
		plate(canvas,Rect2(span*(.62-.30*i),-20,span*(.24-.07*i),stage_h+40),"tag",{"fill":Color(1,1,1,(.34 if bright else .07)*(1.-.22*i)),"lean":14.,"corner":0.})
	var center=Vector2(span*.5,stage_h*.55)
	var n=minf(span*.92,stage_h*.88)
	var halo_=place(canvas,Astrolabe.new(),A.center(center,n))
	halo_.set_ring(shade,2.5,reduced,1.,1.)
	var p0=art(canvas,A.frame(item.atlas,item.icon),A.center(center,n*.74))
	pulse_in(p0,0.,Vector2(0,11),.22)
	if not on:p0.modulate=Color(.45,.53,.68,.55)
	stand_plate(canvas,id,stage_h,span,bottom_,item,entry,relic,memory)

# 상반신 그림은 뒤에서 읽어 온다. 그 전에는 같은 자리의 카드 그림을 먼저 깐다.
func bust_stand(canvas,id,box,on):
	var slot=cutout(canvas,A.thumb(id,"cards"),box,0.,8.,Vector2(.5,.4),{"round":Vector4(1,1,0,0),"wash":Color("14204f",.62),"wash_axis":Vector2(.25,1.),"wash_from":.80,"wash_to":1.25,"gray":0. if on else .85})
	if not on:slot.modulate=Color(.86,.90,1.,.72)
	var path=A.bust_path(id)
	if ResourceLoader.has_cached(path):_bust_ready(load(path),id,slot)
	else:app.stream.inspect_picture(path,_bust_ready.bind(id,slot))
	var n=clampf(box.size.y*.36,120.,178.)
	var spot=Rect2(box.end.x-n-6.,box.end.y-n-9.,n,n)
	image(canvas,A._light,A.center(Vector2(spot.get_center().x,spot.end.y-5.),Vector2(n*.86,n*.18)),Color(.06,.10,.28,.46))
	var small=art(canvas,A.thumb(id,"figures"),spot,Vector2(.5,1.))
	small.material=Doll.print_material()
	if not on:small.modulate=Color(.60,.66,.82,.80)
	if not reduced and Time.get_ticks_usec()-last_stand>150000:pulse_in(small,0.,Vector2(10,0),.16)
	last_stand=Time.get_ticks_usec()

func _bust_ready(tex,id,slot):
	if tex and _matches_stand(id,slot):slot.texture=A.bust(id,slot.size,2.0,Vector2(.47,.42))

func stand_plate(canvas,id,stage_h,span,bottom_,item,entry,relic,memory):
	# 이름판은 그림 위로 비스듬히 올라온다.
	var base=plate(canvas,Rect2(-24,stage_h-14,span+48,bottom_-stage_h+30),"panel",{"corner":0.,"edge":0.,"drop":Color("0d1b4026"),"depth":-3.,"soft":8.})
	var left=24.+20.
	badge(base,item.rarity,left,16,40)
	var sub=item.name if memory else ("유물" if relic else item.role)
	txt(base,sub,Rect2(left+49,16,span-200,23),15,MUTE,680,LEFT)
	if not entry.owned:pin(base,24+span-18,15,"미보유",MUTE,13,true,24,RIGHT)
	elif memory:pin(base,24+span-18,15,"호감도 "+str(entry.bond),ROSE,13,true,24,RIGHT)
	elif relic:txt(base,"Lv. %d"%P.relic_level(entry),Rect2(24+span-140,11,122,30),22,SKY,900,RIGHT,"num")
	else:
		var power_=fmt(P.power_of(p,id))
		var pw=A.measure(power_,24,900,"num")
		txt(base,power_,Rect2(24+span-26-pw,9,pw+8,32),24,SKY,900,RIGHT,"num")
		txt(base,"전투력",Rect2(24+span-32-pw-60,14,56,24),13,MUTE,680,RIGHT)
	var title=P.stories[id].title if memory else item.name
	titled(base,title,left,46,span-40,26)
	var y0=94.
	var foot_=bottom_-stage_h-52.
	if not memory:
		if not relic:
			txt(base,item.skill.name,Rect2(left,y0,span-130,24),17,SKY,800,LEFT)
			txt(base,"필살기 %d"%item.skill.cost,Rect2(24+span-150,y0,132,24),14,MUTE,680,RIGHT)
			y0+=29.
		var max_h=foot_-y0-6.
		if max_h>20.:
			var subtitle=relic_text(id,maxi(1,P.relic_level(entry))) if relic else item.skill.text
			var body_text=para(base,A.compose(subtitle,span-40,15,560),left,y0,span-36,15,WHITE,560,LEFT,5)
			if body_text.size.y>max_h:
				body_text.size.y=max_h
				body_text.max_lines_visible=maxi(1,int(max_h/float(body_text.get_line_height()+5)))
				body_text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	btn(base,Rect2(left-4,foot_,span-32,46),"","호감도 보기" if memory and entry.owned else "자세히 보기",null,"sky",16,"love" if memory and entry.owned else "")

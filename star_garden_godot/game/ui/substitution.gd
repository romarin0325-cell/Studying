extends "res://ui/sheet.gd"
## Compare a candidate with each equipped slot. The enclosing formation
## owns the draft, so declining this prompt cannot consume a roster change.
var forecasts={}
var party
var heroes=true
var candidate=""

func build():
	heroes=vm.tab=="hero"
	candidate=vm.id
	party=vm.members
	frame("누구와 교체할까요?" if heroes else "어떤 유물을 바꿀까요?","출전 편성" if heroes else "유물 장착",574,770,{"icon":"swap"})
	var item=P.H[candidate] if heroes else P.R[candidate]
	var col=A.GRADE[item.rarity]
	var box=plate(body,Rect2(0,y,bw,102),"royal",{"high":col.darkened(.65),"low":Color("0e2038"),"trim":Color(col,.86),"lip":0.,"gloss":.008})
	if heroes:
		portrait(box,candidate,51,51,80)
	else:
		haze(box,52,51,88,85,Color(col,.31))
		art(box,A.thumb(candidate,"relics"),Rect2(11,11,80,80))
	badge(box,item.rarity,102,14,32)
	var title=item.name if heroes else item.name+"   Lv. "+str(P.relic_level(p.relics[candidate]))
	txt(box,title,Rect2(142,10,bw-153,27),19,col,780,LEFT)
	if heroes:
		var more=" · 파견 중" if P.away(p,candidate) else ""
		txt(box,item.role+more,Rect2(102,41,bw-114,25),15,WHITE,610,LEFT)
		txt(box,"전투력 "+fmt(P.power_of(p,candidate)),Rect2(102,66,bw-114,23),16,CREAM,660,LEFT)
	else:
		var desc=para(box,A.compose(relic_text(candidate,P.relic_level(p.relics[candidate])),bw-116,15,540),102,42,bw-116,15,WHITE,540,LEFT,2)
		box.size.y=maxf(102.,desc.position.y+desc.size.y+12.)
	y+=box.size.y+13.
	if heroes:
		var before=P.team_power(p,party)
		txt(body,"현재 전투력  "+fmt(before),Rect2(2,y,bw*.56,27),15,GOLD,650,LEFT)
		txt(body,"교체 후 전투력",Rect2(bw*.56,y,bw*.44-2.,27),15,MUTE,630,RIGHT)
		y+=33.
		for i in party.size():
			var id=party[i]
			var deck=party.duplicate()
			deck[i]=candidate
			var after=P.team_power(p,deck)
			var change=after-before
			forecasts[id]=after
			var b=click(body,Rect2(0,y,bw,69),"replace_"+id,replace_member.bind(id),"plate")
			b.no_zoom=true
			portrait(b,id,36,34.5,50)
			var l=bw-201.
			txt(b,P.H[id].name,Rect2(73,9,l,25),18,CREAM,720,LEFT)
			txt(b,P.H[id].role,Rect2(73,34,l,24),14,MUTE,560,LEFT)
			var color=AQUA if change>0 else ROSE if change<0 else MUTE
			var mark=("+" if change>0 else "−")+fmt(abs(change)) if change else "동일"
			txt(b,fmt(after),Rect2(bw-127,9,110,25),18,WHITE,760,RIGHT)
			txt(b,mark,Rect2(bw-127,35,110,22),15,color,655,RIGHT)
			y+=76.
	else:
		section("장착 중인 유물")
		for id in party:
			var row=click(body,Rect2(0,y,bw,79),"replace_"+id,replace_member.bind(id),"plate")
			row.no_zoom=true
			var ink=preload("res://ui/roster_item.gd").new()
			place(row,ink,Rect2(Vector2.ZERO,row.size))
			ink.setup(self,id,[],false)
			ink.icon_id="swap"
			y+=row.size.y+7.
	prose("편성을 확정해야 교체 내용이 저장돼요.",MUTE,15,MID)
	primary("취소",dismiss,"cancel","button")
	end(7.)

func replace_member(id):
	if app.top()!=self or id not in party:return
	var kind=vm.tab
	var chosen=candidate
	close_sheet()
	var parent=app.top()
	if parent and parent.page_id=="formation":parent.exchange_slot(kind,chosen,id)


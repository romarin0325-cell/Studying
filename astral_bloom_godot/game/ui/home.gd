extends "res://ui/painter.gd"
func logo(x,y,s=1.):
	var at=Vector2(x+18*s,y)
	disk(at,13*s,Color.TRANSPARENT,GOLD,1.1)
	for j in 4:
		var u=Vector2.from_angle(j*PI*.5+PI*.25)*16*s
		bar(at+u*.52,at+u,GOLD,1.4)
	glint(at,19*s,GOLD)
	glint(at,9*s,INK)
	gem(at,3.3*s,6.1*s,MINT)
	txt("ASTRAL BLOOM",x+46*s,y-1,21*s,LEMON,-600,182*s)
	
func stars():
	for i in 76:
		var at=Vector2(fposmod(47+i*137.315,W),fposmod(87+i*51.15-now*(1.+float(i%5)*.89),H))
		var a=.34+.23*sin(now*(.62+.11*(i%7))+i)
		if i%8==0:glint(at,3.7+sin(i+now),alpha(LEMON,a))
		else:draw_circle(at,.6+i%3*.22,alpha(MINT,a),true,-1,true)

func astrolabe(at,r,col):
	halo(at,r*1.35,alpha(col,.42))
	for n in [1.,.977,.85,.66]:
		disk(at,r*n,Color.TRANSPARENT,alpha(col,.22 if n>.7 else .1),1.)
	for k in 12:
		var t=TAU*k/12.+now*.019
		draw_arc(at,.904*r,t+.014,t+TAU/12.-.014,23,alpha(GOLD,.48),1.,true)
		var a=at+Vector2.from_angle(t)*r*.904
		glint(a,r*(.065 if k%3==0 else .027),GOLD if k%3==0 else alpha(GOLD,.6),t)
		var v=Vector2.from_angle(t)
		bar(at+v*r*.74,at+v*r*.856,alpha(GOLD,.18))
	for i in 96:
		var u=Vector2.from_angle(i*TAU/96.-now*.021)
		bar(at+u*r*.978,at+u*r*(.92 if i%4==0 else .956),alpha(GOLD,.5 if i%4==0 else .25))
	for i in 3:
		var t=now*.07+i*PI*2/3.
		var a=at+Vector2.from_angle(t)*r
		halo(a,20,alpha(col,.88))
		glint(a,6.,MILK,t*.3)
		draw_arc(at,r,t-.27,t,24,alpha(col,.75),1.4,true)

func wallet(x,y):
	if ar.error:
		keycap("settings",Rect2(x,y-18,142,38),"기록 보호   ·   복원",0,14)
		return
	for i in 2:
		var c=Vector2(x+74*i,y)
		picture(lib.get_tex("shopItems",i),c+Vector2(14,0),31)
		txt(number(p.dreamShards if i==0 else p.tickets.size()),c.x+30,c.y,16,MILK,700,42)
		target("shop" if i==0 else "relics",Rect2(c-Vector2(2,20),Vector2(72,40)))

func showcase(h,at,r):
	astrolabe(at,r,tint)
	var progress=clampf((now-changed)*3.5,0,1)
	var travel=pow(1-progress,3)
	var c=at+Vector2(travel*r*.43*direction,sin(now*1.91)*r*.019)
	if app.random_pick:
		picture(lib.get_tex("sigil"),c,r*1.6,alpha(LILAC,.68),now*.06)
		txt("?",c.x-r*.5,c.y,r*.82,MILK,-700,r,C,true)
	else:
		halo(c+Vector2(0,r*.59),r*.68,alpha(tint,.3))
		var tex=lib.actor(app.hero)
		var extent=2.19 if wide else (2.10 if H<830 else 2.28)
		if app.hero==1:extent-=.087
		# A graduated print shadow also primes textured polygons for cut-ins.
		var half=Vector2(r*extent,r*extent*tex.get_height()/tex.get_width())*.5
		var shadow=c+Vector2(0,r*.025)
		var tl=shadow-half
		var br=shadow+half
		draw_polygon(PackedVector2Array([tl,Vector2(br.x,tl.y),br,Vector2(tl.x,br.y)]),PackedColorArray([Color(.04,.07,.14,.19),Color(.04,.07,.14,.19),Color(.04,.07,.14,.42),Color(.04,.07,.14,.42)]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),tex)
		picture(tex,c,r*extent,Color(1,1,1,1-travel*.78))
	for i in 9:
		var t=fposmod(now*.31+i*.241,1.)
		var a=c+r*Vector2(sin(i*2.22+now*.07)*.87,.96-t*.89)
		glint(a,3.6+3.1*sin(t*PI),alpha(LEMON,sin(t*PI)*.83),.22)
	if travel>.01:draw_arc(c,r*(1.-travel),0,TAU,80,alpha(tint,travel),1.5,true)

func home():
	var h=d.HEROES[app.hero]
	var randhero=app.random_pick
	var title="새로운 만남" if randhero else h.title
	var hero_name="랜덤" if randhero else h.name
	var quote="수호자 %d명 중 누가 기다리고 있을까요?"%d.HEROES.size() if randhero else h.quote
	var en="WISH" if randhero else h.en
	var cast=ar.HEROES+[-1]
	var m=38. if wide else 17.
	var side=clampf(W*.43,465,544) if wide else W-2*m
	var x=W-side-m
	var short=H<800 and not wide
	var bottom=H-(26 if wide else 16)
	var footer=bottom-(78 if wide else 68)
	var nav=footer-65
	var weapon_y=nav-124
	var select_y=weapon_y-110
	var trait_y=select_y-123
	if wide:
		var pane=Rect2(x-23,0,side+23+m,H)
		fill(pane,Color("09132add"))
		bar(pane.position,Vector2(pane.position.x,H),alpha(GOLD,.39))
		bar(pane.position+Vector2(5,0),Vector2(pane.position.x+5,H),alpha(GOLD,.12))
		logo(m,47)
		wallet(x,45)
		for i in 4:roundkey(["achievements","help","full","settings"][i],Vector2(W-m-19-(3-i)*48,45),["trophy","help","expand","cog"][i],18)
		var center=Vector2((x-23)*.5,H*.454)
		var rad=min((x-95)*.47,H*.319)
		showcase(h,center,rad)
		var b=H-118
		rule(m,b-30,x-2*m-20,alpha(GOLD,.36))
		glint(Vector2(m+1,b-30),5,GOLD)
		txt(title,m,b-7,17,tint,600)
		txt(hero_name,m,b+36,41,MILK,800,x-m*2-135,L,true)
		txt(en,m,b+80,16,GOLD,-600)
		if not randhero:
			keycap("wardrobe",Rect2(x-m-137,b+53,113,42),"의상실",0,15,"hang")
		txt(quote,m+face(800).get_string_size(hero_name,L,-1,41).x+24,b+36,16,BLUE,500,max(80,x-2*m-65-face(800).get_string_size(hero_name,L,-1,41).x))
		select_y=116
		weapon_y=select_y+116
		trait_y=weapon_y+152
	else:
		logo(m,32,.83)
		roundkey("achievements",Vector2(W-130,32),"trophy",17)
		roundkey("help",Vector2(W-84,32),"help",17)
		roundkey("settings",Vector2(W-38,32),"cog",17)
		wallet(m,77)
		for j in 3:
			var slot=Vector2(191+43*j,77)
			disk(slot,17,Color("0c1732dd"),alpha(GOLD,.56 if j<p.equipped.size() else .25))
			if j<p.equipped.size():picture(lib.relic(p.equipped[j]),slot,32)
			else:glint(slot,6,SMOKE)
		target("relics",Rect2(171,56,126,42))
		if not randhero:keycap("wardrobe",Rect2(W-m-104,59,104,38),"의상실",0,14,"hang")
		nav=footer-59
		weapon_y=nav-(110 if short else 118)
		select_y=weapon_y-(91 if short else 100)
		trait_y=select_y-(95 if short else 111)
		var rad=min(W*.335,(trait_y-80)*.522)
		var center=Vector2(W*.624,88+(trait_y-85)*.48)
		showcase(h,center,rad)
		txt(title,m,121,14,tint,600,161,L,true)
		txt(hero_name,m,156,37,MILK,900,152,L,true)
		txt(en,m,190,14,GOLD,-700,142,L,true)
		if trait_y>281:body(quote,m,211,121,14,MILK,500)
		fill(Rect2(0,trait_y-10,W,H-trait_y+10),Color("091329ed"))
		rule(0,trait_y-10,W,alpha(GOLD,.55))
		glint(Vector2(W*.5,trait_y-10),6,GOLD)
	# Passive and ultimate
	var passive=h.get("trait")
	var label="균등 추첨" if randhero else passive.name
	var desc="히든 수호자 %d인을 포함해 모두 같은 확률로 만나요. 수호자가 공개될 때 1회 차감됩니다."%(d.HEROES.size()-ar.HEROES.size()) if randhero else passive.text
	var ult=app.bomb_info()
	txt(label,x,trait_y+8,18,tint,800,side*.6)
	if randhero:
		txt("오늘 %d / 3회"%ar.remaining(),x+side*.48,trait_y+8,14,GOLD,700,side*.52,R)
	else:
		var skill="BLOOM   "+ult[0]+"   〉"
		var width=minf(side*.52-19,face(700).get_string_size(skill,L,-1,14).x+1)
		picture(active_seal(),Vector2(x+side-width-16,trait_y+8),22,GOLD)
		txt(skill,x+side-width,trait_y+8,14,GOLD,700,width,R)
	body(desc,x,trait_y+25,side,15 if wide else 14,BLUE,500,21)
	if wide:
		rule(x,trait_y+82,side,LINE)
		body(ult[1] if not randhero else "만남이 끝나면 공격 스타일을 선택하세요.",x,trait_y+94,side,14,BLUE,500,20)
	if not randhero:target("ability",Rect2(x,trait_y-8,side,146 if wide else 68))
	# Crew selector
	txt("수호자",x,select_y-22,16,MILK,800)
	var names=[]
	for index in ar.available_today():names.append(d.HEROES[index].name)
	txt("오늘의 수호자    "+"  ·  ".join(names),x+68,select_y-22,13,BLUE,500,side-68,R)
	var gap=7.
	var sw=(side-gap*(cast.size()-1))/cast.size()
	for i in cast.size():
		var index=cast[i]
		var id="hero/"+str(index)
		var picked=(index==app.hero and not randhero) or (index==-1 and randhero)
		var r=Rect2(x+i*(sw+gap),select_y,sw,sw+14)
		var locked=index>=0 and not ar.available(index)
		border(r,Color("314361") if not picked else Color("345466"),GOLD if picked or active(id) else LINE,4,2 if picked else 1)
		var frame=Rect2(r.position+Vector2(2,2),Vector2(sw-4,sw-5))
		if index>=0:
			crop(lib.actor(index),frame,lib.eyes(index),.445,Color(.54,.57,.69) if locked else Color.WHITE)
			if locked:
				var at=r.position+Vector2(sw-10,10)
				disk(at,10,alpha(INK,.95))
				symbol("lock",at,6,LEMON)
		else:
			crop(lib.get_tex("sigil"),frame,Vector2(.5,.5),.8,alpha(LILAC,.37))
			txt("?",r.position.x,r.position.y+sw*.44,33,MILK,-700,sw,C,true)
		if picked:fill(Rect2(r.position.x,r.end.y-18,sw,18),GOLD)
		txt(d.HEROES[index].name if index>=0 else "랜덤",r.position.x+1,r.end.y-9,12,INK if picked else MILK,700,sw-2,C)
		target(id,r)
	if wide:
		var sy=nav-68
		rule(x,sy-13,side,LINE)
		txt("장착 유물",x,sy+19,14,BLUE,600)
		for j in 3:
			var c=Vector2(x+95+53*j,sy+19)
			disk(c,21,DEEP,alpha(GOLD,.46))
			if j<p.equipped.size():picture(lib.relic(p.equipped[j]),c,39)
			else:glint(c,6,SMOKE)
		txt("최고 기록   "+number(ar.raw.best.get(ar.prefs.mode+"-"+str(app.stage_id),0)) if app.stage_id!=6 else "챌린지   21 STAGE",x+235,sy+19,14,GOLD,700,side-235,R)
		target("relics",Rect2(x,sy-7,243,53))
	if randhero:
		keycap("reset",Rect2(x,weapon_y+5,side,56),"랜덤 횟수 리셋     ·     리셋권 %d장"%p.randomResetTickets,0,17)
		txt("남은 만남이 0회일 때 사용할 수 있어요.",x,weapon_y+87,14,BLUE,500,side,C)
	else:
		for i in 2:
			var r=Rect2(x+i*(side*.5+4),weapon_y,side*.5-4,60 if not short else 52)
			var item=h.weapons[i]
			var id="weapon/"+str(i)
			var picked=i==app.weapon
			border(r,Color("193846") if picked else PAPER,tint if picked else (GOLD if active(id) else LINE),6,1.5)
			txt(item.name,r.position.x+13,r.get_center().y-10,17,tint if picked else MILK,800,r.size.x-45)
			txt(item.tag,r.position.x+13,r.get_center().y+12,13,BLUE,500)
			if picked:glint(Vector2(r.end.x-19,r.get_center().y),7,tint)
			target(id,r)
		body(h.weapons[app.weapon].description,x+2,weapon_y+(58 if short else 66),side-4,14,BLUE,500,20)
	# Management row and launch
	for i in 3:
		var r=Rect2(x+i*(side+8)/3.,nav,(side-16)/3.,47)
		keycap(["relics","shop","library"][i],r,["유물함","상점","도서관"][i],0,16,["relic","bag","book"][i])
	var route=d.DUNGEONS[app.stage_id]
	var rr=Rect2(x,footer,side*.54,bottom-footer)
	border(rr,DEEP,LINE)
	crop(lib.get_tex("worlds",app.stage_id),rr.grow(-1),Vector2(.5,.22),1.,Color(.46,.54,.66))
	fill(rr.grow(-1),Color("05102a58"))
	var diff=d.DIFFICULTIES[ar.MODES.find(ar.prefs.mode)]
	var route_type="챌린지" if app.stage_id==6 else (("주간 이벤트" if wide else "주간") if app.stage_id>6 else "던전")
	txt(route_type+"   /   "+diff.name,rr.position.x+14,rr.get_center().y-14,13,LEMON,700,rr.size.x-(39 if wide else 142),L,true)
	txt(route.name if app.stage_id!=6 else "일곱 하늘",rr.position.x+14,rr.get_center().y+11,21,MILK,800,rr.size.x-40,L,true)
	if not wide:
		var best=number(ar.raw.best.get(ar.prefs.mode+"-"+str(app.stage_id),0))
		var record="최고  "+best if app.stage_id!=6 else "21 STAGE"
		txt(record,rr.end.x-123,rr.get_center().y-14,13,MILK,700,108,R,true)
	symbol("next",Vector2(rr.end.x-18,rr.get_center().y+10 if not wide else rr.get_center().y),10,MILK)
	target("routes",rr)
	var start=Rect2(rr.end.x+10,footer,W-m-rr.end.x-10,rr.size.y)
	keycap("go",start,"출격",1,26)
	symbol("next",Vector2(start.end.x-23,start.get_center().y),11,INK)
	glint(start.position+Vector2(8,4),5.+3*sin(now*2),MILK)

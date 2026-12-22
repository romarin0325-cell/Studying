extends "res://ui/hud.gd"
var panel
var sheet_x
var sheet_y
var sheet_w
var sheet_end
var sheet_bottom
var title
var eyebrow
var sheet_center=225.
var spread=false
var guide=""
var closable=true
var filter_kind="all"
var owned_only=false
var tab_index=0
var shelf=0
var saved_y=0.
var query_word=""
var backup={}
var proposal={}
var next_action=""
var subtitle=""
var tutor_text=""
var lesson={}
var tutor_status=""
var roster=[]
var available_reviews=0
var chosen_costume=""
var search_on=false
var help_start=false


## Wide menus pair the working surface with the object currently being examined.
func chapter(at,w):
	stars()
	var spr=lib.actor(app.hero)
	var h=d.HEROES[app.hero]
	var short_name=h.name
	var line=h.title
	var sub=h.quote
	var accent=Color(h.color)
	var factor=2.24
	match page:
		"library","entry","lecture","tutor","tutor_settings","question","answer":
			h=d.HEROES[0]
			spr=lib.actor(0)
			line="별의 도서관"
			short_name="루미의 노트"
			var learn=p.learning
			sub="정답 %d개    /    학습 %d회    ·    오답장 %d개"%[learn.correct,learn.total,learn.mistakes.size()]
			accent=Color(h.color)
		"relics":
			var candidate=focus if focus else hot
			var relic_id=candidate.get_slice("/",1) if candidate.get_slice("/",0) in ["equip","inspect"] else detail
			if relic_id not in ar.relics:relic_id=p.equipped[0] if p.equipped else p.owned[0]
			var relic=ar.relics[relic_id]
			short_name=relic.name
			spr=lib.relic(relic_id)
			accent=rarity_c(relic.rarity)
			line="유물    ·    "+rarity(relic.rarity)
			sub=relic.text
			factor=1.52
		"wardrobe","tier","shop":
			var c=chosen_costume if page!="shop" else ""
			if not c and page!="wardrobe":
				var row=d.COSTUME_TIERS.filter(func(group):return group.id==detail)
				c=row[0].lineup[0].id if page=="tier" and row else d.COSTUMES[(ar.weekday()+1)%d.COSTUMES.size()].id
			var id=int(ar.outfits[c].hero) if c else selected
			h=d.HEROES[id]
			spr=lib.get_tex("costumes",ar.costume_index[c]) if c else lib.get_tex("heroes",id)
			short_name=ar.outfits[c].name if c else h.name
			line=h.name+"    ·    "+("의상 미리보기" if c else "기본 의상")
			accent=Color(h.color)
			sub=h.quote
		"achievements","routes","record":
			var i=selected if page=="record" else app.stage_id
			var candidate=focus if focus else hot
			if candidate.get_slice("/",0) in ["record","route"]:i=int(candidate.get_slice("/",1))
			var dng=d.DUNGEONS[i]
			spr=lib.get_tex("bosses",i)
			short_name=dng.boss
			line=dng.name+"    /    "+("챌린지" if i==6 else ("주간 이벤트" if i>6 else "일반 던전"))
			sub=dng.intro
			accent=Color(dng.color)
			factor=2.03
	var margin=40.
	var mid=at+Vector2(0,H*.444)
	var r=minf(w*.423,H*.317)
	logo(margin,47)
	astrolabe(mid,r,accent)
	var pos=mid+Vector2(0,4*sin(now*1.38))
	picture(spr,pos+Vector2(0,6),r*factor,Color(.06,.09,.16,.52))
	picture(spr,pos,r*factor)
	rule(margin,H-152,w-2*margin,alpha(accent,.42))
	glint(Vector2(margin,H-152),5,GOLD)
	txt(line,margin,H-123,17,accent,600,w-2*margin)
	txt(short_name,margin,H-78,34,MILK,800,w-2*margin,L,true)
	txt(sub,margin,H-34,16,BLUE,500,w-2*margin)

func prepare(name,eng,foot=71,close=true,width=590):
	title=name
	eyebrow=eng
	closable=close
	spread=wide and not app.running and page in ["ability","routes","record","achievements","library","tutor","tutor_settings","entry","lecture","settings","wardrobe","tier","shop","help","question","answer","relics"]
	var step=clampf((now-enter)*5.6,0.,1.)
	var rise=pow(1.-step,3)*16.
	var w=clampf(W*.479,513,698) if spread else (width if wide else W)
	var x=W-w if spread else (W-w)*.5
	var h=minf(H,{"confirm":604. if proposal.get("tex") else 427.,"reward":377.,"offer":767.,"reveal":763.,"run_items":727.,"challenge":676.,"pause":541. if app.rehearsing else 747.,"ability":751.,"tutor_settings":564.,"record":742.,"entry":652. if list_kind=="vocab" else H,"question":764.,"answer":819.,"result":816.}.get(page,H)) if not spread else H
	var top=(H-h)*.5
	panel=Rect2(x,top,w,h)
	sheet_center=x+w*.5
	if spread:
		chapter(Vector2(x*.5,0),x)
	else:
		fill(Rect2(-2000,-2000,5000,5000),Color("020717bd"))
		if not app.running:stars()
	if h<H:panel.position.y+=rise*(1.-.58*float(wide))
	sheet_x=panel.position.x+19
	sheet_end=panel.end.x-19
	sheet_w=w-38
	sheet_y=panel.position.y+87
	sheet_bottom=panel.end.y-foot
	clip_y0=sheet_y-3
	clip_y1=sheet_bottom
	in_list=true
	border(panel,Color("0b1830"),Color("506784"),10 if h<H else 0)
	if spread:bar(panel.position,Vector2(panel.position.x,H),alpha(GOLD,.39),1.5)
	return sheet_y-scroll+12.

func finish(y,buttons=[],highlight=0):
	in_list=false
	maxscroll=maxf(0.,y+scroll+14-sheet_bottom)
	if scroll>maxscroll:scroll=maxscroll
	var x=sheet_x
	var top=panel.position.y
	var start=sheet_y-4
	var cy=top+42
	# Opaque masks above and below the scroll band keep the header and actions pinned.
	if maxscroll>0. or top==0.:
		fill(Rect2(panel.position.x,-2000,panel.size.x,2001+top),Color("070f22"))
		fill(Rect2(panel.position.x,panel.end.y-1,panel.size.x,2000),Color("070f22"))
	fill(Rect2(panel.position.x+1,top+.5,panel.size.x-2,start-top),Color("111f39"))
	fill(Rect2(panel.position.x+1,sheet_bottom,panel.size.x-2,panel.end.y-sheet_bottom),Color("0d1930"))
	rule(panel.position.x,top+.5,panel.size.x,LINE)
	rule(panel.position.x,panel.end.y-.5,panel.size.x,LINE)
	rule(sheet_x,start,sheet_w,alpha(GOLD,.38))
	glint(Vector2(sheet_end-2,start),4.5,GOLD)
	var offset=0
	if closable:
		roundkey("back",Vector2(x+19,cy),"back",18)
		offset=53
	txt(eyebrow,x+offset,cy-15,13,GOLD,-600,sheet_w-offset-40)
	txt(title,x+offset,cy+12,24,MILK,800,sheet_w-offset)
	if maxscroll>0:
		var l=sheet_bottom-start-16
		var hh=maxf(36,l*l/(l+maxscroll))
		fill(Rect2(sheet_end+9,start+9,2,l),LINE)
		fill(Rect2(sheet_end+9,start+9+(l-hh)*scroll/maxscroll,2,hh),GOLD)
	if buttons:
		rule(sheet_x,sheet_bottom,sheet_w,LINE)
		var w=(sheet_w-9*(buttons.size()-1))/buttons.size()
		for i in buttons.size():
			var btn=buttons[i]
			keycap(btn[0],Rect2(sheet_x+i*(w+9),sheet_bottom+11,w,48),btn[1],1 if i==highlight else 0,16)
	
func visible_y(y,h):
	return y+h>=clip_y0-50 and y<=clip_y1+50

func head(y,s,note_text=""):
	if visible_y(y,38):
		txt(s,sheet_x,y+18,16,GOLD,800,sheet_w*.72)
		if note_text:txt(note_text,sheet_x+sheet_w*.37,y+18,13,BLUE,500,sheet_w*.63,R)
	return y+39

func item(y,id,label,descr="",tex=null,side="",c=GOLD,chosen=false,height=76):
	if not visible_y(y,height):return y+height+8
	var r=Rect2(sheet_x,y,sheet_w,height)
	var left=sheet_x+14
	var sy=height*.5+y
	border(r,Color("193649") if chosen else (Color("1e3050") if active(id) else PAPER),c if chosen or active(id) else LINE)
	if tex:
		var dim=minf(height-6,76)
		picture(tex,Vector2(sheet_x+dim*.5+7,sy),dim)
		left=sheet_x+dim+12
	if id!="" and not side:symbol("next",Vector2(sheet_end-19,sy),9,c)
	if side:txt(side,sheet_end-103,sy,14,c,700,90,R)
	var space=sheet_end-left-(105 if side else (42 if id else 12))
	txt(label,left,sy-(12 if descr else 0),17,MILK,700,space)
	if descr:txt(descr,left,sy+13,14,BLUE,500,space)
	target(id,r)
	return y+height+8

func prose(y,s,px=16,c=BLUE):
	return body(s,sheet_x+2,y,sheet_w-4,px,c,500)+10

func paragraph(y,name,copy,co=GOLD):
	var rows=lines_for(copy,15,500,sheet_w-25)
	var h=48+rows.size()*23
	if visible_y(y,h):
		fill(Rect2(sheet_x,y,sheet_w,h),PAPER)
		fill(Rect2(sheet_x,y,3,h),co)
		txt(name,sheet_x+13,y+20,16,co,800,sheet_w-24)
		body(copy,sheet_x+13,y+36,sheet_w-25,15,MILK,500,23)
	return y+h+10

func tabs(y,rows,pick,prefix):
	var step=(sheet_w+6.)/rows.size()
	for i in rows.size():
		keycap(prefix+"/"+str(i),Rect2(sheet_x+i*step,y,step-6,45),rows[i],2 if i==pick else 0,14)
	return y+57

func route_page():
	var y=prepare("목적지","Flight chart")
	y=tabs(y,["쉬움","보통","어려움","심연"],ar.MODES.find(ar.prefs.mode),"mode")
	var tickets=1 if ar.prefs.mode in ["easy","normal"] else 2
	y=prose(y,"주간 첫 클리어 시 유물 뽑기권 %d장  ·  월요일 0시 갱신"%tickets,14)
	for i in [0,1,2,3,4,5,6,ar.event()]:
		if i==0:y=head(y,"일반 던전","각 3스테이지")
		if i==6:y=head(y,"챌린지","7개 던전 연속 · 유물 최대 9개")
		if i>6:y=head(y,"이번 주의 하늘","주간 이벤트")
		var entry=d.DUNGEONS[i]
		var chosen=app.stage_id==i
		var h=132 if chosen else 86
		var id="route/"+str(i)
		if visible_y(y,h):
			var rect=Rect2(sheet_x,y,sheet_w,h)
			border(rect,DEEP,GOLD if chosen or active(id) else LINE,7,1.7)
			crop(lib.get_tex("worlds",i),Rect2(sheet_x+2,y+2,sheet_w-4,81),Vector2(.5,.23),1.,Color(.46,.54,.69))
			fill(Rect2(sheet_x+2,y+2,sheet_w-4,81),Color("07102b58"))
			picture(lib.get_tex("bosses",i),Vector2(sheet_x+45,y+42),83)
			txt(entry.name if i!=6 else "일곱 하늘",sheet_x+94,y+23,19,MILK,800,sheet_w-196,L,true)
			var rec=ar.raw.best.get(ar.prefs.mode+"-"+str(i),0)
			txt("최고   "+number(rec) if i!=6 else "마도제국부터 천계의 계단까지",sheet_x+94,y+52,13,BLUE,600,sheet_w-183,L,true)
			var done=p.claims.has(ar.monday()+":"+str(min(i,7)))
			txt("수령 완료" if done else "보상 가능",sheet_end-93,y+22,13,MINT if not done else BLUE,600,79,R,true)
			if chosen:symbol("check",Vector2(sheet_end-27,y+55),11,GOLD)
			if chosen:body(entry.mechanic if i!=6 else "생명·봄·화력을 이어가며 마지막 하늘까지 도전해요.",sheet_x+12,y+85,sheet_w-24,13,MILK,500,19)
			target(id,rect)
		y+=h+9
	finish(y,[["home","선택 완료   ·   "+(d.DUNGEONS[app.stage_id].name if app.stage_id!=6 else "챌린지")]])

func art_index(id):
	return ar.relics.keys().find(id)
func rarity(r):
	return {"normal":"일반","rare":"레어","epic":"에픽"}[r]
func rarity_c(r):
	return {"normal":BLUE,"rare":MINT,"epic":LILAC}[r]
func relic_copy(r,challenge=false):
	if challenge:return {"resurgence":"생명 전부 회복 · 파워 최대","miracle":"봄 5 획득 · 파워 최대","origin":"파워 1 증가","clover":"피격 1회를 막는 보호막 생성 · 중첩 불가"}.get(r.id,r.text)
	return r.text

func relic_row(y,r,id,side="",selected2=false,challenge=false):
	var desc=relic_copy(r,challenge)
	var rows=lines_for(desc,14,500,sheet_w-96)
	var h=max(77,43+rows.size()*21)
	var col=rarity_c(r.rarity)
	if visible_y(y,h):
		var rect=Rect2(sheet_x,y,sheet_w,h)
		border(rect,Color("1b3544") if selected2 else PAPER,col if selected2 or active(id) else LINE)
		picture(lib.relic(r.id),Vector2(sheet_x+38,y+h*.5),61,Color.WHITE if id or selected2 else Color(.6,.65,.8))
		txt(r.name,sheet_x+79,y+21,16,MILK,800,sheet_w-216)
		txt(rarity(r.rarity)+("   ·   "+side if side else ""),sheet_end-134,y+21,13,col,700,121,R)
		body(desc,sheet_x+79,y+36,sheet_w-96,14,BLUE,500,21)
		target(id,rect)
	return y+h+8

func relics_page():
	var y=prepare("유물함","Relics    ·    %d / %d"%[p.owned.size(),ar.relics.size()])
	y=head(y,"장착    %d / 3"%p.equipped.size(),"선택하면 해제")
	var sw=(sheet_w+8)/3.
	for i in 3:
		var r=Rect2(sheet_x+sw*i,y,sw-8,98)
		var id=p.equipped[i] if i<p.equipped.size() else ""
		border(r,DEEP,GOLD if id else LINE)
		if not id:glint(r.get_center(),12,SMOKE)
		else:
			picture(lib.relic(id),r.get_center()-Vector2(0,11),63)
			txt(ar.relics[id].name,r.position.x+5,y+79,14,MILK,700,r.size.x-10,C)
			target("equip/"+id,r)
	y+=111
	y=tabs(y,["전체","보유","일반","레어","에픽"],tab_index,"relic_tab")
	for r in ar.relics.values():
		var owned=r.id in p.owned
		var worn=r.id in p.equipped
		if tab_index==1 and not owned:continue
		if tab_index>=2 and r.rarity!=["normal","rare","epic"][tab_index-2]:continue
		y=relic_row(y,r,"equip/"+r.id if owned else "inspect/"+r.id,"장착 중" if worn else ("보유" if owned else "미보유"),worn)
	finish(y,[["home","장착 완료"],["draw","유물 뽑기   × %d"%p.tickets.size()]],1 if p.tickets else 0)

func shop_page():
	var y=prepare("별빛 상점","Dream exchange")
	y=item(y,"","꿈의결정","유물 · 의상 중복 획득, 업적, 오답 복습",lib.get_tex("shopItems",0),number(p.dreamShards),MINT,false,78)
	y=head(y,"교환소","보유한 티켓이 먼저 사용됩니다")
	y=item(y,"buy/artifact","유물 뽑기권","보유 %d장"%p.tickets.size(),lib.get_tex("shopItems",1),"결정  5")
	y=item(y,"buy/reset","랜덤 리셋권","보유 %d장"%p.randomResetTickets,lib.get_tex("shopItems",2),"결정  1")
	if p.randomResetTickets:y=item(y,"reset","리셋권 사용","오늘 만남 %d회 남음"%ar.remaining(),null,"사용",MINT,false,60)
	y=head(y,"의상 컬렉션","%d / %d"%[p.costumesOwned.size(),d.COSTUMES.size()])
	for i in 4:
		var t=d.COSTUME_TIERS[i]
		y=item(y,"tier/"+t.id,t.name+(" 선택권" if i==3 else " 의상"),"%d종 중 직접 선택"%t.lineup.size() if t.id=="miracle" else "%d종 균등 추첨"%t.lineup.size(),lib.get_tex("costumeTickets",i),"티켓  × %d"%p.costumeTickets[t.id] if p.costumeTickets[t.id]>0 else "결정  %d"%t.cost,GOLD,false,81)
	y=prose(y,"얻은 의상은 바로 착용해요. 중복 의상은 꿈의결정 3개로 돌려드려요.",14)
	finish(y,[["relics","유물함"],["wardrobe","의상실"]],-1)
	
func costume_tile(y,c,id,side,chosen):
	var cr=ar.costume_index[c.id]
	return item(y,id,c.name,d.HEROES[int(c.hero)].name,lib.get_tex("costumes",cr),side,MINT if chosen else GOLD,chosen,83)

func wardrobe_page():
	var y=prepare("의상실","Atelier   ·   %d / %d"%[p.costumesOwned.size(),d.COSTUMES.size()])
	var h=selected
	var worn=p.costumesEquipped.get(str(h),"")
	var c=chosen_costume
	var tex=lib.get_tex("heroes",h) if not c else lib.get_tex("costumes",ar.costume_index[c])
	var owned=not c or c in p.costumesOwned
	var name=d.HEROES[h].name
	y=tabs(y,ar.HEROES.map(func(idx):return d.HEROES[idx].name),ar.HEROES.find(h),"outfit_hero")
	var size2=clampf(H*.36,237,369) if not spread else 0.
	var mid=Vector2(sheet_center,y+size2*.5)
	var fx=now-changed
	if not spread:
		astrolabe(mid,size2*.49,Color(d.HEROES[h].color))
		picture(tex,mid+Vector2(0,sin(now*1.8)*3),size2*1.10)
		if fx<.68 and fx>=0:picture(lib.get_tex("wardrobeFx"),mid,size2,alpha(Color.WHITE,.78*sin(PI*fx/.68)))
	elif fx<.68 and fx>=0:
		picture(lib.get_tex("wardrobeFx"),Vector2(panel.position.x*.5,H*.444),H*.74,alpha(Color.WHITE,.68*sin(PI*fx/.68)))
	y+=size2+4
	y=head(y,name+"   ·   "+(ar.outfits[c].name if c else "기본 의상"),"능력치 동일")
	y=item(y,"outfit/","기본 의상",name,lib.get_tex("heroes",h),"착용 중" if not worn else "보유",MINT,c=="",70)
	for outfit in d.COSTUMES:
		if outfit.hero==h:y=costume_tile(y,outfit,"outfit/"+outfit.id,"착용 중" if worn==outfit.id else ("보유" if outfit.id in p.costumesOwned else "미보유"),c==outfit.id)
	finish(y,[["shop","상점"],["wear" if owned else "tier/"+ar.outfits[c].tier,"착용하기" if owned else "얻는 방법"]],1)
	
func tier_page():
	var tier=d.COSTUME_TIERS.filter(func(z):return z.id==detail)[0]
	var pick=tier.id=="miracle"
	var y=prepare(tier.name+(" 선택권" if pick else " 의상"),"Costume collection")
	var count=tier.lineup.size()
	y=prose(y,"원하는 의상 한 벌을 직접 고르세요." if pick else "의상을 누르면 크게 볼 수 있어요. 한 벌당 %s 확률입니다."%(("%d%%"%roundi(100./count)) if 100%count==0 else "1/%d"%count),15)
	y=prose(y,"획득 시 자동 착용  ·  중복 시 꿈의결정 3개 환급",14,GOLD)
	var cols=3 if spread and pick else 2
	var cell_w=(sheet_w+10.)/cols
	var cell_h=clampf(cell_w+20.,201,260)
	var scale_factor=minf(cell_w-20.,cell_h-66)
	var base=lib.get_tex("worlds",[0,3,5,1][d.COSTUME_TIERS.find(tier)])
	for i in count:
		var c=tier.lineup[i]
		var py=y+cell_h*(i/cols)
		if not visible_y(py,cell_h-10):continue
		var r=Rect2(sheet_x+cell_w*(i%cols),py,cell_w-10,cell_h-10)
		var pos=r.position
		var hero=d.HEROES[int(c.hero)]
		var id=("choose/" if pick else "preview/")+c.id
		var chosen=pick and chosen_costume==c.id
		var focused=active(id) or chosen
		var shade=Color(hero.color).lerp(GOLD,.29)
		var tex=lib.get_tex("costumes",ar.costume_index[c.id])
		var edge=GOLD if chosen else (shade if focused else LINE)
		var stageH=r.size.y-54.
		border(r,Color("16273f") if not focused else DEEP.lerp(shade,.21),edge,6,2.2 if focused else 1.)
		var backing=Rect2(pos.x+3,pos.y+3,r.size.x-6,stageH-2)
		crop(base,backing,Vector2(.5,.28+fmod(.158*i,.54)),.82,Color(.39,.42,.56))
		fill(backing,alpha(DEEP,.46))
		var mid=Vector2(r.get_center().x,pos.y+stageH*.53)
		var size2=scale_factor*1.13
		var radius=stageH*.46
		disk(mid,radius,alpha(shade,.065),alpha(shade,.35))
		halo(mid,radius,alpha(shade,.36))
		for j in 4:
			var a=PI*.5*j+.21*now
			glint(mid+Vector2.from_angle(a)*radius,3.,alpha(GOLD,.85),a)
			draw_arc(mid,radius*.927,a+.13,a+1.24,14,alpha(shade,.45),1.,true)
		var progress=pow(1.-clampf((now-enter-i*.025)*5.,0.,1.),3)
		var at=mid+Vector2(0,progress*11+(2.5*sin(now*2) if focused else 0))
		picture(tex,at+Vector2(0,3),size2,alpha(DEEP,.63))
		picture(tex,at,size2,alpha(Color.WHITE,1.-progress*.69))
		var own=c.id in p.costumesOwned
		var badge=Vector2(r.end.x-24,py+21)
		if chosen:
			disk(badge,14,GOLD)
			symbol("check",badge,8,INK)
		else:
			if own:
				disk(badge,13,DEEP,MINT)
				symbol("check",badge,7,MINT)
		rule(pos.x+7,py+stageH,r.size.x-14,alpha(edge,.88))
		txt(c.name,pos.x+10,r.end.y-36,18,MILK,800,r.size.x-20)
		txt(hero.name,pos.x+10,r.end.y-15,13,shade,700,r.size.x*.53)
		txt("선택" if chosen else ("보유" if own else "미보유"),pos.x+r.size.x*.54,r.end.y-15,13,GOLD if chosen else (MINT if own else BLUE),600,r.size.x*.46-10,R)
		target(id,r)
	y+=cell_h*ceili(count/float(cols))
	var cost="티켓 1장" if p.costumeTickets[detail] else "꿈의결정 %d개"%tier.cost
	finish(y,[["pay","%s   ·   %s"%[cost,(ar.outfits[chosen_costume].name+" 선택" if chosen_costume else "의상을 선택하세요") if pick else "1회 뽑기"]]])


func shelf_refresh():
	available_reviews=ar.reviewable().size()
	var rows=p.learning.mistakes if list_kind=="mistakes" else ar.books[list_kind]
	roster=[]
	for i in rows.size():
		var row=rows[i]
		if query_word:
			var cols={"vocab":["w","m","tw","tm"],"collocation":["expression","meaning"],"grammar":["title","content"],"mistakes":["prompt","answer","id"]}[list_kind]
			var query2=query_word.to_lower()
			if not row is Dictionary or not cols.any(func(k):return str(row.get(k,"")).to_lower().contains(query2)):continue
		roster.append(i)
	shelf=clampi(shelf,0,max(0,(roster.size()-1)/30))

func book_row(y,e,index):
	var words=list_kind=="vocab"
	var label=e.w if words else e.expression
	var desc=e.m if words else e.meaning
	var pair=e.tw+"   ·   "+e.tm if words and e.get("tw") else ""
	var width=sheet_w-48.
	var h=46+lines_for(desc,15,500,width).size()*21
	if pair:h+=lines_for(pair,14,500,width).size()*20+3
	var code="entry/"+str(index)
	if visible_y(y,h):
		var r=Rect2(sheet_x,y,sheet_w,h)
		fill(r,Color("1e3252") if active(code) else PAPER)
		fill(Rect2(sheet_x,y,3,h),MINT if active(code) else GOLD)
		txt(label,sheet_x+14,y+20,17,LEMON,700,width)
		symbol("next",Vector2(sheet_end-18,r.get_center().y),9,BLUE)
		var next=body(desc,sheet_x+14,y+34,width,15,MILK,500,21)
		if pair:body(pair,sheet_x+14,next+3,width,14,BLUE,500,20)
		target(code,r)
	return y+h+8

func library_page():
	var learning=p.learning
	var y=prepare("별의 도서관","Library   ·   정답 %d / %d    ·    강의 %d / %d"%[learning.correct,learning.total,learning.read.size(),ar.books.grammar.size()])
	y=tabs(y,["단어","숙어","문법","오답장"],["vocab","collocation","grammar","mistakes"].find(list_kind),"shelf")
	keycap("search",Rect2(sheet_x,y,sheet_w-100,43),"검색   ·   "+(query_word if query_word else "단어와 해설 찾기"),0,14)
	keycap("unsearch",Rect2(sheet_end-92,y,92,43),"지우기" if query_word else "%d개"%roster.size(),0,14)
	y+=54
	var mistakes=list_kind=="mistakes"
	var summary="오늘 보상 완료" if learning.get("reviewRewardDate")==ar.today() else "첫 복습 시 꿈의결정 1개"
	y=item(y,"tutor" if available_reviews else "","루미의 개인 과외",summary if available_reviews else "오답이 생기면 함께 복습해요.",lib.get_tex("heroes",0),"오답 %d개"%available_reviews if available_reviews else "",MINT,false,67)
	if mistakes:
		if learning.mistakes:
			keycap("clear_mistakes",Rect2(sheet_x,y,sheet_w,39),"오답장 비우기",3,14)
			y+=49
	if not roster:y=prose(y,"표시할 내용이 없어요. 검색어나 탭을 바꿔 보세요.")
	var pages=max(1,(roster.size()+29)/30)
	var count=min(30,roster.size()-shelf*30)
	if pages>1:y=pager(y,pages)
	for n in count:
		var i=roster[n+30*shelf]
		var e=learning.mistakes[i] if mistakes else ar.books[list_kind][i]
		match list_kind:
			"grammar":y=item(y,"lecture/"+str(i),"%02d   %s"%[i+1,e.title],"%d문항"%e.quizzes.size(),null,"읽음" if e.id in learning.read else "읽기",MINT,false,67)
			"mistakes":
				if not ar.valid_mistake(e):
					var legacy=str(e.get("id","")) if e is Dictionary else str(e)
					y=item(y,"old_record/"+str(i),"이전 오답 기록   "+legacy,"다시 풀 수 있는 보기가 없어요.",null,"관리",SMOKE)
					continue
				var msg2=e.prompt+"\n정답   "+e.answer
				var b=y
				y=paragraph(y,str(n+30*shelf+1)+"    "+kind_name(e.kind),msg2)
				target("mistake/"+str(i),Rect2(sheet_x,b,sheet_w,y-b-8))
			_:y=book_row(y,e,i)
	if pages>1:y=pager(y,pages)
	finish(y,[["home","출격 준비"],["practice" if not mistakes or available_reviews else "","오답 복습" if mistakes else "연습 문제"]],1)
	
func pager(y,pages):
	keycap("prev" if shelf>0 else "",Rect2(sheet_x,y,84,40),"이전",0,14)
	txt("%d   /   %d"%[shelf+1,pages],sheet_x,y+20,14,BLUE,700,sheet_w,C)
	keycap("next" if shelf<pages-1 else "",Rect2(sheet_end-84,y,84,40),"다음",0,14)
	return y+50

func entry_page():
	var e=ar.books[list_kind][selected]
	var words=list_kind=="vocab"
	var y=prepare("단어 카드" if words else "숙어 카드","Lexicon")
	y=head(y,"%03d"%(selected+1))
	txt(e.w if words else e.expression,sheet_x,y+29,34,MILK,800,sheet_w)
	y=prose(y+72,e.m if words else e.meaning,18,MINT)
	if words and e.get("tw"):y=paragraph(y+10,"혼동하기 쉬운 단어",e.tw+"   ·   "+e.tm)
	elif not words:
		var examples=e.quizzes if e.get("quizzes") else [e]
		for entry in examples:
			y=paragraph(y,"예문",RegEx.create_from_string("_{2,}").sub(entry.question,entry.answer,true)+"\n"+str(entry.get("translation","")))
	finish(y,[["back","목록"],["study","문제 풀기"]],1)

func lecture_page():
	var l=ar.books.grammar[selected]
	var y=prepare("루미의 문법 노트","Lecture    %02d"%[selected+1])
	y=item(y,"",l.title,"문법 · %d문항"%l.quizzes.size(),lib.get_tex("heroes",0))
	y=prose(y+7,l.content,17,MILK)
	if resume_page=="library":finish(y,[["back","목록"],["study","문제 풀기"]],1)
	else:finish(y,[["back","문제로 돌아가기" if resume_page=="question" else "풀이로 돌아가기"]])

func kind_name(kind):return {"vocab":"단어","collocation":"숙어","grammar":"문법","mistakes":"오답"}[kind]

func tutor_page():
	var y=prepare("루미의 개인 과외","Rumi    ·    Study room")
	y=item(y,"tutor_settings","루미 선생님","내장 해설 사용" if not app.tutor.online else app.tutor.model_name(),lib.get_tex("heroes",0),"과외 설정",MINT)
	y=paragraph(y,"단어를 다시 읽어 보세요" if q.kind=="vocab" else "문제를 다시 읽어 보세요",q.prompt)
	var pick=q.get("selectedAnswer")
	var wrong="고른 답   "+pick+"\n" if pick is String and pick.strip_edges() else ""
	y=paragraph(y,"틀린 문장을 찾는 문제" if lesson.get("correction") else "답 확인",wrong+("문제가 있는 문장   " if lesson.get("correction") else "정답   ")+q.answer,MINT)
	for row in lesson.get("cards",[]):y=paragraph(y,row[0],row[1],LILAC)
	if tutor_text:y=prose(y+4,tutor_text,16,MILK)
	elif not lesson.get("correction") and (q.kind!="vocab" or not lesson):
		y=prose(y+4,q.get("explanation",""),16,MILK)
	if q.get("lectureId") and ar.lecture(q.lectureId):
		var l=ar.lecture(q.lectureId)
		y=item(y,"related",l.title,"연결된 강의",null,"읽기")
		y=prose(y,l.content,15,MILK)
	var tip={"vocab":"뜻을 먼저 떠올리고, 헷갈린 단어와 어떻게 다른지 비교해 보세요.","collocation":"완성 문장을 읽으며 정답 앞뒤에 함께 쓰인 표현을 기억해 보세요.","grammar":"정답을 문장에 넣고 관련 강의에서 그 답을 뒷받침하는 규칙을 찾아보세요."}
	y=paragraph(y,"다시 기억하기",tip[q.kind],LILAC)
	if app.tutor.online:y=item(y,"ask_tutor","AI 해설 요청",tutor_status if tutor_status else "선택한 문항만 사용",null,"요청")
	y=prose(y,"설명을 읽었다면 같은 문제에 다시 도전하세요. 맞힌 문제는 오답장에서 사라집니다.",14)
	y=item(y,"remove_mistake","이 오답 지우기","",null,"삭제",ROSE,false,52)
	finish(y,[["next_mistake","다른 오답"],["retry_mistake","다시 풀기"]],1)
	
func offer_page():
	var g=app.game
	var name="퀴즈에 도전할까요?"
	var subtitle2="Learning bonus"
	var text=""
	var desc=""
	var skip="건너뛰기"
	match task:
		"revive":
			name="다시 일어설까요?"
			subtitle2="Continue   ·   %d"%g.reviveRemaining
			var life=g.maxLife if not g.challenge and "resurgence" in g.artifacts else min(2,g.maxLife)
			text="문법 문제를 맞히면 생명 %d개로 부활해요."%life
			if not g.challenge and "miracle" in g.artifacts:text+=" 봄 5개도 회복해요."
			if not g.challenge and ("resurgence" in g.artifacts or "miracle" in g.artifacts):text+=" 화력이 최대가 됩니다."
			desc="이번 출격에 남은 기회  %d회"%g.reviveRemaining
			skip="그만하기"
		"stage":
			subtitle2="Stage    %02d   /   03"%(g.room+1)
			if g.room<2:text="맞히면 생명 1개나 봄 1개를 회복해요."
			elif g.challenge and g.stageIndex<6:text="맞히면 유물 세 개 중 하나를 고를 수 있어요. 이번 챌린지에서만 함께합니다."
			else:text="맞히면 지금까지 쌓은 점수의 10%를 더 받아요."
			desc="건너뛰어도 기본 보상과 진행은 유지돼요."
		"unlock","unlock_go":
			name=d.HEROES[app.hero].name+"   ·   오늘의 동료"
			text="오늘은 쉬는 수호자예요. 문법 문제를 맞히면 자정까지 함께 날 수 있어요."
			desc="오늘의 수호자는 문제 없이 출격할 수 있어요."
			skip="돌아가기"
		"draw":
			name="유물 뽑기"
			text="맞히면 이번 뽑기의 레어 확률이 15%에서 30%로, 에픽 확률이 1%에서 2%로 올라갑니다."
			desc="건너뛰면 기본 확률로 한 번 뽑아요. 중복은 일반 1개, 레어 3개, 에픽 5개의 결정으로 돌아옵니다."
			skip="바로 뽑기"
	var y=prepare(name,subtitle2,71,task in ["unlock","unlock_go","draw"])
	var mid=Vector2(sheet_center,y+125)
	halo(mid,160,alpha(tint,.52))
	astrolabe(mid,105,tint)
	picture(lib.get_tex("shopItems",1) if task=="draw" else lib.actor(app.hero),mid,193 if task=="draw" else 238)
	y+=254
	y=paragraph(y,kind_name(list_kind)+" 퀴즈",text,MINT)
	y=prose(y,desc,15)
	if task=="stage":y=prose(y,"생명  %d / %d      봄  %d / %d      화력  P%d"%[g.player.lives,g.maxLife,g.bombs,g.maxBombs,g.power],15,GOLD)
	finish(y,[["skip",skip],["accept","퀴즈 도전"]],1)

func question_page(solved):
	var name=kind_name(q.kind)+" 퀴즈"
	if solved:name="정답이에요!" if answer.correct else "다시 살펴볼까요?"
	var y=prepare(name,"Lesson  ·  "+("Review" if task=="review" else "Question"),71 if solved else 22,false)
	var lec=ar.lecture(q.get("lectureId"))
	if lec:y=item(y,"related",lec.title,"연결된 문법 강의",lib.get_tex("heroes",0),"읽기",MINT,false,63)
	y=prose(y+18,q.prompt,21,MILK)+12
	for i in q.options.size():
		var option=q.options[i]
		var id="answer/"+str(i)
		var correct=option==q.answer
		var pick=solved and answer.pick==option
		var c=MINT if solved and correct else (ROSE if pick else BLUE)
		var h=maxf(56,27+23*lines_for(option,16,600,sheet_w-74).size())
		var rect=Rect2(sheet_x,y,sheet_w,h)
		border(rect,Color("17414a") if solved and correct else (Color("46253c") if pick else PAPER),c if (solved and correct) or pick or active(id) else LINE)
		txt(String.chr(65+i) if i<26 else str(i+1),sheet_x+13,y+27,18,c,-700,25,C)
		body(option,sheet_x+49,y+14,sheet_w-74,16,MILK,600,23)
		if not solved:target(id,rect)
		y+=h+9
	if solved:
		if lesson.get("correction"):
			y=paragraph(y+4,"어색한 문장을 고쳐 쓰면",lesson.correction,MINT)
		else:y=paragraph(y+4,"해설",q.get("explanation",q.answer))
		if not answer.correct:
			for row in lesson.get("cards",[]):
				if row[0] in ["답을 고르는 단서","빈칸을 채운 문장","고른 뜻과 연결되는 단어"]:
					y=paragraph(y,row[0],row[1],LILAC)
		if answer.reward:y=prose(y,"오늘의 오답 복습 보상    꿈의결정 +1",15,MINT)
	finish(y,[["continue","계속"]] if solved else [])

func collection_page():
	var y=prepare("심연의 기록","Achievements     %02d / %d"%[p.achievementClaims.size(),d.ACHIEVEMENTS.size()])
	y=prose(y,"각 던전을 심연으로 처음 클리어하면 꿈의결정 3개를 받습니다. 천계의 계단은 챌린지 마지막에 만나요.",15)
	for a in d.ACHIEVEMENTS:
		var done=a.id in p.achievementClaims
		var n=int(a.dungeon)
		var desc=""
		var count=0
		for k in p.clears:
			if k.ends_with(":"+str(n)):count+=1
		desc="조합별 클리어   %d"%count
		y=item(y,"record/"+str(n),d.DUNGEONS[n].name,desc,lib.get_tex("bosses",n),"달성  +3" if done else "미달성",MINT if done else SMOKE,done)
	finish(y,[["home","돌아가기"]])

func record_page():
	var route=d.DUNGEONS[selected]
	var y=prepare(route.name,"Clear history")
	for i in 4:
		var key=ar.MODES[i]
		var names=[]
		for h in d.HEROES.size():
			for w in 2:
				if p.clears.has("%d:%d:%s:%d"%[h,w,key,selected]):names.append(d.HEROES[h].name+"  /  "+d.HEROES[h].weapons[w].name)
		y=paragraph(y,d.DIFFICULTIES[i].name+("   ·   최고 "+number(ar.raw.best.get(key+"-"+str(selected),0)) if selected!=6 else ""),"\n".join(names) if names else "아직 클리어 기록이 없어요.")
	finish(y,[["back","돌아가기"]])


func help_page():
	var h=d.HEROES[app.hero]
	var ult=app.bomb_info()
	var y=prepare("플레이 방법","Flight guide",71,not help_start)
	y=item(y,"",h.name,h.title,lib.actor(app.hero))
	y=paragraph(y,"작은 코어를 지키세요","공격은 자동이에요. 전장 아무 곳에서나 끌면 움직인 만큼 따라가요. 머리와 옷은 맞아도 괜찮아요. 빨간 코어에 적탄이 닿지 않게 하세요.")
	y=paragraph(y,"BLOOM    ·    "+ult[0],ult[1]+" 이동 중 다른 손가락으로 눌러도 돼요.",MINT)
	y=paragraph(y,h.get("trait").name,h.get("trait").text)
	y=paragraph(y,"성장과 스침","P 아이템으로 화력을 5단계까지 올려요. 카오스카니발을 제외하고 전장 위쪽 32%에 들어가면 아이템이 모여요. 탄을 스치거나 연속으로 적을 쓰러뜨리면 점수가 올라갑니다.")
	y=paragraph(y,"세 번의 스테이지","첫 스테이지의 엘리트, 다음 관문의 중간 보스, 마지막 보스의 세 페이즈를 클리어하세요. 페이즈 제한 시간 안에 피격 없이 격파하면 퍼펙트! 봄을 써도 괜찮아요.")
	if OS.has_feature("mobile"):
		y=paragraph(y,"손끝으로 조작해요","손가락을 조금씩 끌면 좁은 탄 사이를 통과하기 쉬워요. 오른쪽 위의 정지 버튼이나 기기의 뒤로 가기를 누르면 멈춰요. 다른 앱으로 이동해도 전투가 멈춰요.")
	else:
		y=paragraph(y,"키보드와 터치","이동   방향키 / WASD / 드래그\n정밀 이동   Shift     봄   Space\n일시정지   Esc / P     전체 화면   F11\n메뉴   Tab · 방향키 / Enter / Esc\n목록 스크롤   Page Up / Page Down / Home / End")
	y=paragraph(y,"게임패드","왼쪽 스틱 또는 방향 패드로 이동해요. LB나 RB를 누르면 정밀 이동, A나 X는 봄, Y는 유물 확인, Start는 일시정지예요. 메뉴에서는 A로 선택하고 B로 돌아가요. LB와 RB로 수호자나 목록을 넘겨요. 글자 입력은 키보드가 필요해요.")
	y=paragraph(y,"기록과 주간 보상","생명을 모두 잃으면 문법 문제로 부활에 도전할 수 있어요. 진행 중인 전투는 저장되지 않아요. 주간 첫 클리어는 월요일 자정에 갱신돼요.")
	finish(y,[["drill_in","조작 연습"],["help_ok","출격하기" if help_start else "확인"]],1)

func ability_page():
	var h=d.HEROES[app.hero]
	var y=prepare(h.name,"Guardian profile")
	y=paragraph(y,h.title,h.description)
	for item2 in h.weapons:y=paragraph(y,item2.name+"   /   "+item2.tag,item2.description)
	y=paragraph(y,h.get("trait").name,h.get("trait").text,MINT)
	var ult=app.bomb_info()
	var cy=y+20
	y=paragraph(y,"BLOOM   ·   "+ult[0],ult[1],tint)
	if visible_y(cy-15,30):picture(active_seal(),Vector2(sheet_end-22,cy),28,tint)
	finish(y,[["back","확인"]])

func pause_page():
	var g=app.game
	if app.rehearsing:
		var py=prepare("조작 연습","Flight school",71,false,479)
		py=item(py,"",g.hero.name,g.hero.weapons[g.weaponIndex].name,lib.actor(g.heroIndex))
		py=paragraph(py,"기록 없는 연습","기본 장비와 보통 난이도로 진행해요. 생명과 봄은 자동으로 채워져요. 점수, 보상, 랜덤 만남 횟수에는 영향이 없어요.",MINT)
		py=item(py,"settings","설정","소리와 연출 조정")
		py=item(py,"drill_again","처음부터 연습","이동부터 다시 연습합니다.")
		finish(py,[["drill_out","연습 종료"],["resume","계속하기"]],1)
		return
	var y=prepare("일시정지","Paused   ·   %02d / %02d"%[g.stageIndex*3+g.room+1 if g.challenge else g.room+1,21 if g.challenge else 3],71,false,478)
	y=item(y,"",g.stage.name,g.dungeon.name+"    /    "+number(g.score),lib.actor(g.heroIndex))
	y=paragraph(y,"재시작 안내","처음부터 다시 시작하면 챌린지 도중 획득한 유물이 사라지고 첫 던전부터 시작해요." if g.challenge else "처음부터 다시 시작하면 이 던전의 첫 스테이지부터 시작해요.")
	y=item(y,"run_items","함께하는 유물","이번 출격에 적용되는 효과",null,"%d개"%g.artifacts.size(),MINT)
	y=item(y,"settings","설정","음향 · 연출 · 진동" if OS.has_feature("mobile") else "음향 · 연출 · 전체 화면")
	y=item(y,"restart","처음부터","출격을 다시 시작합니다")
	y=item(y,"leave","출격 준비로","현재 전투 진행은 사라져요")
	finish(y,[["resume","계속하기"]])

func rank_emblem(center,grade,t):
	var a=clampf(t*6.,0.,1.)
	if a<=.01:return
	var anim=1.-pow(1.-clampf(t*4.9,0.,1.),3.)
	var r=46*(1.+(1.-anim)*.69-.054*sin(anim*PI))
	var c={"S":GOLD,"A":MINT,"B":LILAC}.get(grade,GOLD)
	var enamel=Color("492035") if grade=="S" else INK
	var at=center-Vector2(0,13.*(1.-anim))
	halo(at,r*2.41,alpha(c,.55*a))
	for side in [-1,1]:
		var u=Vector2(side,.0)
		var delta=Vector2(0,1)
		var p2=at+u*r*.55
		poly([p2,p2+u*r*.73+delta*r*1.12,p2+u*r*.17+delta*r*.93,p2-u*r*.11+delta*r*1.32,p2-u*r*.59+delta*r*.33],alpha(c,a))
		poly([p2,p2+u*r*.63+delta*r*1.02,p2+u*r*.15+delta*r*.87,p2-u*r*.10+delta*r*1.21,p2-u*r*.42+delta*r*.33],alpha(enamel,a))
	for i in 12:
		var angle=TAU*i/12.-.31*(1.-anim)
		var v=Vector2.from_angle(angle)*r
		var h=v.orthogonal()
		poly([at+v*1.08,at+v*.81+h*.34,at+v*.73,at+v*.81-h*.34],alpha(c,a))
	disk(at,r*.98,alpha(enamel,a),alpha(c,a),1.5)
	disk(at,r*.88,alpha(DEEP,.52*a),alpha(c,.78*a),1.3)
	txt(grade,at.x-r,at.y+2,1.24*r,alpha(c,a),-800,r*2,C)
	glint(at-Vector2(0,r*.97),9.,alpha(MILK,a))
	for side in [-1,1]:
		for i in 6:
			var v=Vector2(side*cos(.29+i*.18),sin(.29+i*.18))*r
			var ray=v.orthogonal()*side
			var origin=at+v*1.06
			poly([origin,origin+v*.11-ray*.14,origin+v*.17-ray*.31,origin-ray*.14],alpha(c,a))
	var s=clampf(t*2.4-.55,0.,1.)
	var u=Vector2.from_angle(-2.11+2.6*s)
	glint(at+u*r*.91,4+sin(PI*s)*13,alpha(MILK,a))
	if ar.prefs.effects:
		for i in 22:
			var v=Vector2.from_angle(i*TAU/22.+.27*anim)
			var p2=at+v*r*(1.+(.9+.35*sin(i*121))*clampf(1.-pow(1.-clampf(1.55*t,0.,1.),2.),0.,1.))
			bar(p2,p2+v*(4+float(i%3)*3),alpha(c,(1.-s)*a),1.4)

func recap_line(y,k,val,grade=false):
	txt(k,sheet_x+9,y,15,BLUE,600,sheet_w*.53)
	txt(val,sheet_x+sheet_w*.55,y,16,GOLD if grade else MILK,800,sheet_w*.45-9,R)
	return y+25

func result_page():
	var g=app.game
	var win=result.won
	var title2=("일곱 하늘 완주!" if g.challenge else "던전 클리어") if win else "다음엔 닿을 거예요"
	var y=prepare(title2,"Flight report    ·    "+d.DIFFICULTIES[ar.MODES.find(g.mode)].name,71,false)
	var center=Vector2(sheet_center,y+79)
	var elapsed=maxf(0.,now-enter)
	var u=1.-pow(1.-clampf(elapsed*1.9,0.,1.),3)
	var scenic=Rect2(sheet_x,y,sheet_w,162)
	crop(lib.get_tex("worlds",g.stageIndex),scenic,Vector2(.5,.245),.93,Color(.53,.6,.76))
	var fog=Color("0b1830")
	facets([scenic.position,Vector2(scenic.end.x,y),scenic.end,Vector2(sheet_x,y+162)],[alpha(fog,.22),alpha(fog,.13),fog,fog])
	rule(sheet_x,y,sheet_w,alpha(GOLD,.37))
	if win and ar.prefs.effects:
		for i in 42:
			var t=fposmod(i*.317+elapsed*.25,1.)
			var v=Vector2(9+fposmod(i*57.1+14*sin(t*4.+i),sheet_w-18),9+t*139.)
			glint(scenic.position+v,1.6+float(i%4),alpha([MILK,GOLD,tint][i%3],sin(PI*t)),i+elapsed)
	var avatar=center-Vector2(48 if win else 0,(10 if win else 2)*sin(u*PI))
	halo(avatar,132,alpha(tint,.55))
	picture(lib.actor(app.hero),avatar,196*(.88+.12*u))
	if win:rank_emblem(center+Vector2(101,-2),g.rank,elapsed-.286)
	txt(number(lerpf(0,g.score,1.-pow(1.-clampf(elapsed*1.3,0,1),3))),sheet_x,y+192,41,MILK,900,sheet_w,C)
	y+=233
	if not g.challenge and g.score>result.best:
		for side in [-1,1]:
			var at=Vector2(sheet_center+side*78,y)
			glint(at,5,GOLD)
			bar(at+Vector2(side*7,0),at+Vector2(side*64,0),alpha(GOLD,.55))
		txt("NEW RECORD",sheet_x,y,16,GOLD,-700,sheet_w,C)
	else:
		txt("최고 기록   "+number(result.best) if not g.challenge else "C H A L L E N G E",sheet_x,y,15,BLUE,600 if not g.challenge else -600,sheet_w,C)
	y+=24
	var rows=[["도달",("%d / %d"%[g.stageIndex*3+g.room+1 if g.challenge else g.room+1,21 if g.challenge else 3])],["최고 콤보",number(g.bestCombo)],["스침",number(g.graze)],["퍼펙트",str(int(g.stats.spellsCaptured))],["격파",number(g.kills)],["피격",number(g.stats.deaths)]]
	rule(sheet_x,y,sheet_w)
	for k in 6:
		var x=sheet_x+k%3*sheet_w/3.
		var top=y+k/3*60.
		var width=sheet_w/3.
		txt(rows[k][0],x,top+16,14,BLUE,600,width,C)
		txt(rows[k][1],x,top+40,19,MILK,800,width,C)
		if k%3!=2:bar(Vector2(x+width,top+9),Vector2(x+width,top+51),alpha(LINE,.64))
	y+=120.
	rule(sheet_x,y,sheet_w)
	y+=21.
	if win or g.challenge:
		y=recap_line(y,"보스 시간 보너스","+"+number(g.timeBonus))
		y=recap_line(y,"랭크 보너스","+"+number(g.rankBonus))
		y=recap_line(y,"마지막 퀴즈","+"+number(g.scoreBonus))
		y=recap_line(y,"퍼펙트 합계","+"+number(g.spellBonusTotal),true)
		y+=3
	else:
		y=recap_line(y,"함께한 수호자",g.hero.name)
		y=recap_line(y,"사용한 무기",g.hero.weapons[g.weaponIndex].name)
		y=recap_line(y,"사용한 봄",str(int(g.stats.bombs))+"회")
		y+=8
	if win:
		var reward=("이번 주 첫 클리어! 유물 뽑기권 %d장"%result.count if result.count else "이번 주 보상은 이미 받았어요.")+("  심연 업적  +%d 결정"%result.shards if result.shards else "")
		if not result.get("saved",true):y=paragraph(y,"기록 보호","저장할 수 없어 클리어 기록과 보상을 반영하지 못했습니다.",ROSE)
		else:y=paragraph(y,"클리어 보상",reward,MINT)
	else:
		var tip="적탄은 수호자 중앙의 작은 점에 닿을 때만 피해를 줘요. 몸과 날개를 스쳐도 괜찮아요."
		if g.bombs>0:tip="이번 전투에서 봄이 %d개 남았어요. 탄을 피하기 어려울 땐 미리 봄을 사용해 보세요."%g.bombs
		elif g.boss:tip=g.dungeon.mechanic
		y=paragraph(y,"다음 출격을 위한 기록",tip,MINT)
	if g.challenge:y=item(y,"run_items","함께한 유물","이번 챌린지의 장비",null,"%d개"%g.artifacts.size())
	finish(y,[["home","출격 준비"],["restart","다시 출격"]],1)

func run_items():
	var g=app.game
	var y=prepare("함께하는 유물","Loadout    ·    %d / %d"%[g.artifacts.size(),9 if g.challenge else 3])
	for id in g.artifacts:y=relic_row(y,ar.relics[id],"","적용 중",true,g.challenge)
	if g.artifacts.is_empty():y=prose(y,"장착한 유물이 없습니다.")
	finish(y,[["back","돌아가기"]])
	
func reward_page():
	var g=app.game
	var y=prepare("무엇을 회복할까요?","Recovery",20,false,470)
	y=item(y,"heal_life","생명 1 회복","최대 %d개"%g.maxLife,lib.get_tex("relics",2),"%d / %d"%[g.player.lives,g.maxLife])
	y=item(y,"heal_bomb","봄 1 회복","최대 %d개"%g.maxBombs,lib.get_tex("relics",4),"%d / %d"%[g.bombs,g.maxBombs])
	finish(y)

func challenge_page():
	var g=app.game
	var y=prepare("유물을 선택하세요","Challenge   ·   Reward",22,false)
	y=prose(y,"이번 챌린지에서만 함께하는 유물입니다. 보유 목록에 추가되지는 않아요.")
	for id in proposal.ids:y=relic_row(y,ar.relics[id],"take/"+id,"선택",false,true)
	finish(y)
	
func random_page():
	var h=d.HEROES[app.hero]
	var y=prepare(h.name,"Secret wish" if h.get("hidden") else "New encounter")
	var mid=Vector2(sheet_center,y+102)
	astrolabe(mid,91,tint)
	picture(lib.actor(app.hero),mid,206)
	y+=207
	y=prose(y,h.description)
	for i in 2:
		var w=h.weapons[i]
		y=item(y,"weapon/"+str(i),w.name,w.tag,null,"선택" if i==app.weapon else "변경",MINT,i==app.weapon,61)
	y=prose(y,h.weapons[app.weapon].description,14)
	y=paragraph(y,h.get("trait").name,h.get("trait").text)
	y=paragraph(y,app.bomb_info()[0],app.bomb_info()[1])
	finish(y,[["home","돌아가기"],["random_go","함께 출격"]],1)
	
func setting_page():
	var y=prepare("설정","Preferences")
	for k in ["sound","music","shake","effects","vibration"]:
		var desc={"sound":"전체 소리","music":"배경 음악","shake":"카메라 흔들림","effects":"빛 번짐과 장식 입자","vibration":"모바일 진동"}[k]
		y=item(y,"toggle/"+k,desc,"",null,"켜짐" if ar.prefs[k] else "꺼짐",MINT if ar.prefs[k] else SMOKE,ar.prefs[k],53)
	if not OS.has_feature("mobile"):y=item(y,"full","전체 화면 전환","",null,"F11",GOLD,false,54)
	y=item(y,"notice","제작 및 사용권","Astral Bloom    ·    Godot 4.8",null,"보기",GOLD,false,67)
	if not app.running:
		y=head(y,"기록 관리")
		y=prose(y,"출격 중인 전투를 제외한 설정·학습·최고 기록·캠페인을 자동 저장해요. 웹판의 astral-bloom-v1 전체 JSON과 호환됩니다.",14)
		if ar.error:y=paragraph(y,"기록 보호",ar.error,ROSE)
		if not ar.locked:y=item(y,"backup","백업 내보내기","JSON 전체 복사 · 앱 보관함에 저장" if OS.has_feature("mobile") else "JSON 확인 · 전체 복사 · 파일 생성")
		y=item(y,"restore","백업 복원","전체 JSON 붙여넣기 · 복원 전 미리보기")
		if ar.directory and FileAccess.file_exists(ar.directory+"/astral-bloom-v1.json.bak"):y=item(y,"rollback","자동 백업 복원","직전 저장본을 미리 봅니다")
		if ar.locked:y=item(y,"new_record","새 기록으로 시작","읽지 못한 파일은 별도로 보존합니다.",null,"확인",GOLD)
	finish(y,[["back","확인"]])
	
func confirm_page():
	var y=prepare(proposal.name,"Confirm",71,true,470)
	if proposal.get("tex"):
		var at=Vector2(sheet_center,y+127)
		astrolabe(at,113,GOLD)
		picture(proposal.tex,at,233)
		y+=264
	y=prose(y,proposal.copy,17,MILK)
	if proposal.get("hint"):y=prose(y,proposal.hint,15,GOLD)
	finish(y,[["back","취소"],[proposal.go,proposal.btn]],1)
	
func reveal_page():
	var r=shown.item
	var is_skin=shown.has("skin")
	var col=Color(d.HEROES[int(r.hero)].color).lerp(MINT,.27) if is_skin else rarity_c(r.rarity)
	var y=prepare("의상 획득" if is_skin else "유물 획득","Dream exchange",71,false)
	var at=Vector2(sheet_center,y+166)
	var elapsed=now-enter
	var k=clampf(elapsed/.55,0,1)
	var t=1+2.7*pow(k-1,3)+1.7*pow(k-1,2)
	var bright=pow(1-clampf((elapsed-.27)*2.9,0,1),3) if ar.prefs.effects else 0.
	var box=Rect2(sheet_x,y,sheet_w,352)
	var back=lib.get_tex("worlds",3 if is_skin else 0)
	crop(back,box,Vector2(.5,.35),.87,Color(.37,.43,.58))
	var base=Color("0b1830")
	var top=box.position
	var right=Vector2(box.end.x,box.position.y)
	var left=Vector2(box.position.x,box.end.y)
	facets([top,right,box.end,left],[alpha(base,.4),alpha(base,.46),base,base])
	halo(at,220,alpha(col,.27+.43*bright))
	for i in 28:
		var a=TAU*i/28.+elapsed*.069+.14*(1.-k)
		var v=Vector2.from_angle(a)
		var rise=7*sin(float(i)*17+elapsed*2)
		var h=(172+rise*1.4)*(.55+k*.45)
		var end=at+v*h
		var range2=5.+sin(i*4.21)*4
		facets([at+v*35.,end+v.orthogonal()*range2,end-v.orthogonal()*range2],[alpha(col,.20+.18*bright),alpha(col,0.),alpha(col,0.)])
		glint(end,3.1+2.3*cos(now*2.4+i*.9),alpha(GOLD,.48+.24*sin(i)),a)
	astrolabe(at,136,col)
	var tex=lib.get_tex("costumes",ar.costume_index[r.id]) if is_skin else lib.relic(r.id)
	var sz=(329 if is_skin else 211)*t
	picture(tex,at+Vector2(0,4),sz,alpha(DEEP,.84))
	picture(tex,at+Vector2(0,sin(now*1.98)*3),sz,Color(1+bright,1+bright,1+bright,1))
	if ar.prefs.effects:
		for i in 24:
			var delta=Vector2.from_angle(TAU*i/24.+.38*k)
			var spot=at+delta*(168*k+18*sin(i*2.4))
			glint(spot,(1.-k)*12+2.6,alpha(col,1.-k*.47))
			if k<1:bar(spot,spot-delta*29,alpha(MILK,1-k),1.7)
	var duplicate=shown.duplicate
	var state="보유 중" if duplicate else "NEW"
	var banner_y=y+328
	rule(sheet_x,banner_y,sheet_w,alpha(GOLD,.64))
	var center=Vector2(sheet_center,banner_y)
	var ribbon=Rect2(center-Vector2(57,15),Vector2(114,30))
	for side in [-1,1]:
		var loc=center+Vector2(86*side,0)
		glint(loc,7,GOLD)
		gem(loc+Vector2(side*14,0),1.5,3.7,GOLD)
	border(ribbon,GOLD if not duplicate else INK,GOLD,8.,1.1)
	txt(state,center.x-53,center.y,15,GOLD if duplicate else INK,700 if duplicate else -800,106,C)
	y+=384
	txt(r.name,sheet_x,y,29,MILK,800,sheet_w,C)
	y+=41
	txt(d.HEROES[int(r.hero)].name+"    ·    바로 착용했어요" if is_skin else rarity(r.rarity),sheet_x,y,17,col,700,sheet_w,C)
	y+=30
	if not is_skin:y=body(r.text,sheet_x+12,y,sheet_w-24,16,BLUE,500,23.,true)+9
	if duplicate:y=body("꿈의결정 %d개를 돌려받았어요."%shown.refund,sheet_x+3,y,sheet_w-6,16,GOLD,700,22.,true)
	y+=19
	var left_half=sheet_w*.5
	rule(sheet_x,y,sheet_w,LINE)
	y+=31
	txt("의상 컬렉션" if is_skin else "유물 도감",sheet_x+6,y,15,BLUE,600,left_half*.62)
	txt("%d / %d"%[p.costumesOwned.size(),d.COSTUMES.size()] if is_skin else "%d / %d"%[p.owned.size(),ar.relics.size()],sheet_x+left_half*.54,y,16,MILK,800,left_half*.39,R)
	bar(Vector2(sheet_center,y-10),Vector2(sheet_center,y+10),LINE)
	picture(lib.get_tex("shopItems",0),Vector2(sheet_center+28,y),29)
	txt("꿈의결정",sheet_center+48,y,15,BLUE,600,77)
	txt(number(p.dreamShards),sheet_center+113,y,16,GOLD,800,left_half-120,R)
	finish(y+32,[["shop" if is_skin else "relics","확인"]])


func tutor_settings():
	var y=prepare("루미 과외 설정","Private lesson")
	y=paragraph(y,"내장 해설 사용","고른 뜻과 연결되는 단어, 다른 예문과 문법 단서를 보여 줍니다. 교재가 바뀐 오답은 저장된 해설을 사용해요.",MINT)
	if not app.tutor.online:y=prose(y,"이 빌드는 외부 전송을 막아 두었습니다. 온라인 AI 설명과 API 키 설정은 비활성 상태입니다.",15,GOLD)
	else:
		y=tabs(y,["Neon","Hydrogen","Lite"],app.tutor.model,"model")
		y=item(y,"key","개인 API 키","입력한 키는 진행 기록과 따로 관리해요.",null,"변경" if app.tutor.secret else "입력")
		y=item(y,"remember_key","이 기기에서 기억","별도 로컬 파일에 평문 저장",null,"켜짐" if app.tutor.keep else "꺼짐")
		y=item(y,"forget","연결 해제","저장한 개인 키 삭제")
	finish(y,[["back","돌아가기"]])

func pages():
	match page:
		"routes":route_page()
		"ability":ability_page()
		"relics":relics_page()
		"shop":shop_page()
		"tier":tier_page()
		"wardrobe":wardrobe_page()
		"achievements":collection_page()
		"record":record_page()
		"library":library_page()
		"entry":entry_page()
		"lecture":lecture_page()
		"tutor":tutor_page()
		"tutor_settings":tutor_settings()
		"offer":offer_page()
		"question":question_page(false)
		"answer":question_page(true)
		"reward":reward_page()
		"run_items":run_items()
		"challenge":challenge_page()
		"pause":pause_page()
		"result":result_page()
		"settings":setting_page()
		"help":help_page()
		"random":random_page()
		"confirm":confirm_page()
		"reveal":reveal_page()

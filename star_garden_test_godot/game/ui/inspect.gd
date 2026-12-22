extends "res://ui/sheet.gd"
## Live numbers come from the combat and progression modules. The full
## description and training previews use the same numeric replacements.
const Astrolabe=preload("res://ui/astrolabe.gd")
const Doll=preload("res://ui/figure.gd")
const B=P.Battle
var item
var ent
var hero_key=""
var rarity_color
var k=1.
var base_multiplier=1.
var draft=false
var relic_mode=false
var stats
var figure
var ring_center=Vector2.ZERO
var stat_start=.0
var next_guardian
var guardian_label
var shown_bond=-1
var shown_partner=false

func build():
	if page_id=="relic_info":
		bonus()
		return
	hero_key=vm.id
	relic_mode=page_id=="relic"
	item=P.R[hero_key] if relic_mode else P.H[hero_key]
	ent=p.relics[hero_key] if relic_mode else p.heroes[hero_key]
	rarity_color=A.GRADE[item.rarity]
	draft=vm.get("draft",false)
	if not relic_mode:
		k=P.special_multiplier(ent.enhance) if ent.owned else 1.
		stats=B.scaled_tokens(hero_key,k)
		base_multiplier=P.hero_multiplier(ent,p.beds)*(1.+P.collection_bonus(p.relics))
	match page_id:
		"hero":hero()
		"forms":forms()
		"relic":relic()
	if vm.get("pop",false):
		vm.pop=false
		sparkle(body,ring_center,rarity_color,1.62)
		if is_instance_valid(figure) and figure.has_method("hop"):figure.hop()

func uncovered():
	# A gift or a partner choice can change the detail beneath the sheet.
	if page_id!="hero" or draft or not ent.owned:return
	if shown_partner!=(p.partner==hero_key) or shown_bond!=p.heroes[hero_key].bond:
		refresh()

func hero():
	shown_bond=ent.bond
	shown_partner=p.partner==hero_key
	frame(item.name,item.title,585,915,{"outside":true})
	hero_stage()
	if ent.owned and not draft:upgrade()
	var price="별빛 %d"%item.skill.cost+(" 이상" if item.skill.type=="starfall" else "")
	if item.skill.get("goldCost",0)>0:price+="   골드 %d"%item.skill.goldCost
	insight("필살기",item.skill.name,replace_tokens(item.skill.text,stats.skill,true),GOLD,price)
	insight("특성","",replace_tokens(item.trait.text,stats.trait,true),SKY)
	if hero_key=="miracle_larva":row_button("forms","미라클라바의 네 형태",show_sheet.bind("forms",{"id":hero_key}),"royal","aura")
	if ent.owned and not draft:
		var c=click(body,Rect2(0,y,bw,79),"bond",show_sheet.bind("bond",{"id":hero_key}),"velvet")
		var story=P.stories[hero_key]
		txt(c,"호감도 %d"%ent.bond,Rect2(14,10,85,24),16,ROSE,750,LEFT)
		bond_strip(c,Rect2(100,10,minf(bw-145,242),23),ent.bond)
		txt(c,story.title,Rect2(14,36,bw-67,29),17,CREAM,730,LEFT)
		icon(c,"next",bw-21,40,19,WHEAT)
		y+=90
	stat_block()
	if draft:
		primary("드래프트로 돌아가기")
	elif ent.owned:
		var on=shown_partner
		actions(["team","편성",show_sheet.bind("formation"),"button","edit"],["partner","지금 파트너" if on else "파트너로",null if on else partner,"jade" if on else "gold","check" if on else "heart"])
	else:
		var banner="season" if item.hidden else "normal"
		primary("수호자 소환" if item.hidden else "일반 소환",app.go.bind("summon",{"banner":banner},true),"find","gold","summon")
	end()

func hero_stage():
	var h=clampf(bw*.55,200.,262.)
	var area=layer(body,Rect2(0,y,bw,h),true)
	var panel=Rect2(0,0,bw,h)
	var swatch=Color(item.color)
	var mix=rarity_color.lerp(swatch,.47)
	var anchor=Vector2(bw*.273,h*.50)
	ring_center=area.position+anchor
	block(area,panel,Color("f4f8ff").lerp(mix,.45) if sunlit else mix.darkened(.74))
	cover(area,"eyes-"+hero_key,panel,Vector2(.41,.48),Color(.69,.84,1.,.24))
	gradient(area,panel,[Color("ffffff00"),Color("f8f5ed21"),Color("fffcf0ed"),Color("fffdf8ff")] if sunlit else [Color("04173312"),Color("07152968"),Color("071730e7"),Color("071730e7")],true,[0.,.35,.65,1.])
	gradient(area,panel,[Color("fffffe1e"),Color("e3eeff28"),Color("c9deef96")] if sunlit else [Color("020e2000"),Color("0413291c"),Color("040f26aa")])
	decor(area,h,mix,anchor)
	figure=Doll.new().configure(area,hero_key,Rect2(7,18,bw*.51,h-33),reduced)
	var icon_hit=click(area,Rect2(0,0,bw*.51,h),"gesture",figure.hop)
	icon_hit.no_zoom=true
	var left=bw*.535
	var width=bw-left-11
	var cx=left+width*.5
	var badge_size=minf(65.,h*.28)
	badge(area,item.rarity,left,22,badge_size)
	if ent.owned and ent.enhance:txt(area,"+"+str(ent.enhance),Rect2(left+badge_size+7,22,width-badge_size-9,badge_size*.58),23,rarity_color,765,LEFT)
	elif P.away(p,hero_key):txt(area,"파견 중",Rect2(left+badge_size+6,22,width-badge_size-10,badge_size*.58),16,SKY,680,LEFT)
	var start=22+badge_size*.58+7
	txt(area,item.role,Rect2(left,start,width,27),17,CREAM,725,LEFT)
	txt(area,P.glossary.SHAPE_TEXT.get(item.shape,item.shape)+"   ·   사거리 %d"%item.range,Rect2(left,start+27,width,24),15,MUTE,570,LEFT)
	if ent.owned or draft:
		var cp=P.combat_power(hero_key,ent if ent.owned else {"owned":true,"enhance":0},p.beds,P.collection_bonus(p.relics))
		txt(area,"전투력" if ent.owned else "용병 전투력",Rect2(left+1,h-84,width,24),15,rarity_color,680,LEFT)
		txt(area,fmt(cp),Rect2(left,h-60,width,43),32,GOLD,820,LEFT,"body",1)
	else:
		var word="수호자 소환 전용" if item.hidden else "일반 소환에서 만나요"
		tag(area,Rect2(left,h-67,width,37),word,rarity_color,15)
	y+=h+13
	if item.hidden and not ent.owned and not draft:
		var current=P.calendar(now)
		next_guardian=current.periods.guardian.end
		if current.guardian==hero_key:
			guardian_label=prose(duration(next_guardian-now)+" 후 수호자 교대",GOLD,16)
		prose("다음 등장   "+guardian_times(hero_key)+"   KST",MUTE,15)

func second():
	if next_guardian!=null:
		if now>=next_guardian:refresh()
		elif guardian_label:guardian_label.text=duration(next_guardian-now)+" 후 수호자 교대"

func decor(area,h,tone,anchor):
	var n=minf(bw*.48,h*.92)
	haze(area,anchor.x,anchor.y,n*1.64,n*1.64,Color(tone,.46))
	haze(area,anchor.x,h*.918,n*1.24,n*.19,Color(tone,.54))
	var ring=place(area,Astrolabe.new(),A.center(anchor,n))
	ring.set_ring(Day.text(tone).lerp(tone,.26) if sunlit else tone,2.2,reduced,1.,.79)
	for j in 6:
		var at=anchor+Vector2.from_angle(PI/3.*j+.39)*n*.465
		glint(area,at.x,at.y,11+j%3*2,Color(CREAM,.82),1.+j*.23)
	for edge_ in [1.,h-2.]:
		gradient(area,Rect2(0,edge_,bw,1.),[Color(tone,.24),tone,Color(tone,.35)],true)

func upgrade():
	var lv=ent.enhance
	var need=P.relic_cost(item.rarity,lv) if relic_mode else P.duplicate_cost(lv)
	var can=ent.copies>=need
	var row=plate(body,Rect2(0,y,bw,76),"dark")
	var a="Lv. %d   →   %d"%[lv+1,lv+2] if relic_mode else "강화  +%d   →   +%d"%[lv,lv+1]
	var w=bw-136
	txt(row,a,Rect2(13,9,w*.7,26),17,CREAM,730,LEFT)
	txt(row,"%s / %s"%[fmt(ent.copies),fmt(need)],Rect2(15+w*.593,11,w*.412,23),14,AQUA if can else MUTE,670,RIGHT)
	meter(row,Rect2(14,47,w,9),float(ent.copies)/need,AQUA if can else SKY)
	btn(row,Rect2(bw-111,11,101,54),"enhance","강화",enhance if can else null,"gold" if can else "off",18,"up",null if can else MUTE)
	y+=87

func enhance():
	var r=act("enhance",{"id":hero_key,"kind":"relic" if relic_mode else "hero"})
	if r.ok:
		app.cue("enhance")
		vm.pop=true
		refresh()
		if app.base.page_id in ["collection","home"]:app.refresh(app.base)

func insight(label,title,text,color,cost=""):
	var box=plate(body,Rect2(0,y,bw,95),"plate",{"trim":Color(color,.34)})
	var cost_w=clampf(A.measure(cost,14,695)+6,68.,bw*.36)
	tag(box,Rect2(12,11,65,27),label,color,14)
	if title:txt(box,title,Rect2(86,9,bw-cost_w-104,31),18,CREAM,745,LEFT)
	if cost:txt(box,cost,Rect2(bw-cost_w-11,10,cost_w,28),14,color,695,RIGHT)
	var t=rich(box,text,14,49,bw-27,16,WHITE,535)
	box.size.y=t.position.y+t.size.y+13
	y+=box.size.y+9.

func partner():
	if act("partner",{"id":hero_key}).ok:
		close_sheet()
		note("파트너   ·   "+item.name)

func toggle_stats():
	vm.details=not vm.get("details",false)
	var next=refresh()
	if vm.details and next:next.scroll_host.set_deferred("scroll_vertical",int(next.stat_start))

func stat_block():
	stat_start=y
	var opened=vm.get("details",false)
	var controls=click(body,Rect2(0,y,bw,51),"stats",toggle_stats,"tab")
	icon(controls,"sword",26,25,28)
	txt(controls,"능력치 자세히",Rect2(49,0,bw-89,51),17,CREAM,740,LEFT)
	icon(controls,"minus" if opened else "plus",bw-24,25,20,GOLD)
	y+=62
	if not opened:return
	var damage=item.damage*base_multiplier if ent.owned else item.damage
	combat_stats(item,damage)
	if ent.owned:
		power("기본 공격력",_compact(item.damage))
		power("강화 +%d"%ent.enhance,"× %.2f"%P.enhance_multiplier(ent.enhance))
		power("용기의 장미 Lv.%d"%p.beds.rose,"× %.2f"%(1.+P.bed_effect("rose",p.beds.rose)))
		power("유물 수집 보너스","× %.3f"%(1.+P.collection_bonus(p.relics)))
		line(body,4,y,bw-8,Color(MUTE,.44))
		space(6)
		power("원정 시작 공격력","%.1f"%damage,GOLD)
		space(7)
	var notes="강화마다 기본 공격력 +5%."
	if hero_key=="storm_sage":notes+=" 5단계마다 즉사율을 0.1%p 올려요."
	elif stats.skill or stats.trait:notes+=" 5단계마다 민트색 수치가 10%씩 올라요."
	prose(notes+" 전투 중에는 성급과 훈련, 오라, 유물 효과가 더해집니다.",MUTE,15)

func combat_stats(h,damage):
	var w=(bw-15.)*.25
	var shape=P.glossary.SHAPE_TEXT.get(h.shape,h.shape)
	var labels=["공격력","공격 주기","사거리","공격"]
	var values=["%.1f"%damage,"%.2f초"%(h.interval+P.F.ATTACK_WINDUP),_compact(h.range),shape]
	for i in 4:
		var t=plate(body,Rect2(i*(w+5),y,w,70),"dark")
		txt(t,labels[i],Rect2(5,7,w-10,23),14,MUTE,555)
		txt(t,values[i],Rect2(4,29,w-8,32),18,WHITE,725)
	y+=82

func power(label,value,ink=WHITE):
	txt(body,label,Rect2(6,y,bw*.59,32),16,MUTE,565,LEFT)
	txt(body,value,Rect2(bw*.58,y,bw*.42-6,32),17,ink,710,RIGHT)
	y+=35

func forms():
	frame("네 가지 형태","미라클라바",610,870,{"icon":"spark"})
	for key in P.F.MIRACLE_FORMS:
		var form=P.F.MIRACLE_FORMS[key]
		var stage=layer(body,Rect2(0,y,bw,109))
		haze(stage,58,55,148,148,Color(Color(form.color),.39))
		art(stage,A.figure(key),Rect2(4,3,105,101))
		txt(stage,form.name,Rect2(122,15,bw-130,32),21,CREAM,730,LEFT)
		txt(stage,"공격력 %.1f   ·   %.2f초"%[form.damage*base_multiplier,form.interval+P.F.ATTACK_WINDUP],Rect2(122,49,bw-126,25),16,WHITE,610,LEFT)
		txt(stage,"%s   ·   사거리 %d"%[P.glossary.SHAPE_TEXT[form.shape],form.range],Rect2(122,74,bw-126,24),15,MUTE,570,LEFT)
		y+=118
		var text=form.trait.text
		if key=="miracle_wing":text=text.replace("20%p","[color=#78f8e0]"+_compact(20.*k)+"%p[/color]")
		elif key=="abyss_wing":text=text.replace("25%","[color=#78f8e0]"+_compact(minf(80.,25.*k))+"%[/color]")
		y+=rich(body,text,4,y,bw-9,16).size.y+9
		divider()
	primary("돌아가기")
	end()

func relic():
	var lv=P.relic_level(ent) if ent.owned else 1
	var worn=hero_key in p.equipped
	var full=p.equipped.size()>=3
	frame(item.name,"유물",562,754,{"icon":"relic"})
	var h=clampf(bw*.5,188.,235.)
	var area=layer(body,Rect2(0,y,bw,h),true)
	var w=bw*.53
	ring_center=Vector2(bw*.27,y+h*.49)
	var tone=rarity_color
	gradient(area,Rect2(0,0,bw,h),[Color("c8dcf2").lerp(tone,.35),Color("fffbf0")] if sunlit else [tone.darkened(.74),DEEP],true)
	decor(area,h,tone,Vector2(bw*.27,h*.5))
	var atlas=item.get("atlas","relics-v2")
	var tex=A.frame(atlas,item.icon)
	figure=art(area,tex,Rect2(14,17,w-28,h-34))
	var label="장착 중" if worn else "보유 중" if ent.owned else "유물 소환에서 획득"
	badge(area,item.rarity,w+8,h*.5-68,55)
	txt(area,"Lv. %d"%lv if ent.owned else "미보유",Rect2(w+9,h*.5-28,bw-w-21,41),25,CREAM,770,LEFT)
	txt(area,label,Rect2(w+9,h*.5+21,bw-w-22,28),17,AQUA if worn else MUTE,670,LEFT)
	y+=h+13
	insight("장착 효과","",relic_text(hero_key,lv,true),GOLD)
	if ent.owned:
		var tokens=relic_tokens(hero_key,lv)
		if tokens:
			var after=relic_tokens(hero_key,lv+1)
			var lines_=[]
			for i in tokens.size():lines_.append(str(tokens[i][1])+" → "+str(after[i][1]))
			prose("Lv.%d   ·   "%(lv+1)+"   ·   ".join(lines_),AQUA,16,MID,630)
		upgrade()
		var score=P.relic_points(hero_key,ent)
		choice_row("bonus","유물 수집 보너스","이 유물의 수집 점수   "+_compact(score),show_sheet.bind("relic_info"),false,"relic")
		if full and not worn:
			primary("장착 칸 교체하기",show_sheet.bind("formation",{"tab":"relic","weekly":true}),"replace","teal","edit")
		else:primary("장착 해제" if worn else "장착",equip,"equip","button" if worn else "gold","minus" if worn else "plus")
	else:primary("유물 소환하러 가기",app.go.bind("summon",{"banner":"relic"},true),"find","gold","summon")
	end()

func equip():
	if act("equip",{"id":hero_key}).ok:
		var on=hero_key in p.equipped
		vm.pop=on
		refresh()
		if app.base.page_id in ["collection","home"]:app.refresh(app.base)
		if on:app.cue("equip")

func bonus():
	frame("유물 수집 보너스","모든 동료 공격력",536,667,{"icon":"relic"})
	var points=P.collection_points(p.relics)
	var value=P.collection_bonus(p.relics)*100.
	var box=plate(body,Rect2(0,y,bw,119),"velvet")
	txt(box,"+%.1f%%"%value,Rect2(0,8,bw,58),40,GOLD,810)
	txt(box,"수집 점수  "+_compact(points),Rect2(6,69,bw-12,31),17,WHITE,695)
	y+=143
	prose("유물을 보유하거나 강화하면 장착 여부에 관계없이 공격력이 오릅니다. 장착한 세 개는 원정에 고유 효과도 더해요.",CREAM,17)
	divider()
	section("한 개당 수집 점수")
	prose("등급별 가중치 × (레벨 + %d)"%P.G.COLLECTION_OWN_BONUS,WHITE)
	for grade in P.G.COLLECTION_WEIGHT:power(grade,"× "+_compact(P.G.COLLECTION_WEIGHT[grade]),A.GRADE[grade])
	space()
	prose("%d점마다 공격력이 1%% 오릅니다."%P.G.COLLECTION_POINTS_PER_PERCENT,SKY)
	primary()
	end()


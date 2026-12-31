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
var shown_worn=[]
var picture
var level_tag
var power_tag
var ring_host
var gain_box=Rect2()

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
		celebrate(vm.get("prior",0))
		vm.erase("prior")

## 강화한 순간. 그림 위로 빛이 한 번 지나가고, 단계 숫자가 찍히고, 전투력이 올라간다.
func celebrate(prior):
	sparkle(ring_host if is_instance_valid(ring_host) else body,ring_center,rarity_color,1.62)
	if is_instance_valid(figure) and figure.has_method("hop"):figure.hop()
	if reduced:return
	if is_instance_valid(picture):
		var sweep=picture.create_tween()
		sweep.tween_method(func(v):picture.material.set_shader_parameter("glint",v),.001,1.,.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(level_tag):
		level_tag.pivot_offset=Vector2(A.measure(level_tag.text,level_tag.get_theme_font_size("font_size"),900,"num")*.5,level_tag.size.y*.5)
		level_tag.scale=Vector2(2.1,2.1)
		level_tag.modulate.a=0.
		var stamp=level_tag.create_tween().set_parallel()
		stamp.tween_property(level_tag,"modulate:a",1.,.09).set_delay(.16)
		stamp.tween_property(level_tag,"scale",Vector2.ONE,.30).set_delay(.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(power_tag) and prior>0 and power_value()>prior:
		var goal=power_value()
		power_tag.text=fmt(prior)
		var climb=power_tag.create_tween()
		climb.tween_interval(.20)
		climb.tween_method(func(v):power_tag.text=fmt(roundi(v)),float(prior),float(goal),.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var gain=txt(power_tag.get_parent(),"+"+fmt(goal-prior),gain_box,22 if wide else 18,AQUA,900,RIGHT if wide else LEFT,"num")
		var home_=gain.position.y
		gain.position.y=home_+12.
		gain.modulate.a=0.
		var rise=gain.create_tween()
		rise.tween_interval(.20)
		rise.set_parallel()
		rise.tween_property(gain,"modulate:a",1.,.12)
		rise.tween_property(gain,"position:y",home_,.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rise.chain().tween_interval(1.5)
		rise.chain().tween_property(gain,"modulate:a",0.,.30)
		rise.chain().tween_callback(gain.queue_free)

func uncovered():
	if page_id=="relic":
		if shown_worn!=[hero_key in p.equipped,p.equipped.size()>=3]:refresh()
		return
	# A gift or a partner choice can change the detail beneath the sheet.
	if page_id!="hero" or draft or not ent.owned:return
	if shown_partner!=(p.partner==hero_key) or shown_bond!=p.heroes[hero_key].bond:
		refresh()

func hero():
	shown_bond=ent.bond
	shown_partner=p.partner==hero_key
	if wide:
		frame(item.name,item.title,1184,794,{"outside":true,"aside":604.,"bare":true,"head":112.,"pad":30.})
		showcase()
		facts()
	else:
		frame(item.name,item.title,585,915,{"outside":true})
		hero_stage()
	guardian_note()
	if ent.owned and not draft:upgrade()
	var price="별빛 %d"%item.skill.cost+(" 이상" if item.skill.type=="starfall" else "")
	if item.skill.get("goldCost",0)>0:price+="   골드 %d"%item.skill.goldCost
	insight("필살기",item.skill.name,replace_tokens(item.skill.text,stats.skill,true),GOLD,price)
	insight("특성","",replace_tokens(item.trait.text,stats.trait,true),SKY)
	if hero_key=="miracle_larva":row_button("forms","미라클라바의 네 형태",show_sheet.bind("forms",{"id":hero_key}),"sky","aura")
	if ent.owned and not draft:
		var c=click(body,Rect2(0,y,bw,79),"bond",show_sheet.bind("bond",{"id":hero_key}),"plate")
		var story=P.stories[hero_key]
		var love=layer(c,Rect2(12,11,52,56))
		image(love,A.icon("love"),A.center(Vector2(26,28),52),Color("ee3f69"))
		txt(love,str(ent.bond),Rect2(0,8,52,34),22,Color.WHITE,900,MID,"num").add_theme_color_override("font_color",Color.WHITE)
		txt(c,"인연의 기억   ·   "+story.title,Rect2(76,11,bw-115,27),17,CREAM,780,LEFT)
		bond_strip(c,Rect2(76,44,minf(bw-150,220),19),ent.bond)
		icon(c,"next",bw-21,40,17,MUTE)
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

# 넓은 창의 왼쪽. 동료의 상반신과 이름, 전투에서 쓰는 모습을 보여 준다.
func showcase():
	var h=aside_box.size.y
	var w=aside-14.
	var navy=Color("14204f")
	picture=stage_art(A.bust(hero_key,Vector2(w,h),2.6,Vector2(.46,.37)),rarity_color,{"wash":Color(navy,.93),"wash_axis":Vector2(0,1),"wash_from":.53,"wash_to":.88})
	# 전신은 그림판의 기운 모서리 앞에 세운다.
	var foot_x=w-h*SLOPE
	var n=206.
	var box=Rect2(foot_x+8.-n*.42,h-n-20.,n,n)
	ring_host=aside_box
	ring_center=box.get_center()
	image(aside_box,A._light,A.center(Vector2(box.get_center().x,box.end.y-4.),Vector2(n*.92,n*.20)),Color(.06,.10,.28,.42))
	figure=Doll.new().configure(aside_box,hero_key,box,reduced)
	var hit=click(aside_box,box,"gesture",figure.hop)
	hit.no_zoom=true
	var plate_=layer(aside_box,Rect2(28,h-150.,box.position.x-30.,130))
	Day.mark(plate_,false)
	badge(plate_,item.rarity,0,4,60)
	if ent.owned and ent.enhance:level_tag=txt(plate_,"+%d"%ent.enhance,Rect2(70,0,80,41),30,WHITE,900,LEFT,"num")
	var px=46
	while px>30 and A.measure(item.name,px,900,"title")>plate_.size.x-4.:px-=1
	txt(plate_,item.name,Rect2(-2,42,plate_.size.x,px*1.36),px,WHITE,900,LEFT,"title")
	txt(plate_,item.title,Rect2(0,102,plate_.size.x,25),17,Color("dbe6ff"),700,LEFT)

# 전투에서 쓰는 작은 모습. 그림의 어두운 아래쪽에 그대로 세우고, 등 뒤에 옅은 빛을 두어 어두운 옷도 묻히지 않게 한다. 누르면 인사한다.
func standing(parent,box):
	image(parent,A._light,A.center(box.get_center()+Vector2(0,box.size.y*.06),box.size*Vector2(1.5,1.35)),Color(Color(item.color).lerp(Color.WHITE,.62),.50))
	image(parent,A._light,A.center(Vector2(box.get_center().x,box.end.y-2.),Vector2(box.size.x*1.02,box.size.x*.21)),Color(.03,.06,.20,.62))
	ring_center=box.get_center()
	figure=Doll.new().configure(parent,hero_key,box,reduced)
	var hit=click(parent,box,"gesture",figure.hop)
	hit.no_zoom=true

func power_value():
	return P.combat_power(hero_key,ent if ent.owned else {"owned":true,"enhance":0},p.beds,P.collection_bonus(p.relics))

func reach_line():return P.glossary.SHAPE_TEXT.get(item.shape,item.shape)+"   ·   사거리 %d"%item.range

# 오른쪽 머리. 역할과 전투력을 먼저 읽게 둔다.
func facts():
	var room=bw-56.
	plate(top_bar,Rect2(0,30,6,48),"tag",{"fill":rarity_color,"corner":1.,"lean":0.})
	txt(top_bar,item.role,Rect2(18,24,room*.6,34),24,CREAM,850,LEFT,"title")
	txt(top_bar,reach_line(),Rect2(18,57,room*.6,24),15,MUTE,680,LEFT)
	if ent.owned or draft:
		var value=fmt(power_value())
		txt(top_bar,"전투력" if ent.owned else "용병 전투력",Rect2(room*.5,24,room*.5,20),14,MUTE,740,RIGHT)
		power_tag=txt(top_bar,value,Rect2(room*.5,42,room*.5,44),36,SKY,900,RIGHT,"num")
		gain_box=Rect2(room*.30,50,room*.70-A.measure(value,36,900,"num")-14.,32)
	else:pin(top_bar,room,38,"수호자 소환 전용" if item.hidden else "일반 소환에서 등장",rarity_color,15,true,30,RIGHT)
	if P.away(p,hero_key):pin(top_bar,18+A.measure(item.role,24,850,"title")+12,30,"파견 중",SKY,13,true,22)
	line(surface,aside+pad,hh-1.,bw)

# 좁은 창에서는 상반신 그림 한 장 위에 정보를 얹는다.
func hero_stage():
	var h=clampf(bw*.80,264.,360.)
	var area=layer(body,Rect2(0,y,bw,h))
	var navy=Color("14204f")
	picture=cutout(area,A.bust(hero_key,Vector2(bw,h),1.95,Vector2(.55,.44)),Rect2(0,0,bw,h),0.,10.,Vector2(.5,.5),{"wash":Color(navy,.93),"wash_axis":Vector2(0,1),"wash_from":.40,"wash_to":.82})
	plate(area,Rect2(0,h-4,bw,4),"tag",{"fill":rarity_color,"corner":2.,"lean":0.,"drop":Color.TRANSPARENT})
	var tw=clampf(bw*.27,96.,128.)
	standing(area,Rect2(bw-tw-14.,h-tw*1.16-14.,tw,tw*1.16))
	ring_center+=area.position
	var left=14.
	var low=layer(area,Rect2(left,h-96.,bw-tw-left-26.,84.))
	Day.mark(low,false)
	var bs=44.
	badge(low,item.rarity,0,3,bs)
	if ent.owned and ent.enhance:level_tag=txt(low,"+%d"%ent.enhance,Rect2(bs+8,-1,60,33),24,WHITE,900,LEFT,"num")
	elif P.away(p,hero_key):txt(low,"파견 중",Rect2(bs+10,2,90,25),15,SKY,760,LEFT)
	txt(low,item.role,Rect2(0,30,low.size.x,25),17,WHITE,820,LEFT)
	txt(low,reach_line().replace("   "," "),Rect2(0,53,low.size.x,20),13,Color("dbe6ff"),660,LEFT)
	if ent.owned or draft:
		var value=fmt(power_value())
		var label="전투력" if ent.owned else "용병 전투력"
		var nw=A.measure(label,13,760)+7.
		var vw=A.measure(value,24,900,"num")+8.
		var chip=plate(area,Rect2(12,12,nw+vw+20.,34),"light",{"corner":8.,"lean":0.})
		txt(chip,label,Rect2(10,0,nw+4,34),13,MUTE,740,LEFT)
		power_tag=txt(chip,value,Rect2(10+nw,0,vw+4,34),24,SKY,900,LEFT,"num")
		gain_box=Rect2(nw+vw+30.,1,110,32)
	else:pin(area,12,14,"수호자 소환 전용" if item.hidden else "일반 소환에서 등장",rarity_color,14,true,28)
	y+=h+12

func guardian_note():
	if item.hidden and not ent.owned and not draft:
		var current=P.calendar(now)
		next_guardian=current.periods.guardian.end
		if current.guardian==hero_key:
			guardian_label=prose("현재 등장 중   ·   "+duration(next_guardian-now)+" 남음",GOLD,16)
		prose("다음 등장   "+guardian_times(hero_key)+"   KST",MUTE,15)

func second():
	if next_guardian!=null:
		if now>=next_guardian:refresh()
		elif guardian_label:guardian_label.text="현재 등장 중   ·   "+duration(next_guardian-now)+" 남음"

func upgrade():
	var lv=ent.enhance
	var need=P.relic_cost(item.rarity,lv) if relic_mode else P.duplicate_cost(lv)
	var can=ent.copies>=need
	var row=plate(body,Rect2(0,y,bw,72),"velvet" if can else "dark")
	var from="Lv.%d"%(lv+1) if relic_mode else "+%d"%lv
	var to="Lv.%d"%(lv+2) if relic_mode else "+%d"%(lv+1)
	var w=bw-138
	txt(row,"강화",Rect2(14,9,40,24),16,CREAM,800,LEFT)
	var fw=A.measure(from,18,900,"num")+6
	txt(row,from,Rect2(56,9,fw,24),18,MUTE,900,LEFT,"num")
	icon(row,"next",56+fw+9,21,13,MUTE)
	txt(row,to,Rect2(56+fw+20,9,70,24),20,SKY,900,LEFT,"num")
	txt(row,"재료 %s / %s"%[fmt(ent.copies),fmt(need)],Rect2(w-96,10,110,23),14,AQUA if can else MUTE,760,RIGHT)
	meter(row,Rect2(14,46,w,8),float(ent.copies)/need,AQUA if can else SKY)
	btn(row,Rect2(bw-110,11,100,50),"enhance","강화",enhance if can else null,"gold" if can else "off",18,"up",null if can else MUTE)
	y+=84

func enhance():
	var before=0 if relic_mode else power_value()
	var r=act("enhance",{"id":hero_key,"kind":"relic" if relic_mode else "hero"})
	if r.ok:
		app.cue("enhance")
		vm.pop=true
		vm.prior=before
		refresh()
		if app.base.page_id in ["collection","home"]:app.refresh(app.base)

func insight(label,title,text,color,cost=""):
	var box=plate(body,Rect2(0,y,bw,95),"plate")
	var main=label=="필살기"
	var tw=A.measure(label,14,800)+20
	var mark=plate(box,Rect2(12,12,tw,25),"royal" if main else "teal",{"lean":9.,"corner":4.,"drop":Color.TRANSPARENT,"facet":0.})
	txt(mark,label,Rect2(0,0,tw,25),14,WHITE,800)
	var cost_w=clampf(A.measure(cost,14,760)+6,60.,bw*.40) if cost else 0.
	if title:txt(box,title,Rect2(tw+23,9,bw-cost_w-tw-40,31),18,CREAM,820,LEFT)
	if cost:txt(box,cost,Rect2(bw-cost_w-13,10,cost_w,28),14,SKY,760,RIGHT)
	var t=rich(box,text,14,48,bw-27,16,WHITE,540)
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
	var damage=item.damage*base_multiplier if ent.owned else item.damage
	# 넓은 창에는 자리가 있으므로 능력치 네 칸을 접지 않고 보여 준다.
	if aside>0.:combat_stats(item,damage)
	stat_start=y
	var opened=vm.get("details",false)
	var controls=click(body,Rect2(0,y,bw,51),"stats",toggle_stats,"tab")
	icon(controls,"sword",26,25,28)
	txt(controls,"공격력 계산" if aside>0. else "능력치 자세히",Rect2(49,0,bw-89,51),17,CREAM,740,LEFT)
	icon(controls,"minus" if opened else "plus",bw-24,25,20,GOLD)
	y+=62
	if not opened:return
	if aside<=0.:combat_stats(item,damage)
	if ent.owned:
		power("기본 공격력",strength(item.damage))
		power("강화 +%d"%ent.enhance,"× %.2f"%P.enhance_multiplier(ent.enhance))
		power("용기의 장미 Lv.%d"%p.beds.rose,"× %.2f"%(1.+P.bed_effect("rose",p.beds.rose)))
		power("유물 수집 보너스","× %.3f"%(1.+P.collection_bonus(p.relics)))
		line(body,4,y,bw-8,Color(MUTE,.44))
		space(6)
		power("전투 시작 공격력",strength(damage),GOLD)
		space(7)
	var notes="강화 1단계마다 기본 공격력 +5%."
	if hero_key=="storm_sage":notes+=" 5단계마다 즉사 확률 +0.1%p."
	elif stats.skill or stats.trait:notes+=" 5단계마다 강조된 수치 +10%."
	prose(notes+" 전투에서는 성급, 훈련, 오라, 유물 효과가 추가로 적용됩니다.",MUTE,15)

func combat_stats(h,damage):
	var w=bw*.25
	var shape=P.glossary.SHAPE_TEXT.get(h.shape,h.shape)
	var labels=["공격력","공격 간격","사거리","공격"]
	var values=[strength(damage),"%.2f초"%(h.interval+P.F.ATTACK_WINDUP),_compact(h.range),shape]
	var t=plate(body,Rect2(0,y,bw,66),"dark")
	for i in 4:
		if i:block(t,Rect2(w*i,14,1,38),Color("c3d0e2") if bright else Color("46579a"))
		txt(t,labels[i],Rect2(w*i+3,9,w-6,20),13,MUTE,660)
		txt(t,values[i],Rect2(w*i+3,29,w-6,28),18,WHITE,850,MID,"num" if i<3 else "body")
	y+=78

func power(label,value,ink=WHITE):
	# 등급 이름처럼 한두 글자뿐인 줄은 획이 가늘어 흐려 보이므로 굵게 쓴다.
	txt(body,label,Rect2(6,y,bw*.59,32),16,MUTE,565 if label.length()>2 else 780,LEFT)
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
		txt(stage,"공격력 %s   ·   %.2f초"%[strength(form.damage*base_multiplier),form.interval+P.F.ATTACK_WINDUP],Rect2(122,49,bw-126,25),16,WHITE,610,LEFT)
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
	shown_worn=[worn,full]
	frame(item.name,"유물",562,754,{"icon":"relic"})
	var h=clampf(bw*.5,188.,235.)
	var area=layer(body,Rect2(0,y,bw,h),true)
	var w=bw*.53
	ring_center=Vector2(bw*.27,y+h*.49)
	var pair=A.tints(item.rarity)
	plate(area,Rect2(0,0,bw,h),"tag",{"fill":[pair[0].lerp(Color.WHITE,.30),pair[1].lerp(Color.WHITE,.12)] if bright else [pair[0].darkened(.30),pair[1].darkened(.42)],"corner":10.,"lean":0.,"facet":0.,"drop":Color.TRANSPARENT})
	plate(area,Rect2(0,h-4,bw,4),"tag",{"fill":rarity_color,"corner":2.,"lean":0.,"drop":Color.TRANSPARENT})
	var ring=place(area,Astrolabe.new(),A.center(Vector2(bw*.27,h*.5),h*.96))
	ring.set_ring(rarity_color,2.2,reduced)
	var atlas=item.get("atlas","relics-v2")
	var tex=A.frame(atlas,item.icon)
	figure=art(area,tex,Rect2(14,17,w-28,h-34))
	var label="장착 중" if worn else "보유 중" if ent.owned else "유물 소환에서 획득"
	badge(area,item.rarity,w+8,h*.5-68,55)
	var stage_=txt(area,"Lv. %d"%lv if ent.owned else "미보유",Rect2(w+9,h*.5-30,bw-w-21,42),30 if ent.owned else 24,CREAM,900,LEFT,"num" if ent.owned else "body")
	if ent.owned:level_tag=stage_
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
	prose("보유한 유물과 강화 단계에 따라 모든 동료의 공격력이 증가합니다. 장착 여부와 관계없이 적용되며, 장착한 유물 3개는 고유 효과를 추가로 발휘합니다.",CREAM,17)
	divider()
	section("한 개당 수집 점수")
	prose("등급별 가중치 × (레벨 + %d)"%P.G.COLLECTION_OWN_BONUS,WHITE)
	for grade in P.G.COLLECTION_WEIGHT:power(grade,"× "+_compact(P.G.COLLECTION_WEIGHT[grade]),A.GRADE[grade])
	space()
	prose("%d점마다 공격력이 1%% 오릅니다."%P.G.COLLECTION_POINTS_PER_PERCENT,SKY)
	primary()
	end()


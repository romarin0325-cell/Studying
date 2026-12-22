extends "res://ui/sheet.gd"
## Announcements are pages on the same stack as the result that produced
## them. Four-hour changes are re-resolved before starting an event.
const Air=preload("res://ui/ambience.gd")
const Compass=preload("res://ui/astrolabe.gd")
const Doll=preload("res://ui/figure.gd")
const LIST={
	"garden":["꿈의 온실","garden","정원으로","형아, 꿈의 온실이 열렸어! 별가루로 물을 주면 동료들이 다 같이 세져. 선물 바구니도 구경 가자!"],
	"library":["별의 서재","library","서재로","형아한테만 보여 주는 루미의 비밀 서재야. 형아가 이길 때마다 별을 하나씩 켜 둘게. 별자리가 다 이어지면… 루미가 그린 그림을 한 장씩 걸어 줄게!"],
	"relic":["유물","relic","유물 소환으로","유물 소환이 열렸어! 장착하면 편성한 동료 모두에게 힘을 보태 줘. 하루 한 번은 무료야!"],
	"draft":["유성 드래프트","adventure","모험으로","유성 드래프트가 열렸어! 두 동료 중 하나씩 다섯 번 골라서, 그 자리에서 꾸린 편성으로 싸우는 거야. 아직 없는 동료도 나와!"],
	"dispatch":["파견","garden","정원으로","파견이 열렸어! 동료를 보내면 %d시간 뒤에 별가루랑 꿈의결정을 챙겨 와. 파견 중에도 전투에 나갈 수 있어!"],
	"season":["수호자 소환","summon","소환으로","이제 수호자를 만날 수 있어! %s 새로운 수호자가 찾아와. 지금은 누가 왔는지 보러 가자!"],
	"monthly":["만월 토벌전","crown","모험으로","만월 토벌전이 열렸어! 보스만 줄줄이 나오는 도전이야. 이번 만월 최고 기록만큼 보상을 받고, 기록을 올리면 차이만큼 더 받아!"],
	"request":["동료의 부탁","heart","확인","이제 동료들이 가끔 부탁하러 정원에 찾아올 거야. 들어주면 그 동료랑 훨씬 가까워져!"],
	"event":["이벤트","award","모험으로","이벤트가 열렸어! 별빛 서약이랑 쌍성 원정이 %s 번갈아 열려. 지금 열린 쪽부터 같이 보자!"]}
var period={}
var name_=""
var clock_node
var season=""
var max_pay=0
var focus=""
var events_art

func build():
	match page_id:
		"news":news()
		"season_news":season_announcement()
		"arrival":arrival()
	if not vm.get("played",false):
		app.cue("dawn" if page_id=="arrival" else "notice")
		vm.played=true

func news():
	var ids=vm.ids
	focus=ids[0]
	var meta=LIST[focus]
	var word=meta[3]
	match focus:
		"dispatch":
			word=(word%P.T.dispatchHours) if P.PUBLIC else "파견이 열렸어! 동료가 %d시간 뒤에 보상을 가져올 거야. 돌아오기 전에는 전투에 데려갈 수 없어."%P.T.dispatchHours
		"library":
			if P.HAS_STUDY:word="별의 서재에 강의와 용어를 모아 뒀어. 오답 노트에서 복습하면 하루에 별 하나씩 켤 수 있어!"
		"season":word=word%P.rotation("guardian")
		"event":word=word%P.rotation("event")
	frame("새로 열렸어요" if ids.size()>1 else meta[0],"루미의 새 소식",565,825,{"icon":meta[1]})
	var n=minf(bw*.368,171.)
	var room=bw-n-16
	var text=A.compose(word,room-6,18,635)
	var lines=para(body,text,n+8,y+22,room,18,CREAM,635,LEFT,6)
	var h=maxf(n+18,lines.size.y+38)
	lines.position.y=y+(h-lines.size.y)*.5
	var pos=Vector2(n*.48,y+h*.5)
	haze(body,pos.x,pos.y,n*1.62,n*1.41,Color("67bcff75"))
	var compass=place(body,Compass.new(),A.center(pos,n))
	compass.set_ring(GOLD,.0,reduced,1.,.65)
	var rumi=Doll.new().configure(body,"rumi",A.center(pos,n*.992),reduced)
	if not reduced:rumi.hop()
	y+=h+6
	rule(body,0,y,bw,WHEAT)
	y+=17
	for k in ids:
		var data=LIST[k]
		var b=click(body,Rect2(0,y,bw,64),"feature_"+k,visit.bind(k) if k!="request" else null,"jade")
		icon(b,data[1],36,32,42)
		txt(b,data[0],Rect2(73,0,bw-188,64),19,CREAM,725,LEFT)
		txt(b,"스테이지 %d"%P.G.UNLOCKS[k],Rect2(bw-118,2,88,61),14,AQUA,655,RIGHT)
		if k!="request":icon(b,"next",bw-17,32,15,MUTE)
		y+=71
	var heading="계속 진행" if vm.get("continue",false) else "나중에"
	if focus=="request" and ids.size()==1:primary("확인")
	else:actions(["later",heading,dismiss],["visit",meta[2],visit.bind(focus),"gold",meta[1]])
	end()

func visit(k):
	if k=="request":
		dismiss()
		return
	app.guide.cancel_next()
	app.guide.back_home=true
	match k:
		"garden","dispatch":app.go("garden",{},true)
		"library":app.go("library",{},true)
		"relic","season":app.go("summon",{"banner":k})
		"draft","monthly","event":app.go("adventure",{"mode":"weekly" if k=="draft" else "monthly" if k=="monthly" else P.active_event(now,p.eventFlip)})

func season_announcement():
	period=P.period("event",now)
	season=P.active_event(now,p.eventFlip)
	var oath=season=="oath"
	var palette=GOLD if oath else LILAC
	name_=mode_name(season)
	frame(name_,"이벤트",557,818,{"icon":"award"})
	var height_=clampf(bw*.555,178.,268.)
	var area=layer(body,Rect2(0,y,bw,height_),true)
	var r=Rect2(Vector2.ZERO,area.size)
	Day.mark(area,false)
	cover(area,"event-"+season,r,Vector2(.64,.47))
	gradient(area,r,[Color("041127eb"),Color("0411270f")],true)
	gradient(area,r,[Color("07173307"),Color("030d2493")])
	if not reduced and not app.low:Air.dust(area,r,43,false,31)
	Air.stars(area,r,28,reduced)
	var accent=place(area,Compass.new(),A.center(Vector2(bw*.805,height_*.4),height_*1.21))
	accent.set_ring(palette,.68,reduced,1.,.65)
	var label=ribbon_text(area,"S E A S O N",16,22,118,palette,13)
	label.horizontal_alignment=LEFT
	txt(area,name_,Rect2(14,56,bw*.83,54),38,CREAM,775,LEFT,"title",2)
	txt(area,kst_time(period.start,true)+"  –  "+kst_time(period.end,true),Rect2(17,height_-70,bw-34,26),17,WHITE,665,LEFT,"body",2)
	clock_node=txt(area,duration(period.end-now)+" 남음",Rect2(17,height_-43,bw-34,28),19,palette,780,LEFT,"body",1)
	y+=height_+17
	prose("서약을 걸고 아홉 웨이브를 넘어 점수를 남겨요." if oath else "두 편성으로 은빛과 금빛 별길을 하나씩 넘어요.",WHITE,17)
	var idx=P.season(now).index
	var met=mini(9,p.cleared)
	var all=P.event_lineup(season,idx,met) if oath else P.event_lineup(season,idx,met,"left")+P.event_lineup(season,idx,met,"right")
	var bosses=[]
	for key in all:
		if key not in bosses:bosses.append(key)
	if oath:
		for band in P.E.OATH_BANDS:max_pay+=band.reward
	else:
		for tier in P.C.TIER_IDS:
			for i in P.E.TWIN_BANDS.size():max_pay+=P.twin_band_reward(tier,i)
	var span=minf(bw/bosses.size(),133.)
	var n=minf(span-7,102.)
	for j in bosses.size():
		var bid=bosses[j]
		var pt=Vector2(bw*.5+(j-.5*(bosses.size()-1))*span,y+n*.5)
		haze(body,pt.x,pt.y,n,n,Color(palette,.61))
		art(body,A.boss(bid),A.center(pt,n))
		txt(body,P.C.BOSSES[bid].name,Rect2(pt.x-span*.5+3,y+n,span-6,25),15,CREAM,665)
	y+=n+43
	var gain=plate(body,Rect2(0,y,bw,59),"velvet")
	txt(gain,"시즌 구간 보상   ·   최대",Rect2(16,0,bw-133,59),16,WHITE,670,LEFT)
	icon(gain,"dream",bw-99,30,31)
	txt(gain,fmt(max_pay),Rect2(bw-80,0,69,59),21,SKY,755,LEFT)
	y+=64
	actions(["later","닫기",dismiss],["visit","바로 가기",enter,"gold","adventure"])
	end()

func second():
	if page_id=="season_news":
		if now>=period.end:
			close_sheet()
		else:clock_node.text=duration(period.end-now)+" 남음"

func enter():
	if P.active_event(now,p.eventFlip)!=season:
		app.close()
		app.toast("새 이벤트가 시작됐어요.")
		return
	app.go("adventure",{"mode":season})

func arrival():
	var second=vm.part
	var data=P.C.PARTS[1]
	var first=data.first
	var title=data.name+"이 열렸어요" if second else "정원을 찾아온 동료"
	frame(title,"스테이지 %d 클리어"%P.C.PART_STAGES,638,875,{"icon":"sun"})
	var h=clampf(bw*.84,276.,377.)
	var wrap=layer(body,Rect2(0,y,bw,h),true)
	var rect=Rect2(0,0,bw,h)
	var background=cover(wrap,"greenhouse-dawn",rect,Vector2(.5,.224))
	var mat=ShaderMaterial.new()
	background.material=mat
	mat.shader=preload("res://ui/sunrise.gdshader")
	mat.set_shader_parameter("ratio",bw/h)
	mat.set_shader_parameter("extent",background.size)
	var motion=not reduced and not vm.get("played",false)
	var t=0.
	if motion:
		var tw=wrap.create_tween().set_parallel()
		tw.tween_method(func(v):mat.set_shader_parameter("rise",v),.0,1.,1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v):mat.set_shader_parameter("settle",v),.0,1.,1.08).set_delay(.67)
		tw.tween_method(func(v):mat.set_shader_parameter("time",v),.0,14.,14.)
		background.scale=Vector2.ONE*1.17
		tw.tween_property(background,"scale",Vector2.ONE,4.).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		Air.dust(wrap,rect,58,true,26)
		t=.56
	else:
		mat.set_shader_parameter("rise",1.)
		mat.set_shader_parameter("settle",1.)
	var label=layer(wrap,rect)
	gradient(label,rect,[Color("0c192600"),Color("10142832"),Color("230d24e0")],false,[0.,.37,1.])
	ribbon_text(label,"PART   II",5,h*.44,bw-10,GOLD,18)
	txt(label,data.name,Rect2(6,h*.532,bw-12,h*.223),43,CREAM,750,MID,"title",2,1)
	txt(label,"스테이지   %02d  –  %02d"%[first,data.last],Rect2(8,h*.758,bw-16,38),20,GOLD,720,MID,"body",2)
	Air.stars(wrap,rect,43,reduced,true)
	rule(label,18,h*.901,bw-36,GOLD)
	if motion:pulse_in(label,t,Vector2(0.,26.),.64)
	y+=h+18.
	for id in vm.get("unlocked",[]):
		if id not in P.H:continue
		var node=hero_choice(body,Rect2(0,y,bw,75),id,show_sheet.bind("hero",{"id":id}),true,"new_"+id,"새로 합류한 동료")
		if motion:pulse_in(node,t+.34,Vector2(24.,0.),.37)
		y+=84.
	if second:
		for item in [["adventure","새벽의 별길","스테이지 %d부터 %d까지"%[first,data.last]],["garden","새벽 온실","치명타 확률과 피해를 키우는 화단"]]:
			var row=plate(body,Rect2(0,y,bw,77),"jade" if item[0]=="garden" else "plate",{"corner":-8.})
			icon(row,item[0],39,38,53)
			txt(row,item[1],Rect2(80,11,bw-94,27),18,GOLD,730,LEFT)
			txt(row,item[2],Rect2(80,39,bw-94,26),16,WHITE,595,LEFT)
			t+=.17
			if motion:pulse_in(row,t+.27,Vector2(31,0),.39)
			y+=86.
		actions(["confirm","계속 진행" if app.guide.resume_news.has("next") else "확인",dismiss],["dawn","새벽 온실 보기",to_dawn,"gold","garden"])
	else:primary()
	end(3.)

func to_dawn():
	app.guide.cancel_next()
	app.go("garden",{"tab":"dawn","selected":"crit"})

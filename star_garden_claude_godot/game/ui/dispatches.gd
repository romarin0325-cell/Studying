extends "res://ui/sheet.gd"
## Announcements are pages on the same stack as the result that produced
## them. Four-hour changes are re-resolved before starting an event.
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
	frame("콘텐츠 해금" if ids.size()>1 else meta[0],"루미의 새 소식",565,825,{"icon":meta[1]})
	# 루미가 말풍선으로 소식을 전한다.
	var n=minf(bw*.38,176.)
	var room=bw-n+4.
	var text=A.compose(word,room-34,16,640)
	var h=n*1.02
	var bubble=plate(body,Rect2(n-4,y,room,h),"sky",{"corner":12.,"lean":0.,"drop":Color.TRANSPARENT})
	var lines=para(bubble,text,18,0,room-34,16,CREAM,640,LEFT,6)
	h=maxf(n*1.02,lines.size.y+34.)
	bubble.size.y=h
	lines.position.y=(h-lines.size.y)*.5
	var tail=plate(body,Rect2(n-12,y+h*.42,16,16),"plate",{"fill":Color("e4f5fd") if bright else Color("33448f"),"tone":bright,"lean":0.,"corner":2.,"edge":0.,"facet":0.,"drop":Color.TRANSPARENT})
	tail.pivot_offset=Vector2.ONE*8.
	tail.rotation=PI*.25
	body.move_child(tail,bubble.get_index())
	var rumi=Doll.new().configure(body,"rumi",A.center(Vector2(n*.46,y+h-n*.5),n),reduced)
	if not reduced:rumi.hop()
	y+=h+14
	for k in ids:
		var data=LIST[k]
		var b=click(body,Rect2(0,y,bw,62),"feature_"+k,visit.bind(k) if k!="request" else null,"plate")
		icon(plate(b,Rect2(12,11,44,40),"teal",{"corner":4.,"lean":8.,"drop":Color.TRANSPARENT}),data[1],22,20,23)
		txt(b,data[0],Rect2(72,0,bw-188,62),18,CREAM,820,LEFT)
		txt(b,"스테이지 %d"%P.G.UNLOCKS[k],Rect2(bw-124,0,90,62),14,MUTE,700,RIGHT)
		if k!="request":icon(b,"next",bw-18,31,14)
		y+=69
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
	name_=mode_name(season)
	frame(name_,"이벤트",557,818,{"icon":"award"})
	var height_=clampf(bw*.52,172.,250.)
	var area=layer(body,Rect2(0,y,bw,height_))
	Day.mark(area,bright)
	var fog=Color("f6fbff") if bright else Color("202b66")
	cutout(area,"mode-"+season,Rect2(0,0,bw,height_),0.,10.,Vector2(.74,.5),{"wash":Color(fog,.95),"wash_axis":Vector2(-1.,.18),"wash_from":.36,"wash_to":.98,"dusk":0. if bright else 1.})
	pin(area,18,20,"기간 한정",GOLD if oath else SKY,13,true,24)
	titled(area,name_,18,52,bw*.8,33)
	# 같은 날에 끝나면 날짜를 한 번만 적는다.
	var over_=P.calendar(period.end).day!=P.calendar(period.start).day
	txt(area,kst_time(period.start,true)+" – "+kst_time(period.end,over_),Rect2(18,height_-64,bw-34,22),15,WHITE,720,LEFT)
	clock_node=txt(area,duration(period.end-now)+" 남음",Rect2(18,height_-41,bw-34,28),18,SKY,880,LEFT)
	y+=height_+14
	prose("서약을 선택하고 %d웨이브를 완주하면 점수를 얻습니다."%P.E.OATH_WAVES if oath else "서로 다른 두 부대로 두 별길을 방어합니다.",WHITE,16)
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
		plate(body,A.center(pt,n),"dark",{"corner":n*.5,"lean":0.,"drop":Color.TRANSPARENT})
		art(body,A.boss(bid),A.center(pt,n*.96))
		txt(body,P.C.BOSSES[bid].name,Rect2(pt.x-span*.5+3,y+n,span-6,25),15,CREAM,665)
	y+=n+43
	var gain=plate(body,Rect2(0,y,bw,59),"velvet",{"facet":0.})
	txt(gain,"달성 보상 최대",Rect2(16,0,bw-133,59),16,WHITE,670,LEFT)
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
		app.toast("새 이벤트가 시작되었습니다.")
		return
	app.go("adventure",{"mode":season})

func arrival():
	var second=vm.part
	var data=P.C.PARTS[1]
	var first=data.first
	var title=data.name+" 해금" if second else "새 동료 합류"
	frame(title,"스테이지 %d 클리어"%P.C.PART_STAGES,638,875,{"icon":"sun"})
	# 가로 창에서는 아래의 새 동료와 새 온실까지 한 번에 보이게 그림을 낮춘다.
	var h=236. if wide else clampf(bw*.84,276.,377.)
	var wrap=layer(body,Rect2(0,y,bw,h),true)
	var rect=Rect2(0,0,bw,h)
	var background=cutout(wrap,"map-4" if second else "map-3",rect,0.,12.,Vector2(.5,.3),{"dusk":0. if bright else 1.})
	background.pivot_offset=rect.size*.5
	var motion=not reduced and not vm.get("played",false)
	var t=0.
	if motion:
		background.scale=Vector2.ONE*1.14
		var tw=background.create_tween()
		tw.tween_property(background,"scale",Vector2.ONE,2.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		t=.34
	var sh=74.
	var strip=plate(wrap,Rect2(-20,h*.60,bw+40,sh),"royal",{"lean":0.,"corner":0.,"facet":.08})
	txt(strip,data.name,Rect2(38,8,bw*.62,36),27,WHITE,900,LEFT,"slant")
	txt(strip,"스테이지 %d–%d"%[first,data.last],Rect2(38,43,bw*.6,22),14,WHITE,740,LEFT)
	pin(strip,bw+2,24,"2부",GOLD,15,true,27,RIGHT)
	if motion:pulse_in(strip,t,Vector2(-60.,0.),.34)
	y+=h+18.
	for id in vm.get("unlocked",[]):
		if id not in P.H:continue
		var node=hero_choice(body,Rect2(0,y,bw,75),id,show_sheet.bind("hero",{"id":id}),false,"new_"+id,"새로 합류한 동료")
		if motion:pulse_in(node,t+.34,Vector2(24.,0.),.37)
		y+=84.
	if second:
		for item in [["adventure","새벽의 별길","스테이지 %d부터 %d까지"%[first,data.last]],["garden","새벽 온실","치명타 확률과 피해를 키우는 화단"]]:
			var row=plate(body,Rect2(0,y,bw,72),"plate")
			icon(plate(row,Rect2(13,14,48,44),"teal",{"corner":4.,"lean":8.,"drop":Color.TRANSPARENT}),item[0],24,22,25)
			txt(row,item[1],Rect2(78,11,bw-94,26),18,WHITE,850,LEFT)
			txt(row,item[2],Rect2(78,38,bw-94,24),14,MUTE,680,LEFT)
			t+=.17
			if motion:pulse_in(row,t+.27,Vector2(31,0),.39)
			y+=80.
		actions(["confirm","계속 진행" if app.guide.resume_news.has("next") else "확인",dismiss],["dawn","새벽 온실 보기",to_dawn,"gold","garden"])
	else:primary()
	end(3.)

func to_dawn():
	app.guide.cancel_next()
	app.go("garden",{"tab":"dawn","selected":"crit"})

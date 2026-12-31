extends "res://ui/shell.gd"
const Voyage=preload("res://ui/voyage.gd")
var agenda
var hero:Dictionary
var partner
var face_note
var caption
var nameplate
var rapport_hint
var affinity_note
var affection_icons=[]
var flourish
var affinity_fill
var tray
var jar
var idle_total
var idle_bar
const Star=preload("res://ui/shooting_star.gd")
var idle_shards=[]
var shard_layer
var haze_collect=0
var season_clock
var visited
var _talk=0
var moon:bool
const Mount=preload("res://ui/matting.gdshader")
static var focus_map={}
var print_mat
var veil
var glide
var art_layer
var ui_layer
var base_y
var feet_y
var portrait_width
var quiet=false
var gift_on=false
var current_period
var current_day
var season_holder
var _last_arrival=-1

func build():
	hero=P.H[p.partner]
	agenda=Voyage.read(p)
	current_period=P.calendar(now)
	current_day=current_period.day
	moon=p.lobby!=null and p.lobby==p.partner and p.heroes[p.partner].bond>=P.G.BOND_MAX
	base_y=bottom-(104 if wide else 170)
	feet_y=base_y-(35 if wide else 13)
	portrait_width=minf(W*(.42 if wide else .85),H*.47)
	_arrivals()
	backdrop()
	ui_layer=layer(self,screen)
	shard_layer=layer(ui_layer,screen)
	shortcuts()
	if feature("season"):season_banner()
	request_badge()
	name_plate()
	greeting()
	idle_stars()
	if wide:chapter()
	else:departure(Rect2(edge-3,bottom-91,W-edge*2-115,73))
	build_jar()
	shell()
	if vm.get("view",false):set_view(true)
	if vm.get("gift",false) and not quiet:gift_tray(true)
	if vm.has("line"):
		say(vm.line)
		vm.erase("line")

func backdrop():
	art_layer=layer(self,screen,true)
	block(art_layer,screen,Color("dff0fb") if bright else Color("121a40"))
	if moon:painting()
	else:platform()
	var touch_box=Rect2(W*.245,head_h,W*.51,base_y-head_h) if wide else Rect2(0,head_h,W,base_y-head_h)
	var tap=click(self,touch_box,"talk",talk)
	tap.sound=""
	var catch_all=click(self,screen,"view_exit",set_view.bind(false))
	catch_all.visible=false
	catch_all.sound=""
	catch_all.name="FullscreenExit"

func painting():
	if focus_map.is_empty():focus_map=P.read_table("compositions")
	var t=A.texture("memory-"+hero.id)
	var bg=image(art_layer,t,screen)
	var size_in=t.get_size()
	var gallery=A.fit(screen,t)
	var anchor=focus_map.get(hero.id,[.5,.21])
	var framed=A.mounted(screen.size,size_in,wide,head_h,anchor)
	var x=framed.x
	var w=framed.z
	print_mat=ShaderMaterial.new()
	print_mat.shader=Mount
	print_mat.set_shader_parameter("clean",0.)
	print_mat.set_shader_parameter("display",framed)
	print_mat.set_shader_parameter("gallery",Vector4(gallery.position.x,gallery.position.y,gallery.size.x,gallery.size.y))
	print_mat.set_shader_parameter("light",1. if bright else 0.)
	print_mat.set_shader_parameter("drift",0. if reduced else 1.)
	bg.material=print_mat
	veil=layer(art_layer,screen)
	if not app.low and not reduced:
		for r in [Rect2(0,head_h,maxf(0.,x),H-head_h),Rect2(x+w,head_h,maxf(0.,W-(x+w)),H-head_h)]:
			if r.size.x>30.:Air.dust(veil,r,20,bright,13)
	gradient(veil,Rect2(0,base_y-86,W,H-base_y+86),[Color("08152a00"),Color("0a172f9f") if not bright else Color("eaf5ff93"),Color("061533f7") if not bright else Color("e7f3fcb0")],false,[0.,.62,1.])

func platform():
	var key=("lobby-wide" if wide else "bright-lobby") if bright else "event-twin" if wide else "summon-altar"
	var bg=A.texture(key)
	var focus=Vector2(.5,.55)
	if wide and not bright:
		var r=bg.get_width()*H/bg.get_height()
		var f=clampf((r*.724-W*.5)/maxf(1.,r-W),0.,1.)
		focus=Vector2(f,.7)
	if not wide:
		var height=maxf(H,W*bg.get_height()/bg.get_width())
		var width=bg.get_width()*height/bg.get_height()
		var py=feet_y-height*(.804 if bright else .683)+12
		var frame=Rect2((W-width)*.5,py,width,height)
		image(art_layer,bg,frame)
		if py+height<H:
			gradient(art_layer,Rect2(0,H-235,W,235),[Color("03122400"),Color("09172d"),Color("081326")],false,[0.,.71,1.])
	elif bright:staged(art_layer,key,screen,.83,Vector2(W*.5,feet_y),H*1.03)
	else:cover(art_layer,bg,screen,focus)
	if not app.low and not reduced:
		Air.dust(art_layer,screen,40 if wide else 22,bright)
	if not bright:Air.stars(art_layer,Rect2(0,head_h,W,feet_y-head_h),40 if wide else 22,reduced,bright)
	# 이름표와 단추가 놓이는 아래쪽만 옅게 눌러 준다. 인물과 창밖 하늘은 그대로 둔다.
	var foot_c=Color("eef6fc") if bright else Color("121a40")
	gradient(art_layer,Rect2(0,feet_y-H*.02,W,H-feet_y+H*.02),[Color(foot_c,0.),Color(foot_c,.72),foot_c],false,[0.,.45,1.])
	var hh=minf(H*(.56 if wide else .41),feet_y-head_h-(96 if wide else 84))
	hh=maxf(200.,hh)
	var box=Rect2((W-portrait_width)*.5,feet_y-hh,portrait_width,hh)
	partner=Doll.new().configure(art_layer,hero.id,box,reduced)
	if not bright:partner.moonlit()

func shortcuts():
	var n=74. if wide else 58.
	var h=n+2.
	var y=head_h+19 if wide else head_h+(80 if feature("season") else 8)
	var start=edge
	var beginner=P.beginner_state(p)
	# 넓은 창은 출격 묶음에 편성이 있다. 휴대폰에서는 여기에 둔다.
	for id in ["sprout","daily","library"]+([] if wide else ["deck"]):
		if id=="sprout" and not beginner.active:continue
		if id=="library" and not feature("library"):continue
		var cb=app.go.bind(id) if id=="library" else show_sheet.bind("active" if p.active else "formation",{}) if id=="deck" else show_sheet.bind(id)
		var button=click(ui_layer,Rect2(start,y,n,h),id,cb,"light",{"corner":9.})
		if id=="deck":duo(button,"collection",n*.5,h*.37,n*.46)
		else:icon(button,id,n*.5,h*.37,n*.50)
		txt(button,{"sprout":"초보자","daily":"임무","library":"서재","deck":"편성"}[id],Rect2(0,h*.62,n,h*.34),16 if wide else 13,WHITE,700)
		if id!="deck":alerts[id]=dot(button,n-5,6,12)
		if wide:start+=n+11
		else:y+=h+11
	var side=48. if wide else 44.
	icbtn(ui_layer,Rect2(W-edge-side,head_h+(10 if wide else 9),side,side),"view","eye",set_view.bind(true),"float",22)

func season_banner():
	# 수호자 그림이 표 밖으로 살짝 나오게 두어 누를 수 있는 표처럼 보이게 한다.
	var area=Rect2(edge,bottom-284,300,142) if wide else Rect2(edge,head_h+10,236,60)
	var id=current_period.guardian
	var w=area.size.x
	var h=area.size.y
	var lean_=5.5 if wide else 10.
	var button=click(ui_layer,area,"season",app.go.bind("summon",{"banner":"season"}),"royal",{"lean":lean_,"corner":9. if wide else 6.})
	Day.mark(button,false)
	var tone=Color("2b458f") if bright else Color("3a4f9f")
	cutout(button,"bright-summon-altar" if bright else "event-oath",Rect2(0,0,w,h),lean_,9. if wide else 6.,Vector2(.5,.34),{"wash":tone,"wash_axis":Vector2(-1,0) if wide else Vector2(-1.,-.45),"wash_from":.18 if wide else .10,"wash_to":.72 if wide else .50})
	if wide:
		art(button,A.figure(id),Rect2(w-154,-22,146,h+17),Vector2(.5,1.))
		pin(button,27,16,"수호자 소환",GOLD,14)
		txt(button,P.H[id].name,Rect2(22,46,w-150,42),30,WHITE,850,LEFT,"title")
		icon(button,"time",25,h-29,16,WHITE)
		season_clock=txt(button,"",Rect2(39,h-44,150,30),15,WHITE,700,LEFT)
	else:
		cutout(button,A.thumb(id,"faces"),Rect2(w-79,0,79,h),lean_,6.,Vector2(.5,.32),{"melt":Vector2(.42,0.)})
		txt(button,"수호자 소환",Rect2(17,7,80,18),12,GOLD,800,LEFT)
		season_clock=txt(button,"",Rect2(82,7,88,18),12,WHITE,700,LEFT)
		txt(button,P.H[id].name,Rect2(14,25,w-92,29),20,WHITE,850,LEFT,"title")
	timer_tick()

func timer_tick():
	if season_clock:
		var remaining=maxi(0,current_period.periods.guardian.end-now)
		season_clock.text=duration(remaining)+" 남음"

func _arrivals():
	if not feature("request") or p.active or now<_last_arrival:return
	var state=P.request_state(p,now)
	if state.active.size()>=P.E.REQUEST_MAX or now<state.next:return
	_last_arrival=now+60000
	act("requestArrive",{},false)

func request_badge():
	if is_instance_valid(visited):visited.queue_free()
	visited=null
	if not feature("request"):return
	var state=P.request_state(p,now)
	var task=null
	for item in state.active:
		if item.done or (task==null and not item.seen):
			task=item
			if item.done:break
	if task==null:return
	var id=P.Q[task.id].hero
	var w=212. if wide else 148.
	var h=66. if wide else 54.
	var box=Rect2(W-edge-w,head_h+(70 if wide else 63),w,h)
	visited=click(ui_layer,box,"visitor",show_sheet.bind("request",{"id":task.id}),"light",{"lean":8.})
	var n=54. if wide else 42.
	portrait(visited,id,n*.5+12,h*.5,n)
	var x=n+21
	txt(visited,"부탁 완료" if task.done else "동료의 부탁",Rect2(x,9 if wide else 7,w-x-12,21 if wide else 17),14 if wide else 12,ROSE if task.done else SKY,750,LEFT)
	txt(visited,P.H[id].name,Rect2(x,31 if wide else 24,w-x-14,27 if wide else 23),19 if wide else 16,WHITE,800,LEFT)
	plate(visited,A.center(Vector2(n+8,h-13),23 if wide else 20),"dot",{"edge":1.6})
	icon(visited,"love" if task.done else "letter",n+8,h-13,14 if wide else 12,Color.WHITE)

func chapter():
	# 사진, 편성, 출격이 같은 기울기로 내려오는 세 장짜리 묶음.
	var slope_=.2
	var w=372.
	var hs=[152.,76.,74.]
	var gap=9.
	var x=W-edge-w
	var y=bottom-22.-hs[0]-hs[1]-hs[2]-gap*2.
	var stage=P.goal_stage(p)
	var boss=agenda.boss
	var site=P.chapters[(p.active.stage if p.active and p.active.mode=="main" else stage)-1]
	var card=click(ui_layer,Rect2(x,y,w,hs[0]),"chapter",app.go.bind("adventure",{}),"royal",{"corner":10.})
	Day.mark(card,false)
	var scene="event-oath" if agenda.mode=="oath" else "event-twin" if agenda.mode=="twin" else ""
	var view=A.texture(scene) if scene else A.scenery(site,true)
	# 판의 기울기는 17px에서 멈추므로 그림도 같은 각도로 맞춘다.
	var lean_=17.*50./hs[0]
	cutout(card,view,Rect2(0,0,w,hs[0]),lean_,10.,Vector2(.5,.12),{"wash":Color("223a80"),"wash_axis":Vector2(-1,0),"wash_from":.24,"wash_to":.86})
	# 모험 지도와 같은 차례로 읽히게 메인 스테이지는 보스 이름을 크게, 장소를 작게 적는다.
	var label=P.C.BOSSES[boss].name if boss and agenda.mode=="main" else agenda.theme.name if agenda.mode=="main" else mode_name(agenda.mode,p.active.get("side",""))
	var under=agenda.theme.name if boss and agenda.mode=="main" else P.C.BOSSES[boss].name if boss else "동료 선택 중" if agenda.pending else "전투 진행 중"
	if boss:
		cutout(card,A.bust("boss-"+boss,Vector2(w*.66,hs[0]),1.5,Vector2(.56,.52)),Rect2(w*.34,0,w*.66,hs[0]),lean_,10.,Vector2(.5,.5),{"melt":Vector2(.42,0.),"round":Vector4(0,1,1,0)})
	# 진행 중이면 글자가 길어져 그림의 밝은 후광까지 나간다. 그림 위 글자는 남색 꼬리표에 얹는다.
	var note_w=ceilf(A.measure(agenda.progress,14,800))+20.
	var note_=plate(card,Rect2(29,15,note_w,24),"tag",{"fill":Color("1b2a56e6"),"tone":false,"corner":3.,"lean":10.,"drop":Color.TRANSPARENT})
	txt(note_,agenda.progress,Rect2(0,0,note_w,24),14,GOLD,800)
	var px=27
	while px>18 and A.measure(label,px,850,"title")>(140. if boss else 240.):px-=1
	txt(card,label,Rect2(35,40,178,40),px,WHITE,850,LEFT,"title")
	txt(card,under,Rect2(28,82,170. if boss else 190.,26),16,WHITE,700,LEFT)
	var x2=x-slope_*(gap+hs[1])
	var y2=y+hs[0]+gap
	var squad=click(ui_layer,Rect2(x2,y2,w,hs[1]),"deck",show_sheet.bind("active" if p.active else "formation",{}),"light",{"lean":10.,"corner":10.})
	for i in P.TEAM:
		var cx=47.+i*56.
		if i<agenda.deck.size():
			portrait(squad,agenda.deck[i],cx,hs[1]*.5,50)
		else:
			plate(squad,A.center(Vector2(cx,hs[1]*.5),50),"dark")
			icon(squad,"plus",cx,hs[1]*.5,19,MUTE)
	duo(squad,"collection",w-39,26,27)
	txt(squad,"편성",Rect2(w-69,41,56,22),14,WHITE,750)
	departure(Rect2(x2-slope_*(gap+hs[2]),y2+hs[1]+gap,w,hs[2]))

func departure(rect):
	var stage=P.goal_stage(p)
	var cap="출격" if p.cleared<P.C.MAIN_STAGES else "다시 도전" if stage in p.perfect else "퍼펙트 도전"
	var side_mode=p.active and p.active.mode!="main"
	if p.active:
		cap="이어하기"
		if not side_mode:stage=p.active.stage
	var boss=P.chapters[stage-1].bosses[0]
	var b=click(ui_layer,rect,"depart",depart,"gold",{"corner":9.})
	b.sound="select"
	var w=rect.size.x
	var h=rect.size.y
	if not wide and not side_mode:
		cutout(b,A.bust("boss-"+boss,Vector2(132,h),1.25,Vector2(.56,.52)),Rect2(w-132,0,132,h),10.,9.,Vector2(.5,.5),{"melt":Vector2(.42,0.),"round":Vector4(0,1,1,0)})
	var x=27.
	if side_mode:
		icon(b,"play",x+20,h*.5,28,WHITE)
		x+=52.
	else:
		txt(b,"STAGE",Rect2(x+2,9,62,18),14,WHITE,850,LEFT,"slant",0,1)
		var nw=A.measure("%d"%stage,41,900,"num")
		txt(b,"%d"%stage,Rect2(x-3,21,nw+12,44),41,WHITE,900,LEFT,"num")
		x+=maxf(56.,nw+17.)
	plate(b,Rect2(x-6,15,2,h-30),"tag",{"fill":Color("1b2a5638"),"lean":10.,"corner":0.})
	x+=9.
	var space_=w-x-(40. if wide else 92.)
	var px=26
	while px>20 and A.measure(cap,px,900,"title")>space_:px-=1
	txt(b,cap,Rect2(x,10,space_,32),px,WHITE,900,LEFT,"title")
	var desc=mode_name(p.active.mode,p.active.get("side","")) if side_mode else "전투력 "+fmt(P.team_power(p))
	txt(b,desc,Rect2(x-1,h*.5+5,w-x-(40 if wide else 92),23),15 if wide else 14,WHITE,700,LEFT)
	if wide:icon(b,"next",w-33,h*.5,23,WHITE)

func depart():
	if p.active:app.resume()
	else:show_sheet("prepare",{"stage":P.goal_stage(p),"mode":"main"})

func build_jar():
	var rect=Rect2(edge-4,bottom-116,226,92) if wide else Rect2(W-edge-112,bottom-91,112,73)
	jar=click(ui_layer,rect,"idle",collect,"light",{"lean":7. if wide else 0.,"corner":9.})
	jar.sound=""
	var w=rect.size.x
	var h=rect.size.y
	if wide:
		icon(jar,"idle",50,h*.46,55)
		txt(jar,"별똥별",Rect2(88,13,w-100,23),16,MUTE,700,LEFT)
		idle_total=txt(jar,"0",Rect2(87,34,w-104,36),29,WHITE,850,LEFT,"num")
		idle_bar=meter(jar,Rect2(27,h-14,w-54,5),0.,GOLD)
	else:
		icon(jar,"idle",24,27,33)
		txt(jar,"별똥별",Rect2(45,8,w-52,18),12,MUTE,700,LEFT)
		idle_total=txt(jar,"0",Rect2(43,24,w-50,26),21,WHITE,850,LEFT,"num")
		idle_bar=meter(jar,Rect2(11,h-14,w-22,4),0.,GOLD)
	update_idle()

func update_idle():
	var reward=P.idle_reward(p,now)
	idle_total.text=fmt(reward)
	refill(idle_bar,(now-p.idleAt)/float(P.T.idleHours*P.HOUR))
	jar.disabled=reward<1

func idle_stars():
	if moon:return
	# 항아리가 가득 차 더 모이지 않을 때만 바닥에 떨어진다. 늘 놓여 있으면 뜻 없는 장식으로 보인다.
	var count=5 if now-p.idleAt>=P.T.idleHours*P.HOUR and P.idle_reward(p,now)>0 else 0
	if idle_shards.size()==count:return
	while idle_shards.size()>count:idle_shards.pop_back().queue_free()
	var span=minf(W*.5-34.,maxf(166.,portrait_width*.55))
	var tallness=minf(405.,feet_y-head_h-135.)
	var spots=[[-.62,.050],[.66,.085],[.97,.030],[-.98,.105],[.40,.012]]
	var forbidden=[]
	for node in ui_layer.get_children():
		if node is BaseButton or node==face_note:
			forbidden.append(node.get_rect().grow(27.))
	for n in idle_shards:forbidden.append(A.center(n.home_point,98.))
	for i in range(idle_shards.size(),count):
		var rel=spots[i]
		var target=Vector2(W*.5+span*rel[0],feet_y-maxf(29.,tallness*rel[1]))
		var point=target
		var cost=INF
		# Side buttons and the first greeting heart remain fully tappable on
		# short displays, even when the seventh-day shortcut is still present.
		for side in [signf(rel[0]),-signf(rel[0])]:
			for dx in [absf(rel[0]),.94,.81,.70,.54,1.]:
				for j in 21:
					var h=maxf(29.,tallness*rel[1])+(j%2*2-1)*ceili(j*.5)*16.
					if h<26 or h>tallness:continue
					var pt=Vector2(W*.5+side*span*dx,feet_y-h)
					var rating=pt.distance_to(target)
					if rating>=cost or pt.x<26 or pt.x>W-26:continue
					if forbidden.any(func(box):return box.has_point(pt)):continue
					var r=partner.sprite.get_global_rect()
					var local=pt+position-r.position
					if local.y>0. and local.y<r.size.y and absf(local.x-r.size.x*.5)<r.size.x*(.51 if local.y<r.size.y*.56 else .35)+16:rating+=120.
					if rating<cost:
						point=pt
						cost=rating
					if cost==0.:break
				if cost==0.:break
			if cost==0.:break
		forbidden.append(A.center(point,97.))
		idle_shards.append(Star.new().setup(self,point,i))
	if is_instance_valid(caption) and not caption.is_queued_for_deletion():avoid_caption(caption.pane)

func twinkle(at):
	haze_collect+=1
	if haze_collect==1 or haze_collect%4==0:sparkle(ui_layer,at,GOLD,.49)

func collect():
	var r=act("idle")
	if not r.ok:return
	app.cue("collect")
	var to=wallet.dust.get_global_rect().get_center()-position
	haze_collect=0
	if not idle_shards and jar:
		idle_shards.append(Star.new().setup(self,jar.get_global_rect().get_center()-position,0))
	for i in idle_shards.size():idle_shards[i].launch(to,i)
	idle_shards.clear()
	update_idle()
	update_alerts()
	credit("dust",r.reward,.0 if reduced else .43)

func greeting():
	if is_instance_valid(face_note):face_note.queue_free()
	face_note=null
	if p.petDay==current_day:return
	var spot=partner.position+partner.head if partner else Vector2(W*.5,feet_y*.43)
	spot+=Vector2(minf(portrait_width*.35,142),-40)
	face_note=layer(ui_layer,A.center(spot,50.))
	plate(face_note,A.center(Vector2(25,25),44),"float")
	icon(face_note,"heart",25,26,26)
	if not reduced:
		var tw=face_note.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(face_note,"position:y",spot.y-32,1.2)
		tw.tween_property(face_note,"position:y",spot.y-25,1.2)

func name_plate():
	if is_instance_valid(nameplate):nameplate.queue_free()
	var e=p.heroes[hero.id]
	var width=minf(W-2*edge,430 if wide else 474)
	var h=70. if wide else 62.
	var rect=Rect2((W-width)*.5-(18. if wide else 0.),base_y,width,h)
	affection_icons.clear()
	nameplate=layer(ui_layer,rect)
	var gap=74. if feature("garden") else 0.
	var n=rect.size.x-gap
	var b=click(nameplate,Rect2(0,0,n,h),"bond",show_sheet.bind("bond",{"id":hero.id}),"royal",{"corner":7.})
	badge(b,hero.rarity,23,h*.5-19,38)
	var reserve=95. if n<355. else 123.
	txt(b,hero.name,Rect2(70,5 if wide else 3,n-104-reserve,33),24 if wide else 21,WHITE,850,LEFT,"title")
	rapport_hint=txt(b,"",Rect2(n-52-reserve,h*.5-25,reserve,27),16 if wide else 14,ROSE,815,RIGHT)
	affinity_note=txt(b,"호감도 최대" if e.bond>=P.G.BOND_MAX else "호감도 %d"%e.bond,Rect2(n-52-reserve,h*.5-25,reserve,27),15 if wide else 13,Color("ffdfe8"),760,RIGHT)
	var sy=h-19.
	var empty=Color("ffffff48")
	for i in P.G.BOND_MAX:
		affection_icons.append(image(b,A.icon("love"),A.center(Vector2(27+i*12.6,sy),12.5),Color("ff7f9c") if i<e.bond else empty))
	var xx=160.
	if n>238:
		affinity_fill=meter(b,Rect2(xx,sy-3,n-xx-52,6),1. if e.bond>=10 else e.get("bondXp",0)/float(P.bond_need(e.bond)),Color("ff7f9c"))
		affinity_fill.get_parent().restyle("meter",{"fill":Color("8fa3dd"),"corner":3.,"lean":14.})
	icon(b,"next",n-27,h*.5,17,WHITE)
	if gap:
		var g=click(nameplate,Rect2(n+4,0,gap-4,h),"gift_tray",func():gift_tray(not gift_on),"light",{"lean":10.,"corner":7.})
		var total=0
		for id in P.G.GIFT_IDS:total+=p.gifts[id]
		# 세 가지 선물을 모두 합한 수라서 꽃다발 하나가 아니라 선물 상자로 나타낸다.
		icon(g,"gift",(gap-4)*.5,(h-17.)*.5,minf(38.,h-28.))
		txt(g,"선물 %s"%fmt(total),Rect2(1,h-23,gap-12,20),13,WHITE if total else MUTE,800,MID)

func set_view(value):
	quiet=value
	if quiet:
		if gift_on:gift_tray(false)
		if is_instance_valid(caption):caption.queue_free()
	vm.view=value
	for n in [ui_layer,bar,dock]:n.visible=not value
	$FullscreenExit.visible=value
	if print_mat:
		if glide and glide.is_valid():glide.kill()
		var target=1. if value else 0.
		if not is_node_ready() or reduced:
			clean_painting(target)
		else:
			glide=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			glide.tween_method(clean_painting,print_mat.get_shader_parameter("clean"),target,.42)

func clean_painting(progress:float):
	print_mat.set_shader_parameter("clean",progress)
	veil.modulate.a=1.-progress
	veil.visible=progress<.9999

func back():
	if quiet:set_view(false)
	elif gift_on:gift_tray(false)
	else:return false
	return true


func talk():
	if quiet:return set_view(false)
	if gift_on:gift_tray(false)
	var lines=P.lines.PARTNER_LINES[hero.id]
	var earned=p.petDay!=current_day and p.heroes[hero.id].bond<P.G.BOND_MAX
	if p.petDay!=current_day:
		var before=p.heroes[hero.id].bond
		var xp=p.heroes[hero.id].bondXp
		var previous=p.dreams
		var r=act("pet")
		if not r.ok:return
		var g=lines.greet
		var n=0
		for c in current_day:n+=c.unicode_at(0)
		say(g[n%g.size()])
		update_alerts()
		credit("dreams",p.dreams-previous)
		name_plate()
		greeting()
		bond_up(before,xp,P.G.GREETING_POINTS)
		app.cue("greet")
	else:
		_talk+=1
		var msgs=lines.talk.duplicate()
		var bond=p.heroes[hero.id].bond
		if bond>=P.lines.CLOSE_BOND:msgs.append(lines.close)
		say(msgs[(bond+_talk)%msgs.size()])
		app.cue("tap")
	hearts(earned)

func bond_up(before,xp,points,favorite=false):
	if before>=P.G.BOND_MAX:return
	var lv=p.heroes[hero.id].bond
	var label=rapport_hint
	var seq=label.create_tween()
	var advanced=lv>before
	if is_instance_valid(affinity_note):affinity_note.hide()
	label.text="호감도 +%d"%points
	label.add_theme_color_override("font_color",GOLD if favorite else ROSE)
	if not reduced:
		label.modulate.a=.0
		var y=label.position.y
		label.position.y+=5.
		seq.tween_property(label,"modulate:a",1.,.1)
		seq.parallel().tween_property(label,"position:y",y,.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if affinity_fill:
			var bar=affinity_fill
			var finish=bar.size.x if bar.visible else 0.
			bar.show()
			bar.size.x=bar.get_parent().size.x*xp/float(P.bond_need(before))
			var glide=bar.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			glide.tween_property(bar,"size:x",bar.get_parent().size.x if advanced else finish,.26)
			if advanced and lv<P.G.BOND_MAX:
				glide.tween_property(bar,"size:x",0.,.075)
				glide.tween_property(bar,"size:x",finish,.22)
	if advanced:
		seq.tween_interval(.37 if not reduced else .52)
		seq.tween_callback(func():
			label.text="기억 개방" if lv>=P.G.BOND_MAX else "호감도 %d ↑"%lv
			label.add_theme_color_override("font_color",GOLD if lv>=P.G.BOND_MAX else ROSE)
		)
		if not reduced:
			for n in range(before,mini(lv,affection_icons.size())):
				var heart=affection_icons[n]
				heart.pivot_offset=heart.size*.5
				seq.parallel().tween_property(heart,"scale",Vector2(1.28,1.28),.13).set_delay((n-before)*.047)
				seq.tween_property(heart,"scale",Vector2.ONE,.22).set_trans(Tween.TRANS_SINE)
	seq.tween_interval(1.16)
	seq.tween_property(label,"modulate:a",0.,.23)
	seq.tween_callback(func():
		if not is_instance_valid(affinity_note):return
		affinity_note.text="호감도 최대" if lv>=P.G.BOND_MAX else "호감도 %d"%lv
		affinity_note.show())
	if lv>=P.G.BOND_MAX:
		# Keep the receipt beside the bond meter, away from the visitor,
		# the favourite line, and the character's eyes on a compact phone.
		var tw=create_tween()
		tw.tween_interval(.95)
		tw.tween_callback(func():
			if app.top()==self:show_sheet("memory",{"id":hero.id})
		)

func hearts(earned=false,special=false):
	if reduced:return
	if partner:partner.hop()
	if is_instance_valid(flourish):
		flourish.visible=false
		flourish.queue_free()
	flourish=place(ui_layer,preload("res://ui/affection.gd").new(),screen)
	flourish.play(self,earned,special,1. if _talk%2 else -1.)

func say(value):
	if is_instance_valid(caption):
		caption.on_leave=Callable()
		caption.queue_free()
	caption=preload("res://ui/whisper.gd").new()
	place(ui_layer,caption,Rect2())
	caption.prepare(self,value)

func gift_tray(value):
	gift_on=value
	vm.gift=value
	if is_instance_valid(tray):tray.queue_free()
	if not value:return
	if is_instance_valid(caption):caption.queue_free()
	var w=minf(375.,W-edge*2)
	tray=plate(ui_layer,Rect2((W-w)*.5,base_y-108,w,99),"panel")
	var sw=(w-28)/4.
	for i in 3:
		var gift=P.G.GIFT_IDS[i]
		var n=p.gifts[gift]
		var b=click(tray,Rect2(11+sw*i,6,sw,85),"give_"+gift,give.bind(gift))
		art(b,A.frame("gifts",i),Rect2(sw*.5-27,3,54,53))
		txt(b,"%s   %d"%[P.G.GIFTS[gift].name,n],Rect2(0,55,sw,27),14,CREAM,700)
		if P.G.FAVORITE[hero.id]==gift:icon(b,"heart",sw-17,12,19)
		if not n or p.heroes[hero.id].bond>=P.G.BOND_MAX:
			b.modulate.a=.53
			b.disabled=true
		line(tray,11+sw*(i+1),21,1,WHEAT,53)
	var go_btn=click(tray,Rect2(11+sw*3,6,sw,85),"more_gifts",app.go.bind("garden",{"tab":"basket"}))
	icon(go_btn,"garden",sw*.5,31,36)
	txt(go_btn,"바구니",Rect2(0,55,sw,27),14,SKY,700)
	pulse_in(tray)
	if P.G.GIFT_IDS.all(func(k):return p.gifts[k]==0):
		note("선물은 정원 바구니에 %d분마다 1개씩 쌓입니다."%roundi(P.T.basketHours*60))

func give(gift):
	var before=p.heroes[hero.id].bond
	var xp=p.heroes[hero.id].bondXp
	var r=act("gift",{"id":hero.id,"gift":gift})
	if not r.ok:return
	app.cue("greet")
	gift_tray(false)
	say(r.line if r.line else "고맙습니다.")
	name_plate()
	hearts(r.points>0 and before<P.G.BOND_MAX,r.favorite)
	bond_up(before,xp,r.points,r.favorite)
	update_alerts()

func second():
	super.second()
	var c=P.calendar(now)
	if (c.day!=current_day or c.guardian!=current_period.guardian) and self==app.top():
		refresh()
		return
	timer_tick()
	update_idle()
	idle_stars()
	if app.top()==self:
		var ct=P.request_state(p,now).active.size()
		_arrivals()
		if P.request_state(p,now).active.size()!=ct:request_badge()

func uncovered():
	if hero.id!=p.partner or moon!=(p.lobby==p.partner) or (wide and not p.active and agenda.deck!=p.deck):
		refresh()
		return
	request_badge()
	update_idle()
	name_plate()
	update_alerts()


func credit(key,amount,delay=0.):
	# Reserve the number's own aperture, including on a phone in landscape.
	# The live wallet remains updated below the short-lived gain.
	var number=wallet[key]
	var slot=number.get_parent()
	var pos=number.position
	var val=number.size
	var root=layer(slot,Rect2(pos,val))
	var delta=txt(root,"+%s"%fmt(amount),Rect2(Vector2.ZERO,val),19 if wide else 16,AQUA,850,LEFT,"num")
	root.modulate.a=0.
	var tw=root.create_tween()
	if delay:tw.tween_interval(delay)
	tw.tween_property(number,"modulate:a",0.,.06)
	if not reduced:
		delta.position.y+=5.
		tw.parallel().tween_property(delta,"position:y",delta.position.y-5.,.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root,"modulate:a",1.,.11)
	tw.tween_interval(.47 if not reduced else .97)
	tw.tween_property(root,"modulate:a",0.,.09)
	tw.tween_property(number,"modulate:a",1.,.08)
	tw.tween_callback(root.queue_free)

func avoid_caption(area:Rect2):
	if not idle_shards:return
	if not area.has_area():
		for star in idle_shards:star.shift(star.home_point)
		return
	var blockers=[area.grow(29.)]
	var moving=[]
	for n in ui_layer.get_children():
		if n.is_queued_for_deletion():continue
		if n is BaseButton or n==face_note:
			blockers.append(n.get_rect().grow(27.))
	for star in idle_shards:
		if blockers[0].has_point(star.home_point):
			moving.append(star)
		else:
			star.shift(star.home_point)
			blockers.append(A.center(star.home_point,99.))
	if not moving:return
	var area_actor=Rect2(partner.position+partner.sprite_origin,partner.sprite.size)
	var mid=area_actor.get_center()
	var face=Rect2(area_actor.position+area_actor.size*Vector2(.135,.22),area_actor.size*Vector2(.73,.32)).grow(14.)
	# Short screens need a second row, near the arch above the head.
	var left=maxf(28.,W*.5-310.)
	var right=minf(W-28.,W*.5+310.)
	var points=[]
	for y in range(roundi(feet_y-19.),int(head_h)+24,-27):
		for side in [-1,1]:
			for j in range(0,ceili((right-left)*.5),27):
				var q=Vector2((right-j if side==1 else left+j),y).round()
				if face.has_point(q):continue
				var collides=false
				for r in blockers:
					if r.has_point(q):
						collides=true
						break
				if not collides:points.append(q)
	var reserved=[]
	for star in moving:
		var best=INF
		var spot=star.home_point
		for q in points:
			var cost=q.distance_to(star.home_point)
			if cost>best:continue
			if area_actor.grow(13.).has_point(q):cost+=380.
			if signf(q.x-mid.x)!=signf(star.home_point.x-mid.x):cost+=34.
			for r in reserved:
				if r.has_point(q):
					cost+=10000.
					break
			if cost<best:
				spot=q
				best=cost
		reserved.append(A.center(spot,100.))
		star.shift(spot)


# Receipts on this screen share the available space with three rails.
# Test both edges of each obstacle. Prefer open space near the moon.
func place_notice(extent:Vector2):
	var danger=[]
	var soft=[]
	var start=Vector2(edge,head_h+6.)
	var finish=Vector2(W-edge,base_y-8.)-extent
	var desired=Vector2((W-extent.x)*.5,head_h+(9. if wide else 62.))
	for child in ui_layer.get_children():
		if child.is_queued_for_deletion() or not child.visible:continue
		if child is BaseButton or child==face_note or child==tray:
			danger.append(child.get_rect().grow(7.))
	if is_instance_valid(caption) and not caption.is_queued_for_deletion():danger.append(caption.pane.grow(6.))
	if partner:
		var front=Rect2(partner.position+partner.sprite_origin,partner.sprite.size)
		var relative=Vector2(hero.art.frame.x,hero.art.frame.y+26)*(A.region.side[hero.id]/512.)
		var cell=A.box(A.region.figures[hero.id])
		var pupil=front.position+(relative-cell.position)*front.size/cell.size
		danger.append(A.center(pupil,Vector2(188.,137.)*(front.size.x/cell.size.x)*(A.region.side[hero.id]/512.)))
		soft.append(front.grow(12.))
	if print_mat:
		var mount=print_mat.get_shader_parameter("display")
		var anchor=focus_map.get(hero.id,[.5,.21])
		var focus=Vector2(mount.x+mount.z*anchor[0],mount.y+mount.w*anchor[1])
		danger.append(A.center(focus,Vector2(mount.z*.39,mount.w*.16)))
	for s in idle_shards:soft.append(A.center(s.seat,48.))
	var columns=[desired.x,start.x,finish.x]
	var rows=[desired.y,start.y,finish.y]
	for r in danger:
		columns.append(r.position.x-extent.x-1.)
		columns.append(r.end.x+1.)
		rows.append(r.position.y-extent.y-1.)
		rows.append(r.end.y+1.)
	var best=INF
	var point=desired
	for x in columns:
		for y in rows:
			var pos=Vector2(x,y).round()
			if pos.x<start.x or pos.x>finish.x or pos.y<start.y or pos.y>finish.y:continue
			var cost=pos.distance_to(desired)
			if cost>=best:continue
			var rect=Rect2(pos,extent)
			for r in danger:
				if rect.intersects(r):cost+=1500.+rect.intersection(r).get_area()
			for r in soft:
				if rect.intersects(r):cost+=86.
			if cost<best:
				point=pos
				best=cost
	return point

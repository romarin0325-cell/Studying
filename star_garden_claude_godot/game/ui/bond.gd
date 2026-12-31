extends "res://ui/sheet.gd"
## Story and progression always ask the profile for the current entry. A
## claim receipt is never recomputed from the currently highlighted button.
const Doll=preload("res://ui/figure.gd")
var hero_id=""
var hero
var data
var favorite
var task
var current
var reply
var cast
var maxed=false
var gem
var prior=-1
var spot=Vector2.ZERO

func build():
	if page_id=="partners":
		partners()
		return
	hero_id=vm.id if page_id=="bond" else P.Q[vm.id].hero
	hero=P.H[hero_id]
	data=p.heroes[hero_id]
	favorite=P.G.FAVORITE[hero_id]
	match page_id:
		"bond":bond()
		"request":request()


func bond():
	if not data.owned:
		frame(hero.name,"인연",479,454)
		prose("아직 보유하지 않은 동료입니다.",WHITE,18,MID)
		primary()
		end()
		return
	maxed=data.bond>=P.G.BOND_MAX
	var need=P.bond_need(data.bond)
	var exp=data.get("bondXp",0)
	var next=need-exp
	var h=161.
	var zone
	if wide:frame("인연","",1080,760,{"icon":"heart","aside":500.,"pad":28.,"head":84.})
	else:
		frame(hero.name,"인연",579,914,{"icon":"heart"})
		zone=layer(body,Rect2(0,y,bw,h),true)
	var x=2.
	var width=bw-4.
	var card=body
	var top=y-4.
	if not wide:
		# 좁은 창에서는 상반신 그림이 카드의 왼쪽을 채운다.
		var fog=[Color("fff7f9"),Color("ffeaf0")] if bright else [Color("4a3570"),Color("3b2b63")]
		plate(zone,Rect2(0,0,bw,h),"velvet",{"fill":fog,"tone":bright,"facet":0.,"edge":0.,"corner":8.})
		var w=roundf(bw*.46)
		cast=cutout(zone,A.bust(hero_id,Vector2(w,h),1.62,Vector2(.47,.44)),Rect2(0,0,w,h),0.,8.,Vector2(.5,.5),{"slash":h*SLOPE,"round":Vector4(1,0,0,1)})
		plate(zone,Rect2(w+3.-h*SLOPE,0,h*SLOPE+4.,h),"tag",{"fill":ROSE,"lean":SLOPE*50.,"steep":true,"corner":0.,"facet":0.,"drop":Color.TRANSPARENT})
		spot=Vector2(w*.47,h*.42)
		card=zone
		top=10.
		x=w+8.
		width=bw-x-12.
		txt(card,hero.title,Rect2(x,top,width,24),15,MUTE,720,LEFT)
		bond_strip(card,Rect2(x-1,top+30,width,26),data.bond)
		top+=62.
	txt(card,"호감도",Rect2(x,top+3,60,28),16,CREAM,780,LEFT)
	txt(card,"%d"%data.bond,Rect2(x+56,top-4,44,38),30,ROSE,900,LEFT,"num")
	txt(card,"/ %d"%P.G.BOND_MAX,Rect2(x+(94 if data.bond>9 else 78),top+4,60,28),16,MUTE,800,LEFT,"num")
	var rest="최고 호감도" if maxed else "다음 하트까지 호감 %d"%next
	if wide:
		bond_strip(card,Rect2(x+140,top+3,minf(250.,width-140.),27),data.bond)
		meter(card,Rect2(x,top+43,width,8),1. if maxed else float(exp)/need,ROSE)
		txt(card,rest,Rect2(x,top+55,width,26),15,ROSE,820,RIGHT)
		y+=92.
	else:
		meter(card,Rect2(x,top+38,width,7),1. if maxed else float(exp)/need,ROSE)
		txt(card,rest,Rect2(x,top+51,width,26),15,ROSE,820,LEFT)
		y+=h+13.
	var line_=vm.get("reply","")
	if not line_:line_=word()
	var dialogue=plate(body,Rect2(0,y,bw,63),"velvet",{"fill":[Color("fff7f9"),Color("ffeaf0")] if bright else [Color("4a3570"),Color("3b2b63")],"trim":Color("ffb7c8") if bright else Color("a06aa8"),"facet":0.})
	reply=para(dialogue,A.compose(line_,bw-30,17,555,"title"),15,13,bw-30,17,CREAM,555,MID,4,"title")
	dialogue.size.y=reply.size.y+26
	y+=dialogue.size.y+15
	gifts()
	memory_card()
	tasks()
	var has_partner=hero_id==p.partner
	actions(["partners","파트너 바꾸기" if has_partner else "파트너로",show_sheet.bind("partners") if has_partner else choose.bind(hero_id)],["confirm","닫기",dismiss],.56)
	if wide:
		fit_aside(600.)
		zone=portrait_side()
	end()
	if vm.has("sent"):
		var last=vm.sent
		vm.erase("sent")
		if not reduced:
			var tween=reply.create_tween()
			reply.visible_ratio=.0
			tween.tween_property(reply,"visible_ratio",1.,minf(.73,reply.text.length()*.026))
			cheer()
			if last.hearts:sparkle(zone,spot,ROSE,1.51)
		var gain="+%d"%last.points
		var gw=A.measure(gain,24,900,"num")+58.
		var pop=plate(zone,Rect2(spot.x-gw*.5,spot.y-10.,gw,36.),"tag",{"fill":Color("c8264e"),"tone":false,"corner":6.,"lean":8.})
		image(pop,A.icon("love"),A.center(Vector2(24,18),21))
		txt(pop,gain,Rect2(38,0,gw-46,36),24,WHITE,900,LEFT,"num")
		var anim=pop.create_tween()
		if not reduced:anim.tween_property(pop,"position:y",maxf(8.,spot.y-74.),.56).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		anim.tween_interval(.51)
		anim.tween_property(pop,"modulate:a",0.,.27)
		anim.tween_callback(pop.queue_free)

# 넓은 창의 왼쪽. 상반신 그림 앞에 전투에서 쓰는 모습이 서서 선물에 반응한다.
func portrait_side():
	var h=aside_box.size.y
	var w=aside-14.
	var navy=Color("14204f")
	stage_art(A.bust(hero_id,Vector2(w,h),2.15,Vector2(.45,.37)),ROSE,{"wash":Color(navy,.93),"wash_axis":Vector2(0,1),"wash_from":.55,"wash_to":.90})
	var foot_x=w-h*SLOPE
	var n=178.
	var box=Rect2(foot_x+4.-n*.42,h-n-18.,n,n)
	image(aside_box,A._light,A.center(Vector2(box.get_center().x,box.end.y-4.),Vector2(n*.92,n*.20)),Color(.06,.10,.28,.42))
	cast=Doll.new().configure(aside_box,hero_id,box,reduced)
	spot=box.get_center()-Vector2(0,n*.12)
	var low=layer(aside_box,Rect2(26,h-118.,box.position.x-30.,100))
	Day.mark(low,false)
	var px=40
	while px>26 and A.measure(hero.name,px,900,"title")>low.size.x-4.:px-=1
	txt(low,hero.name,Rect2(-2,8,low.size.x,px*1.36),px,WHITE,900,LEFT,"title")
	txt(low,hero.title,Rect2(0,64,low.size.x,25),16,Color("dbe6ff"),700,LEFT)
	return aside_box

# 선물을 받았을 때. 전신은 뛰고, 상반신 그림은 살짝 고개를 든다.
func cheer():
	if cast.has_method("hop"):
		cast.hop()
		return
	cast.pivot_offset=Vector2(cast.size.x*.5,cast.size.y)
	var nod=cast.create_tween()
	nod.tween_property(cast,"scale",Vector2(1.035,1.035),.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	nod.tween_property(cast,"scale",Vector2.ONE,.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# 선물을 받기 전에는 동료가 먼저 말을 건다. 하루 동안 같은 말을 유지한다.
func word():
	var lines=P.lines.PARTNER_LINES[hero_id]
	var list_=lines.talk.duplicate()
	if p.heroes[hero_id].bond>=P.lines.CLOSE_BOND:list_.append(lines.close)
	return list_[absi(hash(P.calendar(now).day+hero_id))%list_.size()]

func gifts():
	section("선물하기","" if maxed else "좋아하는 선물   "+P.G.GIFTS[favorite].name,ROSE)
	var width=(bw-16)/3
	var h=123.
	for i in P.G.GIFT_IDS.size():
		var key=P.G.GIFT_IDS[i]
		var n=p.gifts[key]
		var fav=favorite==key
		var okay=n>0 and not maxed
		var c=click(body,Rect2(i*(width+8),y,width,h),"give_"+key,give.bind(key) if okay else null,"plate",{"trim":Color("ff8fa9"),"edge":2.} if fav else {})
		if fav:icon(c,"heart",16,16,22)
		art(c,A.frame("gifts",i),Rect2(6,4,width-12,65),Vector2(.5,.58),Color.WHITE if okay else Color(.83,.83,.88,.74))
		txt(c,P.G.GIFTS[key].name+"  ×"+str(n),Rect2(4,66,width-8,25),16,CREAM if okay else MUTE,675)
		var gain=P.gift_points(hero_id,key)
		txt(c,"호감 +%d"%gain,Rect2(4,91,width-8,23),15,ROSE if fav else GOLD,620)
	y+=h+12
	if not maxed and feature("garden") and p.gifts.values().all(func(n):return n==0):
		row_button("basket","정원의 선물 바구니",app.go.bind("garden",{"tab":"basket"}),"jade","garden",16,44)

func give(key):
	var r=act("gift",{"id":hero_id,"gift":key})
	if not r.ok:return
	vm.reply=r.line if r.line else "고맙습니다."
	vm.sent=r
	app.cue("bond_up" if r.hearts else "greet")
	var opened=r.hearts and p.heroes[hero_id].bond>=P.G.BOND_MAX
	refresh()
	if opened:note(hero.name+"   ·   인연의 기억 해금!")

func memory_card():
	var open_=has_memory(hero_id)
	var story=P.stories[hero_id]
	var c=click(body,Rect2(0,y,bw,109),"memory",show_sheet.bind("memory",{"id":hero_id}),"plate" if open_ else "dark")
	if open_:art(c,A.thumb(hero_id,"album"),Rect2(7,5,73,99))
	else:icon(c,"lock",41,54,33,MUTE)
	var width=bw-128
	txt(c,"인연의 기억",Rect2(89,11,width,22),14,SKY,760,LEFT)
	txt(c,story.title,Rect2(89,34,width,32),19,CREAM,750,LEFT,"title")
	txt(c,"감상하기" if open_ else "호감도 %d 달성 시 해금"%story.unlockBond,Rect2(89,70,width,23),15,SKY if open_ else MUTE,740 if open_ else 620,LEFT)
	icon(c,"next",bw-24,54,21,WHEAT)
	y+=122

func tasks():
	if not hero_id in P.request_heroes:return
	var st=P.request_state(p,now)
	var count=st.claimed.filter(func(id):return id in P.Q and P.Q[id].hero==hero_id).size()
	var after=hero_id in st.after
	for entry in st.active:
		if P.Q[entry.id].hero==hero_id:
			request_row(entry)
			break
	txt(body,"부탁",Rect2(4,y,51,30),16,WHITE,680,LEFT)
	for j in 3:image(body,A.icon("star"),A.center(Vector2(60+j*27,y+14),21),Color("ffc21f") if j<count else Color("c9d6e8") if bright else Color("4b5b97"))
	var msg="후일담   ·   "+P.lines.AFTERWORDS[hero_id].title if after and has_memory(hero_id) else "인연의 기억 해금 후 공개" if after else "%d / 3"%count
	txt(body,msg,Rect2(139,y,bw-144,30),15,GOLD if after else WHITE,660,RIGHT)
	y+=34

func partners():
	frame("파트너","홈에 함께할 동료",652,852,{"icon":"people"})
	var list_=P.H.keys().filter(func(id):return p.heroes[id].owned)
	var cols=4 if bw>=545. else 3
	var w=(bw-(cols-1)*8)/cols
	var h=w+33.
	for i in list_.size():
		var id=list_[i]
		var grade=P.H[id].rarity
		var on=id==p.partner
		var b=click(body,Rect2(i%cols*(w+8.),y+i/cols*(h+9.),w,h),"partner_"+id,choose.bind(id),"plate",{"fill":A.tints(grade),"tone":bright,"trim":A.LEMON if on else A.GRADE[grade],"edge":3. if on else 1.3})
		art(b,A.thumb(id),Rect2(5,7,w-10,w-9))
		plate(b,Rect2(1,w-3,w-2,h-w+2),"plate" if bright else "dark",{"corner":7.,"round":Vector4(0,0,1,1),"edge":0.,"drop":Color.TRANSPARENT})
		badge(b,grade,6,5,33)
		if on:
			plate(b,Rect2(w-29,6,23,23),"gold",{"corner":12.,"lean":0.})
			icon(b,"check",w-17.5,17.5,15,Color("24407f"))
		plate(b,Rect2(w-41,w-26,37,19),"tag",{"fill":Color("c8264e"),"tone":false,"corner":10.,"lean":0.})
		image(b,A.icon("love"),A.center(Vector2(w-31,w-16.5),12))
		txt(b,str(p.heroes[id].bond),Rect2(w-26,w-26,20,19),14,Color.WHITE,900,MID,"num").add_theme_color_override("font_color",Color.WHITE)
		txt(b,P.H[id].name,Rect2(5,w,w-10,h-w-2),15,CREAM,790)
	y+=ceili(float(list_.size())/cols)*(h+9)
	primary("닫기")
	end()

func choose(id):
	if act("partner",{"id":id}).ok:
		# Only confirmation completes the bond sheet. Back keeps the old
		# partner and the caller's scroll position. Home refreshes on uncover.
		app.close(false,"bond" if page_id=="partners" else "")
		note("파트너   ·   "+P.H[id].name)

func request():
	var id=vm.id
	task=P.Q[id]
	var state=P.request_state(p,now)
	for candidate in state.active:
		if candidate.id==id:current=candidate
	if not current:
		frame(hero.name,"동료의 부탁",461,624,{"icon":"letter"})
		prose("이미 완료한 부탁입니다." if id in state.claimed else "지금은 진행할 수 없는 부탁입니다. 새 부탁이 도착하면 홈에 표시됩니다.",WHITE,17)
		primary()
		end()
		return
	if not vm.has("fresh"):
		vm.fresh=not current.seen and not current.done
		if vm.fresh:act("requestSeen",{"id":id})
	var thanks=current.done
	frame(hero.name,"감사 인사" if thanks else "동료의 부탁",610,899,{"icon":"heart" if thanks else "letter"})
	var h=clampf(bw*.47,163.,214.)
	var bg=layer(body,Rect2(0,y,bw,h),true)
	cutout(bg,"lobby-wide",Rect2(0,0,bw,h),0.,8.,Vector2(.5,.62),{"dusk":0. if bright else 1.})
	cast=Doll.new().configure(bg,hero_id,Rect2(4,9,bw-8,h-19),reduced)
	pin(bg,10,11,"부탁 %d / 3"%task.order,WHITE,14,true,26)
	for j in 6:
		var t=j*TAU/6+.33
		var point=Vector2(bw*.5+cos(t)*bw*.37,h*.51+sin(t)*h*.27)
		glint(bg,point.x,point.y,12.+j,Color(GOLD,.73),1.+j*.14)
	y+=h+15
	var text=task.thanks if thanks else task.arrive
	for j in text.size():
		var font_px=17 if not wide else 18
		var clean=A.compose(text[j],bw-22,font_px,610,"title")
		var sentence=para(body,clean,11,y,bw-22,font_px,WHITE if j<text.size()-1 else CREAM,610,MID,4,"title")
		y+=sentence.size.y+10
		if not vm.get("shown",false):pulse_in(sentence,.095+j*.12,Vector2(0,8),.31)
	if not vm.get("shown",false) and thanks:
		sparkle(bg,Vector2(bw*.58,h*.43),ROSE,1.24)
	vm.shown=true
	space(6)
	var box=plate(body,Rect2(0,y,bw,154),"jade" if thanks else "plate")
	txt(box,task.title,Rect2(16,12,bw-32,29),19,GOLD,775,LEFT)
	var desc=para(box,task.hint,16,49,bw-32,16,CREAM,625,LEFT,4)
	var start=desc.position.y+desc.size.y+9
	var needed=P.request_goal(task.id)
	var count=mini(current.count,needed)
	meter(box,Rect2(16,start+8,bw-106,8),float(count)/needed,AQUA if thanks else GOLD)
	txt(box,"%d / %d"%[count,needed],Rect2(bw-85,start,68,25),16,AQUA if thanks else GOLD,680,RIGHT)
	var reward=P.E.REQUEST_REWARD
	var bottom=start+57
	var idx=P.G.GIFT_IDS.find(favorite)
	image(box,A.frame("gifts",idx),A.center(Vector2(36,bottom),43))
	txt(box,"%s ×%d"%[P.G.GIFTS[favorite].name,reward.gifts],Rect2(63,bottom-14,bw*.47-51,30),16,WHITE,690,LEFT)
	icon(box,"heart",bw*.56,bottom,27)
	txt(box,"호감 +%d"%reward.bond,Rect2(bw*.56+20,bottom-14,bw*.44-27,30),16,ROSE,695,LEFT)
	box.size.y=bottom+31
	y+=box.size.y+6
	if thanks:primary("감사 인사 받기",thank,"thank","gold","gift")
	else:actions(["decline","다음에" if vm.fresh else "그만두기",decline],["accept","들어줄게" if vm.fresh else "닫기",dismiss])
	end()

func decline():
	if act("requestDecline",{"id":vm.id}).ok:
		close_sheet()
		note("부탁을 미뤘습니다. 나중에 다시 찾아옵니다.")

func thank():
	var before=data.bond
	var xp=data.bondXp
	var stock=p.gifts[favorite]
	var result=act("requestThank",{"id":vm.id})
	if not result.ok:return
	app.cue("bond_up" if result.afterword else "collect")
	var gained=p.gifts[favorite]-stock
	var text="%s ×%d"%[P.G.GIFTS[favorite].name,gained] if gained else "선물 보관함이 가득 찼습니다."
	close_sheet()
	var host=app.top()
	if result.afterword:text="후일담 해금   ·   "+P.lines.AFTERWORDS[hero_id].title
	elif before<P.G.BOND_MAX and (host.page_id!="home" or hero_id!=p.partner):
		text+="   ·   "+hero.name+" 호감 +%d"%result.points
	if host.page_id!="home":
		host.sparkle(host,host.size*Vector2(.5,.31),ROSE,1.8)
	elif hero_id!=p.partner:
		var plate=host.nameplate.get_rect()
		host.sparkle(host,Vector2(plate.end.x-34.,plate.get_center().y),ROSE,.7)
	if host.page_id=="home" and hero_id==p.partner:
		host.hearts(before<P.G.BOND_MAX)
		host.bond_up(before,xp,result.points)
	elif before<P.G.BOND_MAX and p.heroes[hero_id].bond>=P.G.BOND_MAX:text+="\n인연의 기억 해금!"
	note(text)

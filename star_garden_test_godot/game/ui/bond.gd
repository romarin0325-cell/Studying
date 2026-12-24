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
		prose("먼저 이 동료를 만나 주세요.",WHITE,18,MID)
		primary()
		end()
		return
	maxed=data.bond>=P.G.BOND_MAX
	var need=P.bond_need(data.bond)
	var exp=data.get("bondXp",0)
	var next=need-exp
	frame(hero.name,"인연",579,914,{"icon":"heart"})
	var zone=layer(body,Rect2(0,y,bw,161),true)
	cover(zone,"eyes-"+hero_id,Rect2(Vector2.ZERO,zone.size),Vector2(.39,.4),Color(1.,.9,1.,.5))
	gradient(zone,Rect2(Vector2.ZERO,zone.size),[Color("fff4ff1b"),Color("f1f6ffc3"),Color("fff9f3f9"),Color("fffbf8ff")] if sunlit else [Color("08183225"),Color("0e1a37a0"),Color("0b172af9"),Color("0b152dfb")],true,[0.,.21,.51,1.])
	var w=minf(bw*.38,176.)
	haze(zone,w*.5,70,w*1.56,w*1.46,Color(ROSE,.29))
	cast=Doll.new().configure(zone,hero_id,Rect2(3,9,w-6,145),reduced)
	var x=w+9.
	var width=bw-x-12
	txt(zone,hero.title,Rect2(x,10,width,24),16,GOLD,670,LEFT)
	bond_strip(zone,Rect2(x-1,40,width,26),data.bond)
	txt(zone,"호감도  %d / %d"%[data.bond,P.G.BOND_MAX],Rect2(x,72,width,32),22,CREAM,765,LEFT)
	meter(zone,Rect2(x,111,width,7),1. if maxed else float(exp)/need,ROSE)
	txt(zone,"가장 가까운 사이예요" if maxed else "다음 하트까지  %d"%next,Rect2(x,124,width,26),15,Color("ffadc1"),655,LEFT)
	y+=174
	var line_=vm.get("reply","")
	if not line_:line_="함께한 기억이 열려 있어요." if maxed else "가장 좋아하는 선물   ·   "+P.G.GIFTS[favorite].name
	var dialogue=plate(body,Rect2(0,y,bw,63),"velvet")
	reply=para(dialogue,A.compose(line_,bw-30,17,555,"title"),15,13,bw-30,17,CREAM,555,MID,4,"title")
	dialogue.size.y=reply.size.y+26
	y+=dialogue.size.y+15
	gifts()
	memory_card()
	tasks()
	var has_partner=hero_id==p.partner
	actions(["partners","파트너 바꾸기" if has_partner else "파트너로",show_sheet.bind("partners") if has_partner else choose.bind(hero_id)],["confirm","닫기",dismiss],.56)
	end()
	if vm.has("sent"):
		var last=vm.sent
		vm.erase("sent")
		if not reduced:
			var tween=reply.create_tween()
			reply.visible_ratio=.0
			tween.tween_property(reply,"visible_ratio",1.,minf(.73,reply.text.length()*.026))
			cast.hop()
			if last.hearts:sparkle(zone,Vector2(w*.5,78),ROSE,1.51)
		var n=txt(zone,"+%d"%last.points,Rect2(0,65,w,49),26,ROSE if last.favorite else GOLD,790,MID,"body",3)
		var anim=n.create_tween()
		if not reduced:anim.tween_property(n,"position:y",11.,.56).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		anim.tween_interval(.51)
		anim.tween_property(n,"modulate:a",0.,.27)
		anim.tween_callback(n.queue_free)

func gifts():
	var width=(bw-16)/3
	var h=123.
	for i in P.G.GIFT_IDS.size():
		var key=P.G.GIFT_IDS[i]
		var n=p.gifts[key]
		var fav=favorite==key
		var okay=n>0 and not maxed
		var c=click(body,Rect2(i*(width+8),y,width,h),"give_"+key,give.bind(key) if okay else null,"velvet" if fav else "plate",{"trim":Color(ROSE,.79) if fav else Color(MUTE,.36)})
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
	vm.reply=r.line if r.line else "고마워요."
	vm.sent=r
	app.cue("bond_up" if r.hearts else "greet")
	var opened=r.hearts and p.heroes[hero_id].bond>=P.G.BOND_MAX
	refresh()
	if opened:note(hero.name+"   ·   인연의 기억이 열렸어요!")

func memory_card():
	var open_=has_memory(hero_id)
	var story=P.stories[hero_id]
	var c=click(body,Rect2(0,y,bw,109),"memory",show_sheet.bind("memory",{"id":hero_id}),"royal" if open_ else "dark")
	if open_:art(c,A.thumb(hero_id,"album"),Rect2(7,5,73,99))
	else:icon(c,"lock",41,54,33,MUTE)
	var width=bw-128
	txt(c,"인연의 기억",Rect2(89,11,width,22),14,GOLD,680,LEFT)
	txt(c,story.title,Rect2(89,34,width,32),19,CREAM,750,LEFT,"title")
	txt(c,"감상하기" if open_ else "호감도 %d에서 열려요"%story.unlockBond,Rect2(89,70,width,23),15,SKY if open_ else MUTE,600,LEFT)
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
	for j in 3:icon(body,"star",60+j*29,y+14,23,Color.WHITE if j<count else Color(.48,.61,.73,.42))
	var msg="후일담   ·   "+P.lines.AFTERWORDS[hero_id].title if after and has_memory(hero_id) else "인연의 기억 뒤에 후일담이 열려요" if after else "%d / 3"%count
	txt(body,msg,Rect2(139,y,bw-144,30),15,GOLD if after else MUTE,610,RIGHT)
	y+=34

func partners():
	frame("파트너","함께 정원에 설 동료",652,852,{"icon":"people"})
	var list_=P.H.keys().filter(func(id):return p.heroes[id].owned)
	var cols=4 if bw>=545. else 3
	var w=(bw-(cols-1)*8)/cols
	var h=w+33.
	for i in list_.size():
		var id=list_[i]
		var grade=P.H[id].rarity
		var on=id==p.partner
		var b=click(body,Rect2(i%cols*(w+8.),y+i/cols*(h+9.),w,h),"partner_"+id,choose.bind(id),"active" if on else "plate",{"trim":GOLD if on else Color(A.GRADE[grade],.54)})
		art(b,A.thumb(id),Rect2(5,7,w-10,w-13))
		badge(b,grade,6,5,33)
		if on:icon(b,"check",w-16,17,19,AQUA)
		icon(b,"heart",21,w-1,17)
		txt(b,str(p.heroes[id].bond),Rect2(33,w-10,27,20),14,ROSE,730,LEFT)
		txt(b,P.H[id].name,Rect2(5,w+4,w-10,27),16,CREAM,720)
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
		prose("이미 감사 인사를 받았어요." if id in state.claimed else "지금은 맡을 수 없는 부탁이에요.",WHITE,17)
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
	cover(bg,"bright-lobby" if bright else "garden",Rect2(0,0,bw,h),Vector2(.51,.14))
	gradient(bg,Rect2(0,0,bw,h),[Color("0b1e3470"),Color("0717340f"),Color("051129ce")])
	haze(bg,bw*.5,h*.56,h*2.2,h*1.8,Color(ROSE if thanks else GOLD,.38))
	cast=Doll.new().configure(bg,hero_id,Rect2(4,9,bw-8,h-19),reduced)
	tag(bg,Rect2(10,11,85,27),"부탁 %d / 3"%task.order,GOLD,15)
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
		note("부탁을 미뤄 두었어요. 나중에 다시 찾아와요.")

func thank():
	var before=data.bond
	var xp=data.bondXp
	var stock=p.gifts[favorite]
	var result=act("requestThank",{"id":vm.id})
	if not result.ok:return
	app.cue("bond_up" if result.afterword else "collect")
	var gained=p.gifts[favorite]-stock
	var text="%s ×%d"%[P.G.GIFTS[favorite].name,gained] if gained else "선물 보관함이 가득 찼어요."
	close_sheet()
	var host=app.top()
	if result.afterword:text="후일담이 열렸어요   ·   "+P.lines.AFTERWORDS[hero_id].title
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
	elif before<P.G.BOND_MAX and p.heroes[hero_id].bond>=P.G.BOND_MAX:text+="\n인연의 기억이 열렸어요!"
	note(text)

extends "res://ui/sheet.gd"
const LABELS={"dreams":"꿈의결정","dust":"별가루","bouquet":"꽃다발","choice":"UR"}
var track="login"
var steps
var options=[]
var claimable_steps=[]
var total=0
var choice=""
var last
var left=7
var cards={}
var go_btn
var selection
var details
var picked
var notes
var glow

func build():
	steps=P.beginner_state(p)
	options=P.ur_choices(p)
	if page_id=="ur":select_ur()
	else:show_steps()

func choose_track(id):
	vm.track=id
	vm.scroll_sheet=0
	refresh()

func show_steps():
	track=vm.get("track","login")
	if not P.PUBLIC:
		for d in steps.days:
			var part=d[track]
			d.claimed=part.claimed
			d.claimable=part.claimable
			d.reward=part.reward
	claimable_steps=steps.days.filter(func(d):return d.claimable)
	left=steps.days.filter(func(d):return not d.claimed).size()
	last=steps.days.back()
	frame("초보자 미션","" if P.PUBLIC else "누적 출석  %d / 7일"%steps.count,580,913,{"foot":79. if claimable_steps.size()>1 else 18.,"icon":"sprout"})
	if not P.PUBLIC:
		var tw=(bw-8.)*.5
		var raw=P.beginner_state(p).days
		for id in ["login","task"]:
			var label="출석 보상" if id=="login" else "일차별 미션"
			var tab=btn(body,Rect2(0 if id=="login" else tw+8,y,tw,44),"track_"+id,label,choose_track.bind(id),"active" if id==track else "dark",17)
			if raw.any(func(row):return row[id].claimable):dot(tab,tw-14,10,10)
		y+=54.
	var ribbon_y=y
	var h=small_height()
	var n=clampf(h*1.414,90.,119.)
	var c=plate(body,Rect2(0,y,bw,n),"velvet",{"corner":-10.,"trim":GOLD})
	haze(c,bw*.23,n*.5,bw*.49,n*1.07,Color(GOLD,.42))
	var m=minf(n*.61,bw*.161)
	var l=mini(5,options.size())
	for j in l:
		var i=[0,4,1,3,2][j] if l==5 else j
		var offset=i-(l-1)*.5
		var face=portrait(c,options[i].id,bw*.242+offset*m*.427,n*.432+absf(offset)*n*.081,m)
		face.rotation=offset*.173
	glint(c,bw*.238,n*.811,19,GOLD)
	glint(c,bw*.12,n*.148,16,GOLD,1.35)
	glint(c,bw*.41,n*.211,13,GOLD,1.18)
	var x=bw*.47
	txt(c,"최종 보상" if P.PUBLIC else "7일 출석 보상",Rect2(x,n*.089,bw-x-9,n*.262),15,GOLD,635,LEFT)
	txt(c,"원하는 UR 동료 한 명",Rect2(x,n*.344,bw-x-9,n*.301),22,CREAM,715,LEFT,"title",1)
	var get_ur=last.claimable if P.PUBLIC else last.login.claimable
	var has_ur=last.claimed if P.PUBLIC else last.login.claimed
	var label="미션 %d개 남음"%left if P.PUBLIC else "출석 %d일 남음"%(7-steps.count)
	txt(c,"선택 가능" if get_ur else "수령 완료" if has_ur else label,Rect2(x,n*.64,bw-x-9,n*.258),16,AQUA if get_ur else WHITE,650,LEFT)
	y+=n+14.
	var shift=(bw-50.)/6
	var k=0
	for d in steps.days:
		var reached=d.unlocked
		var done=d.claimed
		var focus=d.claimable
		var bg="jade" if done else "royal" if focus else "plate" if reached else "dark"
		var node=plate(body,Rect2(0,y,bw,h),bg,{"corner":-8.,"inlay":0.})
		var cc=AQUA if done else GOLD if focus else WHITE if reached else MUTE
		var pin=plate(node,Rect2(8,h*.5-16,32,32),"float",{"trim":Color(cc,.6)})
		if done or not reached:icon(pin,"check" if done else "lock",16,16,18,cc)
		else:txt(pin,str(d.day),Rect2(0,0,32,32),17,cc,850)
		var col=CREAM if reached else MUTE
		var title=d.task.text if P.PUBLIC or track=="task" else "%d일차 출석"%d.day
		var status="수령 완료" if done else "달성" if focus else "진행 중" if reached else "이전 미션 완료 후" if P.PUBLIC else "%d일차에 열림"%d.day
		if not P.PUBLIC and track=="login":status="수령 완료" if done else "출석 완료" if focus else "출석 %d일 남음"%(d.day-steps.count)
		if not P.PUBLIC and track=="task" and reached:status="%d일차 미션"%d.day
		var reward_x=bw-169.
		txt(node,title,Rect2(48,5,reward_x-53,h*.451),17,col,720,LEFT)
		txt(node,status,Rect2(48,h*.464,reward_x-53,h*.429),14,cc if done or focus else MUTE,590,LEFT)
		# Locked rows reserve precisely the same two columns.
		write_rewards(node,d.reward,Rect2(reward_x,0,84,h))
		var text="완료" if done else "선택" if focus and d.reward.has("choice") else "받기" if focus else "진행 중" if reached else "잠김"
		var b=btn(node,Rect2(bw-79,h*.5-22,70,44),"step_"+str(d.day),text,claim.bind([d.day]),"gold" if focus else "off",16)
		b.disabled=not focus
		if not focus:b.modulate.a=.67 if reached else .48
		if reached:node.set_meta("action","task_"+str(d.day))
		y+=h+7
		var dx=25.+shift*k
		if k<6:line(body,dx,ribbon_y+n+5,shift,AQUA if done else Color("8bacc450"),2.)
		if done:glint(body,dx,ribbon_y+n+6.,13.,cc)
		else:plate(body,A.center(Vector2(dx,ribbon_y+n+6),9 if reached else 6),"float",{"high":cc if reached else DEEP,"low":cc if reached else DEEP,"trim":cc})
		k+=1
	if claimable_steps.size()>1:primary("모두 받기",claim.bind([1,2,3,4,5,6,7]),"sprout_all","gold","gift")
	end(3.)
	if steps.count>=6 and not vm.has("scroll_sheet"):scroll_host.set_deferred("scroll_vertical",roundi(y-bh))

func small_height():
	return clampf((bh-(88. if P.PUBLIC else 142.))/8.414,59.,78.)

func write_rewards(node,reward,rect):
	var keys=LABELS.keys().filter(func(k):return reward.get(k,0))
	for j in keys.size():
		var key=keys[j]
		var x=rect.position.x
		var y_=rect.size.y*.5+26.*(j-(keys.size()-1)*.5)
		var value=reward[key]
		if key=="bouquet":art(node,A.frame("gifts",2),Rect2(x-1,y_-12,24,24))
		else:icon(node,"dream" if key=="dreams" else "dust" if key=="dust" else "star",x+11,y_,21)
		txt(node,"UR 선택" if key=="choice" else fmt(value),Rect2(x+26,y_-13,59,26),15,SKY if key=="dreams" else GOLD,730,LEFT)

func claim(days):
	var items={"dreams":0,"dust":0,"bouquet":0}
	var choose=false
	for day in days:
		var status=P.beginner_state(p)
		var d=status.days[day-1]
		if not P.PUBLIC:d=d[track]
		if not d.claimable:continue
		var args={"day":day,"kind":track}
		if d.reward.has("choice"):
			if not status.choice:
				choose=true
				continue
			args.choice=status.choice
		var r=act("beginnerClaim",args)
		if not r.ok:return
		for k in items:items[k]+=r.reward.get(k,0)
	if choose:
		show_sheet("ur")
		return
	var words=reward_words(items)
	if words:
		app.refresh(app.base)
		app.cue("harvest")
		if not P.beginner_state(p).active:close_sheet()
		else:
			var screen_=refresh()
			var b=app.by_key("step_"+str(days[0]))
			if b:
				var target=screen_.get_global_transform().affine_inverse()*b.get_global_rect().get_center()
				sparkle(screen_,target,GOLD,1.54)
		note(words)

func reward_words(items):
	var result=[]
	for k in items:
		if k in LABELS and k!="choice" and items[k]:result.append(LABELS[k]+"  +"+fmt(items[k]))
	return "   ·   ".join(result)

func select_ur():
	choice=vm.get("choice","")
	frame("UR 동료 선택","초보자 미션 최종 보상" if P.PUBLIC else "7일 출석 보상",753,894,{"icon":"crown","foot":90.})
	prose("이미 함께하는 동료를 고르면 강화 재료가 돼요.",WHITE)
	var n=clampf(.237*panel_h,149.,196.)
	selection=layer(body,Rect2(0,y,bw,n))
	y+=n+13
	var cols=4 if bw<451 else 5
	var width=(bw+8)/cols-8.
	var h=width+34.
	for i in options.size():
		var data=options[i]
		var id=data.id
		var b=click(body,Rect2((i%cols)*(width+8),y+floorf(i/float(cols))*(h+10),width,h),"ur_"+id,pick.bind(id),"plate")
		art(b,A.figure(id),Rect2(1,3,width-2,width-3))
		var bg=gradient(b,Rect2(2,width-24,width-4,46),[Color("04112500"),Color("041325da")])
		txt(b,P.H[id].name,Rect2(4,width-10,width-8,23),16,CREAM,745,MID,"body",1)
		txt(b,"보유 · 강화" if data.owned else P.H[id].role.get_slice(" · ",0),Rect2(4,width+10,width-8,21),13,AQUA if data.owned else MUTE,600)
		cards[id]=b
	y+=ceilf(options.size()/float(cols))*(h+10)
	end()
	pick(choice,false)

func pick(id,animate=true):
	vm.choice=id
	choice=id
	for key in cards:
		cards[key].restyle("active" if id==key else "plate",{"corner":-7.,"edge":2. if id==key else 1.})
	for child in selection.get_children():
		child.hide()
		child.queue_free()
	for child in foot.get_children():
		child.hide()
		child.queue_free()
	var n=selection.size.y
	var x=minf(n,bw*.43)
	var enabled=false
	var title="동료를 골라요"
	var c=plate(selection,Rect2(0,0,bw,n),"velvet",{"corner":-9.})
	haze(c,x*.5,n*.5,x*1.4,n,Color(GOLD,.38))
	if id:
		var h=P.H[id]
		enabled=true
		var b=click(c,Rect2(0,0,x,n),"more",show_sheet.bind("hero",{"id":id}))
		art(b,A.figure(id),Rect2(5,6,x-10,n-12))
		if animate:pulse_in(b,.0,Vector2(9,0),.21)
		icbtn(c,Rect2(bw-47,8,40,40),"ur_info","info",show_sheet.bind("hero",{"id":id}),"float",21)
		txt(c,h.name,Rect2(x,10,bw-x-52,37),24,GOLD,770,LEFT,"title")
		txt(c,h.role,Rect2(x,46,bw-x-12,27),16,CREAM,675,LEFT)
		var note_="이미 보유한 동료예요. 강화 재료 하나를 받습니다." if p.heroes[id].owned else "새 동료로 합류해요. 초상화를 눌러 특기와 궁극기를 살펴보세요."
		para(c,note_,x,80,bw-x-13,15,AQUA if not p.heroes[id].owned else ROSE,580)
		var last_=h.name.unicode_at(h.name.length()-1)-0xac00
		title=h.name+("과" if last_>=0 and last_<11172 and last_%28 else "와")+" 함께하기"
	else:
		icon(c,"crown",x*.5,n*.5,minf(.62*x,101.))
		txt(c,"UR 동료 선택",Rect2(x,22,bw-x-12,42),23,GOLD,770,LEFT,"title")
		para(c,"아래에서 함께할 동료 한 명을 골라 주세요.",x,76,bw-x-15,17,CREAM,630)
	var buttons=actions(["return","돌아가기",dismiss],["ur_confirm",title,confirm,"gold" if enabled else "off"],.312,18)
	buttons[1].disabled=not enabled

func confirm():
	if not choice:return
	var result=act("beginnerClaim",{"day":7,"choice":choice,"kind":"login"})
	if not result.ok:return
	var words=reward_words(result.reward)
	app.close(true)
	app.refresh(app.base)
	if result.has("hero"):
		var label="초보자 미션 최종 보상" if P.PUBLIC else "7일 출석 보상"
		if words:label+="   ·   "+words
		app.open("reveal",{"banner":"normal","items":[result.hero],"cost":0,"label":label})
	elif words:note(words)

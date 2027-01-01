extends "res://ui/shell.gd"
## All editions share the same chapter view. The active stage catalogue is the
## sole source of part and chapter boundaries. A list and a chart open exactly
## the same preparation dialog.
const StarPath=preload("res://ui/star_path.gd")
var mode="main"
var cycle=0
var tier="easy"
var event
var space:Rect2
var start_y=0.
var next_stage=1
var area
var aside
var chart
var chart_side
var stage_hot=0
var chest
var event_boundary=0
var clock_nodes=[]

# The settlement covers this page with the just-completed arena. Spread
# navigation, the map frame and its nine live seals over separate frames.
# Dismissing immediately always makes the full menu available synchronously.
var return_step=0
var return_time=0.
var chart_to_mount=Rect2()

func build():
	if vm.erase("returning"):
		mode=vm.get("mode","main")
		return_step=1
		set_process(true)
		return
	set_process(false)
	mount_route()

func _process(dt):
	if return_step==0 or app.suspended or app.blocked or is_queued_for_deletion():return
	return_time+=minf(dt,.05)
	if return_time<.14:return
	return_time=.0
	return_part()

func return_part():
	match return_step:
		1:
			return_step=2
			mount_route()
		2:
			return_step=3
			mount_mode()
		3:
			return_step=0
			if chart_to_mount.has_area():map_sheet(chart_to_mount)
			set_process(false)

func mount_route():
	next_stage=mini(p.cleared+1,P.C.MAIN_STAGES)
	cycle=clampi(vm.get("cycle",(P.goal_stage(p)-1)/P.C.CHAPTER_STAGES),0,(next_stage-1)/P.C.CHAPTER_STAGES)
	tier=app.session.get("tier","easy")
	event=P.active_event(now,p.eventFlip)
	event_boundary=P.period("event",now).end
	var modes={"main":"메인"}
	if feature("draft"):modes.weekly="드래프트"
	if feature("monthly"):modes.monthly="토벌"
	if feature("event"):modes[event]="서약" if event=="oath" else "쌍성"
	mode=vm.get("mode","main")
	if mode in ["oath","twin"]:mode=event
	if not mode in modes:mode="main"
	vm.mode=mode
	area=part_of(cycle)
	if mode=="main":chapter_sky()
	else:skyfield()
	var col_width=minf(inside.size.x,1450. if wide else 760.)
	space=Rect2((W-col_width)*.5,head_h+7,col_width,inside.size.y-19)
	start_y=space.position.y
	if modes.size()>1:
		var w=minf(580.,space.size.x)
		var rect=Rect2(space.position.x,start_y,w,46 if wide else 44)
		var nav=tabs(self,rect,modes,mode,swap_mode,17 if wide else 16,"mode_")
		if event in nav:
			var trigger=nav[event]
			# 좁은 화면에서는 꼬리표가 탭 밖, 화면 끝으로 나가지 않게 당긴다.
			pin(trigger,minf(trigger.size.x*.5+(18. if wide else 16.),trigger.size.x-(0. if wide else 52.)),-7.,"이벤트",ROSE,12,true,19.)
		if wide:
			var label="진행 중인 전투" if p.active else "편성"
			var key_="active" if p.active else "formation"
			btn(self,Rect2(space.end.x-166,start_y,166,46),"party",label,show_sheet.bind(key_),"button",17,"people")
			power_note(Rect2(space.end.x-372,start_y,194,46))
		start_y+=58 if wide else 51
	if return_step:return
	mount_mode()

func mount_mode():
	if mode=="main":
		if wide:main_wide()
		else:main_tall()
	else:
		challenge()
	shell()

func second():
	if return_step:return
	super.second()
	if not app.stack and mode in ["oath","twin"] and P.active_event(now,p.eventFlip)!=event:
		refresh()
		return
	for item in clock_nodes:
		var label=item[0]
		if is_instance_valid(label):label.text=duration(item[1]-now)+item[2]
	if not app.stack and now>=event_boundary:refresh()

func uncovered():
	while return_step:return_part()
	if now>=event_boundary:refresh()
	else:super.uncovered()

func swap_mode(key):
	if mode==key:return
	vm.mode=key
	vm.erase("scroll")
	refresh()

func change_part(id):
	var info=P.C.PARTS[id-1]
	if info.first>p.cleared+1:
		show_sheet("part",{"part":id})
		return
	var first=info.chapterAt
	change_cycle(clampi((next_stage-1)/P.C.CHAPTER_STAGES,first,first+info.chapters.size()-1))

func change_cycle(n):
	if n*P.C.CHAPTER_STAGES>p.cleared:
		note("스테이지 %d 클리어 시 해금됩니다."%(n*P.C.CHAPTER_STAGES))
		return
	if n==cycle:return
	vm.cycle=n
	vm.erase("scroll")
	refresh()

func select_stage(stage):
	if stage>p.cleared+1:
		note("스테이지 %d부터 순서대로 도전할 수 있습니다."%(p.cleared+1))
		return
	if p.active:show_sheet("active")
	else:show_sheet("prepare",{"mode":"main","stage":stage})

func switch_view():
	app.session.chart_list=not app.session.get("chart_list",false)
	refresh()

func chapter_row(parent,rect):
	# 네 장뿐인 체험판은 한 줄로 끝낸다. 부는 색 대신 자물쇠와 이름으로 구분한다.
	var total=P.C.CHAPTER_STAGES
	var count=P.C.MAIN_STAGES/total
	var from=0
	var last=count
	if count>6:
		from=area.chapterAt
		last=from+area.chapters.size()
	var g=2.
	var n=last-from
	var step=(rect.size.x+g)/n
	for j in n:
		var idx=from+j
		var current=idx==cycle
		var unlocked=idx*total<=p.cleared
		var qty=clampi(p.cleared-idx*total,0,total)
		var stars=0
		for i in total:
			if idx*total+i+1 in p.perfect:stars+=1
		var r=Rect2(rect.position+Vector2(j*step,0),Vector2(step-g,rect.size.y))
		var chip=click(parent,r,"chapter_"+str(idx+1),change_cycle.bind(idx),"active" if current else "light" if unlocked else "off",{"lean":10.,"corner":7.})
		chip.sound="select" if unlocked else "deny"
		var w=chip.size.x
		var h=chip.size.y
		if unlocked:
			txt(chip,"%d장"%(idx+1),Rect2(7,h*.08,w-14,h*.52),18 if wide else 17,WHITE,850,MID,"slant")
			txt(chip,"완료" if qty==total else "%d / %d"%[qty,total],Rect2(4,h*.54,w-13,h*.38),14,WHITE if current else AQUA if qty==total else MUTE,700)
			if stars==total:icon(chip,"perfect-mark",w-20,13,17)
		else:
			icon(chip,"lock",w*.5-19,h*.5,14,MUTE)
			txt(chip,"%d장"%(idx+1),Rect2(w*.5-9,0,40,h),17,MUTE,800,LEFT,"slant")

func map_header(rect):
	var x=rect.position.x
	var y=rect.position.y
	var w=rect.size.x
	var h=rect.size.y
	var name_=area.chapters[cycle-area.chapterAt]
	var px=30 if wide else 25
	var slab=plate(self,Rect2(x-2,y+(h-34)*.5,66 if wide else 58,34),"caption",{"corner":4.,"lean":10.})
	txt(slab,"%d장"%(cycle+1),Rect2(3,0,slab.size.x-8,34),19 if wide else 17,WHITE,850,MID,"slant")
	var left=x+slab.size.x+9
	var tw=A.measure(name_,px,850,"title")
	marker(self,left-2,y+h*.5+px*.24,tw+8,px*.36)
	txt(self,name_,Rect2(left,y,w-slab.size.x-118,h),px,WHITE,850,LEFT,"title")
	var list=app.session.get("chart_list",false)
	icbtn(self,Rect2(x+w-44,y+(h-44)*.5,44,44),"view","map" if list else "list",switch_view,"float",21)
	icbtn(self,Rect2(x+w-95,y+(h-44)*.5,44,44),"records","history",show_sheet.bind("records"),"float",20)

func main_tall():
	var top=start_y
	var x=space.position.x
	var w=space.size.x
	chapter_row(self,Rect2(x,top,w,50))
	top+=55
	map_header(Rect2(x,top,w,46))
	# "새 규칙" 이름표가 장 제목의 밑줄에 닿지 않게 그만큼 띄운다.
	top+=47+(7 if app.rule_new(P.rule_of(cycle*P.C.CHAPTER_STAGES)) else 0)
	if trail_strip(Rect2(x,top,w,36)):top+=40
	var foot=space.end.y
	var ready_=79.
	if H>=700.:
		goal_card(Rect2(x,foot-ready_+3.,w,ready_-3.))
		foot-=ready_+4.
	map_sheet(Rect2(x-2,top,w+4,foot-top))

## 이 장의 규칙 한 줄. 누르면 그림과 함께 자세히 볼 수 있다.
func trail_strip(rect):
	var id=P.rule_of(cycle*P.C.CHAPTER_STAGES)
	if not id:return false
	var r=P.trail_rules[id]
	var fresh=app.rule_new(id)
	var strip=click(self,rect,"trail_rule",show_sheet.bind("trail",{"cycle":cycle}),"light",{"lean":10.,"corner":4.})
	var h=rect.size.y
	var tile=plate(strip,Rect2(0,0,h*1.35,h),"tag",{"fill":Color(r.color),"corner":4.,"lean":10.,"drop":Color.TRANSPARENT})
	icon(tile,"rule-"+id,h*.66,h*.5,h*.62,INK if id in ["shower","mist","temple","ruins","canyon"] else Color.WHITE)
	var x=h*1.35+11.
	var nw=A.measure(r.name,16,840)+3.
	txt(strip,r.name,Rect2(x,0,nw,h),16,WHITE,840,LEFT)
	x+=nw+9.
	txt(strip,r.short,Rect2(x,0,rect.size.x-x-34.,h),14,MUTE,650,LEFT)
	icon(strip,"info",rect.size.x-19.,h*.5,17,SKY)
	if fresh:pin(strip,h*1.35-2.,-9.,"새 규칙",ROSE,12,true,18.)
	return true

func main_wide():
	var gap=24.
	var width=clampf(space.size.x*.315,378.,430.)
	var left=space.size.x-width-gap
	var side_x=space.end.x-width
	var top=start_y
	var x=space.position.x
	map_header(Rect2(x,top,left,52))
	var rule_w=minf(392.,left-A.measure(area.chapters[cycle-area.chapterAt],30,850,"title")-210.)
	if rule_w>250.:trail_strip(Rect2(x+left-rule_w-112.,top+7.,rule_w,38))
	chapter_row(self,Rect2(side_x,top,width,54))
	chart_side=Rect2(side_x,top+66,width,space.end.y-top-66.)
	var going=p.active.stage if p.active and p.active.mode=="main" and (p.active.stage-1)/P.C.CHAPTER_STAGES==cycle else goal_here()
	preview_stage(clampi(going,cycle*9+1,cycle*9+9))
	map_sheet(Rect2(x,top+54,left,space.end.y-top-54))

func map_sheet(rect):
	if return_step:
		chart_to_mount=rect
		return
	if not app.session.get("chart_list",false):
		chart=place(self,StarPath.new(),rect)
		chart.mount(self,cycle)
		pulse_in(chart,0.,Vector2(0,8),.21)
		return
	var wrap=scroll(self,rect,"map_list")
	var w=rect.size.x
	var total=P.C.CHAPTER_STAGES
	var y=3
	for j in total:
		var stage=cycle*total+j+1
		var info=P.chapters[stage-1]
		var done=stage<=p.cleared
		var active=stage==next_stage and not done
		var perfect=stage in p.perfect
		var row=click(wrap,Rect2(0,y,w,66),"stage_"+str(stage),select_stage.bind(stage),"active" if active else "light" if done else "dark",{"lean":8.})
		app.stream.on_press(row,app.stream.stage_art.bind(stage))
		txt(row,"%d"%stage,Rect2(16,0,44,66),25,WHITE if active or done else MUTE,900,MID,"num")
		image(row,A.boss(info.bosses[0]),Rect2(63,3,60,60),Color.WHITE if active or done else Color(.67,.69,.76,.8))
		txt(row,P.C.BOSSES[info.bosses[0]].name,Rect2(134,9,w-201,27),18,WHITE if active or done else MUTE,800,LEFT)
		txt(row,info.name,Rect2(133,35,w-200,22),14,MUTE,600,LEFT)
		if perfect:icon(row,"perfect-mark",w-38,33,27)
		else:icon(row,"check" if done else "play" if active else "lock",w-38,33,21,AQUA if done else WHITE if active else MUTE)
		y+=73
	extent(wrap,y+7)

## 보고 있는 장에서 다음에 할 스테이지. 장을 다 깼으면 퍼펙트가 남은 곳을 가리킨다.
func goal_here():
	return P.goal_stage(p,cycle*P.C.CHAPTER_STAGES+1,(cycle+1)*P.C.CHAPTER_STAGES)

func preview_stage(level):
	if stage_hot==level:return
	stage_hot=level
	if is_instance_valid(aside):
		aside.hide()
		aside.queue_free()
	var info=P.chapters[level-1]
	var enemy=P.C.BOSSES[info.bosses[0]]
	var own=level in p.perfect
	var beaten=level<=p.cleared
	var blocked=level>next_stage
	aside=plate(self,chart_side,"panel")
	var w=aside.size.x
	var h=aside.size.y
	var top=clampf(h*.44,160.,330.)
	var navy=Color("223a80") if bright else Color("1b2656")
	var view=plate(aside,Rect2(0,0,w,top),"royal",{"lean":0.,"corner":14.,"round":Vector4(1,1,0,0),"drop":Color.TRANSPARENT})
	Day.mark(view,false)
	var boss=cutout(view,A.bust("boss-"+info.bosses[0],Vector2(w-2,top-1),2.25,Vector2(.60,.46)),Rect2(1,1,w-2,top-1),0.,13.,Vector2(.5,.5),{"round":Vector4(1,1,0,0),"wash":navy,"wash_axis":Vector2(-.45,.9),"wash_from":.46,"wash_to":.92,"gray":.55 if blocked else 0.})
	if not reduced:
		boss.modulate.a=.0
		boss.create_tween().tween_property(boss,"modulate:a",1.,.16)
	stage_flag(view,level,54.)
	pin(view,24,top-97,"퍼펙트 클리어" if own else "클리어" if beaten else "잠김" if blocked else "다음 목표",GOLD if own else AQUA if beaten else MUTE if blocked else SKY,13)
	txt(view,info.name,Rect2(24,top-70,w-40,22),15,CREAM,650,LEFT)
	txt(view,enemy.name,Rect2(23,top-50,w-36,42),29,WHITE,850,LEFT,"title")
	var y=top+16.
	txt(aside,"보스 특성",Rect2(24,y,127,24),15,SKY,800,LEFT)
	y+=29.
	for t_ in boss_points(info.bosses[0]):
		if y>h-150.:break
		var small=t_.begins_with("(")
		if small:y-=5.
		else:plate(aside,Rect2(25,y+8,6,6),"tag",{"fill":A.AQUA,"corner":1.,"lean":0.})
		var line_=para(aside,A.compose(t_,w-68,14 if small else 16,600),39,y,w-64,14 if small else 16,MUTE if small else WHITE,600,LEFT,3)
		y+=line_.size.y+7.
	var foot_y=h-122.
	line(aside,22,foot_y,w-44.)
	icon(aside,"dream",37,foot_y+22,22)
	txt(aside,"첫 클리어",Rect2(54,foot_y+6,80,33),14,MUTE,650,LEFT)
	txt(aside,"완료" if beaten else "+"+fmt(P.stage_reward(level)),Rect2(116,foot_y+6,w*.5-120,33),17,WHITE,850,LEFT,"num" if not beaten else "body")
	icon(aside,"dream",w*.54+10,foot_y+22,22)
	txt(aside,"퍼펙트",Rect2(w*.54+27,foot_y+6,70,33),14,MUTE,650,LEFT)
	txt(aside,"완료" if own else "+%d"%P.G.PERFECT_REWARD,Rect2(w*.54+74,foot_y+6,w*.46-94,33),17,WHITE,850,RIGHT,"num" if not own else "body")
	btn(aside,Rect2(17,h-74,w-34,58),"preview_stage","잠긴 스테이지" if blocked else "출격 준비" if not p.active else "이어하기" if p.active.mode=="main" and p.active.stage==level else "진행 중인 전투 보기",select_stage.bind(level),"off" if blocked else "gold",20,"lock" if blocked else "")

func challenge():
	var panel=preload("res://ui/trials.gd").new()
	add_child(panel)
	panel.mount(app,mode,vm)

func part_of(chapter):
	var found=P.C.PARTS[0]
	for item in P.C.PARTS:
		if chapter>=item.chapterAt:found=item
	return found

func chapter_sky():
	# 장마다 다른 그림을 화면 전체에 깐다. 낮에는 그대로, 밤에는 푸르게 가라앉힌다.
	var box=Rect2(outer.position.x,head_h-12.,outer.size.x,bottom-head_h+20.)
	var tex=A.texture("map-%d"%(cycle%4+1))
	var bg=moonlit(cover(self,tex,box,Vector2(.5,.5)))
	if not reduced:
		bg.scale=Vector2(1.035,1.035)
		bg.create_tween().tween_property(bg,"scale",Vector2.ONE,1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if bright:gradient(self,Rect2(box.position,Vector2(box.size.x,150)),[Color("ffffffc8"),Color("ffffff00")])
	else:gradient(self,box,[Color("121a4088"),Color("121a4000"),Color("121a4055")])

func power_note(rect):
	var value=fmt(P.team_power(p))
	var tw=A.measure(value,22,850,"num")
	txt(self,"전투력",Rect2(rect.position,Vector2(rect.size.x-tw-13,rect.size.y+2)),15,MUTE if mode!="main" else WHITE,700,RIGHT)
	txt(self,value,Rect2(rect.end.x-tw-8,rect.position.y,tw+8,rect.size.y),22,WHITE,850,LEFT,"num")

## 세로 화면 아래에 다음 목표를 바로 띄운다. 지도를 훑지 않아도 이어서 출격할 수 있다.
func goal_card(rect):
	if p.active:return run_card(rect)
	var level=goal_here()
	var info=P.chapters[level-1]
	var boss=info.bosses[0]
	var card=click(self,rect,"goal",select_stage.bind(level),"light",{"lean":8.,"corner":9.})
	var h=rect.size.y
	var w=rect.size.x
	cutout(card,A.bust("boss-"+boss,Vector2(118,h),1.22,Vector2(.52,.52)),Rect2(0,0,118,h),0.,9.,Vector2(.5,.5),{"slash":h*SLOPE,"round":Vector4(1,0,0,1)})
	var state="퍼펙트" if level in p.perfect else "클리어" if level<=p.cleared else "다음 목표"
	txt(card,"%d"%level,Rect2(116,9,60,32),27,WHITE,900,LEFT,"num")
	var nx=116.+A.measure("%d"%level,27,900,"num")+8.
	pin(card,7.,h-27.,state,GOLD if level in p.perfect else AQUA if level<=p.cleared else SKY,12,true,20)
	# 아직 받지 않은 보상만 적는다.
	var prize=P.stage_reward(level) if level>p.cleared else P.G.PERFECT_REWARD if not level in p.perfect else 0
	if prize:
		# 반복해서 받는 보상으로 읽히지 않게 조건을 함께 적는다.
		txt(card,"첫 클리어" if level>p.cleared else "퍼펙트",Rect2(nx+4,5,w-127.-nx-4.,18),12,MUTE,760,LEFT)
		icon(card,"dream",nx+12,31,17)
		txt(card,"+"+fmt(prize),Rect2(nx+24,20,w-127.-nx-24.,22),15,SKY,850,LEFT,"num")
	txt(card,P.C.BOSSES[boss].name,Rect2(114,40,w-114-126,27),19,WHITE,850,LEFT,"title")
	var go_=plate(card,Rect2(w-127,10,113,h-20),"gold",{"lean":10.,"corner":7.})
	txt(go_,"출격 준비",Rect2(5,0,103,h-20),19,WHITE,900,MID,"title")

## 진행 중인 전투가 있을 때의 목표 카드. 다음 스테이지의 보상이 아니라 실제로 이어질 전투를 보인다.
func run_card(rect):
	var note_=preload("res://ui/voyage.gd").read(p)
	var main=note_.mode=="main"
	var card=click(self,rect,"goal",show_sheet.bind("active"),"light",{"lean":8.,"corner":9.})
	var h=rect.size.y
	var w=rect.size.x
	var face=A.bust("boss-"+note_.boss,Vector2(118,h),1.22,Vector2(.52,.52)) if note_.boss else {"weekly":"mode-draft","monthly":"mode-moon","oath":"mode-oath","twin":"mode-twin"}.get(note_.mode,"mode-draft")
	cutout(card,face,Rect2(0,0,118,h),0.,9.,Vector2(.5,.5),{"slash":h*SLOPE,"round":Vector4(1,0,0,1)})
	pin(card,7.,h-27.,"진행 중",SKY,11,true,20)
	var step="동료 선택 %d / %d"%[p.active.draft.size(),P.TEAM] if note_.pending else "%s %d / %d"%["보스" if note_.mode=="monthly" else "웨이브",note_.wave,note_.total]
	var nx=116.
	if main:
		txt(card,"%d"%note_.stage,Rect2(116,9,60,32),27,WHITE,900,LEFT,"num")
		nx+=A.measure("%d"%note_.stage,27,900,"num")+10.
	txt(card,step,Rect2(nx,14,w-127.-nx-6.,24),15,SKY,850,LEFT)
	txt(card,P.C.BOSSES[note_.boss].name if main and note_.boss else note_.theme.name if main else mode_name(note_.mode,p.active.get("side","")),Rect2(114,40,w-114-126,27),19,WHITE,850,LEFT,"title")
	var go_=plate(card,Rect2(w-127,10,113,h-20),"gold",{"lean":10.,"corner":7.})
	txt(go_,"이어하기",Rect2(5,0,103,h-20),19,WHITE,900,MID,"title")

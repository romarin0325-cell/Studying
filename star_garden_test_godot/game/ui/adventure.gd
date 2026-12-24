extends "res://ui/shell.gd"
## All editions share the same chapter view. The active stage catalogue is the
## sole source of part and chapter boundaries. A list and a chart open exactly
## the same preparation dialog.
const MapPlate=preload("res://ui/atlas_plate.gd")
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
var always=Color("0a1836e9")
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
	cycle=clampi(vm.get("cycle",(next_stage-1)/P.C.CHAPTER_STAGES),0,(next_stage-1)/P.C.CHAPTER_STAGES)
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
	var dawn=cycle*P.C.CHAPTER_STAGES>=P.C.PART_STAGES
	area=P.C.PARTS[1 if dawn else 0]
	var key="event-twin" if dawn or mode in ["twin","monthly"] else "event-oath"
	sky(key,.51 if mode=="main" else .38)
	if bright:
		gradient(self,screen,[Color("effeff4e"),Color("e5f4ff77"),Color("eee7ceb0")])
	elif dawn:
		gradient(self,screen,[Color("86424f28"),Color("c8487126"),Color("310f2ba1")])
	var col_width=minf(inside.size.x,1450. if wide else 760.)
	space=Rect2((W-col_width)*.5,head_h+7,col_width,inside.size.y-19)
	start_y=space.position.y
	if modes.size()>1:
		var w=minf(631.,space.size.x)
		var rect=Rect2(space.position.x,start_y,w,47 if wide else 45)
		var nav=tabs(self,rect,modes,mode,swap_mode,17,"mode_")
		if event in nav:
			var trigger=nav[event]
			var color=Color("f9d589") if event=="oath" else Color("adb7ff")
			for caption in trigger.get_children():
				if caption is Label:caption.position.y+=5.
			tag(trigger,Rect2(trigger.size.x*.5-30,-6,60,20),"이벤트",color,13,true)
		if wide:
			var label="진행 중인 원정" if p.active else "편성"
			var key_="active" if p.active else "formation"
			btn(self,Rect2(space.end.x-171,start_y,171,46),"party",label,show_sheet.bind(key_),"button",17,"people")
			var score=P.team_power(p)
			txt(self,"전투력   %s"%fmt(score),Rect2(space.end.x-367,start_y,179,46),17,A.AZURE if bright else CREAM,725,RIGHT,"body",0 if bright else 2)
		start_y+=59 if wide else 52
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
		note("스테이지 %d 클리어 후 열려요."%(n*P.C.CHAPTER_STAGES))
		return
	if n==cycle:return
	vm.cycle=n
	vm.erase("scroll")
	refresh()

func select_stage(stage):
	if stage>p.cleared+1:
		note("스테이지 %d부터 순서대로 도전해 주세요."%(p.cleared+1))
		return
	if p.active:show_sheet("active")
	else:show_sheet("prepare",{"mode":"main","stage":stage})

func switch_view():
	app.session.chart_list=not app.session.get("chart_list",false)
	refresh()

func parts(parent,rect):
	var w=(rect.size.x-7)*.5
	var h=rect.size.y
	for item in P.C.PARTS:
		var on=area.id==item.id
		var opened=item.first<=p.cleared+1
		var total=item.last-item.first+1
		var count=clampi(p.cleared-item.first+1,0,total)
		var color=SKY if item.id==1 else Color("ffbcaa")
		var style="active" if on else "plate" if opened else "dark"
		var part=click(parent,Rect2(rect.position+Vector2((item.id-1)*(w+7),0),Vector2(w,h)),"part_"+str(item.id),change_part.bind(item.id),style,{"high":Color("2e5369") if item.id==1 else Color("633d62"),"low":Color("0f213c") if item.id==1 else Color("261936"),"trim":GOLD if on else Color(color,.51),"corner":-9.,"inlay":3. if on else 0.})
		var sz=minf(44.,w*.25)
		haze(part,w-sz*.6,h*.48,sz*1.6,sz*1.6,Color(color,.29))
		icon(part,"moon" if item.id==1 else "sun",w-sz*.61,h*.46,sz,Color(1,1,1,1 if opened else .49))
		txt(part,"%d부  %s"%[item.id,item.name],Rect2(12,5,w-sz-9,26),17,CREAM if opened else MUTE,720,LEFT,"title")
		if opened:
			meter(part,Rect2(13,h-18,w-112,5),count/float(total),color)
			txt(part,"%d / %d"%[count,total],Rect2(w-101,h-27,55,21),13,color,655,RIGHT)
		else:
			icon(part,"lock",20,h-16,15,MUTE)
			txt(part,"스테이지 %d"%int(item.first-1),Rect2(31,h-28,w-67,24),13,MUTE,625,LEFT)

func chapter_row(parent,rect):
	var g=5.
	var n=area.chapters.size()
	var step=(rect.size.x+g)/n
	var total=P.C.CHAPTER_STAGES
	for j in n:
		var idx=area.chapterAt+j
		var current=idx==cycle
		var unlocked=idx*total<=p.cleared
		var qty=clampi(p.cleared-idx*total,0,total)
		var stars=0
		for i in total:
			if idx*total+i+1 in p.perfect:stars+=1
		var r=Rect2(rect.position+Vector2(j*step,0),Vector2(step-g,rect.size.y))
		var chip=click(parent,r,"chapter_"+str(idx+1),change_cycle.bind(idx),"active" if current else "dark" if not unlocked else "tab")
		var w=chip.size.x
		var h=chip.size.y
		txt(chip,"%d장"%(idx+1),Rect2(0,3,w,24),17,GOLD if current else WHITE if unlocked else Color("8ba1b9"),770)
		if unlocked:
			txt(chip,"%d / %d"%[qty,total],Rect2(0,h-24,w,21),13,AQUA if qty==total else MUTE,625)
			if stars==total:icon(chip,"crown",w-11,12,15,GOLD)
		else:icon(chip,"lock",w*.5,h-14,15,Color("8ba1b9"))

func map_header(rect):
	var title_="%d장    %s"%[cycle+1,area.chapters[cycle-area.chapterAt]]
	var tc=CREAM if not bright else A.AZURE
	var x=rect.position.x
	var y=rect.position.y
	var w=rect.size.x
	var h=rect.size.y
	var width=208 if wide else 137.
	var medallion=43 if wide else 37
	place(self,MapPlate.new(),A.center(Vector2(x+medallion*.5,y+h*.5),medallion)).mount(cycle,bright,reduced,true)
	txt(self,title_,Rect2(x+medallion+6,y,w-width-medallion-6,h),27 if wide else 22,tc,720,LEFT,"title",0 if bright else 2)
	var list=app.session.get("chart_list",false)
	icbtn(self,Rect2(x+w-45,y+(h-44)*.5,44,44),"view","map" if list else "list",switch_view,"float",20)
	btn(self,Rect2(x+w-width,y+(h-44)*.5,width-53,44),"records","원정 기록" if wide else "기록",show_sheet.bind("records"),"plate",16,"history")
	if wide:
		var qty=clampi(p.cleared-cycle*P.C.CHAPTER_STAGES,0,P.C.CHAPTER_STAGES)
		txt(self,"클리어  %d / %d"%[qty,P.C.CHAPTER_STAGES],Rect2(x+w-width-157,y,139,h),16,Color("814323") if bright else GOLD,650,RIGHT,"body",0 if bright else 1)

func main_tall():
	var top=start_y
	var x=space.position.x
	var w=space.size.x
	parts(self,Rect2(x,top,w,59))
	top+=67
	chapter_row(self,Rect2(x,top,w,51))
	top+=55
	map_header(Rect2(x,top,w,49))
	top+=51
	var rect=Rect2(x-2,top,w+4,space.end.y-top)
	map_sheet(rect)

func main_wide():
	var gap=22.
	var width=clampf(space.size.x*.315,378.,453.)
	var left=space.size.x-width-gap
	var side_x=space.end.x-width
	var top=start_y
	var x=space.position.x
	map_header(Rect2(x,top,left,55))
	parts(self,Rect2(side_x,top,width,66))
	chapter_row(self,Rect2(side_x,top+76,width,55))
	chart_side=Rect2(side_x,top+144,width,space.end.y-top-144.)
	preview_stage(clampi(next_stage,cycle*9+1,cycle*9+9))
	map_sheet(Rect2(x,top+61,left,space.end.y-top-61))

func map_sheet(rect):
	if return_step:
		chart_to_mount=rect
		return
	if not app.session.get("chart_list",false):
		place(self,MapPlate.new(),rect).mount(cycle,bright,reduced)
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
		var h=P.chapters[stage-1]
		var done=stage<=p.cleared
		var active=stage==next_stage
		var perfect=stage in p.perfect
		var row=click(wrap,Rect2(0,y,w,67),"stage_"+str(stage),select_stage.bind(stage),"active" if active else "plate" if done else "dark")
		var color=GOLD if active or perfect else WHITE if done else MUTE
		txt(row,"%02d"%stage,Rect2(5,0,46,67),22,color,770)
		image(row,A.boss(h.bosses[0]),Rect2(46,3,60,60),Color.WHITE if active or done else Color(.67,.69,.72))
		txt(row,P.C.BOSSES[h.bosses[0]].name,Rect2(119,8,w-186,27),18,color,770,LEFT)
		txt(row,h.name,Rect2(119,35,w-186,23),15,MUTE,540,LEFT)
		icon(row,"crown" if perfect else "check" if done else "play" if active else "lock",w-33,33,26,color)
		y+=74
	extent(wrap,y+7)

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
	var top=clampf(h*.465,162.,354.)
	var rect=Rect2(7,7,w-14,top)
	var tex=A.scenery(info,info.part==2)
	cover(aside,tex,rect,Vector2(.5,.16))
	gradient(aside,rect,[Color("05193833"),Color("10274354"),Color("132744ff")],false,[0.,.57,1.])
	gradient(aside,rect,[Color("06152bea"),Color("06152b00")],true,[0.,.77])
	var loc=Vector2(w*.72,top*.58)
	haze(aside,loc.x,loc.y,top*1.38,top*1.40,Color(enemy.color,.36))
	var boss=image(aside,A.boss(info.bosses[0]),A.center(loc,minf(w*.63,top*.93)))
	pulse_in(boss,0.,Vector2(12,5),.16)
	if sunlit:Day.mark(aside,false)
	var stage_label="STAGE  %02d"%level
	txt(aside,stage_label,Rect2(21,22,w-45,27),18,GOLD,750,LEFT,"roman",2,2)
	tag(aside,Rect2(21,59,104,30),"퍼펙트" if own else "클리어" if beaten else "미개방" if blocked else "다음 목표",GOLD if own else MUTE if blocked else AQUA,15)
	txt(aside,info.name,Rect2(20,top-82,w-40,25),17,WHITE,650,LEFT,"body",2)
	txt(aside,enemy.name,Rect2(20,top-58,w-36,45),31,CREAM,770,LEFT,"title",3)
	if sunlit:Day.mark(aside,true)
	var y=top+21.
	txt(aside,"보스 특성",Rect2(22,y,127,26),18,GOLD,740,LEFT)
	var lines=A.compose(enemy.get("trait",enemy.warning),w-42,16,540)
	var text=rich(aside,lines,22,y+34,w-41,16)
	y+=44.+text.size.y
	if h-y>125.:
		rule(aside,25,y+3,w-50.)
		var desc="첫 클리어   +%s"%fmt(P.stage_reward(level)) if not beaten else "첫 클리어   완료"
		icon(aside,"dream",36,y+35,22)
		txt(aside,desc,Rect2(52,y+17,w*.45-16,35),16,CREAM,670,LEFT)
		txt(aside,"퍼펙트  "+("완료" if own else "+%d"%P.G.PERFECT_REWARD),Rect2(w*.51,y+17,w*.49-24,35),16,GOLD,650,RIGHT)
	btn(aside,Rect2(17,h-75,w-34,57),"preview_stage","잠긴 스테이지" if blocked else "이어하기" if p.active else "출격 준비",select_stage.bind(level),"off" if blocked else "gold",19,"lock" if blocked else "adventure")

func challenge():
	var panel=preload("res://ui/trials.gd").new()
	add_child(panel)
	panel.mount(app,mode,vm)

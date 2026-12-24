extends "res://ui/sheet.gd"
## Device preferences stay local. The five account settings and progress move
## with the backup. A restore prompt owns the exact revision it previews.
const TABS={"play":"조작·연출","sound":"소리·화면","data":"진행 기록"}
const QUALITIES={"low":"절전","standard":"기본","high":"고화질"}
const LEVELS={"music":60,"effects":80}
const KEY_GUIDE=[
	["소환   /   훈련","S   /   T"],["필살기","1   ~   5"],["자동   /   배속   /   일시정지","A   /   V   /   P"],
	["배치 선택 · 이동 · 확정","Enter  ·  방향키  ·  Enter"],["메뉴에서 탭 이동","1   ~   5"],["버튼 이동   /   선택","Tab · Shift+Tab   /   Enter"],["뒤로   /   전체 화면","Esc   /   F11"]]
var pane="play"
var copy_hint
var hint_timer
var initial_hint=""

func build():
	match page_id:
		"settings":settings()
		"controls":controls()
		"copies":copies()
		"restore":restore()
		"reset":reset_form()
		"recovery":recovery()
		"exit":exit_game()

func settings():
	pane=vm.get("tab","data" if app.store.broken or app.store.conflict else "play")
	frame("설정","별빛 정원   ·   "+P.Edition.TITLE,566,760,{"head":135.,"fit":false,"foot":80.})
	# The tab selector remains accessible even when a short display scrolls.
	top_bar.get_child(0).position.y=13
	top_bar.get_child(1).position.y=32
	icon_btn.position.y=20
	tabs(top_bar,Rect2(0,76,bw,45),TABS,pane,choose_tab)
	if pane=="data":data_tab()
	elif pane=="sound":sound_tab()
	else:play_tab()
	actions(["exit","게임 종료",show_sheet.bind("exit"),"button","leave"],["confirm","확인",dismiss],.39)
	end()

func choose_tab(key):
	if key==pane:return
	scroll_host.scroll_vertical=0
	vm.tab=key
	refresh()

func toggle(key,title,description,on,cb):
	var r=click(body,Rect2(0,y,bw,76),key,cb)
	r.no_zoom=true
	txt(r,title,Rect2(2,7,bw-102,24),18,WHITE,695,LEFT)
	var desc=para(r,A.compose(description,bw-104,15,520),2,36,bw-104,15,MUTE,520)
	r.size.y=maxf(72,desc.size.y+50.)
	var knob=plate(r,Rect2(bw-82,(r.size.y-36)*.5,81,36),"jade" if on else "dark",{"corner":22.,"trim":AQUA if on else Color("8095a8")})
	txt(knob,"켬" if on else "끔",Rect2(7 if on else 33,0,41,36),15,AQUA if on else MUTE,720)
	plate(knob,Rect2(49 if on else 5,5,26,26),"light",{"corner":22.,"low":AQUA if on else Color("718499"),"high":WHITE if on else MUTE,"lip":0.})
	y+=r.size.y
	line(body,0,y,bw,Color("83b5db36"))
	y+=6.
	return r

func change(id,value):
	if act("setting",{"id":id,"value":value}).ok:
		if id=="sound" and value:app.cue("confirm")
		if id in ["quality","reduced"]:app.refresh(app.base)
		refresh()
	elif app.store.conflict:app.show_failure()

func flag(key):
	app.prefs.set_value("interface",key,not app.prefs.get_value("interface",key,true))
	app.save_prefs()
	refresh()

func play_tab():
	if not app.run:
		choice_row("lab_tools","테스트 도구","진행도 · 재화 · 성장 · 계정 초기화",show_sheet.bind("laboratory"),true,"settings")
	toggle("auto","자동 전투","소환, 합성, 훈련과 필살기를 맡겨요. 동료의 자리는 직접 옮겨 주세요.",p.settings.auto,change.bind("auto",not p.settings.auto))
	toggle("cutin","필살기 컷인","필살기를 쓸 때 동료의 얼굴과 기술 이름을 보여 줘요.",p.settings.cutin,change.bind("cutin",not p.settings.cutin))
	toggle("reduced","연출 줄이기","화면 흔들림과 배경 움직임을 줄여요. 위험 예고는 계속 보여 줘요.",p.settings.reduced,change.bind("reduced",not p.settings.reduced))
	if OS.has_feature("mobile"):
		toggle("haptic","터치 진동","합성과 필살기 때 짧게 울려요.",app.prefs.get_value("interface","haptic",true),flag.bind("haptic"))
	space(9)
	choice_row("controls","조작 안내","배치와 합성, 기술 미리보기",show_sheet.bind("controls"),false,"help")
	choice_row("credits","게임 정보","버전과 오픈소스 라이선스",show_sheet.bind("credits"),false,"info")

func sound_tab():
	toggle("sound","사운드","배경음과 효과음을 함께 켜거나 꺼요.",p.settings.sound,change.bind("sound",not p.settings.sound))
	mixer_row("music","배경음")
	mixer_row("effects","효과음")
	divider()
	section("전장 화질",str(Engine.max_fps)+" FPS 한도")
	tabs(body,Rect2(0,y,bw,46),QUALITIES,p.settings.quality,func(q):change("quality",q),16,"quality_")
	y+=56
	prose({"standard":"기기가 느려지면 글자 크기를 유지하며 전장 해상도를 조절해요." if app.budget.mobile else "선명도와 전력 사용량의 균형을 맞춰요.","low":"발광과 파티클을 줄여 전력을 아껴요.","high":"더 선명한 화면으로 즐겨요. 실제 프레임은 기기의 성능과 주사율에 따라 달라져요."}[p.settings.quality],MUTE,15)
	space(3)
	toggle("daylight","낮의 정원","밝은 하늘과 햇빛이 드는 풍경으로 바꿔요.",bright,daylight)

func daylight():
	app.bright=not bright
	app.save_prefs()
	app.refresh(app.base)
	refresh()

func mixer_row(key,label):
	var row=layer(body,Rect2(0,y,bw,57))
	var read=int(app.prefs.get_value("audio",key,LEVELS[key]))
	txt(row,label,Rect2(1,0,66,57),16,WHITE,650,LEFT)
	icbtn(row,Rect2(72,5,46,46),key+"_down","minus",tune.bind(key,read-10),"button",17)
	icbtn(row,Rect2(bw-50,5,46,46),key+"_up","plus",tune.bind(key,read+10),"button",17)
	var value=txt(row,str(read),Rect2(bw-97,0,44,57),16,GOLD,750)
	var control=preload("res://ui/fader.gd").new()
	place(row,control,Rect2(121,2,bw-216.,52),true)
	control.bind(self,key,read,value)
	y+=57.

func tune(key,n):
	app.prefs.set_value("audio",key,clampi(n,0,100))
	app.save_prefs()
	app._apply()
	if key=="effects" and p.settings.sound:app.cue("confirm")
	refresh()

func data_tab():
	var state=app.store
	if state.broken or state.conflict:
		prose(state.warning,ROSE,16)
		row_button("recover","기록 복구",app.show_failure,"teal","reload")
		return
	overview(p,"현재 진행")
	if P.PUBLIC and p.get("abyssBest",{}).get("rev")==1:
		section("심연 최고 기록","이 기기의 기록")
		for mode in ["weekly","monthly"]:
			var record=p.abyssBest[mode]
			var title="유성 드래프트" if mode=="weekly" else "만월 토벌전"
			var value=("%d웨이브"%record.round+("   "+duration(record.seconds*1000) if record.seconds else "")) if record else "기록 없음"
			prose(title+"    "+value,SKY,16)
	space(9)
	var width=(bw-9.)*.5
	btn(body,Rect2(0,y,width,54),"export","백업 저장",make_copy,"teal",17,"save")
	btn(body,Rect2(width+9,y,width,54),"copies","불러오기",show_sheet.bind("copies"),"button",17,"open")
	y+=66
	copy_hint=prose("진행 상황은 이 기기에 자동 저장돼요. 다른 기기로 옮길 때는 파일로 내보내세요.",MUTE,15)
	initial_hint=copy_hint.text
	var old_h=copy_hint.size.y
	copy_hint.size.y=maxf(old_h,copy_hint.get_line_height()*2.+6.)
	y+=copy_hint.size.y-old_h
	row_button("export_as","파일로 내보내기",app.pick_copy.bind(true),"button","arrow",16)
	divider()
	var b=choice_row("reset","진행 초기화","기본 테스트 계정으로 초기화",show_sheet.bind("reset"),false,"reset")
	b.get_child(1).add_theme_color_override("font_color",Day.ROSE if Day.on(b) else ROSE)
	prose("이벤트와 일일 임무는 기기 시각을 기준으로 해요. 같은 기록을 두 창에서 바꾸면 충돌한 창의 저장을 중단해요.",MUTE,14)

func controls():
	frame("조작 안내","전투와 메뉴",534,718)
	for pair in [["배치와 합성","동료를 다른 칸으로 끌면 자리를 옮겨요. 같은 동료 두 명의 성급이 같으면 겹쳐서 합성할 수 있어요."],["목표 지정과 회수","전장에서 동료를 눌러 공격 목표와 능력치를 확인하거나 골드로 회수하세요."],["보스 공격","빨간 느낌표는 곧 공격받을 동료예요. 끌고 있는 동안에는 놓은 뒤의 위험 인원이 표시돼요. 보호 중인 칸은 체크 표시가 떠요."],["필살기","초상화를 길게 누르면 기술과 발동 조건이 보여요. 손을 놓으면 미리보기만 닫혀요. 짧게 눌러야 발동해요."]]:
		section(pair[0])
		prose(pair[1],MUTE,16,LEFT,540,16)
	if not OS.has_feature("mobile"):
		divider()
		section("키보드")
		for pair in KEY_GUIDE:
			txt(body,pair[0],Rect2(0,y,bw*.57,31),16,MUTE,560,LEFT)
			txt(body,pair[1],Rect2(bw*.57,y,bw*.43,31),16,GOLD,710,RIGHT)
			y+=33.
	primary()
	end()

func overview(account,label,accent=GOLD):
	var h=146. if account.active else 119.
	var panel=plate(body,Rect2(0,y,bw,h),"dark",{"trim":Color(accent,.49)})
	portrait(panel,account.partner,45,54,62)
	var x=93.
	var rt=bw-x-14
	txt(panel,label,Rect2(x,9,rt,26),16,accent,670,LEFT)
	txt(panel,("첫 클리어 전" if account.cleared==0 else "%02d단계 클리어"%account.cleared)+"  ·  동료 %d명"%account.heroes.values().filter(func(hero):return hero.owned).size(),Rect2(x,38,rt,26),19,CREAM,710,LEFT)
	var dy=80.
	for res in ["dreams","dust"]:
		icon(panel,"dream" if res=="dreams" else "dust",x+12,dy,22)
		txt(panel,fmt(account[res]),Rect2(x+28,dy-13,rt*.5-30,26),16,WHITE,685,LEFT)
		x+=rt*.5
	txt(panel,P.calendar(account.clockAt).day+"   "+kst_time(account.clockAt)+"  KST",Rect2(13,92,bw-26,21),14,MUTE,520,RIGHT)
	if account.active:
		var a=account.active
		var activity="스테이지 %02d"%a.stage if a.mode=="main" else mode_name(a.mode,a.get("side",""))
		var point="원정 진행 중"
		if P.pending_draft(a):point="동료 선택 중"
		elif a.get("run") is String and a.run!="":
			var saved=P.decode(a.run)
			if saved is Dictionary and saved.has("time") and saved.has("wave"):
				var stamp=duration(saved.time*1000.).trim_prefix("00:")
				point="%d웨이브  ·  %s"%[saved.wave,stamp]
				if saved.get("phase")=="reward":point="%d웨이브  ·  축복 선택"%saved.wave
		txt(panel,activity+"  ·  "+point,Rect2(12,114,bw-26,23),15,AQUA,620,RIGHT)
	y+=h+9.

func show_copy_status(value,ok):
	if not is_instance_valid(copy_hint) or not copy_hint.is_visible_in_tree():return false
	var visible_part=scroll_host.get_global_rect()
	if not visible_part.encloses(copy_hint.get_global_rect().grow(-1.)):return false
	var wrapped=A.compose(value,bw-2,15,520)
	if wrapped.count("\n")>1:return false
	if hint_timer and hint_timer.is_valid():hint_timer.kill()
	copy_hint.text=wrapped
	if copy_hint.get_line_count()>2:
		copy_hint.text=initial_hint
		copy_hint.add_theme_color_override("font_color",Day.SLATE if Day.on(copy_hint) else MUTE)
		return false
	var shade=AQUA if ok else ROSE
	copy_hint.add_theme_color_override("font_color",Day.text(shade) if Day.on(copy_hint) else shade)
	hint_timer=create_tween()
	hint_timer.tween_interval(4.)
	hint_timer.tween_callback(func():
		copy_hint.text=initial_hint
		copy_hint.add_theme_color_override("font_color",Day.SLATE if Day.on(copy_hint) else MUTE))
	return true

func make_copy():
	var result=app.store.write_copy(now,app.current_backup())
	if not result.ok:app._copy_notice(result.message,false)
	else:
		app.cue("confirm")
		app._copy_notice("기기 백업을 저장했어요.\n"+result.file,true)

func copies():
	frame("백업 불러오기","진행 기록",530,740)
	row_button("import","파일에서 불러오기",app.pick_copy.bind(false),"teal","open",17,54)
	prose(("체험판 기록과 이전 90스테이지판 백업을 읽을 수 있습니다." if P.PUBLIC else "정식판 웹 백업을 읽을 수 있습니다.")+" 불러올 기록을 먼저 확인하세요.",MUTE,15)
	var replaces=app.store.path+".before-import"
	if FileAccess.file_exists(replaces):
		choice_row("rollback","교체 전 기록","마지막 복원이나 초기화 직전",app.review_copy.bind(replaces,"교체 전 기록"),false,"reload")
	var older=app.store.previous_text()
	if older!=null:
		choice_row("previous","직전 자동 저장","지난번에 저장한 기록",app.review_text.bind(older,"직전 자동 저장"),false,"history")
	var list=app.store.copies()
	section("이 기기의 백업",str(list.size())+"개")
	if not list:prose("설정에서 ‘백업 저장’을 누르면 여기에 사본이 쌓여요.")
	var index=int(vm.get("from",0))
	if index>=list.size():index=0
	var last=mini(list.size(),index+8)
	for i in range(index,last):
		var leaf=list[i]
		var label=leaf.trim_prefix("StarGarden-").trim_suffix(".json")
		if label.length()>=17:
			label=label.left(10)+"   "+label.substr(11,2)+":"+label.substr(13,2)+":"+label.substr(15,2)+"  KST"+("  ·  "+label.substr(18) if label.length()>17 else "")
		choice_row("copy_"+str(i),label,"",app.review_copy.bind(app.store.backup_folder().path_join(leaf),"기기 백업"),false,"save",true,60)
	if list.size()>8:
		actions(["prev", "이전",page.bind(index-8)],["next","다음",page.bind(last),"button"],.5)
		app.by_key("prev",self).disabled=index==0
		app.by_key("next",self).disabled=last==list.size()
	else:primary("닫기",dismiss,"confirm","button")
	end()

func page(index):
	vm.from=index
	scroll_host.scroll_vertical=0
	refresh()

func restore():
	frame("이 기록으로 복원할까요?","진행 기록 교체",502,720)
	if not app.store.broken:overview(p,"현재 진행",MUTE)
	overview(vm.account,vm.label,AQUA)
	prose("진행 상황과 계정 설정이 바뀌어요. 필요한 기록은 먼저 백업해 주세요.",WHITE)
	if vm.restarted:prose("전투 위치를 읽지 못해 원정의 첫 웨이브부터 다시 시작해요.",ROSE)
	if app.store.broken:actions(["cancel","취소",dismiss],["accept","복원",apply_backup])
	else:actions(["export","현재 기록 백업",make_copy],["accept","복원",apply_backup],.51)
	end()

func apply_backup():
	if app.store.conflict:return app.show_failure()
	if app.run:return
	var result=app.store.import_backup(vm.text,app.wall_time())
	if not result.ok:
		if app.store.conflict:app.show_failure()
		else:note(result.message)
		return
	app.restart_profile("원정의 첫 웨이브부터 다시 시작해요." if result.restarted else "기록을 복원했어요.")

func reset_form():
	frame("처음부터 다시 할까요?","진행 초기화",487,636,{"outside":false})
	if not app.store.broken:overview(p,"현재 진행")
	if P.PUBLIC and p.get("abyssBest",{}).get("rev")==1:
		section("심연 최고 기록","이 기기의 기록")
		for mode in ["weekly","monthly"]:
			var record=p.abyssBest[mode]
			var title="유성 드래프트" if mode=="weekly" else "만월 토벌전"
			var value=("%d웨이브"%record.round+("   "+duration(record.seconds*1000) if record.seconds else "")) if record else "기록 없음"
			prose(title+"    "+value,SKY,16)
	prose("동료와 유물, 재화와 모험 기록, 인연이 모두 지워지고 기본 테스트 계정으로 초기화해요.",WHITE,17)
	prose("지금 기록이 필요할 수 있다면 먼저 백업해 주세요." if not app.store.broken else "복구할 수 없던 파일을 따로 보관하고 새 기록을 시작해요.",ROSE)
	if not app.store.broken:row_button("export","현재 기록 백업",make_copy,"teal","save")
	actions(["cancel","취소",dismiss],["accept","초기화",start_over,"danger"],.5)
	end()

func start_over():
	if app.store.conflict:return app.show_failure()
	if app.run:return
	var result=app.store.start_fresh(app.wall_time())
	if not result.ok:
		note(result.message)
		return
	app.seen=[]
	app.save_prefs()
	app.restart_profile("새로운 정원을 열었어요.")

func recovery():
	var state=app.store
	var clash=state.conflict
	frame("진행 기록 확인","다른 창의 변경" if clash else "저장 오류",507,732,{"closable":false})
	prose(state.warning if state.warning else P.IO_WARNING,CREAM,17)
	if not state.broken:
		overview(p,"이 창의 진행")
		if app.run and app.run.s.phase in ["victory","defeat"]:
			prose("전투 결과를 아직 정산하지 못했어요.",GOLD,16)
			if clash:prose("이 창의 기록을 먼저 백업해 주세요. 최신 기록을 불러오면 이 전투의 진행이 사라져요.")
			else:prose("다시 저장하면 정산을 이어갑니다. 종료 전에는 이 창의 기록을 백업할 수 있어요.")
		elif app.run and clash:prose("현재 전투를 포함한 별도 백업을 남길 수 있어요. 최신 기록을 불러오면 이 창의 변경은 사라져요.")
		elif app.run:prose("다시 저장하거나 이 창의 기록을 백업해 주세요. 현재 전투도 함께 저장됩니다.")
		elif clash:prose("이 창의 진행이 필요하면 먼저 백업해 주세요. 새로 불러오면 저장된 최신 진행으로 바뀌어요.")
		row_button("export","이 창의 기록 백업",make_copy,"teal","save")
		row_button("export_as","파일로 내보내기",app.pick_copy.bind(true),"button","arrow",16)
	elif not clash:
		row_button("copies","백업이나 직전 기록 불러오기",show_sheet.bind("copies"),"teal","open")
		row_button("reset","처음부터 시작",show_sheet.bind("reset"),"danger")
	if app.run and not clash:
		actions(["exit","종료",show_sheet.bind("exit")],["retry","다시 저장",app.retry_write])
	else:
		actions(["exit","종료",show_sheet.bind("exit")],["reload","최신 기록 불러오기",app.reload_profile])
	end()

func exit_game():
	frame("게임을 종료할까요?","별빛 정원",444,440,{"outside":false})
	if app.write_failed or app.store.conflict:prose("저장하지 못한 진행이 사라져요. 현재 기록이 필요하면 취소 후 백업해 주세요.",ROSE)
	else:prose("다음에 실행하면 저장된 기록으로 이어서 플레이할 수 있어요.",WHITE)
	actions(["cancel","취소",dismiss],["quit","종료",app.quit_anyway,"danger"],.5)
	end()

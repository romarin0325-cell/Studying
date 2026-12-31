extends "res://ui/sheet.gd"
## Device preferences stay local. The five account settings and progress move
## with the backup. A restore prompt owns the exact revision it previews.
const TABS={"play":"조작·연출","sound":"소리·화면","data":"진행 기록"}
const QUALITIES={"low":"절전","standard":"기본","high":"고화질"}
const LEVELS={"music":60,"effects":80}
const Pin=preload("res://field/pins.gd")
const KEY_GUIDE=[
	["소환   /   훈련","S   /   T"],["필살기","1   ~   5"],["자동   /   배속   /   일시 정지","A   /   V   /   P"],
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
	var kinds=TABS.duplicate()
	if app.run:
		kinds.erase("data")
		if pane=="data":pane="play"
	frame("설정","별빛 정원   ·   "+P.Edition.TITLE,566,760,{"head":135.,"fit":false,"foot":80.})
	# The tab selector remains accessible even when a short display scrolls.
	icon_btn.position.y=20
	tabs(top_bar,Rect2(0,76,bw,45),kinds,pane,choose_tab)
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
	var knob=plate(r,Rect2(bw-70,(r.size.y-34)*.5,69,34),"teal" if on else "off",{"corner":17.,"lean":0.,"facet":0.,"drop":Color.TRANSPARENT} if on else {"corner":17.,"lean":0.,"drop":Color.TRANSPARENT,"fill":Color("d3deeb") if bright else Color("151d47"),"edge":1.4,"trim":Color("a7b8d0") if bright else Color("7d90d2")})
	txt(knob,"켬" if on else "끔",Rect2(8 if on else 28,0,32,34),14,WHITE if on else MUTE,820)
	plate(knob,Rect2(39 if on else 4,4,26,26),"light",{"fill":Color.WHITE,"corner":13.,"edge":0.,"depth":1.,"soft":3.})
	y+=r.size.y
	line(body,0,y,bw)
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
	toggle("auto","자동 전투","소환, 합성, 훈련, 필살기를 자동으로 진행합니다. 배치는 직접 변경해야 합니다.",p.settings.auto,change.bind("auto",not p.settings.auto))
	toggle("cutin","필살기 컷인","UR·SR 필살기를 직접 사용할 때 컷인을 표시합니다. 끄면 이름표만 표시합니다.",p.settings.cutin,change.bind("cutin",not p.settings.cutin))
	toggle("reduced","연출 줄이기","필살기 연출과 번쩍임, 화면 흔들림을 줄입니다. 위험 예고는 그대로 표시됩니다.",p.settings.reduced,change.bind("reduced",not p.settings.reduced))
	if OS.has_feature("mobile"):
		toggle("haptic","터치 진동","합성과 필살기 사용 시 진동합니다.",app.prefs.get_value("interface","haptic",true),flag.bind("haptic"))
	space(9)
	choice_row("controls","조작 안내","배치와 합성, 기술 미리보기",show_sheet.bind("controls"),false,"help")
	choice_row("credits","게임 정보","버전과 오픈소스 라이선스",show_sheet.bind("credits"),false,"info")

func sound_tab():
	toggle("sound","사운드","배경음과 효과음을 모두 켜거나 끕니다.",p.settings.sound,change.bind("sound",not p.settings.sound))
	mixer_row("music","배경음")
	mixer_row("effects","효과음")
	space(4)
	choice_row("jukebox","음악 감상",{"renewal":"새 음악 10곡 사용 중","original":"원작 음악 3곡 사용 중"}[app.audio.score],show_sheet.bind("jukebox"),false,"sound")
	divider()
	section("전장 화질",str(Engine.max_fps)+" FPS 한도")
	tabs(body,Rect2(0,y,bw,46),QUALITIES,p.settings.quality,func(q):change("quality",q),16,"quality_")
	y+=56
	prose({"standard":"기기 성능에 따라 전장 해상도를 자동으로 조절합니다." if app.budget.mobile else "선명도와 전력 사용량의 균형을 맞춥니다.","low":"발광과 파티클을 줄여 배터리를 절약합니다.","high":"가장 선명한 화질입니다. 기기 성능과 주사율에 따라 프레임이 달라질 수 있습니다."}[p.settings.quality],MUTE,15)
	space(3)
	divider()
	section("화면 테마",{"day":"낮","night":"밤","auto":"06시~18시는 낮"}[app.theme])
	theme_cards()

func theme_cards():
	var gap=10.
	var w=(bw-gap*2.)/3.
	var h=92.
	for i in 3:
		var id=["day","night","auto"][i]
		var on=app.theme==id
		var card=click(body,Rect2(i*(w+gap),y,w,h),"theme_"+id,pick_theme.bind(id),"plate",{"lean":0.,"corner":8.,"edge":2.5 if on else 1.,"trim":A.AQUA if on else null} if on else {"lean":0.,"corner":8.})
		var box=Rect2(4,4,w-8,h-34)
		cutout(card,"mode-moon",box,0.,5.,Vector2(.62,.42),{"dusk":1. if id=="night" else 0.})
		if id=="auto":cutout(card,"mode-moon",Rect2(4+(w-8)*.46,4,(w-8)*.54,h-34),10.,5.,Vector2(.78,.42),{"dusk":1.})
		icon(card,{"day":"sun","night":"moon","auto":"time"}[id],w*.5-24.,h-15.,16,SKY if on else MUTE)
		txt(card,{"day":"낮","night":"밤","auto":"자동"}[id],Rect2(w*.5-10.,h-29.,42.,28.),16,CREAM if on else MUTE,820 if on else 720,LEFT)
	y+=h+8.

func pick_theme(id):
	if app.theme==id:return
	app.set_theme_mode(id)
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
	copy_hint=prose("진행 상황은 이 기기에 자동으로 저장됩니다. 다른 기기로 옮기려면 파일로 내보내세요.",MUTE,15)
	initial_hint=copy_hint.text
	var old_h=copy_hint.size.y
	copy_hint.size.y=maxf(old_h,copy_hint.get_line_height()*2.+6.)
	y+=copy_hint.size.y-old_h
	row_button("export_as","파일로 내보내기",app.pick_copy.bind(true),"button","arrow",16)
	divider()
	var b=choice_row("reset","진행 초기화","튜토리얼부터 다시 시작",show_sheet.bind("reset"),false,"reset")
	b.get_child(1).add_theme_color_override("font_color",Day.ROSE if Day.on(b) else ROSE)
	prose("이벤트와 일일 임무는 기기 시각을 기준으로 합니다. 두 창에서 동시에 실행하면 나중에 변경한 창의 저장이 중단됩니다.",MUTE,14)

func controls():
	frame("조작 안내","전투와 메뉴",534,718)
	legend()
	for pair in [["배치와 합성","동료를 다른 칸으로 끌면 이동합니다. 이름과 성급이 같은 동료끼리 겹치면 합성됩니다."],["목표 지정과 회수","동료를 누르면 능력치를 확인하고 공격 목표를 변경하거나 골드로 회수할 수 있습니다."],["필살기","초상화를 짧게 누르면 필살기를 사용합니다. 길게 누르면 효과와 사용 조건을 확인할 수 있습니다."],["보스 공격","보스가 공격을 준비하면 위험한 칸이 표시됩니다. 동료를 끄는 동안에는 놓았을 때 공격받을 인원을 미리 보여 줍니다."]]:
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

# 전장의 작은 표식은 글로 설명하지 않고 실제 그림을 그대로 보인다.
func legend():
	section("전장 표시")
	var rows=[[Pin.merge(),"합성 가능"],[Pin.bonus(),"특성 발동 중"],[Pin.danger(),"공격 예고"],[Pin.safe(),"공격 방어"]]
	var w=(bw-8.)*.5
	for i in rows.size():
		var box=plate(body,Rect2((i%2)*(w+8.),y+(i/2)*50.,w,44),"dark")
		image(box,rows[i][0].tex,A.center(Vector2(27,22),rows[i][0].size))
		txt(box,rows[i][1],Rect2(52,0,w-60,44),16,WHITE,680,LEFT)
	y+=112.

func overview(account,label,accent=GOLD):
	var h=146. if account.active else 119.
	var panel=plate(body,Rect2(0,y,bw,h),"dark",{"trim":Color(accent,.49)})
	portrait(panel,account.partner,45,54,62)
	var x=93.
	var rt=bw-x-14
	txt(panel,label,Rect2(x,9,rt,26),16,accent,670,LEFT)
	txt(panel,("첫 클리어 전" if account.cleared==0 else "스테이지 %d 클리어"%account.cleared)+"  ·  동료 %d명"%account.heroes.values().filter(func(hero):return hero.owned).size(),Rect2(x,38,rt,26),19,CREAM,710,LEFT)
	var dy=80.
	for res in ["dreams","dust"]:
		icon(panel,"dream" if res=="dreams" else "dust",x+12,dy,22)
		txt(panel,fmt(account[res]),Rect2(x+28,dy-13,rt*.5-30,26),16,WHITE,685,LEFT)
		x+=rt*.5
	txt(panel,P.calendar(account.clockAt).day+"   "+kst_time(account.clockAt)+"  KST",Rect2(13,92,bw-26,21),14,MUTE,520,RIGHT)
	if account.active:
		var a=account.active
		var activity="스테이지 %02d"%a.stage if a.mode=="main" else mode_name(a.mode,a.get("side",""))
		var point="전투 진행 중"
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
		app._copy_notice("기기 백업을 저장했습니다.\n"+result.file,true)

func copies():
	frame("백업 불러오기","진행 기록",530,740)
	row_button("import","파일에서 불러오기",app.pick_copy.bind(false),"teal","open",17,54)
	prose(("체험판 기록과 이전 90스테이지판 백업을 읽을 수 있습니다." if P.PUBLIC else "정식판 웹 백업을 읽을 수 있습니다.")+" 불러올 기록을 먼저 확인해 주세요.",MUTE,15)
	var replaces=app.store.path+".before-import"
	if FileAccess.file_exists(replaces):
		choice_row("rollback","교체 전 기록","마지막 복원이나 초기화 직전",app.review_copy.bind(replaces,"교체 전 기록"),false,"reload")
	var older=app.store.previous_text()
	if older!=null:
		choice_row("previous","직전 자동 저장","지난번에 저장한 기록",app.review_text.bind(older,"직전 자동 저장"),false,"history")
	var list=app.store.copies()
	section("이 기기의 백업",str(list.size())+"개")
	if not list:prose("설정의 '백업 저장'으로 만든 사본이 여기에 표시됩니다.")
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
	frame("이 기록으로 복원하시겠습니까?","진행 기록 교체",502,720)
	if not app.store.broken:overview(p,"현재 진행",MUTE)
	overview(vm.account,vm.label,AQUA)
	prose("진행 상황과 계정 설정이 교체됩니다. 필요한 기록은 먼저 백업해 주세요.",WHITE)
	if vm.restarted:prose("전투 위치를 읽지 못해 첫 웨이브부터 다시 시작합니다.",ROSE)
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
	app.restart_profile("첫 웨이브부터 다시 시작합니다." if result.restarted else "기록을 복원했습니다.")

func reset_form():
	frame("진행 기록을 초기화하시겠습니까?","진행 초기화",487,636,{"outside":false})
	if not app.store.broken:overview(p,"현재 진행")
	if P.PUBLIC and p.get("abyssBest",{}).get("rev")==1:
		section("심연 최고 기록","이 기기의 기록")
		for mode in ["weekly","monthly"]:
			var record=p.abyssBest[mode]
			var title="유성 드래프트" if mode=="weekly" else "만월 토벌전"
			var value=("%d웨이브"%record.round+("   "+duration(record.seconds*1000) if record.seconds else "")) if record else "기록 없음"
			prose(title+"    "+value,SKY,16)
	prose("동료, 유물, 재화, 모험 기록, 인연이 모두 삭제되며 튜토리얼부터 다시 시작합니다.",WHITE,17)
	prose("삭제한 기록은 되돌릴 수 없습니다. 필요하다면 먼저 백업해 주세요." if not app.store.broken else "복구하지 못한 파일은 따로 보관하고 새 기록을 시작합니다.",ROSE)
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
	app.restart_profile("진행 기록을 초기화했습니다.")

func recovery():
	var state=app.store
	var clash=state.conflict
	frame("진행 기록 확인","다른 창의 변경" if clash else "저장 오류",507,732,{"closable":false})
	prose(state.warning if state.warning else P.IO_WARNING,CREAM,17)
	if not state.broken:
		overview(p,"이 창의 진행")
		if app.run and app.run.s.phase in ["victory","defeat"]:
			prose("전투 결과를 정산하지 못했습니다.",GOLD,16)
			if clash:prose("이 창의 기록을 먼저 백업해 주세요. 최신 기록을 불러오면 이 전투의 진행이 사라집니다.")
			else:prose("다시 저장하면 정산을 이어서 진행합니다. 종료하기 전에 이 창의 기록을 백업할 수 있습니다.")
		elif app.run and clash:prose("현재 전투를 포함한 백업을 만들 수 있습니다. 최신 기록을 불러오면 이 창의 변경 내용은 사라집니다.")
		elif app.run:prose("다시 저장하거나 이 창의 기록을 백업해 주세요. 현재 전투도 함께 저장됩니다.")
		elif clash:prose("이 창의 진행이 필요하면 먼저 백업해 주세요. 불러오면 저장된 최신 진행으로 교체됩니다.")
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
	frame("게임을 종료하시겠습니까?","별빛 정원",444,440,{"outside":false})
	if app.write_failed or app.store.conflict:prose("저장하지 못한 진행이 사라집니다. 필요하다면 취소한 뒤 백업해 주세요.",ROSE)
	else:prose("진행 상황은 저장되어 있습니다.",WHITE)
	actions(["cancel","취소",dismiss],["quit","종료",app.quit_anyway,"danger"],.5)
	end()

extends "res://ui/sheet.gd"
const TABS={"lab":"진행","team":"성장","cycle":"콘텐츠","stage":"출격","reset":"계정"}
const CONFIRM={
	"trial":"테스트 기록을 보관하고 처음부터 플레이합니다. 홈 왼쪽 위에서 체험을 끝낼 수 있습니다.",
	"return":"신규 플레이 체험 중의 기록을 지우고 보관된 테스트 기록으로 돌아갑니다.",
	"team":"현재 편성을 가디언, 골드 드래곤, 레드 드래곤, 루나, 지크로 바꿉니다.",
	"reset":"테스터의 현재 기록을 지우고 모든 동료와 유물을 가진 기본 테스트 계정으로 돌아갑니다.",
	"onboarding":"튜토리얼과 첫 무료 소환을 처음부터 다시 진행합니다.",
	"cancel":"진행 중인 원정을 정산 없이 취소합니다.",
	"week":"유성 드래프트의 진행 중인 전투, 입장 횟수와 주간 기록을 초기화합니다.",
	"month":"이번 달 토벌 기록, 보상과 진행 중인 토벌전을 초기화합니다. 역대 최고 기록은 유지합니다.",
	"season":"서약과 쌍성 원정의 진행 중인 전투 및 시즌 기록을 초기화합니다. 쌍성 편성은 유지합니다.",
	"board":"초보자 미션을 첫 단계부터 다시 시작합니다.",
	"bare":"새벽 온실의 세 화단 성장 단계를 0으로 되돌립니다.",
	"base":"모든 동료의 강화 단계를 0으로 되돌립니다.",
	"edit":"클리어 수를 낮추면 그 이후의 퍼펙트 기록과 잠기는 슬롯의 파견이 사라집니다. 동료와 유물은 유지됩니다."
}
var fields={}
var pane=""
var preview

func build():
	if app.run:
		battle_lab()
		return
	if page_id=="laboratory_confirm":
		frame("기록 변경","테스터 전용",483,472,{"icon":"settings"})
		if vm.op=="edit":
			prose("클리어   %d → %d\n꿈의결정   %s → %s\n별가루   %s → %s"%[p.cleared,vm.args.stage,P.fmt(p.dreams),P.fmt(vm.args.dreams),P.fmt(p.dust),P.fmt(vm.args.dust)],AQUA,17,LEFT,710)
			divider()
		prose(CONFIRM[vm.op],CREAM,18)
		if vm.op in ["reset"]:prose("변경 전 기록은 진행 기록의 ‘교체 전 기록’에 보관됩니다.",MUTE,15)
		actions(["cancel","취소",dismiss],["accept","적용",run_command.bind(vm.op,vm.args),"danger"])
		end()
		return
	pane=vm.get("tab","lab")
	var title_hint="신규 플레이 체험 중" if p.trial else "테스트 전용"
	if not OS.has_feature("mobile"):title_hint+="   ·   F8"
	frame("테스트 도구",title_hint,638,863,{"head":135.,"fit":false,"foot":80.})
	icon_btn.position.y=17
	tabs(top_bar,Rect2(0,76,bw,45),TABS,pane,select_tab,15,"labtab_")
	match pane:
		"lab":
			if p.active:row_button("test_cancel","진행 중인 원정 취소",choose.bind("cancel"),"danger")
			section("클리어 스테이지","0 ~ "+str(P.C.MAIN_STAGES))
			amount("stage",p.cleared,P.C.MAIN_STAGES,1)
			preview=prose("",AQUA,15)
			preview.size.y=maxf(27,preview.size.y)
			progress_hint("")
			space(18)
			divider()
			for pair in [["dreams","꿈의결정",10000],["dust","별가루",100000]]:
				section(pair[1],"최대 9,999,999")
				amount(pair[0],p[pair[0]],P.LAB_CAP,pair[2])
				space(9)
			prose("가운데 숫자를 눌러 직접 입력할 수 있습니다. 클리어 수를 바꾸면 36스테이지의 해금 순서가 적용됩니다.",MUTE,15)
			divider()
			section("빠른 지급","즉시 적용")
			options([["wallet","꿈의결정 · 별가루 +10,000"],["dreams","꿈의결정 +100,000"],["dust","별가루 +1,000,000"]])
			section("클리어 수 올리기","즉시 적용")
			options([["stage24","스테이지 %d까지 클리어"%P.T.beds.stardust.unlock],["stage36","스테이지 %d까지 클리어"%P.C.MAIN_STAGES]])
			primary("진행도와 재화 적용",apply_editor,"lab_apply","gold","check")
		"team":
			section("동료와 유물","%d명  ·  %d종"%[P.H.size(),P.R.size()])
			options([["roster","모든 동료·유물 해금"],["bond","전체 호감도 최대 · 기억 해금"],["spares","강화 재료 +30 · 선물 +100"],["elite","보유 동료 전원 +15"],["base","동료 강화 초기화"]])
			divider()
			section("정원")
			options([["dawn","새벽 온실 30 · 25 · 49"],["bare","새벽 온실 초기화"],["dispatch","파견 즉시 귀환"],["rest","방치 보상·선물 바구니 채우기"]])
		"cycle":
			section("보상과 시간")
			options([["hour","시간 1시간 앞으로"],["day","다음 접속일 · 일일 보상 갱신"],["request","동료의 부탁 바로 도착"],["first","첫 10회 · 일일 무료 소환 복구"]])
			divider()
			section("회차별 콘텐츠")
			options([["event","쌍성 원정으로 전환" if P.active_event(now,p.eventFlip)=="oath" else "별빛 서약으로 전환"],["week","유성 드래프트 초기화"],["month","만월 토벌전 초기화"],["season","서약 · 쌍성 시즌 초기화"]])
			divider()
			section("안내 다시 보기")
			options([["arrival","%d 스테이지 클리어 연출"%P.C.PART_STAGES],["late","신규 동료 안내"]])
		"stage":
			section("스테이지 선택","클리어 %d / %d"%[p.cleared,P.C.MAIN_STAGES])
			if p.active:
				row_button("lab_resume","진행 중인 원정 보기",show_sheet.bind("active"),"teal")
				row_button("test_cancel","원정 취소",choose.bind("cancel"),"danger")
			else:
				for chapter in P.C.CHAPTER_RULES.size():
					var rule=P.trail_rules[P.C.CHAPTER_RULES[chapter]]
					section(rule.name)
					var step=(bw+5.)/5.
					for i in P.C.CHAPTER_STAGES:
						var n=chapter*P.C.CHAPTER_STAGES+i+1
						var rect=Rect2((i%5)*step,y+(i/5)*48.,step-5.,43.)
						btn(body,rect,"lab_stage_"+str(n),str(n),prepare_stage.bind(n),"button" if n>p.cleared+1 else "teal",17)
					space(104)
				prose("잠긴 스테이지는 진행 탭에서 먼저 열어 주세요. 전투 중에는 일시 정지 후 설정에서 전투 실험을 열 수 있습니다.")
				options([["team","드래곤 · 가디언 시연 편성"]])
		"reset":
			section("테스트 계정","신규 플레이 체험 중" if p.trial else "테스트 전용")
			options([["return","체험 끝내고 이전 기록으로"]] if p.trial else [["trial","신규 플레이 체험"]])
			prose("튜토리얼을 마치거나 건너뛴 뒤 홈 왼쪽 위에서 체험을 끝낼 수 있습니다. 체험을 끝내면 보관된 테스트 계정으로 돌아갑니다.")
			divider()
			section("부분 초기화")
			options([["onboarding","튜토리얼 다시 시작"],["board","초보자 미션 처음부터"]])
			if p.active:options([["cancel","진행 중인 원정 취소"]])
			if not p.trial:
				divider()
				options([["reset","기본 테스트 계정으로 초기화"]])
	if pane!="lab":primary("닫기",dismiss,"confirm","button")
	end()

func options(rows):
	for row in rows:
		row_button("test_"+row[0],row[1],choose.bind(row[0]),"button" if row[0] in CONFIRM else "teal","",17,50)

func select_tab(tab):
	if tab!=pane:app.open("laboratory",{"tab":tab},true)

func amount(key,initial,cap,step):
	var box=plate(body,Rect2(0,y,bw,58),"dark",{"corner":-7.})
	var w=clampf(bw*.145,46.,71.)
	var e=LineEdit.new()
	fields[key]=e
	place(box,e,Rect2(w+8,3,bw-2*w-16,52))
	e.text=str(initial)
	e.max_length=str(cap).length()
	e.alignment=HORIZONTAL_ALIGNMENT_CENTER
	e.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	e.focus_mode=FOCUS_ALL
	e.mouse_filter=MOUSE_FILTER_PASS
	e.select_all_on_focus=true
	e.add_theme_font_override("font",A.font(730))
	e.add_theme_color_override("font_color",Color("192e64") if bright else CREAM)
	e.add_theme_color_override("caret_color",Color("192e64") if bright else CREAM)
	e.add_theme_font_size_override("font_size",23)
	e.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	e.text_submitted.connect(func(_t):e.release_focus())
	if key=="stage":e.text_changed.connect(progress_hint)
	for dir in [-1,1]:
		var sign_="−" if dir<0 else "+"
		btn(box,Rect2(4 if dir<0 else bw-w-4,4,w,50),key+str(dir),sign_,add.bind(key,dir*step,cap),"button",24)
	y+=67.
	var presets=[0,9,18,27,36] if key=="stage" else [0,1000,10000,100000,P.LAB_CAP]
	var width=(bw+5.)/5.
	for i in presets.size():
		var n=presets[i]
		var text_=(str(n) if key=="stage" else ["0","1천","1만","10만","최대"][i])
		btn(body,Rect2(i*width,y,width-5,43),key+"_"+str(n),text_,set_number.bind(key,n),"tab",16)
	y+=52.

func set_number(key,value):
	fields[key].text=str(value)
	if key=="stage":progress_hint("")

func add(key,step,cap):
	set_number(key,clampi(fields[key].text.to_int()+step,0,cap))

func progress_hint(_s):
	if not is_instance_valid(preview):return
	var n=clampi(fields.stage.text.to_int(),0,P.C.MAIN_STAGES)
	preview.text="모든 스테이지 클리어" if n==P.C.MAIN_STAGES else "다음 스테이지   %d   ·   %s"%[n+1,P.chapters[n].name]

func apply_editor():
	var args={}
	for key in fields:
		if not fields[key].text.is_valid_int():
			note("숫자를 입력해 주세요.")
			return
		args[key]=fields[key].text.to_int()
	if args.stage<p.cleared:show_sheet("laboratory_confirm",{"op":"edit","args":args})
	else:run_command("edit",args)

func prepare_stage(stage):
	if stage>p.cleared+1:
		note("진행 탭에서 클리어 수를 먼저 변경해 주세요.")
		return
	app.go("adventure",{"mode":"main","cycle":(stage-1)/P.C.CHAPTER_STAGES})
	app.open("prepare",{"mode":"main","stage":stage})

func choose(op):
	if op=="arrival":
		show_sheet("arrival",{"part":true,"unlocked":[]})
	elif op=="late":
		show_sheet("late",{"ids":P.C.LATE_COMPANIONS.duplicate()})
	elif op in CONFIRM:show_sheet("laboratory_confirm",{"op":op,"args":{}})
	else:run_command(op)

func run_command(op,args={}):
	if app.run:return
	var result=act("lab",{"op":op,"data":args})
	if not result.ok:return
	if op in ["return","trial","reset","onboarding","edit","cancel","request"]:
		app.restart_profile(result.message)
		return
	if page_id=="laboratory_confirm":app.close()
	if op=="day":app.session.erase("accel")
	if op=="event":app.session.erase("event")
	app.refresh(app.base)
	if app.top().page_id=="laboratory":app.refresh()
	app.cue("confirm")
	app.toast(result.message)

# Exercise the current deck through Board.place. No changes to clocks, enemies,
# cast rules, damage, cooldowns or protection. Dispatches and rewards stay real.
func battle_lab():
	var b=app.run
	var s=b.s
	frame("전투 실험","테스트 전용   ·   웨이브 %d"%s.wave,590,810,{"icon":"settings"})
	section("전투 자원","%s G  ·  별빛 %d / %d"%[fmt(s.gold),s.gauge,s.gaugeMax])
	row_button("lab_mana","별빛 가득 채우기",battle_change.bind("mana"),"teal")
	row_button("lab_gold","이번 전투 골드 +1,000",battle_change.bind("gold"),"teal")
	divider()
	section("지정 소환","현재 편성 · 빈칸")
	var ranks={"1":"1성","3":"3성","max":"최대 %d성"%b.rank_cap()}
	tabs(body,Rect2(0,y,bw,44),ranks,vm.get("rank","1"),set_rank,16,"rank_")
	y+=55.
	for id in s.deck:
		row_button("lab_place_"+id,P.H[id].name+" 소환",battle_change.bind("place",id),"button")
	prose("일반 소환 비용과 횟수는 그대로입니다. 필살기는 일시 정지를 풀고 동료 아이콘을 눌러 사용하세요.")
	primary("일시 정지 화면으로",leave_lab,"lab_back")
	end()

func leave_lab():
	app.close(true)

func set_rank(rank_):
	vm.rank=rank_
	refresh()

func battle_change(op,id=""):
	var b=app.run
	if not b or not app.paused or app.tutorial_run or b.s.phase not in ["combat","intermission"]:
		note("튜토리얼을 마치고 전투나 준비 중에 일시 정지해 주세요.")
		return
	match op:
		"mana":b.add_gauge(b.s.gaugeMax)
		"gold":b.s.gold=mini(9999999,b.s.gold+1000)
		"place":
			var tier=vm.get("rank","1")
			var stars=b.rank_cap() if tier=="max" else int(tier)
			if id not in b.s.deck or b.place(id,stars)<0:
				note("소환할 수 있는 빈칸이 없습니다.")
				return
	app.command({"ok":true})
	if not app.flush():return
	refresh()
	app.toast("전투에 적용했습니다.")

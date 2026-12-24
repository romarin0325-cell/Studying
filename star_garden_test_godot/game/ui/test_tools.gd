extends "res://ui/sheet.gd"
const TABS={"lab":"진행·재화","team":"성장","cycle":"콘텐츠","reset":"초기화"}
const CONFIRM={
	"new":"테스터의 현재 기록을 지우고 일반 신규 계정으로 시작합니다. 테스트 메뉴는 계속 쓸 수 있습니다.",
	"reset":"테스터의 현재 기록을 지우고 모든 동료와 유물을 가진 기본 테스트 계정으로 돌아갑니다.",
	"onboarding":"튜토리얼, 첫 무료 소환, 초보자 미션을 처음부터 다시 진행합니다.",
	"cancel":"진행 중인 원정을 정산 없이 취소합니다.",
	"course":"풀었던 문제, 오답 노트, 별자리 기록을 초기화합니다.",
	"week":"유성 드래프트의 진행 중인 전투, 입장 횟수와 주간 기록을 초기화합니다.",
	"month":"이번 달 토벌 기록, 보상과 진행 중인 토벌전을 초기화합니다. 역대 최고 기록은 유지합니다.",
	"season":"서약과 쌍성 원정의 진행 중인 전투 및 시즌 기록을 초기화합니다. 쌍성 편성은 유지합니다.",
	"board":"초보자 미션을 출석 1일차부터 다시 시작합니다.",
	"bare":"온실의 모든 성장 단계를 0으로 되돌립니다.",
	"base":"모든 동료의 강화 단계를 0으로 되돌립니다.",
	"edit":"클리어 수를 낮추면 그 이후의 퍼펙트 기록과 잠기는 슬롯의 파견이 사라집니다. 동료와 유물은 유지됩니다."
}
var fields={}
var pane=""
var preview

func build():
	if page_id=="laboratory_confirm":
		frame("기록 변경","테스터 전용",483,472,{"icon":"settings"})
		if vm.op=="edit":
			prose("클리어   %d → %d\n꿈의결정   %s → %s\n별가루   %s → %s"%[p.cleared,vm.args.stage,P.fmt(p.dreams),P.fmt(vm.args.dreams),P.fmt(p.dust),P.fmt(vm.args.dust)],AQUA,17,LEFT,710)
			divider()
		prose(CONFIRM[vm.op],CREAM,18)
		if vm.op in ["new","reset"]:prose("변경 전 기록은 진행 기록의 ‘교체 전 기록’에 보관됩니다.",MUTE,15)
		actions(["cancel","취소",dismiss],["accept","적용",run_command.bind(vm.op,vm.args),"danger"])
		end()
		return
	pane=vm.get("tab","lab")
	frame("테스트 도구","별빛 정원   ·   테스터 전용",638,863,{"head":135.,"fit":false,"foot":80.})
	top_bar.get_child(0).position.y=12
	top_bar.get_child(1).position.y=31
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
			prose("가운데 숫자를 눌러 직접 입력할 수 있습니다. 클리어 수를 바꾸면 정식판의 해금 순서가 적용됩니다.",MUTE,15)
			primary("진행도와 재화 적용",apply_editor,"lab_apply","gold","check")
		"team":
			section("동료와 유물","%d명  ·  %d종"%[P.H.size(),P.R.size()])
			options([["roster","모든 동료·유물 해금"],["bond","전체 호감도 최대 · 기억 해금"],["spares","강화 재료 +30 · 선물 +100"],["elite","보유 동료 전원 +15"],["base","동료 강화 초기화"]])
			divider()
			section("정원")
			options([["dawn","온실 성장 권장 상한 적용"],["bare","온실 성장 초기화"],["dispatch","파견 즉시 귀환"],["rest","방치 보상·선물 바구니 채우기"]])
		"cycle":
			section("일일 콘텐츠","출석 %d일차"%p.beginner.count if p.beginner else "")
			options([["day","다음 출석일 · 일일 보상 갱신"],["request","동료의 부탁 즉시 도착"],["first","첫 10회·일일 무료 소환 복구"],["review","오답 예시 추가 · 별·가속 재개"],["gallery","별자리 그림 전체 해금"]])
			divider()
			section("주간·월간 콘텐츠")
			options([["event","쌍성 원정으로 전환" if P.active_event(now,p.eventFlip)=="oath" else "별빛 서약으로 전환"],["week","유성 드래프트 초기화"],["month","만월 토벌전 초기화"],["season","서약·쌍성 시즌 초기화"]])
		"reset":
			section("테스트 계정")
			prose("이 빌드의 진행 기록만 변경됩니다. 서로 다른 시나리오를 보존하려면 설정의 진행 기록에서 백업을 저장하세요.")
			options([["reset","기본 테스트 계정으로 초기화"],["new","신규 계정으로 처음부터"]])
			divider()
			section("부분 초기화")
			options([["onboarding","튜토리얼 다시 시작"],["board","초보자 미션 1일차"],["course","학습 기록 초기화"],["cancel","진행 중인 원정 취소"]])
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
	e.add_theme_color_override("font_color",CREAM)
	e.add_theme_font_size_override("font_size",23)
	e.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	e.text_submitted.connect(func(_t):e.release_focus())
	if key=="stage":e.text_changed.connect(progress_hint)
	for dir in [-1,1]:
		var sign_="−" if dir<0 else "+"
		btn(box,Rect2(4 if dir<0 else bw-w-4,4,w,50),key+str(dir),sign_,add.bind(key,dir*step,cap),"button",24)
	y+=67.
	var presets=[0,17,54,90,108] if key=="stage" else [0,1000,10000,100000,P.LAB_CAP]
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

func choose(op):
	if op in CONFIRM:show_sheet("laboratory_confirm",{"op":op,"args":{}})
	else:run_command(op)

func run_command(op,args={}):
	if app.run:return
	var result=act("lab",{"op":op,"data":args})
	if not result.ok:return
	if op in ["new","reset","onboarding","edit","cancel"]:
		app.restart_profile(result.message)
		return
	if page_id=="laboratory_confirm":app.close()
	app.refresh(app.base)
	if app.top().page_id=="laboratory":app.refresh()
	if op=="review" or op=="day":app.session.erase("accel")
	if op=="event":app.session.erase("event")
	app.cue("confirm")
	app.toast(result.message)

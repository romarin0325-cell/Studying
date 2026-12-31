extends RefCounted
## The guide observes the same controls and combat events as the player.
## Waiting for an input suspends the simulation, never a save or UI animation.
const P=preload("res://profile/journal.gd")
const D=preload("res://field/palette.gd")
const A=D.A
const Coach=preload("res://ui/coach.gd")
const ARENA_STEPS=["summon","merge","cast","auto"]
const SAFE_ORDER=[17,12,16,18,11,13,7,6,8,21,23,2,10,14,20,24,1,3,5,9,15,19,0,4,22]
const TOUR_SCREEN={"garden":"garden","library":"library","relic":"summon","draft":"adventure","dispatch":"garden","season":"summon","monthly":"adventure","event":"adventure"}
var app
var overlay
var p:Dictionary:
	get:return app.store.value
var now:
	get:return app.now()
var sheet:
	get:return app.stack.back().page_id if app.stack else ""
var base:
	get:return app.base
var page:
	get:return app.base.page_id if app.base else ""
var focus:
	get:return app.top()
var b:
	get:return app.run
var area:
	get:return overlay.window
var id:
	get:return overlay.id if overlay else ""
var active:
	get:return overlay and overlay.visible and not id.is_empty()
var desired=false
var pending=true
var mark={}
var moved=false
var dodged=false
var cast_time=-1.
var long_tip=false
var wait=.0
var after=""
var tour={}
var back_home=false
var resume_news={}
var changed=false
var prompt_gap=.48
var hovered
var cooldown=.0
var last_gate
var step_cache=""
var tick_rate=.0
var done_sequence=false
var prompt_event=false

# Enter is a shortcut only for the indicated, enabled tutorial target.
# Later tours may spend dust or diamonds and always require explicit focus.
const DIRECT={
	"lobby":"depart","prepare":"begin","rejoin":"depart","ten_nav":"nav_summon",
	"ten_go":"first_ten","ten":"first_ten","team_auto":"auto_pick","team_save":"save_team",
	"stars":"idle","next":"sprout"
}
const CONFIRM=[KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]
const ARROWS=[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]
var seen_welcome=false

func bind(main):
	app=main
	resize()
	app.store.changed.connect(changed_by)

func resize():
	if is_instance_valid(overlay):
		overlay.drop()
		overlay.queue_free()
	overlay=Coach.new()
	app.fx_layer.add_child(overlay)
	overlay.mount(app,"coach",{})
	visit()

func reset():
	hide()
	pending=true
	mark={}
	tour={}
	after=""
	resume_news={}
	back_home=false
	visit()

func changed_by(kind,_receipt):
	pending=true

func visit():
	pending=true
	prompt_gap=.427
	if active:hide()

func hide():
	if overlay and id:overlay.drop()
	app.guide_hold=false

func present(key,words,goal,advance="",next=null,skipable=true,hand="tap",skip_fn=null,col=A.GOLD,shade=.79):
	var target=app.by_key(goal) if goal is String else goal
	if target==null:return false
	desired=true
	overlay.tell(key,words,target,hand,advance,next,skip_fn if skip_fn!=null else skip if skipable else null,col,shade)
	return true

func accepts(control):
	if not active:return true
	if overlay.is_ancestor_of(control):return true
	var pos=control.get_global_rect().get_center()
	return area.has_point(pos-overlay.position)

func accepts_board(at):
	return not active or overlay.current_mode=="drag" and area.has_point(at-overlay.position)

func back():
	if not active:return false
	if b and overlay.current_mode=="drag" and base.carry_uid!=-1:
		base.back()
		return true
	if id=="rejoin":overlay.nudge=1.
	elif overlay.skip_action!=null:overlay.skip()
	elif overlay.action!=null:overlay.accept()
	else:overlay.nudge=1.
	return true

func key_event(e):
	if not active:return false
	var k=e.keycode
	if k in [KEY_F11,KEY_ESCAPE,KEY_BACK]:return false
	if e.alt_pressed or e.meta_pressed or e.ctrl_pressed:return true
	if b and overlay.current_mode=="drag" and (k in CONFIRM or k in ARROWS):
		lesson_cursor(k)
		return true
	if id in DIRECT and k in CONFIRM:
		var goal=overlay.source
		if overlay.delay<=0. and goal is BaseButton and is_instance_valid(goal) and app.keypad.valid(goal) and goal.get_meta("action","")==DIRECT[id]:
			if app.touch_light:app.touch_light.emit(goal)
			goal.pressed.emit()
		return true
	if overlay.action!=null and k in CONFIRM:
		overlay.accept()
		return true
	if id=="draft" and k in [KEY_1,KEY_2]:return false
	if not b:return true
	if id in ["summon","again"] and k==KEY_S:return false
	if id=="auto" and k==KEY_A:return false
	if id=="reward" and k>=KEY_1 and k<=KEY_3:return false
	if id.begins_with("cast/") and k>=KEY_1 and k<=KEY_5:return b.s.deck[k-KEY_1]!=id.get_slice("/",1)
	return true

func lesson_cursor(k):
	if not base.playing() or base.pointer or not overlay.source is Dictionary:return
	var path=overlay.source
	var origin=path.start
	var goal=path.finish
	if base.carry_uid==-1:
		base.keyboard=origin
		base.field.keyboard=origin
		if k in CONFIRM:
			if base.selected!=-1:base.pick(-1)
			base.confirm_cursor()
			if base.carry_uid!=-1:
				app.cue("lift")
				base.field.drag_uid=base.carry_uid
				base.field.drag_to=D.cell(origin)
				base.field.hover=origin
				app.dragging=true
		else:
			overlay.nudge=1.
		base.field.update_input()
		return
	if not base.carry_valid() or base.selected!=origin:
		base.cancel_pointer()
		base.pick(-1)
		return
	if k in CONFIRM:
		if base.keyboard==goal or base.keyboard==origin:base.confirm_cursor()
		else:overlay.nudge=1.
		return
	# Allow backtracking inside the same rectangle the hand is tracing.
	var next=base.keyboard+{KEY_LEFT:-1,KEY_RIGHT:1,KEY_DOWN:5,KEY_UP:-5}[k]
	if next>=0 and next<25 and (k not in [KEY_LEFT,KEY_RIGHT] or next/5==base.keyboard/5):
		if next%5==clampi(next%5,mini(origin%5,goal%5),maxi(origin%5,goal%5)) and next/5==clampi(next/5,mini(origin/5,goal/5),maxi(origin/5,goal/5)):
			base.step_cursor(k)
			return
	overlay.nudge=1.

func complete(step):
	if step in p.ftue.done:return true
	if b and app.unsaved and not app.flush():return false
	return app.act("ftue",{"done":step}).ok

func skip():
	if b and not app.flush():return
	if not app.act("ftue",{"skip":true}).ok:return
	hide()
	if app.tutorial_run:
		app.tutorial_run=false
		if not p.settings.auto:app.act("setting",{"id":"auto","value":true})
		if page=="battle":base.update_hud()
	app.toast("안내를 건너뛰었습니다. 첫 만남 무료 10회는 소환에서 받을 수 있습니다.")

func first_sortie():
	var step=P.ftue_next(p)
	if not b or b.s.mode!="main" or b.s.chapter!=0:return
	if step=="lobby":
		if not complete("lobby"):return
		step=P.ftue_next(p)
	if step=="prepare":
		if not complete("prepare"):return
		step=P.ftue_next(p)
	# "auto" is persisted before the first reward is chosen. A cold return
	# between those two events must still allow a manual choice once.
	if step=="firstTen" and not p.firstTen and p.cleared==0:
		app.tutorial_run=true
		app.reward_guide=b.s.wave>1
		moved=true
		dodged=false
		mark=b.s.stats.duplicate(true)
		pending=true
		return
	if not step in ARENA_STEPS:return
	if p.settings.auto and not app.act("setting",{"id":"auto","value":false}).ok:return
	app.tutorial_run=true
	app.guide_hold=true
	moved=false
	dodged=false
	long_tip=false
	cast_time=0.
	mark=b.s.stats.duplicate(true)
	pending=true

func update(dt):
	if app.blocked or app.suspended or not is_instance_valid(overlay) or not app.base:return
	if app.store.broken or app.store.conflict or app.write_failed:
		hide()
		return
	if wait>0.:
		wait-=dt
		if wait<=0.:pending=true
	if cast_time>0.:cast_time=maxf(.0,cast_time-dt)
	if prompt_gap>0.:
		prompt_gap-=dt
		if prompt_gap<=0.:pending=true
	if not pending and not app.tutorial_run and not active and not tour and not after:return
	desired=false
	pending=false
	app.guide_hold=false
	evaluate()
	if not desired:hide()

func evaluate():
	var step=P.ftue_next(p)
	if sheet in ["splash","recovery","exit","news","season_news","late","arrival"]:return
	if b and page=="battle":
		if not app.tutorial_run or app.paused or app.complete_wait>=0:return
		if app.entry_delay>.0:
			app.guide_hold=true
			return
		if sheet:
			if sheet=="reward" and not app.reward_guide:
				var options=b.s.reward.map(func(k):return app.by_key("reward_"+k))
				present("reward","웨이브를 넘길 때마다 축복 셋 중 하나를 골라. 이번 전투에 제일 도움이 될 걸 골라 봐!",options,"",null,true,"none")
			return
		if not b.s.phase in ["combat","intermission"]:return
		if not dodged and "merge" in p.ftue.done and (not active or id=="dodge") and danger():return
		lesson(step)
		return
	if not b and app.tutorial_run:app.tutorial_run=false
	if step:
		early(step)
		return
	if page=="draft" and not sheet and not app.session.get("draft_tip",false) and not p.results.any(func(r):return r.mode=="weekly"):
		present("draft","둘 중 한 명을 골라 줘! ⓘ를 누르면 자세히 볼 수 있어.",[app.by_key("draft_0"),app.by_key("draft_1")],"알겠어",draft_ack,false,"none")
		return
	if after:
		if page!="home" or sheet:after=""
		else:
			tips()
			if desired or after:return
	if not sheet and page not in ["draft","battle"] and prompt_gap<=0. and announce():return
	if tour or not sheet and page in TOUR_SCREEN.values():
		if tours():return
	if back_home:
		if page in ["adventure","battle","draft"]:back_home=false
		elif not sheet and app.by_key("nav_adventure"):
			present("back","다 둘러봤으면 다시 모험으로 가자! 다음 스테이지가 형아를 기다리고 있어.","nav_adventure","조금 더 볼래",decline,false,"tap")

func decline():
	back_home=false
	hide()

func draft_ack():
	app.session.draft_tip=true
	hide()

func early(step):
	var home=not sheet and page=="home" and not base.quiet
	if sheet=="prepare" and step=="lobby":
		if not complete("lobby"):return
		step="prepare"
	if step in ["prepare","lobby"] or step in ARENA_STEPS:
		if home:
			var words="형아, 어서 와! 오늘부터 대현자 루미가 하나하나 알려 줄게. 먼저 출격부터! {wink}" if step in ["prepare","lobby"] else "같이 싸우러 가자, 형아! 출격!" if not p.active else "아까 싸우던 곳에서 이어 가자, 형아!"
			present("lobby",words,"depart")
		elif sheet=="prepare":
			present("prepare","이 다섯 명이 형아의 첫 동료야. 출격을 누르면 바로 시작!" if step=="prepare" else "출격!","begin")
	elif step=="firstTen":
		if p.firstTen:
			complete("firstTen")
			return
		# A player can close the app after enabling auto, before settlement.
		# Offer the web route as a choice without stealing the saved sortie.
		if home and p.active and p.active.mode=="main" and p.active.stage==1 and p.cleared==0:
			present("rejoin","아직 전투가 끝나지 않았어. 이어서 싸울까? 첫 만남 10회도 기다리고 있어!","depart","소환 먼저",first_offer,false)
			return
		if sheet=="result" and app.by_key("first_ten"):
			present("ten_go","첫 승리 축하해, 형아! 이제 새 동료를 만나러 가자!","first_ten","",null,false,"tap",null,A.GOLD,.22)
		elif not sheet and page=="summon":
			if base.banner!="normal":
				base.switch("normal")
				return
			present("ten","첫 만남 열 번은 루미가 쏠게! 한꺼번에 불러 봐. {giggle}","first_ten","",null,false)
		elif not sheet and page in ["home","adventure","collection","garden"]:
			present("ten_nav","새 동료들이 기다리고 있어! 소환으로 가자.","nav_summon","",null,false)
	elif step=="formation":
		if sheet=="formation":
			var deck=focus.vm.deck
			var recommended=advised("deck")
			var current=not deck.size()==P.TEAM or not deck.all(func(k):return k in recommended)
			if current:present("team_auto","새 동료가 왔으니 편성을 바꿔 보자. 자동 편성을 누르면 한 번에 끝나!","auto_pick","",null,false)
			else:present("team_save","좋아, 이대로 확정!","save_team","",null,false)
		elif not sheet and page!="draft":app.open("formation")

# 자동 편성은 셈이 많다. 편성 창을 지켜보는 동안 매번 다시 셈하지 않고, 편성이 바뀌었을 때만 구한다.
var advice={}
func advised(kind) -> Array:
	var key=[p.cleared,focus.vm.deck.duplicate() if kind=="relic" else []]
	if advice.get(kind,[null])[0]!=key:
		var bosses=P.bosses_of(p,"main",p.cleared+1)
		advice[kind]=[key,P.auto_deck(p,[],null,P.TEAM,bosses) if kind=="deck" else P.auto_relics(p,[],3,focus.vm.deck,bosses)]
	return advice[kind][1]

func first_offer():
	if id!="rejoin" or b or page!="home" or not p.active:return
	hide()
	app.go("summon",{"banner":"normal"})

func tips():
	if wait>0.:return
	if after=="stars":
		if P.idle_reward(p,now)>0:
			present("stars","저기 별똥별 항아리 보여? 형아가 쉬는 동안에도 별가루가 모여. 가득 찼으니까 눌러서 받아 봐!","idle","",null,false)
			return
		after="full"
		wait=.81
		return
	if after=="full":
		if app.by_key("fullscreen") and not app.is_fullscreen():
			present("full","화면을 크게 쓰고 싶을 땐 여기! 전체 화면으로 바꿀 수 있어.","fullscreen","좋아",next_tip,false,"none")
			return
		after="next"
	if after=="next":
		if not app.by_key("sprout"):
			after=""
			return
		present("next","초보자 미션을 모두 끝내면 원하는 UR 동료 한 명을 고를 수 있어!" if P.PUBLIC else "초보자 미션에서 출석 보상도 챙겨. 7일째엔 원하는 UR 동료 한 명을 고를 수 있어!","sprout","",null,false)

func next_tip():
	after="next"
	hide()
	pending=true

func finish_intro():
	hide()
	app.go("home",{},true)
	after="stars"
	wait=.34

func lesson(step):
	var stats=b.s.stats
	if step=="summon":
		if stats.summons>mark.summons:
			if complete("summon"):mark=stats.duplicate(true)
			return
		if b.free_cell()>=0 and b.s.gold>=b.summon_cost():
			app.guide_hold=present("summon","동료가 많을수록 든든하지! 동료 소환을 눌러 봐, 형아.","summon_battle")
		elif b.free_cell()<0 and stats.summons:complete("summon")
		return
	if step=="merge":
		if stats.merges>mark.merges:
			if complete("merge"):
				mark=stats.duplicate(true)
				base.pick(-1)
			return
		var pair=nearest(true)
		if pair:drag_guide("merge",pair,"똑같은 동료끼리 끌어다 겹치면 합성! 별이 하나 늘면서 훨씬 세져. {tada}")
		elif b.s.gold>=b.summon_cost() and b.free_cell()>=0:
			app.guide_hold=present("again","한 번 더 불러 볼까? 똑같은 동료 둘이 모이면 하나로 합칠 수 있어.","summon_battle")
		return
	if step=="cast":
		if stats.skills>mark.skills:
			if complete("cast"):cast_time=.69 if app.reduced else 2.2
			return
		var hero=cast_target()
		if hero:
			app.guide_hold=present("cast/"+hero,"별빛이 모였어! 반짝이는 동료 얼굴을 누르면 필살기가 나가. 지금이야, 형아!","skill_"+hero)
		elif not moved and not base.moved_once:
			var pair=nearest(false)
			if pair:drag_guide("move",pair,"동료는 빈 칸으로 끌어서 옮길 수도 있어. 적이 지나가는 길에 가까울수록 더 잘 맞혀!")
		else:moved=true
		return
	if step=="auto":
		if p.settings.auto:
			complete("auto")
			return
		if cast_time>0:return
		if not long_tip:
			var buttons=b.s.deck.map(func(k):return base.cards.get(k))
			app.guide_hold=present("hold","어떤 필살기인지 궁금하면 동료 얼굴을 꾹 눌러 봐. 무슨 마법인지 바로 보여 줄게!",buttons,"알겠어",hold_understood,true,"none")
			if base.tip:overlay.panel.visible=false
			else:overlay.panel.visible=true
		else:app.guide_hold=present("auto","역시 형아야! 이제 자동을 켜 볼까? 소환과 합성, 필살기는 알아서 하고 자리 옮기기만 형아 몫이야.","auto")

func hold_understood():
	long_tip=true
	hide()
	pending=true

func nearest(merge):
	var pair=[]
	var best=1e6
	for a in 25:
		var u=b.s.board[a]
		if not u or b.charging(u):continue
		for z in 25:
			if a==z:continue
			var v=b.s.board[z]
			if merge:
				if not b.can_merge(u,v):continue
			elif v or b.closed(z):continue
			var d=D.cell(a).distance_squared_to(D.cell(z))
			if d<best:
				pair=[a,z]
				best=d
	return pair

func center(i):
	var lens=base.field.lens
	var pos=D.cell(i)
	if lens and lens.enabled:pos=(pos-D.MIDDLE-lens.offset)*lens.zoom+D.MIDDLE
	return base.board.global_position+pos*base.board.size/D.GROUND

func drag_guide(label,pair,words):
	var a=center(pair[0])
	var z=center(pair[1])
	var w=base.board.size.x/8.
	var rect=Rect2(a,Vector2.ZERO).expand(z).grow(w*.5)
	var path={"rect":rect,"from":a,"to":z,"height":w,"start":pair[0],"finish":pair[1]}
	app.guide_hold=present(label,words,path,"",null,true,"drag",null,A.ROSE if label=="dodge" else A.GOLD,.664)

func cast_target():
	if not b.s.enemies.any(func(e):return e.hp>0):return ""
	var options=[]
	for k in b.s.deck:
		if b.best_unit(k) and b.s.gauge>=b.skill_cost(k) and b.s.gold>=P.H[k].skill.get("goldCost",0) and not b.cast_lock(k):
			if k=="rumi":return k
			options.append(k)
	for k in options:
		if P.H[k].skill.type in ["starfall","flurry","freeze"]:return k
	return options[0] if options else ""

const Tactics=preload("res://ui/counterplay.gd")

func danger():
	var threat=b.s.get("telegraph")
	if threat and threat.pattern in Tactics.AREA and b.move_wait()<=0:
		var lit=-1
		var steps=99
		var safe=-1
		for i in threat.get("cells",[]):
			var u=b.s.board[i]
			if not u or u.get("cursed",false) or b.charging(u):continue
			if Tactics.status(b,i,threat.pattern,b.s.board)!=Tactics.TARGET:continue
			lit=i
			break
		if lit>=0:
			for k in SAFE_ORDER:
				if b.s.board[k] or b.closed(k) or k in threat.cells:continue
				var distance=absi(k%5-lit%5)+absi(k/5-lit/5)
				if distance<steps:
					steps=distance
					safe=k
			if safe>=0:
				drag_guide("dodge",[lit,safe],"빨간 느낌표가 보이지? 보스가 공격하기 전에 저 동료를 안전한 칸으로 끌어 줘, 형아!")
				return true
	if id=="dodge":dodged=true
	return false


const LENGTHS={"garden":2,"library":1,"relic":5,"draft":2,"monthly":2,"dispatch":1,"event":2,"season":1}

func tours():
	if not tour:
		if sheet:return false
		for k in P.G.TOUR_IDS:
			if TOUR_SCREEN[k]==page and k in p.ftue.seen and P.tour_open(p,k):
				tour={"id":k,"at":0,"rose":p.beds.rose,"relic":p.relicDraws,"first":true}
				break
	if not tour:return false
	var k=tour.id
	if k=="relic" and tour.at>=3:
		if sheet!="formation":
			end_tour()
			return false
	elif sheet:
		if k=="dispatch" and sheet=="dispatch":end_tour()
		return false
	elif page!=TOUR_SCREEN[k]:
		tour={}
		return false
	var i=tour.at
	var hero="tour_"+k+"_"+str(i)
	var goal=""
	var line=""
	var next=""
	var action=next_tour
	match k:
		"garden":
			if i==0:
				if tour.first:
					tour.first=false
					if base.dawn or base.selected!="rose":
						base.vm.tab="dream"
						base.vm.selected="rose"
						base.refresh()
						return true
				if p.beds.rose>tour.rose:
					next_tour()
					return true
				goal="water"
				if base.grow_control.disabled:
					line="별가루가 모이면 장미 화단에 물을 줘. 동료 모두의 공격력이 올라! 별가루는 전투랑 별똥별에서 모여."
					next="알겠어"
				else:line="장미 화단에 물을 주면 동료 모두의 공격력이 올라. 별가루로 한 번 줘 봐!"
			else:
				goal="basket_panel"
				line="선물 바구니엔 %d분마다 선물이 하나씩 생겨. 동료에게 건네면 더 친해질 수 있어!"%roundi(P.T.basketHours*60.)
				next="좋아"
		"library":
			goal="painting_"+str(base.at)
			line="스테이지를 이길 때마다 별이 하나씩 켜져. 별자리가 다 이어지면 루미 그림이 걸리니까, 꼭 보러 와야 해?" if P.PUBLIC else "오답 노트에서 틀린 문제를 복습하면 하루에 별 하나를 켤 수 있어. 별자리를 다 채우면 내 그림을 보여 줄게!"
			next="약속할게"
		"season","relic":
			if i==0:
				if base.banner==k:
					next_tour()
					return true
				goal="banner_"+k
				line="유물 탭을 눌러 봐!" if k=="relic" else "수호자 탭을 눌러 봐! 지금 찾아온 수호자는 여기서만 만날 수 있어."
			elif i==1:
				if p.relicDraws>tour.relic:
					next_tour()
					return true
				goal="draw_one"
				if base.is_free("relic"):line="유물도 하루 한 번은 공짜야. 하나 뽑아 보자!"
				else:
					next="다음"
					line="오늘 무료 유물은 이미 받았네! 매일 한 번은 공짜로 소환할 수 있어."
			elif i==2:
				goal="banner_relic"
				line="유물은 장착한 것만 효과가 있어. 편성 창에서 끼워 보자!"
				next="장착하러 가기"
				action=open_relics
			elif i==3:
				if focus.vm.worn==advised("relic"):
					next_tour()
					return true
				goal="auto_pick"
				line="자동 장착을 누르면 좋은 유물부터 알아서 끼워 줘."
			else:
				goal="save_team"
				line="좋아, 이대로 확정!"
		"dispatch":
			if p.dispatches.size()>0:
				end_tour()
				return true
			goal="dispatch_0"
			line="동료를 파견 보내면 %d시간 뒤에 별가루랑 꿈의결정을 가져와. 빈자리를 눌러 골라 봐!"%P.T.dispatchHours
		"draft","monthly","event":
			var mode="weekly" if k=="draft" else P.active_event(now,p.eventFlip) if k=="event" else "monthly"
			if i==0:
				if base.mode==mode:
					next_tour()
					return true
				goal="mode_"+mode
				line="유성 드래프트는 여기 있어. 눌러 봐!" if k=="draft" else "만월 토벌전은 여기! 눌러 봐." if k=="monthly" else "이벤트는 여기 있어! 눌러 봐."
			else:
				goal="challenge_art"
				if k=="draft":line="%s 세 번 도전할 수 있어. 최고 기록만큼 보상이 나오고, 기록을 올리면 오른 만큼 더 받아!"%P.rotation("draft")
				elif k=="monthly":line="보스 %d마리와 차례로 싸워. 보스가 코어에 닿으면 끝이야. 이번 만월 최고 기록만큼 보상을 받아."%P.C.CHALLENGE_WAVES
				elif mode=="oath":line="별빛 서약은 일부러 불리한 서약을 걸고 싸우는 거야. 서약을 많이 걸수록 점수가 오르고, 점수 구간마다 보상이 있어!"
				else:line="쌍성 원정은 두 팀으로 나눠서 은빛과 금빛 별길을 하나씩 넘는 거야. 같은 동료는 한쪽 팀에만 들어갈 수 있어!"
				next="좋아"
	if not app.by_key(goal):return false
	present(hero,line,goal,next,action if next else null,true,"none" if next else "tap",end_tour,A.MINT,.717)
	return true

func next_tour():
	if not tour:return
	hide()
	tour.at+=1
	tour.first=true
	tour.relic=p.relicDraws
	tour.rose=p.beds.rose
	pending=true
	if tour.at>=LENGTHS[tour.id]:end_tour()

func open_relics():
	next_tour()
	app.open("formation",{"tab":"relic"})

func end_tour():
	if tour:app.act("ftue",{"tour":tour.id})
	tour={}
	pending=true
	hide()

func advance_stage(n):
	resume_news.next=n
	if not announce():
		resume_news.erase("next")
		app.open("prepare",{"stage":n,"mode":"main"})

func announce():
	if sheet or page in ["draft","battle"] or b or app.store.broken or app.store.conflict:return false
	# 2부를 연 직후에 게임이 꺼졌다면 다음에 켰을 때 소식을 전한다.
	if not resume_news.has("arrival") and p.cleared==P.C.PART_STAGES and not app.news_told("part-2"):
		resume_news.arrival={"part":true,"unlocked":[]}
	if resume_news.has("arrival"):
		var event=resume_news.arrival
		resume_news.erase("arrival")
		if event.part:app.tell_news("part-2")
		app.open("arrival",event)
		return true
	var late=P.late_notices(p)
	if late.size() and not app.session.get("late_told",false):
		app.open("late",{"announcement":true,"ids":late})
		return true
	if not P.ftue_next(p).is_empty():return false
	var list_=P.newly_opened(p)
	if list_:
		for feature in list_:
			if not app.act("ftue",{"seen":feature}).ok:return false
		tour={}
		app.open("news",{"ids":list_,"continue":resume_news.has("next")})
		return true
	if resume_news.has("next"):
		var n=resume_news.next
		resume_news.erase("next")
		app.open("prepare",{"stage":n,"mode":"main"})
		return true
	if page=="home" and not active and not after and not base.quiet and P.feature_open(p,"event"):
		var period=P.period("event",now)
		if p.eventSeen!=period.id and app.act("eventSeen",{"id":period.id}).ok:
			app.open("season_news")
			return true
	return false

func result(r):
	if r.get("partOpened",false) or r.get("unlocked",[]):
		resume_news.arrival={"part":r.get("partOpened",false),"unlocked":r.get("unlocked",[])}

func cancel_next():
	resume_news.erase("next")

func on_sheet_end(kind):
	if kind in ["arrival","late","news"] and resume_news.has("next"):
		prompt_gap=.016
		pending=true

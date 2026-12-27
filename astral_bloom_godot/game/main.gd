extends "res://state/play.gd"
## Menu transitions keep the parent selection and scroll. Run rewards are terminal
## states and cannot be issued twice by going back through a dialog.
const Editor=preload("res://ui/editor.gd")

func push(which):
	ui.navigation.append([ui.page,ui.scroll,ui.selected,ui.chosen_costume,ui.detail,ui.resume_page])
	goto_page(which)

func pop():
	if ui.navigation.is_empty():
		if running:
			if game.finished:goto_page("result")
			else:resume_game()
		else:go_home()
		return
	var data=ui.navigation.pop_back()
	if data[0]=="flight":
		resume_game()
	else:
		goto_page(data[0])
		ui.scroll=data[1]
		ui.selected=data[2]
		ui.chosen_costume=data[3]
		ui.detail=data[4]
		ui.resume_page=data[5]
		if ui.page=="library":ui.shelf_refresh()

func back():
	if overlay:
		close_entry()
		return
	sound.sfx("back",-12)
	match ui.page:
		"home":return
		"flight":pause_play()
		"pause":resume_game()
		"offer":
			if ui.task in ["unlock","unlock_go"]:undo_pick()
			elif ui.task=="draw":pop()
			else:toast("아래 버튼으로 선택해 주세요.")
		"question":
			if ui.task in ["study","review"]:pop()
			else:toast("답을 골라 주세요.")
		"answer":resolve(ui.answer.correct)
		"reward","challenge":toast("받을 보상을 골라 주세요.")
		"result","random":go_home()
		"reveal":action("shop" if ui.shown.has("skin") else "relics")
		"tutor":
			tutor.cancel()
			pop()
		_:pop()

func confirm(name,copy,btn,go,hint="",tex=null):
	ui.proposal={"name":name,"copy":copy,"hint":hint,"btn":btn,"go":go,"tex":tex}
	push("confirm")

func action(code):
	if code=="" or overlay:return
	var cmd=code.get_slice("/",0)
	var value=code.get_slice("/",1)
	var n=int(value)
	var p=archive.p
	if cmd!="back":sound.sfx("click",-14,1.03 if ui.page=="home" else .95,.025)
	match cmd:
		"back":back()
		"pause":pause_play()
		"resume":resume_game()
		"home":go_home()
		"leave":confirm("출격을 끝낼까요?","진행 중인 전투는 저장되지 않아요.","출격 종료","home")
		"restart":
			if ui.page=="pause":
				confirm("처음부터 다시 할까요?",("지금까지의 진행과 도중에 얻은 유물은 사라져요." if game.challenge else "지금까지의 진행은 사라져요.")+(" 랜덤 횟수도 1회 더 써요." if random_pick else ""),"다시 출격","replay")
			else:restart()
		"replay":restart()
		"full":fullscreen()
		"settings","ability","achievements","routes":push(cmd)
		"sound","toggle":
			var pref="sound" if cmd=="sound" else value
			archive.prefs[pref]=not archive.prefs[pref]
			archive.commit()
			sound.sync(archive.prefs)
		"record":
			push(cmd)
			ui.selected=n
		"hero":
			if n<0 or archive.available(n):select_hero(n)
			else:offer_unlock(n,false)
		"weapon":weapon=n
		"route":
			stage_id=n
			art.prepare_stage(0 if n==6 else n)
			set_sky()
		"mode":
			archive.prefs.mode=archive.MODES[n]
			archive.commit()
		"go","help":
			if cmd=="go" and archive.raw.tutorial:launch()
			else:
				ui.help_start=cmd=="go"
				push("help")
		"drill_in":
			if ui.page=="help":
				ui.navigation.clear()
				begin_run(true)
		"drill_out":
			if rehearsing:
				go_home()
				push("help")
		"drill_again":
			if rehearsing:begin_run(true)
		"help_ok":
			archive.raw.tutorial=true
			archive.commit()
			pop()
			if ui.help_start:launch()
		"random_go":begin_run()
		"run_items":
			if ui.page=="flight":
				pause_play()
				ui.navigation.append(["flight",0,0,"","",""])
				goto_page(cmd)
			else:push(cmd)
		"accept":
			if ui.page!="offer":return
			ui.q=archive.question(ui.list_kind)
			goto_page("question")
		"skip":
			if ui.page=="offer":resolve(false,true)
		"answer":
			if ui.page!="question" or n>=ui.q.options.size():return
			ui.answer=archive.answer(ui.q,ui.q.options[n],ui.task=="review")
			ui.lesson=tutor.local.explain(ui.q,ui.q.options[n])
			sound.sfx("heal" if ui.answer.correct else "back",-10)
			goto_page("answer")
		"continue":
			if ui.page=="answer":resolve(ui.answer.correct)
		"heal_life","heal_bomb":
			if ui.page=="reward":complete_stage(cmd.trim_prefix("heal_"))
		"take":
			if ui.page=="challenge" and game.chooseChallengeArtifact(value):
				art.prepare_stage(game.stageIndex)
				resume_game()
				sound.sfx("relic",-8)
		"backup","search","restore","key","notice":open_entry(cmd)
		"rollback":preview_backup(FileAccess.get_file_as_string(archive.directory+"/astral-bloom-v1.json.bak"))
		"new_record":
			if archive.locked:
				ui.backup=archive.normalize({})
				confirm("새로 시작할까요?","모든 기록이 처음 상태로 돌아가요. 기존 파일은 따로 보관해요.","새로 시작","recover","백업이 있다면 취소하고 백업 복원을 먼저 해 보세요.")
		"recover":
			if archive.restore(ui.backup):
				hero=int(archive.prefs.hero)
				random_pick=archive.prefs.random
				weapon=0
				ui.backup={}
				sound.sync(archive.prefs)
				go_home()
				toast("새 기록으로 시작했어요." if ui.proposal.get("btn")=="새로 시작" else "백업을 복원했어요.")
			else:toast("복원하지 못했어요.")
		"relics","relic_tab","inspect","equip","draw","shop","buy","purchase","reset","redeem","wardrobe","outfit_hero","outfit","wear","tier","choose","preview","pay","get_skin":exchange(cmd,value,n)
		_:study(cmd,value,n)

func offer_unlock(index,play):
	pick_before=[hero,random_pick,weapon]
	hero=index
	random_pick=false
	ui.task="unlock_go" if play else "unlock"
	ui.list_kind="grammar"
	set_sky()
	push("offer")

func undo_pick():
	if pick_before:
		hero=pick_before[0];random_pick=pick_before[1];weapon=pick_before[2]
		pick_before=[]
	set_sky()
	pop()

func restart():
	stage_id=start_id
	go_home()
	launch()

func launch():
	if random_pick:
		if archive.remaining()<=0:
			toast("오늘 랜덤 횟수를 모두 썼어요.")
			return
		var n=archive.draw_random()
		if n<0:return
		hero=n
		weapon=0
		ui.tint=Color(archive.data.HEROES[n].color)
		remember()
		push("random")
		sound.sfx("relic",-8)
	elif not archive.available(hero):offer_unlock(hero,true)
	else:begin_run()

func resolve(correct,skipped=false):
	match ui.task:
		"revive":
			if game.revive(correct):resume_game()
			elif not skipped and game.reviveRemaining>0:goto_page("offer")
			else:finish(false)
		"stage":
			if not correct:complete_stage(null)
			elif game.room<2:goto_page("reward")
			elif game.challenge and game.stageIndex<6:
				ui.proposal={"ids":game.challengeChoices()}
				if ui.proposal.ids:goto_page("challenge")
				else:complete_stage(null)
			else:complete_stage("score")
		"unlock","unlock_go":
			if correct:
				archive.p.unlocks[str(hero)]=archive.today()
				if not archive.commit():
					undo_pick()
					return
				pick_before=[]
				pop()
				if ui.task=="unlock_go":begin_run()
				else:select_hero(hero)
			else:undo_pick()
		"draw":
			ui.shown=archive.get_relic(correct)
			if ui.shown:
				goto_page("reveal")
				sound.sfx("relic",-7)
			else:pop()
		"review","study":
			if ui.task=="review":
				while ui.navigation and ui.navigation.back()[0]=="tutor":ui.navigation.pop_back()
			pop()

func complete_stage(reward):
	if game.challenge and game.room==2 and game.stageIndex<6:art.prepare_stage(game.stageIndex+1)
	if not game.completeQuiz(reward):return
	if game.finished:dispatch_events()
	else:resume_game()

func exchange(cmd,id,n):
	var p=archive.p
	match cmd:
		"shop","relics","wardrobe":
			if ui.page in ["shop","wardrobe","relics","reveal"]:
				ui.navigation=[["home",0,0,"","",""]]
				goto_page(cmd)
			else:push(cmd)
			if cmd=="relics":ui.tab_index=0
			if cmd=="wardrobe":wardrobe_for(hero if hero in archive.HEROES else 0)
		"relic_tab":
			ui.tab_index=n
			ui.scroll=0.
		"inspect":toast("아직 얻지 못한 유물이에요.")
		"equip":
			if not id in p.owned:return
			if id in p.equipped:p.equipped.erase(id)
			elif p.equipped.size()>=3:
				toast("장착한 유물을 눌러 빈자리를 만들어 주세요.")
				return
			else:p.equipped.append(id)
			archive.commit()
			sound.sfx("pickup",-11)
		"draw":
			if not p.tickets:
				toast("주간 첫 클리어나 상점에서 뽑기권을 얻을 수 있어요.")
				return
			ui.task="draw"
			ui.list_kind=["vocab","collocation"].pick_random()
			push("offer")
		"buy":
			if p.dreamShards<archive.COST[id]:
				toast("꿈의결정이 부족해요.")
				return
			var label="유물 뽑기권" if id=="artifact" else "랜덤 리셋권"
			confirm(label+" 교환","꿈의결정 %d개로 %s 1장을 교환할까요?"%[archive.COST[id],label],"교환하기","purchase/"+id,"보유한 꿈의결정  %d개"%p.dreamShards,art.get_tex("shopItems",1 if id=="artifact" else 2))
		"purchase":
			if ui.page!="confirm":return
			var ok=archive.buy(id)
			pop()
			toast("교환을 마쳤어요." if ok else "교환하지 못했어요.")
		"reset":
			if archive.remaining()>0:toast("아직 오늘 랜덤 횟수가 남아 있어요.")
			elif p.randomResetTickets<=0:toast("상점에서 랜덤 리셋권을 교환할 수 있어요.")
			else:confirm("랜덤 횟수 리셋","리셋권 1장을 사용해 오늘 랜덤 횟수 3회를 채울까요?","사용하기","redeem","",art.get_tex("shopItems",2))
		"redeem":
			if ui.page!="confirm":return
			var ok=archive.use_reset()
			pop()
			if ok:toast("오늘 랜덤 횟수 3회를 채웠어요.")
		"outfit_hero":wardrobe_for(archive.HEROES[n])
		"outfit":
			ui.chosen_costume=id
			ui.changed=age
			ui.scroll=0.
		"wear":
			var c=ui.chosen_costume
			if c=="":
				p.costumesEquipped.erase(str(ui.selected))
			elif c in p.costumesOwned and archive.outfits[c].hero==ui.selected:p.costumesEquipped[str(ui.selected)]=c
			else:return
			if archive.commit():
				sound.sfx("relic",-11)
				toast("의상을 갈아입었어요.")
		"tier":
			push(cmd)
			ui.detail=id
			ui.chosen_costume=""
		"choose":ui.chosen_costume=id
		"preview":
			push("wardrobe")
			wardrobe_for(int(archive.outfits[id].hero),id)
		"pay":
			var tier=ui.detail
			var pick=tier=="miracle"
			if pick and not ui.chosen_costume:
				toast("원하는 의상을 먼저 골라 주세요.")
				return
			var ticket=p.costumeTickets[tier]>0
			if not ticket and p.dreamShards<archive.COST[tier]:
				toast("꿈의결정이 부족해요.")
				return
			var cost="보유 티켓 1장" if ticket else "꿈의결정 %d개"%archive.COST[tier]
			var tex=art.get_tex("costumes",archive.costume_index[ui.chosen_costume]) if pick else art.get_tex("costumeTickets",archive.COST.keys().find(tier)-2)
			confirm("의상 선택" if pick else "의상 뽑기",cost+" 사용   ·   "+(archive.outfits[ui.chosen_costume].name if pick else "%d종 중 한 벌을 얻어요."%archive.data.COSTUME_TIERS.filter(func(t):return t.id==tier)[0].lineup.size()),"선택하기" if pick else "뽑기","get_skin","획득 시 자동 착용, 중복 시 꿈의결정 3개를 돌려드려요.",tex)
		"get_skin":
			if ui.page!="confirm":return
			ui.shown=archive.get_costume(ui.detail,ui.chosen_costume)
			if ui.shown:
				ui.shown.skin=true
				sound.sfx("relic",-7)
				goto_page("reveal")
			else:
				pop()
				toast("의상을 얻지 못했어요.")

func wardrobe_for(n,id=null):
	ui.selected=n
	ui.chosen_costume=archive.p.costumesEquipped.get(str(n),"") if id==null else id
	ui.changed=age
	ui.scroll=0.

func study(cmd,id,n):
	var learning=archive.p.learning
	match cmd:
		"library","shelf":
			if cmd=="library":push("library")
			ui.list_kind=["vocab","collocation","grammar","mistakes"][n]
			ui.query_word=""
			ui.shelf=0
			ui.scroll=0.
			ui.shelf_refresh()
		"prev","next","unsearch":
			if cmd=="unsearch":
				ui.query_word=""
				ui.shelf=0
			else:ui.shelf+=1 if cmd=="next" else -1
			ui.scroll=0.
			ui.shelf_refresh()
		"entry":
			push(cmd)
			ui.selected=n
		"lecture","related":
			if cmd=="related":n=archive.books.grammar.find(archive.lecture(ui.q.get("lectureId")))
			if n<0:return
			var lecture=archive.books.grammar[n]
			if not lecture.id in learning.read:
				learning.read.append(lecture.id)
				archive.commit()
			var origin=ui.page
			push("lecture")
			ui.selected=n
			ui.resume_page=origin
		"practice","study","retry_mistake":
			if ui.list_kind=="mistakes" or cmd=="retry_mistake":
				var ready=archive.reviewable()
				if ready.is_empty():
					toast("다시 풀 수 있는 오답이 없어요.")
					return
				ui.task="review"
				if cmd=="practice":ui.q=archive.practice_item(ready[0])
			else:
				ui.task="study"
				ui.q=archive.question(ui.list_kind,ui.selected if cmd=="study" else -1)
			push("question")
		"tutor","mistake","next_mistake":
			var ready=archive.reviewable()
			if ready.is_empty():
				toast("다시 풀 수 있는 오답이 생기면 루미가 함께 복습해 줘요.")
				return
			if cmd=="next_mistake":
				if ready.size()>1:ready.erase(ui.selected)
				n=ready.pick_random()
				ui.scroll=0.
				tutor.cancel()
			else:
				if cmd=="tutor":n=ready.pick_random()
				if n not in ready:return
				push("tutor")
			ui.selected=n
			ui.q=archive.practice_item(n)
			ui.lesson=tutor.local.explain(ui.q)
			ui.tutor_text=""
			ui.tutor_status=""
		"old_record":
			if n>=0 and n<learning.mistakes.size():confirm("예전 오답 기록","문제 내용이 남아 있지 않아 다시 풀 수 없어요. 이 기록을 지울까요?","지우기","delete_legacy/"+str(n))
		"delete_legacy":
			if ui.page=="confirm" and n>=0 and n<learning.mistakes.size() and not archive.valid_mistake(learning.mistakes[n]):
				learning.mistakes.remove_at(n)
				archive.commit()
				pop()
		"clear_mistakes":confirm("오답장 비우기","기록한 오답 %d개를 모두 지울까요? 학습 횟수는 남아요."%learning.mistakes.size(),"지우기","delete_all")
		"remove_mistake":confirm("오답 지우기",ui.q.prompt,"지우기","delete_one")
		"delete_all","delete_one":
			if ui.page!="confirm":return
			if cmd=="delete_one":learning.mistakes=learning.mistakes.filter(func(m):return not m is Dictionary or m.get("id")!=ui.q.id)
			else:learning.mistakes=[]
			archive.commit()
			pop()
			if ui.page=="tutor":pop()
		"tutor_settings":push(cmd)
		"model","remember_key","forget":tutor.option(cmd,n)
		"ask_tutor":
			if tutor.online:confirm("온라인 해설","이 문제와 고른 답을 외부 AI에 보내 해설을 받을까요? 이용료가 나올 수 있어요.","요청하기","send_explanation")
		"send_explanation":
			if not tutor.online or ui.page!="confirm":return
			pop()
			ui.tutor_status="해설을 기다리는 중"
			var uid=ui.q.id
			tutor.explain(ui.q,func(status,body):
				if ui.page=="tutor" and ui.q.id==uid:
					ui.tutor_status=status
					ui.tutor_text=body)

func notices():
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://data/legal.json"))
	var lines=PackedStringArray(["ASTRAL BLOOM    ·    아스트랄 블룸","게임과 캐릭터, 그림, 원곡 및 학습 자료는 기존 Astral Bloom 웹 프로젝트의 자료를 사용했습니다.","Godot 이식, 게임 연출, 인터페이스, 음향 재구성과 도구 제작    ·    아스트라","","ENGINE    /    "+data.engine.name,data.engine.license])
	for name in data.fonts:lines.append("FONT    /    "+name+"\n\n"+data.fonts[name])
	lines.append("THIRD-PARTY COMPONENTS")
	for item in data.components:
		lines.append("\n"+item.name)
		for part in item.parts:
			lines.append("License    "+part.license)
			for text in part.copyright:lines.append("Copyright    "+text)
			lines.append(", ".join(part.files))
	for title in data.notices:
		lines.append("\n\n"+title+"\n\n"+data.notices[title])
	return "\n".join(lines)

func open_entry(purpose):
	var body=""
	if purpose=="notice":body=notices()
	if purpose=="backup":
		if archive.locked:
			toast("기존 저장 파일은 그대로 보관하고 있어요.")
			return
		body=JSON.stringify(archive.raw,"  ")
		var path=archive.directory+"/export-%d.json"%int(Time.get_unix_time_from_system()*1000)
		var f=FileAccess.open(path,FileAccess.WRITE)
		if f:
			f.store_string(body)
			f.flush()
			f.close()
		if FileAccess.get_file_as_string(path)!=body:
			toast("파일을 저장할 수 없어요. 내용을 복사해 주세요.")
	if purpose=="search":body=ui.query_word
	if purpose=="key" and not tutor.online:return
	overlay=Editor.new()
	add_child(overlay)
	overlay.present(self,purpose,body)

func close_entry():
	if not overlay:return
	if OS.has_feature("mobile"):DisplayServer.virtual_keyboard_hide()
	overlay.queue_free()
	overlay=null
	keys.clear()

func accept_entry(purpose,text):
	match purpose:
		"search":
			ui.query_word=text.strip_edges()
			ui.shelf=0
			ui.scroll=0.
			ui.shelf_refresh()
			close_entry()
		"restore":preview_backup(text)
		"key":
			tutor.set_secret(text.strip_edges())
			close_entry()
		_:close_entry()

func preview_backup(text):
	var b=archive.read_backup(text)
	if not b:
		if overlay:
			overlay.set_hint("백업을 읽을 수 없어요. 내용을 모두 붙여넣었는지 확인해 주세요.")
			overlay.hint.add_theme_color_override("font_color",Color("ffbb9a"))
		else:toast("백업을 읽을 수 없어요.")
		return
	close_entry()
	ui.backup=b
	var c=b.campaign
	confirm("백업을 복원할까요?","유물 %d종   ·   의상 %d벌   ·   꿈의결정 %d개\n학습 기록 %d회   ·   오답 %d개"%[c.owned.size(),c.costumesOwned.size(),c.dreamShards,c.learning.total,c.learning.mistakes.size()],"복원하기","recover","지금 기록이 모두 이 백업으로 바뀌어요. 기존 파일은 따로 보관해요.")

func qa():
	if automation:await load("res://dev/session.gd").new().run(self)
